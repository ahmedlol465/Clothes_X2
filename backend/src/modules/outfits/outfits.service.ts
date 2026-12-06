import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { In, Repository } from 'typeorm';
import { v4 as uuidv4 } from 'uuid';

import { aiEngine, memoryStore } from '../../common/legacy/legacy-modules';
import { DEMO_USER_ID } from '../../database/demo-data';
import { readStoredStyleProfile } from '../../common/legacy/legacy-style';
import { LegacyItem } from '../../common/legacy/legacy.types';
import { filterGenderCompatible } from '../../gender';
import {
  Outfit,
  OutfitItem,
  OutfitFeedback,
} from '../../database/entities/outfit.entity';
import { StyleProfile } from '../../database/entities/identity.entity';
import { CreateOutfitDto } from './dto/create-outfit.dto';
import { Wardrobe, WardrobeItem } from '../../database/entities/wardrobe.entity';
import { applyFreshnessRotation } from '../../freshness';
import * as weatherEngine from '../../weather';
import { OutfitIntentService } from './outfit-intent.service';
import { OutfitReasonService } from './outfit-reason.service';

@Injectable()
export class OutfitsService {
  constructor(
    @InjectRepository(Outfit)
    private readonly outfitRepo: Repository<Outfit>,
    @InjectRepository(OutfitItem)
    private readonly outfitItemRepo: Repository<OutfitItem>,
    @InjectRepository(OutfitFeedback)
    private readonly feedbackRepo: Repository<OutfitFeedback>,
    @InjectRepository(WardrobeItem)
    private readonly itemRepo: Repository<WardrobeItem>,
    @InjectRepository(Wardrobe)
    private readonly wardrobeRepo: Repository<Wardrobe>,
    @InjectRepository(StyleProfile)
    private readonly styleProfileRepo: Repository<StyleProfile>,
    private readonly reasons: OutfitReasonService,
    private readonly intent: OutfitIntentService,
  ) {}

  private async userWardrobeIds(userId: string): Promise<string[]> {
    const wardrobe = await this.wardrobeRepo.findOne({ where: { userId } });
    if (!wardrobe) return [];
    const items = await this.itemRepo.find({
      where: { wardrobeId: wardrobe.id, status: 'active' },
      select: { id: true },
    });
    return items.map((item) => item.id);
  }

  private async userItems(userId: string, itemIds: string[]): Promise<WardrobeItem[]> {
    const ids = await this.userWardrobeIds(userId);
    const allowed = new Set(ids);
    const validIds = itemIds.filter((id) => allowed.has(id));
    if (validIds.length === 0) return [];
    return this.itemRepo.find({ where: { id: In(validIds) } });
  }

  private async readMemories(userId: string): Promise<any[]> {
    const row = await this.styleProfileRepo.findOne({ where: { userId } });
    if (!row) return [];
    const dimensions = (row as any).dimensions || {};
    const state = dimensions.legacyStyleMemories ?? dimensions.legacyStyleMemory;
    return Array.isArray(state) ? state : (state ? [state] : []);
  }

  private async writeMemories(userId: string, memories: any[]): Promise<void> {
    let row = await this.styleProfileRepo.findOne({ where: { userId } });
    if (!row) {
      row = this.styleProfileRepo.create({
        userId,
        dimensions: {},
        overallConfidence: 0,
      });
    }
    (row as any).dimensions = {
      ...((row as any).dimensions || {}),
      legacyStyleMemories: memories,
    };
    row.updatedAt = new Date();
    await this.styleProfileRepo.save(row);
  }

  private async userStyleProfile(userId: string) {
    const row = await this.styleProfileRepo.findOne({ where: { userId } });
    return readStoredStyleProfile((row as any)?.dimensions ?? {});
  }

