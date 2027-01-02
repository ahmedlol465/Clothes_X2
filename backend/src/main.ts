import 'reflect-metadata';

import { Logger, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory, Reflector } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { useContainer } from 'class-validator';
import compression from 'compression';
import express from 'express';
import helmet from 'helmet';

import { AppModule } from './app.module';
import { AllExceptionsFilter } from './common/filters/all-exceptions.filter';
import { STORAGE_DIR } from './common/storage/storage';
import { createRateLimiter } from './common/middleware/rate-limit';
import { ResponseInterceptor } from './common/interceptors/response.interceptor';

const limiter = createRateLimiter();
setInterval(limiter.sweep, 5 * 60 * 1000).unref();

async function bootstrap() {
  const logger = new Logger('Bootstrap');

  const app = await NestFactory.create(AppModule, { bufferLogs: false, rawBody: true });
  (app as any).useBodyParser("json", { limit: "25mb" });

  useContainer(app.select(AppModule), { fallbackOnErrors: true });

  const config = app.get(ConfigService);
  const port = config.get<number>('app.port') ?? 3000;
  const prefix = config.get<string>('app.globalPrefix') ?? 'api';

  // Behind a tunnel or reverse proxy every request would otherwise share the
  // proxy's IP (one login bucket for everybody). Set TRUST_PROXY=1 behind one proxy.
  const trustProxy = process.env.TRUST_PROXY;
  if (trustProxy) {
    (app.getHttpAdapter().getInstance() as any).set(
      'trust proxy',
      /^\d+$/.test(trustProxy) ? Number(trustProxy) : trustProxy,
    );
  }
  app.setGlobalPrefix(prefix);
  // Every API response is per-caller and per-Origin, so no shared cache may
  // store one. Without this the CDN in front of the API cached responses
  // (there was no Cache-Control at all) and could hand a caller the
  // Access-Control-Allow-Origin of a different origin, which a browser reports
  // as a CORS failure - intermittent, roughly half of the requests, and it
  // looked like the app was broken. `no-store` keeps preflights and payloads
  // out of the edge cache entirely.
  app.use((_req: any, res: any, next: any) => {
    res.setHeader(
      'Cache-Control',
      'no-store, no-cache, must-revalidate, private',
    );
    res.setHeader('Pragma', 'no-cache');
    next();
  });
  app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
  app.use(compression());
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: false,
      transform: true,
      transformOptions: { enableImplicitConversion: true },
    }),
  );
  app.useGlobalFilters(new AllExceptionsFilter());
  app.useGlobalInterceptors(new ResponseInterceptor());

  // CORS: never combine wildcard origins with credentials. Default origins are
  // localhost dev ports only; production must set CORS_ORIGINS explicitly.
  const configuredOrigins = config.get<string[]>('app.corsOrigins') ?? [];
  // An explicit `*` means dev-permissive: reflect any origin, no credentials.
  if (configuredOrigins.includes('*')) {
    app.enableCors({
      origin: true,
      exposedHeaders: ['X-Total-Count'],
      maxAge: 600,
    });
  } else {
    const hasExplicitOrigins = configuredOrigins.length > 0;
    // Default: the Flutter dev/web server picks a free localhost port, so any
    // localhost or 127.0.0.1 port is allowed (no credentials).
    const corsOrigins = hasExplicitOrigins
      ? configuredOrigins
      : [/^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/];
    app.enableCors({
      origin: corsOrigins,
      credentials: hasExplicitOrigins,
      exposedHeaders: ['X-Total-Count'],
      // The browser may reuse a preflight for ten minutes; the edge may not
      // reuse it at all (see the Cache-Control middleware above).
      maxAge: 600,
    });
  }

  // The limiter runs AFTER CORS on purpose: a 429 without
  // Access-Control-Allow-Origin is invisible to a browser, which reports it as
  // a CORS failure instead of "too many requests". Registered before
  // enableCors it produced exactly that, and the web app looked broken.
  app.use(limiter.middleware);

  if (config.get<boolean>('app.enableSwagger') ?? true) {
    const documentConfig = new DocumentBuilder()
      .setTitle('SmartWardrobe API')
      .setDescription(
        'NestJS main backend for the SmartWardrobe AI fashion stylist. ' +
          'Implements the documented API overview: Auth, Users, Wardrobe, AI, ' +
          'Outfits, Planner, Shopping, Admin, plus the Home/Today command centre.',
      )
      .setVersion('1.0.0')
      .addBearerAuth(
        { type: 'http', scheme: 'bearer', bearerFormat: 'JWT', in: 'header' },
        'bearer',
      )
      .addTag('Home', 'Section 4.2 - the daily personalised command centre')
      .addTag('Auth', 'Section 8.1')
      .addTag('Users', 'Section 8.2')
      .addTag('Wardrobe', 'Section 8.3')
      .addTag('AI', 'Section 8.4')
      .addTag('Outfits', 'Section 8.5')
      .addTag('Planner', 'Section 8.6')
      .addTag('Shopping', 'Section 8.7')
      .addTag('Admin', 'Section 8.8')
      .addTag('Weather', 'Live conditions via keyless Open-Meteo')
      .build();

    const document = SwaggerModule.createDocument(app, documentConfig);
    SwaggerModule.setup('docs', app, document, {
      swaggerOptions: { persistAuthorization: true },
    });
    logger.log(`Swagger UI:  http://localhost:${port}/docs`);
  }

  // Uploaded photos are saved in backend/storage and their URLs are
  // http://<host>/storage/<file>. Nothing served that folder, so every
  // saved item showed the placeholder icon. Serve it (outside the /api prefix).
  app.use('/storage', express.static(STORAGE_DIR, { maxAge: '7d', index: false }));

  await app.listen(port, '0.0.0.0');
  logger.log(`SmartWardrobe API listening on http://localhost:${port}/${prefix}`);
  // Load the clothing model and label bank now, in the background, so the
  // first photo a user adds does not pay the whole model start-up cost.
  if (!/^(off|0|false|no)$/i.test(String(process.env.CLOTHING_VISION || ''))) {
    const t0 = Date.now();
    void require('./clothing-vision/encoder')
      .warmup()
      .then((ok: boolean) =>
        logger.log(`Clothing model warm-up ${ok ? 'done' : 'unavailable'} in ${Date.now() - t0} ms`),
      );
  }
  logger.log(`Health check:  http://localhost:${port}/${prefix}/health`);
}

void bootstrap();
