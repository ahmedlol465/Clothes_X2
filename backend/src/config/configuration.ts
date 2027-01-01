import { registerAs } from '@nestjs/config';

const bool = (value: string | undefined, fallback: boolean): boolean => {
  if (value === undefined || value === '') return fallback;
  return ['1', 'true', 'yes', 'on'].includes(value.toLowerCase());
};

const int = (value: string | undefined, fallback: number): number => {
  const parsed = Number.parseInt(value ?? '', 10);
  return Number.isFinite(parsed) ? parsed : fallback;
};

export const appConfig = registerAs('app', () => ({
  env: process.env.NODE_ENV ?? 'development',
  // Flutter and .env.example default to 3002; keep the fallback in sync.
  port: int(process.env.PORT, 3002),
  globalPrefix: process.env.API_PREFIX ?? 'api',
  corsOrigins: (process.env.CORS_ORIGINS ?? '*')
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean),
  enableSwagger: bool(process.env.ENABLE_SWAGGER, true),
  seedOnBoot: bool(process.env.SEED_ON_BOOT, true),
}));

export const databaseConfig = registerAs('database', () => ({
  // MySQL is the only datastore. There is no SQLite fallback: the API needs a
  // reachable MySQL server (see .env.example) or it refuses to boot.
  type: 'mysql',
  logging: bool(process.env.DB_LOGGING, false),
  // Default OFF: TypeORM's synchronize keeps trying to "fix" MariaDB json
  // columns (they report back as longtext) by dropping and re-adding them,
  // which silently wipes user data (style profiles were lost this way).
  // Fresh deployments get their schema from `npm run seed`, whose CLI
  // bootstrap still synchronizes on an empty database.
  synchronize: bool(process.env.DB_SYNCHRONIZE, false),
  host: process.env.DB_HOST ?? '127.0.0.1',
  port: int(process.env.DB_PORT, 3306),
  username: process.env.DB_USERNAME ?? 'root',
  password: process.env.DB_PASSWORD ?? '',
  database: process.env.DB_NAME ?? 'smartwardrobe',
  charset: 'utf8mb4',
}));

export const redisConfig = registerAs('redis', () => ({
  host: process.env.REDIS_HOST ?? 'localhost',
  port: int(process.env.REDIS_PORT, 6379),
  password: process.env.REDIS_PASSWORD || undefined,
  ttlSeconds: int(process.env.REDIS_TTL_SECONDS, 300),
  /**
   * `auto` connects and silently degrades to the in-process cache when the
   * server is unreachable, so a missing Redis never blocks the API.
   */
  mode: process.env.REDIS_MODE ?? 'auto',
  keyPrefix: process.env.REDIS_KEY_PREFIX ?? 'sw:',
}));

export const googleConfig = registerAs('google', () => ({
  // Web OAuth 2.0 Client ID from Google Cloud Console. Empty means the
  // Google sign-in endpoint answers "not configured" instead of guessing.
  clientId: process.env.GOOGLE_CLIENT_ID ?? '',
}));

export const jwtConfig = registerAs('jwt', () => {
  const accessSecret = process.env.JWT_ACCESS_SECRET;
  const refreshSecret = process.env.JWT_REFRESH_SECRET;

  if (!accessSecret || !refreshSecret) {
    const env = process.env.NODE_ENV ?? 'development';
    if (env === 'production') {
      throw new Error(
        'JWT_ACCESS_SECRET and JWT_REFRESH_SECRET must be set in production. ' +
        'Generate strong secrets (e.g. `openssl rand -hex 32`) and configure them.',
      );
    }
    console.warn(
      '[jwt] WARNING: JWT_ACCESS_SECRET / JWT_REFRESH_SECRET not set. ' +
        'Using insecure development defaults. Do not deploy to production with these values.',
    );
  }

  return {
    accessSecret: accessSecret ?? 'smartwardrobe-dev-access-secret',
    refreshSecret: refreshSecret ?? 'smartwardrobe-dev-refresh-secret',
    accessTtl: process.env.JWT_ACCESS_TTL ?? '15m',
    refreshTtl: process.env.JWT_REFRESH_TTL ?? '30d',
    bcryptRounds: int(process.env.BCRYPT_ROUNDS, 10),
  };
});