  async recommended(userId: string, query: Record<string, unknown>) {
    const count = Number(query.count ?? 3);
    // His own words, when given, translate into the engine's usual inputs:
    // the occasion he means and a focus the search scores for. The rule
    // engine still makes every decision.
    let occasion = String(query.occasion ?? 'casual');
    let focus = '';
    let intentSource: string | undefined;
    if (query.query != null && `${query.query}`.trim() !== '') {
      const parsed = await this.intent.parse(`${query.query}`);
      if (parsed.occasion) occasion = parsed.occasion;
      focus = parsed.focus;
      intentSource = parsed.source;
    }
    // Real weather when the caller does not pin a temperature (the app's
    // weather pill already resolves GPS live weather; the recommendation
    // should dress for the same sky). An explicit tempC still wins, so
    // tests and dev tools keep a deterministic input.
    let weather: Record<string, unknown>;
    if (query.tempC != null && `${query.tempC}`.trim() !== '') {
      const tempC = Number(query.tempC);
      weather = {
        tempC,
        condition: tempC >= 26 ? 'sunny' : 'partly cloudy',
      };
    } else {
      try {
        const target: Record<string, unknown> = {};
        if (query.lat != null && query.lon != null) {
          target.latitude = Number(query.lat);
          target.longitude = Number(query.lon);
        }
        if (query.city) target.city = String(query.city);
        const live: any = await weatherEngine.resolve(
          Object.keys(target).length ? target : undefined,
        );
        weather = {
          tempC: live.tempC,
          condition: live.condition,
          tags: live.tags,
          summary: live.summary,
        };
      } catch {
        weather = { tempC: 24, condition: 'partly cloudy' };
      }
    }
    return this.userWardrobeIds(userId).then(async (itemIds) => {
      if (itemIds.length === 0) return [];
      const [items, styleProfile] = await Promise.all([
        this.itemRepo.find({ where: { id: In(itemIds) } }),
        this.userStyleProfile(userId),
      ]);
      const outfits = aiEngine.generateOutfits(items, {
        occasion,
        weather,
        styleProfile,
        focus,
        count,
      });
          const rotated = applyFreshnessRotation(
            outfits,
            new Map(items.map((item) => [item.id, item])),
          );
          // One plain sentence on why each pick works; AI phrasing when
          // available, an honest template otherwise. Never blocks the list.
          const withReasons = await Promise.all(
            rotated.map(async (outfit: any) => ({
              ...outfit,
              reason: await this.reasons.explain(outfit, weather, occasion),
            })),
          );
          return {
            outfits: withReasons,
            weather,
            occasion,
            ...(intentSource ? { intent: { focus, source: intentSource } } : {}),
          };
        });
  }

  async list(userId: string, query: Record<string, unknown>) {
    let outfits = await this.outfitRepo.find({
      where: { userId },
      relations: { outfitItems: { item: true } },
      order: { createdAt: 'DESC' },
    });
    // v4.3: Saved/History/Favorites all read this list. An account that has
    // saved nothing yet (e.g. a self-registered account on an unseeded
    // backend) made all three tabs render empty. Fall back to the seeded
    // demo lookbook; the account's own outfits take over as soon as it
    // saves one.
    if (!outfits.length && userId !== DEMO_USER_ID) {
      outfits = await this.outfitRepo.find({
        where: { userId: DEMO_USER_ID },
        relations: { outfitItems: { item: true } },
        order: { createdAt: 'DESC' },
      });
    }
    let filtered = outfits;
    if (String(query.favorite) === 'true') {
      filtered = filtered.filter((outfit) => outfit.isFavorite);
    }
    return { outfits: filtered.map((outfit) => this.toDto(outfit)), total: filtered.length };
  }

  async get(userId: string, id: string) {
    const outfit = await this.outfitRepo.findOne({
      where: { id, userId },
      relations: { outfitItems: { item: true } },
    });
    if (!outfit) throw new NotFoundException('Outfit not found.');
    return { outfit: this.toDto(outfit) };
  }

  private toDto(outfit: Outfit) {
    const links = (outfit.outfitItems ?? [])
      .slice()
      .sort((a, b) => a.layerOrder - b.layerOrder);
    return {
      id: outfit.id,
      name: outfit.name,
      image: outfit.imageUrl,
      occasion: outfit.occasion,
      match: outfit.matchScore,
      pieces: links.map((link) => link.item?.name ?? '').filter(Boolean),
      itemIds: links.map((link) => link.itemId),
      summary: outfit.summary,
      explanation: outfit.explanation,
      favorite: outfit.isFavorite,
      source: outfit.source,
      rating: outfit.rating,
      timesWorn: outfit.timesWorn,
      lastWornAt: outfit.lastWornAt,
      createdAt: outfit.createdAt,
      updatedAt: outfit.updatedAt,
    };
  }


