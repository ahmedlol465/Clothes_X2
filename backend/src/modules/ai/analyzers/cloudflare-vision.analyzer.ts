import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import sharp from 'sharp';

import { analyzeColor } from '../../../clothing-vision/color';
import type {
  ClothingAnalyzerInput,
  ClothingAnalyzerResult,
} from './clothing-analyzer.service';

/**
 * Hosted clothing analysis (Cloudflare Workers AI vision).
 *
 * The local transformers.js pipeline is the honest analyzer, but it cannot run
 * on this deployment: loading the ONNX model blocks the Node event loop long
 * enough that the reverse proxy times it out and the process is restarted. This
 * analyzer asks a hosted vision model for the same tag set instead, so a photo
 * still becomes a wardrobe item — and the local pipeline stays available behind
 * `AI_ANALYZER=local`.
 *
 * Two rules carried over from `src/clothing-vision/`:
 *
 *   1. The result shape is the one the wardrobe and stylist services already
 *      consume, so nothing downstream changes.
 *   2. Colour is measured off the garment's own pixels (`analyzeColor`) rather
 *      than taken from the model's description. A vision model asked for the
 *      colour of a navy blazer answers "blue"; the pixel read answers "Navy".
 *      The model's own colour is kept in the payload for the record.
 *
 * A missing token or a failed call is reported as `model_unavailable`, never as
 * "this does not look like clothing" — the same contract the local analyzer
 * keeps, so the client can answer 503 instead of blaming the photo.
 */

/** The tag vocabulary, copied from the local prompt bank so both analyzers agree. */
const GARMENT_SLOTS: Record<string, string> = {
  'T-Shirt': 'Tops',
  Shirt: 'Tops',
  'Polo Shirt': 'Tops',
  Blouse: 'Tops',
  'Tank Top': 'Tops',
  Sweater: 'Tops',
  Hoodie: 'Tops',
  Cardigan: 'Tops',
  Jacket: 'Outerwear',
  Blazer: 'Outerwear',
  Coat: 'Outerwear',
  Suit: 'Outerwear',
  Jeans: 'Bottoms',
  Chinos: 'Bottoms',
  Pants: 'Bottoms',
  Shorts: 'Bottoms',
  Dress: 'Dresses',
  Jumpsuit: 'Dresses',
  Sneakers: 'Shoes',
  'Dress Shoes': 'Shoes',
  Boots: 'Shoes',
  Sandals: 'Shoes',
  'Flip Flops': 'Shoes',
  Flats: 'Shoes',
  Scarf: 'Accessories',
  Sunglasses: 'Accessories',
  Handbag: 'Accessories',
};

const COLORS = [
  'Black', 'White', 'Beige', 'Navy', 'Blue', 'Denim', 'Grey', 'Charcoal',
  'Brown', 'Tan', 'Cream', 'Green', 'Olive', 'Red', 'Burgundy', 'Pink',
  'Purple', 'Yellow', 'Orange', 'Multicolor',
];

const STYLES = [
  'Casual', 'Smart Casual', 'Formal', 'Elegant', 'Sporty',
  'Streetwear', 'Preppy', 'Boho', 'Minimal', 'Vintage',
];

const PATTERNS = [
  'Plain', 'Striped', 'Checked', 'Floral', 'Polka Dot',
  'Graphic Print', 'Camo', 'Colour Blocked',
];

const MATERIALS = [
  'Cotton', 'Denim', 'Leather', 'Suede', 'Wool', 'Knit',
  'Silk', 'Linen', 'Nylon', 'Polyester',
];

const SEASONS = ['Spring / Summer', 'Autumn / Winter', 'All Season'];

const FORMALITIES = [
  'Casual', 'Smart Casual', 'Business Casual', 'Formal',
  'Elegant', 'Sporty', 'Loungewear',
];

const GENDERS = ['Male', 'Female', 'Unisex'];

