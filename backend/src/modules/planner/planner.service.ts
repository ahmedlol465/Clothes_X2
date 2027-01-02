import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { v4 as uuidv4 } from 'uuid';

import { aiEngine } from '../../common/legacy/legacy-modules';
import { StylistContextService } from '../stylist/services/context.service';
import { withHonestPackingEstimate } from './packing-list-fix';
import {
  CalendarEvent,
  EventSchedule,
} from '../../database/entities/planner.entity';
import { WeeklyPlan } from '../../database/entities/weekly-plan.entity';
import { Outfit } from '../../database/entities/outfit.entity';
import { Wardrobe, WardrobeItem } from '../../database/entities/wardrobe.entity';
import { StylistService } from '../stylist/stylist.service';

const WEEKDAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const OCCASIONS = [
  'Smart Casual',
  'Work',
  'Casual',
  'Dinner',
  'Weekend',
  'Brunch',
  'Relaxed',
];

export function toLegacyItem(item: WardrobeItem) {
  return {
    id: item.id,
    name: item.name,
    image: item.imageUrl,
    category: item.category ?? 'Tops',
    color: item.color ?? 'White',
    style: item.style ?? 'Casual',
    material: item.material ?? 'Cotton',
    season: item.season ?? 'All Season',
    formality: item.formality ?? 'Casual',
    pattern: item.pattern ?? 'Plain',
    gender: item.gender ?? null,
    brand: item.brand?.name ?? '',
    timesWorn: item.timesWorn ?? 0,
    archived: item.status === 'archived',
    createdAt: item.createdAt ? item.createdAt.toISOString() : new Date().toISOString(),
  };
}

@Injectable()
export class PlannerService {
  constructor(
    @InjectRepository(CalendarEvent)
    private readonly eventRepo: Repository<CalendarEvent>,
    @InjectRepository(EventSchedule)
    private readonly scheduleRepo: Repository<EventSchedule>,
    @InjectRepository(WeeklyPlan)
    private readonly planRepo: Repository<WeeklyPlan>,
    @InjectRepository(WardrobeItem)
    private readonly itemRepo: Repository<WardrobeItem>,
    @InjectRepository(Wardrobe)
    private readonly wardrobeRepo: Repository<Wardrobe>,
    @InjectRepository(Outfit)
    private readonly outfitRepo: Repository<Outfit>,
    private readonly stylist: StylistService,
    private readonly contextService: StylistContextService,
  ) {}

  private async userWardrobeLegacyItems(userId: string) {
    const wardrobe = await this.wardrobeRepo.findOne({ where: { userId } });
    if (!wardrobe) return [];
    const items = await this.itemRepo.find({
      where: { wardrobeId: wardrobe.id, status: 'active' },
    });
    return items.map(toLegacyItem);
  }

  events(userId: string) {
    return this.eventRepo.find({
      where: { userId },
      order: { createdAt: 'DESC' },
    }).then((events) => ({ events }));
  }

  async createEvent(userId: string, body: Record<string, any>) {
    const { outfitId, ...eventData } = body || {};
    const event = this.eventRepo.create({
      id: uuidv4(),
      userId,
      ...eventData,
    } as CalendarEvent);
    const saved = await this.eventRepo.save(event);
    if (outfitId) {
      await this.scheduleRepo.save(
        this.scheduleRepo.create({ eventId: saved.id, outfitId }),
      );
    }
    return { event: saved };
  }

  async patchEvent(userId: string, id: string, body: Record<string, unknown>) {
    const event = await this.eventRepo.findOne({ where: { id, userId } });
    if (!event) throw new NotFoundException('Event not found.');
    Object.assign(event, body || {});
    const saved = await this.eventRepo.save(event);
    return { event: saved };
  }

  async deleteEvent(userId: string, id: string) {
    const event = await this.eventRepo.findOne({ where: { id, userId } });
    if (!event) throw new NotFoundException('Event not found.');
    await this.eventRepo.remove(event);
    return { ok: true };
  }

  async week(userId: string) {
    const plans = await this.planRepo.find({
      where: { userId },
      order: { createdAt: 'ASC' },
    });
    const ordered = plans.sort(
      (a, b) =>
        WEEKDAYS.indexOf(a.weekday) - WEEKDAYS.indexOf(b.weekday),
    );
    // Dates and the today flag are display facts about THIS week; seeded
    // rows carry stale demo dates (Mon 25 ... Wed "Today"), so compute them
    // at read time from the real calendar.
    const now = new Date();
    const todayIdx = (now.getDay() + 6) % 7; // Monday = 0
    const monday = new Date(now);
    monday.setDate(now.getDate() - todayIdx);
    return {
      week: ordered.map((row) => {
        const idx = Math.max(0, WEEKDAYS.indexOf(row.weekday));
        const day = new Date(monday);
        day.setDate(monday.getDate() + idx);
        return { ...row, date: String(day.getDate()), isToday: idx === todayIdx };
      }),
    };
  }