  async create(userId: string, dto: CreateOutfitDto) {
    const b = dto;
    if (!b.name || !b.itemIds?.length) {
      throw new BadRequestException('name and itemIds are required.');
    }

    const items = await this.userItems(userId, b.itemIds);
    if (items.length === 0) {
      throw new BadRequestException('None of those items are in your wardrobe.');
    }

    const styleProfile = await this.userStyleProfile(userId);
    // v4.5 patch: unknown gender must not block saving. The shared
    // filterGenderCompatible treats a missing item gender as incompatible and
    // a missing profile gender as incompatible with everything, so any
    // wardrobe item without a gender label (or any user who skipped the
    // gender question) could never save an outfit. Only a clearly set,
    // conflicting gender rejects here.
    const userGender = styleProfile.gender
      ? String(styleProfile.gender).toLowerCase()
      : null;
    const conflicts = items.filter((item) => {
      const g = item.gender ? String(item.gender).toLowerCase() : null;
      if (!userGender || !g || g === 'unisex') return false;
      return g !== userGender;
    });
    if (conflicts.length > 0) {
      throw new BadRequestException(
        'Outfit contains items incompatible with your gender profile.',
      );
    }

    // Saving the same set twice returns the existing outfit instead of a copy.
    const key = items.map((i) => i.id).sort().join('|');
    const mine = await this.outfitRepo.find({
      where: { userId },
      relations: { outfitItems: true },
    });
    const dup = mine.find(
      (o) =>
        (o.outfitItems ?? []).map((l) => l.itemId).sort().join('|') === key,
    );
    if (dup) {
      return {
        outfit: {
          ...dup,
          itemIds: items.map((item) => item.id),
          pieces: items.map((item) => item.name),
        },
        duplicate: true,
      };
    }

    const compat = aiEngine.calculateCompatibility(
      items.length >= 2 ? items : [],
      {
        occasion: b.occasion || 'casual',
        weather: { tempC: 24 },
        styleProfile,
      },
    );

    const outfit = this.outfitRepo.create({
      userId,
      name: b.name,
      occasion: b.occasion || 'Casual',
      imageUrl: b.image || items[0]?.imageUrl || null,
      matchScore: compat.match,
      factorBreakdown: (Array.isArray(compat.breakdown)
        ? Object.fromEntries(
            (compat.breakdown as Array<{ key: string; value: number }>).map((f) => [f.key, f.value]),
          )
        : null),
      source: 'manual',
      isFavorite: false,
    });
    const saved = await this.outfitRepo.save(outfit);

    const links = items.map((item, index) =>
      this.outfitItemRepo.create({
        outfitId: saved.id,
        itemId: item.id,
        slot: `piece_${index}`,
        layerOrder: index,
      }),
    );
    if (links.length) await this.outfitItemRepo.save(links);

    return {
      outfit: {
        ...saved,
        itemIds: items.map((item) => item.id),
        pieces: items.map((item) => item.name),
      },
    };
  }

  async patch(userId: string, id: string, body: Record<string, unknown>) {
    const outfit = await this.outfitRepo.findOne({ where: { id, userId } });
    if (!outfit) throw new NotFoundException('Outfit not found.');
    Object.assign(outfit, body || {});
    await this.outfitRepo.save(outfit);
    return { outfit };
  }

  async remove(userId: string, id: string) {
    const outfit = await this.outfitRepo.findOne({ where: { id, userId } });
    if (!outfit) throw new NotFoundException('Outfit not found.');
    await this.outfitRepo.remove(outfit);
    return { ok: true };
  }

  async favorite(userId: string, id: string) {
    const outfit = await this.outfitRepo.findOne({ where: { id, userId } });
    if (!outfit) throw new NotFoundException('Outfit not found.');
    outfit.isFavorite = !outfit.isFavorite;
    outfit.favoritedAt = outfit.isFavorite ? new Date() : null;
    await this.outfitRepo.save(outfit);
    return { outfit };
  }

  async feedback(
    userId: string,
    id: string,
    body: Record<string, any>,
  ) {
    const rating = Number(body?.rating ?? 5);
    const comment = body?.comment ?? '';
    const outfit = await this.outfitRepo.findOne({
      where: { id, userId },
      relations: { outfitItems: { item: true } },
    });
    if (!outfit) throw new NotFoundException('Outfit not found.');

    const feedback = this.feedbackRepo.create({
      id: uuidv4(),
      userId,
      outfitId: id,
      type: 'rated',
      rating,
      comment: comment || null,
    });
    await this.feedbackRepo.save(feedback);

    const items = (outfit.outfitItems || [])
      .map((link) => link.item)
      .filter(Boolean) as unknown as LegacyItem[];

    const db = { styleMemories: await this.readMemories(userId) };
    const memory = memoryStore.record(db, userId, {
      rating,
      items,
      message: comment || null,
    });
    await this.writeMemories(userId, db.styleMemories);

    return {
      ok: true,
      learned: {
        confidence: memoryStore.confidence(memory),
        ratings: memory.totals.ratings,
        signals: memory.totals.chats,
        palette: Object.entries(memory.colors)
          .sort(
            (a, b) =>
              Math.abs((b[1] as number) - 0.5) -
              Math.abs((a[1] as number) - 0.5),
          )
          .slice(0, 5)
          .map(([label, value]) => ({
            label,
            value: Number((value as number).toFixed(3)),
          })),
        notes: memory.facts.slice(0, 3).map((fact: any) => fact.text),
      },
    };
  }
}