/** Formality is a property of the garment class, not something a photo shows. */
const FORMALITY_BY_SUBCATEGORY: Record<string, string> = {
  Suit: 'Formal',
  Blazer: 'Smart Casual',
  'Dress Shoes': 'Formal',
  'Dress Shirt': 'Smart Casual',
  Coat: 'Smart Casual',
  Jacket: 'Casual',
  Hoodie: 'Casual',
  Sweater: 'Casual',
  Cardigan: 'Casual',
  'T-Shirt': 'Casual',
  Polo: 'Smart Casual',
  Blouse: 'Smart Casual',
  'Tank Top': 'Casual',
  Skirt: 'Casual',
  Dress: 'Elegant',
  Jumpsuit: 'Elegant',
  Jeans: 'Casual',
  Chinos: 'Smart Casual',
  Pants: 'Smart Casual',
  Shorts: 'Casual',
  Sneakers: 'Casual',
  Boots: 'Casual',
  Sandals: 'Casual',
  'Flip Flops': 'Casual',
  Flats: 'Casual',
  Scarf: 'Smart Casual',
  Sunglasses: 'Casual',
  Handbag: 'Smart Casual',
};

function prompt(): string {
  return [
    'You are a clothing catalogue tagger. Look at the photo and reply with ONE JSON object, nothing else.',
    '',
    'Only tag a photo that shows ONE garment by itself: laid flat, on a hanger, or a product shot.',
    'If the photo shows a person, a face, a body, several garments together, or a room, reply exactly: {"is_clothing": false}',
    'If the photo does not show a single piece of clothing, reply exactly: {"is_clothing": false}',
    '',
    'Otherwise reply with this shape:',
    '{"is_clothing": true, "category": "...", "subcategory": "...", "color": "...", "style": "...", "pattern": "...", "material": "...", "season": "...", "formality": "...", "gender": "...", "confidence": 0.9, "uncertain": []}',
    '',
    'Pick the closest allowed value for every field. Never invent a value outside these lists.',
    `category: ${[...new Set(Object.values(GARMENT_SLOTS))].join(', ')}`,
    `subcategory: ${Object.keys(GARMENT_SLOTS).join(', ')}`,
    `color: ${COLORS.join(', ')}`,
    `style: ${STYLES.join(', ')}`,
    `pattern: ${PATTERNS.join(', ')}`,
    `material: ${MATERIALS.join(', ')}`,
    `season: ${SEASONS.join(', ')}`,
    `formality: ${FORMALITIES.join(', ')}`,
    `gender: ${GENDERS.join(', ')}`,
    'confidence: 0 to 1, how sure you are of the whole tag set.',
    'uncertain: names of the attributes you had to guess, e.g. ["material"].',
    '',
    'Answer with the JSON object immediately. Do not explain.',
  ].join('\n');
}

/** Case-insensitive snap onto the declared vocabulary. */
function snap(value: unknown, allowed: string[], fallback: string): string {
  const text = String(value ?? '').trim();
  if (!text) return fallback;
  const lower = text.toLowerCase();
  const exact = allowed.find((v) => v.toLowerCase() === lower);
  if (exact) return exact;
  const contains = allowed.find((v) => lower.includes(v.toLowerCase()) || v.toLowerCase().includes(lower));
  return contains ?? fallback;
}

function firstJsonObject(text: string): any {
  const cleaned = String(text || '')
    .replace(/```(?:json)?/gi, '')
    .replace(/```/g, '')
    .trim();
  const start = cleaned.indexOf('{');
  const end = cleaned.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  try {
    return JSON.parse(cleaned.slice(start, end + 1));
  } catch {
    return null;
  }
}

@Injectable()
export class CloudflareVisionAnalyzer {
  private readonly logger = new Logger(CloudflareVisionAnalyzer.name);

  constructor(private readonly config: ConfigService) {}

  private setting(key: string): string {
    return String(this.config.get<string>(`ai.cloudflare.${key}`) ?? '').trim();
  }

