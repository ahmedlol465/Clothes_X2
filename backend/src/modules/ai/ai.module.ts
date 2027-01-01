import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';

import { AiController } from './ai.controller';
import { AiService } from './ai.service';
import { ClothingAnalyzerService } from './analyzers/clothing-analyzer.service';
import { CloudflareVisionAnalyzer } from './analyzers/cloudflare-vision.analyzer';

@Module({
  imports: [ConfigModule],
  controllers: [AiController],
  providers: [AiService, ClothingAnalyzerService, CloudflareVisionAnalyzer],
  exports: [AiService, ClothingAnalyzerService],
})
export class AiModule {}