export const storageConfig = registerAs('storage', () => ({
  driver: process.env.STORAGE_DRIVER ?? 'local',
  localPath: process.env.STORAGE_LOCAL_PATH ?? 'storage',
  publicBaseUrl: process.env.STORAGE_PUBLIC_BASE_URL ?? 'http://localhost:3000/api/storage',
  s3Endpoint: process.env.S3_ENDPOINT,
  s3Region: process.env.S3_REGION ?? 'us-east-1',
  s3Bucket: process.env.S3_BUCKET,
  s3AccessKeyId: process.env.S3_ACCESS_KEY_ID,
  s3SecretAccessKey: process.env.S3_SECRET_ACCESS_KEY,
  maxUploadBytes: int(process.env.MAX_UPLOAD_BYTES, 10 * 1024 * 1024),
}));

export const weatherConfig = registerAs('weather', () => ({
  // Keyless Open-Meteo first, so a fresh checkout gets real conditions.
  // Set WEATHER_PROVIDER=openweathermap with a key to prefer that instead.
  provider: process.env.WEATHER_PROVIDER ?? 'open-meteo',
  apiKey: process.env.OPENWEATHERMAP_API_KEY,
  units: process.env.WEATHER_UNITS ?? 'metric',
  defaultLocation: process.env.DEFAULT_LOCATION ?? 'Cairo',
  defaultCountry: process.env.DEFAULT_COUNTRY ?? 'EG',
  cacheTtlSeconds: int(process.env.WEATHER_CACHE_TTL, 900),
}));

export const aiConfig = registerAs('ai', () => ({
  /** Endpoint of the FastAPI AI service described in the architecture doc. */
  serviceUrl: process.env.AI_SERVICE_URL ?? 'http://localhost:8000',
  timeoutMs: int(process.env.AI_SERVICE_TIMEOUT_MS, 20000),
  /** `rule-engine` keeps everything in-process; `http` proxies to FastAPI. */
  mode: process.env.AI_MODE ?? 'rule-engine',
  /**
   * Which clothing analyzer wardrobe/stylist use.
   * `local` (default) = transformers.js; `python` = FastAPI with local fallback;
   * `auto` = python when AI_MODE=http, else local.
   */
  analyzer: process.env.AI_ANALYZER ?? 'local',
  /**
   * Hosted vision model used by `AI_ANALYZER=cloudflare`. The token is the
   * Workers AI token for the account that already serves the try-on route.
   */
  cloudflare: {
    accountId: process.env.CF_ACCOUNT_ID ?? '',
    apiToken: process.env.CF_API_TOKEN ?? '',
    visionModel: process.env.CF_VISION_MODEL ?? '@cf/qwen/qwen3.8-27b',
    timeoutMs: int(process.env.CF_VISION_TIMEOUT_MS, 30000),
  },
  minMatchScore: int(process.env.AI_MIN_MATCH_SCORE, 55),
  maxRecommendations: int(process.env.AI_MAX_RECOMMENDATIONS, 12),
  /**
   * Floor below which an analysed attribute must not overwrite a value the user
   * typed. "Never let a model overwrite a human" is a wardrobe decision, so it
   * lives here rather than in the Python service, which has no idea a human was
   * involved.
   */
  minStoreConfidence: Number.parseFloat(process.env.AI_MIN_STORE_CONFIDENCE ?? '0.2') || 0.2,
}));

export const queueConfig = registerAs('queue', () => ({
  /** BullMQ is wired but disabled unless Redis is explicitly enabled. */
  enabled: bool(process.env.QUEUE_ENABLED, false),
  name: process.env.QUEUE_NAME ?? 'smartwardrobe',
  concurrency: int(process.env.QUEUE_CONCURRENCY, 4),
}));

export const configFactories = [
  appConfig,
  databaseConfig,
  redisConfig,
  jwtConfig,
  googleConfig,
  storageConfig,
  weatherConfig,
  aiConfig,
  queueConfig,
];

export const configuration = () =>
  configFactories.reduce<Record<string, unknown>>((acc, factory) => {
    const [, value] = (factory as unknown as () => [string, unknown])();
    return { ...acc, ...(value as Record<string, unknown>) };
  }, {});