  private get accountId(): string {
    return this.setting('accountId');
  }

  private get apiToken(): string {
    return this.setting('apiToken');
  }

  private get model(): string {
    return this.setting('visionModel') || '@cf/qwen/qwen3.8-27b';
  }

  get configured(): boolean {
    return Boolean(this.accountId && this.apiToken);
  }

  async analyze(input: ClothingAnalyzerInput): Promise<ClothingAnalyzerResult> {
    if (!this.configured) {
      return this.unavailable(
        'Photo analysis is unavailable right now: no vision model credentials are configured on the server.',
        'CF_ACCOUNT_ID / CF_API_TOKEN are not set',
      );
    }

    let bytes = input.bytes;
    if (!bytes || !bytes.length) {
      return {
        success: false,
        source: 'cloudflare-vision',
        error_type: 'unreadable_image',
        error: 'No image data was provided, so the photo could not be analysed.',
        retake: ['Send the photo itself, not only a file name.'],
        analyzedAt: new Date().toISOString(),
        filename: input.filename,
      };
    }

    let answer: any;
    try {
      const image = await this.prepare(bytes);
      answer = await this.callModel(image);
    } catch (error) {
      const message = String((error as Error)?.message || error).slice(0, 240);
      this.logger.warn(`Cloudflare vision call failed: ${message}`);
      return this.unavailable(
        'Photo analysis is unavailable right now: the hosted vision model did not answer.',
        message,
      );
    }

    if (!answer) {
      return this.unavailable(
        'Photo analysis is unavailable right now: the hosted vision model returned an unreadable answer.',
        'empty or non-JSON model output',
      );
    }

    if (answer.is_clothing === false) {
      return {
        success: false,
        source: 'cloudflare-vision',
        error_type: 'non_clothing',
        error: 'This does not look like a piece of clothing.',
        retake: ['Photograph one garment, laid flat or on a hanger, with the whole item in frame.'],
        analyzedAt: new Date().toISOString(),
        filename: input.filename,
        model: { id: this.model, provider: 'cloudflare-workers-ai' },
      };
    }

    // Colour comes from the garment's pixels when the measurement is confident
    // enough to stand on its own; otherwise the model's answer is kept.
    let colorDetail: Record<string, unknown> | null = null;
    let measuredColor: string | null = null;
    try {
      const measured: any = await analyzeColor(bytes);
      if (measured?.color) {
        colorDetail = measured;
        if (Number(measured.confidence) >= 0.45) measuredColor = String(measured.color);
      }
    } catch (error) {
      this.logger.warn(`Colour measurement failed: ${(error as Error).message}`);
    }

    return this.project(answer, input, measuredColor, colorDetail);
  }

  /** Downscale before upload: a phone photo is 3-5 MB and the model wants far less. */
  private async prepare(bytes: Buffer): Promise<string> {
    const resized = await sharp(bytes)
      .rotate()
      .resize({ width: 768, height: 768, fit: 'inside', withoutEnlargement: true })
      .jpeg({ quality: 82 })
      .toBuffer();
    return `data:image/jpeg;base64,${resized.toString('base64')}`;
  }

  private async callModel(dataUrl: string): Promise<any> {
    const timeoutMs = Number(this.setting('timeoutMs')) || 30000;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);