  async regenerateWeek(userId: string, body: Record<string, any>) {
    const occasion = body?.occasion || 'casual';
    const items = await this.userWardrobeLegacyItems(userId);
    const weather = await this.stylist.resolveWeather();
    const styleProfile = await this.contextService.styleProfile(userId);

    // What each day is FOR belongs to the user ("Team Project Presentation",
    // "Dinner with Friends"), so read it before the rows are replaced and put
    // it back. Only the outfit is re-picked here; rewriting the label is a
    // different bug.
    const existing = await this.planRepo.find({ where: { userId } });
    const occasionByDay = new Map(
      existing.map((row) => [row.weekday, row.occasion]),
    );

    // One outfit per day, rotated off the pieces the previous days already
    // used. `generateOutfits` returns fewer than `count` results for a small
    // wardrobe, and the old code then stamped that single result onto all
    // seven days - the whole week came back as one look. Rotating through the
    // pieces keeps the week varied; when the wardrobe genuinely cannot dress
    // seven different days we repeat, which is honest.
    const usedKeys = new Set<string>();
    const usedItemIds = new Set<string>();
    const keyOf = (o: any) =>
      (Array.isArray(o?.itemIds) ? [...o.itemIds].sort().join('|') : '') ||
      String(o?.id ?? '');

    const pickDay = (): any => {
      // Widening exclusion: everything already worn this week, then only the
      // last few pieces, then nothing. The engine returns its best look first,
      // so asking it again without taking those pieces out of the pool just
      // hands back the same outfit.
      const worn = [...usedItemIds];
      const tries: string[][] = [worn, worn.slice(-6), []];
      let fallback: any = null;
      for (const excludeIds of tries) {
        const batch = aiEngine.generateOutfits(items, {
          occasion,
          weather,
          styleProfile,
          count: 4,
          excludeIds,
        });
        const fresh = batch.find((o: any) => !usedKeys.has(keyOf(o)));
        if (fresh) return fresh;
        if (!fallback && batch.length) fallback = batch[0];
      }
      return fallback;
    };

    // The engine names every look it builds for one occasion the same thing
    // ("Sharp Layered Look"), which reads like a hardcoded label once seven
    // days carry it. Name the day after the garments that are actually in the
    // picture instead: the dominant piece, then the first other piece that
    // makes this day's name different from the ones already used. Deterministic
    // and model-free, so the week reads the same every time it is opened.
    const usedLabels = new Set<string>();
    const labelFor = (pick: any): string => {
      const pieces: string[] = (Array.isArray(pick?.pieces) ? pick.pieces : [])
        .filter((n: any) => typeof n === 'string' && n.trim().length > 0);
      if (!pieces.length) return 'Planned look';
      if (pieces.length === 1) return pieces[0];
      for (let i = 1; i < pieces.length; i += 1) {
        const candidate = `${pieces[0]} and ${pieces[i]}`;
        if (!usedLabels.has(candidate)) return candidate;
      }
      return pieces[0];
    };

    const days = WEEKDAYS.map(
      (weekday, index): Partial<WeeklyPlan> => {
        const pick = pickDay();
        if (pick) {
          usedKeys.add(keyOf(pick));
          for (const id of pick.itemIds ?? []) usedItemIds.add(id);
        }
        const name = labelFor(pick);
        usedLabels.add(name);
        return {
          id: uuidv4(),
          userId,
          weekday,
          date: null,
          occasion: occasionByDay.get(weekday) ?? OCCASIONS[index],
          outfitName: name,
          image: pick?.image || null,
          outfitId: pick?.id || null,
          isToday: index === 0,
        };
      },
    );

    const saved = await this.planRepo.manager.transaction(async (manager) => {
      const plans = manager.getRepository(WeeklyPlan);
      await plans.delete({ userId });
      await plans.save(days);
      return plans.find({
        where: { userId },
        order: { createdAt: 'ASC' },
      });
    });

    const ordered = saved.sort(
      (a, b) =>
        WEEKDAYS.indexOf(a.weekday) - WEEKDAYS.indexOf(b.weekday),
    );
    return { week: ordered };
  }

  async packingList(userId: string, body: Record<string, any>) {
    const items = await this.userWardrobeLegacyItems(userId);
    // v4.3: the engine's outfitsEstimate zeroes out whenever the wardrobe has
    // no dresses (dress slot is index 1 without a max-guard). Recompute the
    // estimate and message honestly without touching the engine.
    return withHonestPackingEstimate(aiEngine.packingList(items, {
      ...(body || {}),
      styleProfile: await this.contextService.styleProfile(userId),
    }));
  }
}