    try {
      const response = await fetch(
        `https://api.cloudflare.com/client/v4/accounts/${this.accountId}/ai/run/${this.model}`,
        {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${this.apiToken}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            messages: [
              {
                role: 'user',
                content: [
                  { type: 'text', text: prompt() },
                  { type: 'image_url', image_url: { url: dataUrl } },
                ],
              },
            ],
            max_tokens: 600,
            chat_template_kwargs: { enable_thinking: false },
          }),
          signal: controller.signal,
        },
      );

      const body: any = await response.json().catch(() => null);
      if (!response.ok || body?.success === false) {
        const detail = body?.errors?.[0]?.message || `HTTP ${response.status}`;
        throw new Error(String(detail).slice(0, 200));
      }

      const content = body?.result?.choices?.[0]?.message?.content;
      return firstJsonObject(String(content ?? ''));
    } finally {
      clearTimeout(timer);
    }
  }

  private project(
    answer: any,
    input: ClothingAnalyzerInput,
    measuredColor: string | null,
    colorDetail: Record<string, unknown> | null,
  ): ClothingAnalyzerResult {
    const subcategory = snap(answer.subcategory, Object.keys(GARMENT_SLOTS), '');
    if (!subcategory) {
      // No recognisable garment class: treat it as not clothing rather than
      // forcing the item into "Tops" with a guessed name.
      return {
        success: false,
        source: 'cloudflare-vision',
        error_type: 'non_clothing',
        error: 'This does not look like a piece of clothing.',
        retake: ['Photograph one garment, laid flat or on a hanger, with the whole item in frame.'],
        analyzedAt: new Date().toISOString(),
        filename: input.filename,
        model: { id: this.model, provider: 'cloudflare-workers-ai' },
      };
    }

    const category = GARMENT_SLOTS[subcategory];
    const color = measuredColor || snap(answer.color, COLORS, 'White');
    const style = snap(answer.style, STYLES, 'Casual');
    const pattern = snap(answer.pattern, PATTERNS, 'Plain');
    const material = snap(answer.material, MATERIALS, 'Cotton');
    const season = snap(answer.season, SEASONS, 'All Season');
    const formality = snap(
      answer.formality,
      FORMALITIES,
      FORMALITY_BY_SUBCATEGORY[subcategory] || 'Casual',
    );
    const gender = snap(answer.gender, GENDERS, 'Unisex');

    const confidenceRaw = Number(answer.confidence);
    const confidence = Number.isFinite(confidenceRaw)
      ? Math.max(0, Math.min(1, confidenceRaw))
      : 0.6;

    const uncertain = Array.isArray(answer.uncertain)
      ? answer.uncertain
          .map((v: unknown) => String(v).toLowerCase().trim())
          .filter((v: string) => ['style', 'season', 'pattern', 'material', 'gender', 'color', 'category'].includes(v))
      : [];

    return {
      success: true,
      source: 'cloudflare-vision',
      category,
      subcategory,
      color,
      pattern,
      material,
      style,
      season,
      gender,
      formality,
      isOnePiece: subcategory === 'Dress' || subcategory === 'Jumpsuit',
      isWinterWear: season === 'Autumn / Winter',
      suggestedName: `${color} ${subcategory}`.trim(),
      confidence: Number(confidence.toFixed(4)),
      confidenceKind: 'model',
      colorDetail: colorDetail
        ? { ...colorDetail, modelColor: snap(answer.color, COLORS, '') || null, cutout: 'none' }
        : { primary: color, method: 'vision-model', modelColor: snap(answer.color, COLORS, '') || null },
      uncertainAttributes: uncertain,
      model: {
        id: this.model,
        provider: 'cloudflare-workers-ai',
        task: 'Image-to-Text',
        raw: {
          category: answer.category ?? null,
          subcategory: answer.subcategory ?? null,
          color: answer.color ?? null,
          style: answer.style ?? null,
          pattern: answer.pattern ?? null,
          material: answer.material ?? null,
          season: answer.season ?? null,
          formality: answer.formality ?? null,
          gender: answer.gender ?? null,
          confidence: Number.isFinite(confidenceRaw) ? confidenceRaw : null,
        },
      },
      analyzedAt: new Date().toISOString(),
      filename: input.filename,
    };
  }

  private unavailable(error: string, detail: string): ClothingAnalyzerResult {
    return {
      success: false,
      source: 'cloudflare-vision',
      error_type: 'model_unavailable',
      error,
      detail,
      analyzedAt: new Date().toISOString(),
      model: { id: this.model, provider: 'cloudflare-workers-ai' },
    };
  }
}
