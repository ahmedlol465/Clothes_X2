/**
 * Outfit-change glue for chat turns (ours, v4.2).
 *
 * The LLM streams prose; prose cannot be trusted to name catalog ids (and in
 * Arabic it never does), so the outfit card is decided HERE, deterministically:
 *
 * - "swap the shoes" (any language) keeps the current outfit and replaces only
 *   the requested slot with the best-scoring alternative from the wardrobe;
 * - a new occasion ("gym", "فرح", "formal") rebuilds the look, never returning
 *   the identical id set the user is already looking at;
 * - when no change is possible (e.g. a single pair of shoes) the caller gets
 *   null and an honest note is appended instead of a claim the card changed.
 *
 * Uses Mahmoud's engines unchanged (generateOutfits / scoreOutfit via
 * buildOutfitFromIds); nothing here edits ai-engine, taxonomy or scoring.
 */
import {
  aiEngine,
  memoryStore,
  taxonomy,
} from '../../../common/legacy/legacy-modules';
import { isGenderCompatible } from '../../../gender';
import { LegacyItem } from '../../../common/legacy/legacy.types';
import {
  StylistContext,
  StylistContextService,
} from './context.service';

export type ChangeRequest =
  | { kind: 'swap'; slot: string }
  | { kind: 'rebuild'; occasion: string | null };

const SWAP_WORDS =
  /(swap|switch|replace|change|exchange|another|different|غيّ?ر|بدّ?ل|استبدل|تاني|تانيه)/i;

const SLOT_WORDS: Array<[RegExp, string]> = [
  [
    /shoes?|sneakers?|trainers?|boots?|loafers?|heels?|footwear|جزم|حذاء|شوز|كوتشي|كوتشى|صندل|بوت|كعب/i,
    'shoes',
  ],
  [
    /pants?|trousers?|jeans?|chinos?|shorts?|skirt|bottoms?|بنطلون|بنطال|جينز|شورت|تنوره|جيبه|برمودا/i,
    'bottom',
  ],
  [
    /t[\s-]?shirts?|tees?|shirts?|tops?|blouse|sweaters?|hoodie|pullover|قميص|تيشيرت|بلوزه|سويتر|هودي|بلوفر|فانله/i,
    'top',
  ],
  [
    /jackets?|coats?|blazers?|cardigans?|جاكيت|جاكت|معطف|بليزر|كارديجان|بالطو/i,
    'outerwear',
  ],
  [/dresses?|فستان/i, 'dress'],
  [
    /belts?|watch|hats?|caps?|bags?|accessor|حزام|ساعه|شنطه|طاقيه|كاب|اكسسوار/i,
    'accessory',
  ],
];

const WARMER_WORDS = /(warmer|warm it up|too cold|أدفى|ادفى|دافئ|دفا|بردان|برد)/i;

const OUTFIT_WORDS = /(outfit|look|طقم|لوك|اوتفيت|الاستايل|الاطلاله)/i;

/** Arabic occasion words (diacritic-folded), mirroring ai-engine's table. */
const ARABIC_OCCASIONS: Array<[RegExp, string]> = [
  [/جنازه|عزاء|مأتم|ماتم/, 'formal dinner'],
  [/فرح|زفاف|خطوبه|عرس/, 'formal dinner'],
  [/مقابله|انترويو|شغل|دوام|اجتماع/, 'meeting'],
  [/معاد|موعد|رومانسي/, 'date night'],
  [/خروجه|سهره|عشا|مطعم/, 'date night'],
  [/حفله|عيد ميلاد/, 'party'],
  [/بحر|شاطي|مصيف|حمام سباحه/, 'beach'],
  [/جيم|رياضه|تمرين|جري|نادي/, 'gym'],
  [/جامعه|محاضره|كليه|مدرسه|سكشن/, 'university casual'],
  [/سفر|رحله|طياره|مطار/, 'travel'],
  [/مشوار|قعده|كاجوال|عادي/, 'casual'],
];

function arabicOccasion(text: string): string | null {
  for (const [re, occasion] of ARABIC_OCCASIONS) {
    if (re.test(text)) return occasion;
  }
  return null;
}

/**
 * Reads the user's intent to change what is on the card. Returns null for
 * ordinary chat ("what do you think?", gibberish) so those turns never touch
 * the card.
 */
export function detectChangeRequest(
  message: string,
  ctx: StylistContext,
): ChangeRequest | null {
  const t = String(message || '');
  if (!t.trim()) return null;
  const slotEntry = SLOT_WORDS.find(([re]) => re.test(t));
  const slot = slotEntry ? slotEntry[1] : undefined;
  if (slot && SWAP_WORDS.test(t)) return { kind: 'swap', slot };
  if (WARMER_WORDS.test(t)) return { kind: 'swap', slot: 'outerwear' };
  const detected: unknown = aiEngine.detectOccasion(t);
  // "Funeral" maps to no engine occasion; the sombrest register we have.
  const funeral = /funeral|memorial service/i.test(t);
  const occasion =
    (funeral ? 'formal dinner' : null) ||
    (typeof detected === 'string' ? detected : null) ||
    arabicOccasion(t);
  if (occasion && occasion !== ctx.occasion) {
    return { kind: 'rebuild', occasion };
  }
  if (OUTFIT_WORDS.test(t) && SWAP_WORDS.test(t)) {
    return { kind: 'rebuild', occasion: null };
  }
  return null;
}

const sameIds = (a: string[], b: string[]) => {
  if (a.length !== b.length) return false;
  const set = new Set(a);
  return b.every((id) => set.has(id));
};

function resolveCurrent(
  ctx: StylistContext,
  currentIds: string[],
): LegacyItem[] {
  const out: LegacyItem[] = [];
  const seen = new Set<string>();
  for (const id of currentIds || []) {
    const item = ctx.wardrobe.find((row) => row.id === id);
    if (!item || (item as any).archived) continue;
    if (!isGenderCompatible(ctx.styleProfile?.gender, item.gender)) continue;
    const key = taxonomy.garmentKey(item);
    if (seen.has(key)) continue;
    seen.add(key);
    out.push(item);
  }
  return out;
}

export interface SwapResult {
  outfit: any;
  oldItem: LegacyItem | null;
  newItem: LegacyItem;
}

/**
 * Keeps every piece of the current outfit except the requested slot, which
 * gets the best-scoring alternative. When the outfit has nothing in that slot
 * the best piece is ADDED (e.g. "make it warmer" with no jacket on the card).
 */
export function swapSlot(
  svc: StylistContextService,
  ctx: StylistContext,
  currentIds: string[],
  slot: string,
): SwapResult | null {
  const current = resolveCurrent(ctx, currentIds);
  if (current.length < 2) return null;
  const kept = current.filter((i) => taxonomy.slotOf(i) !== slot);
  const inSlot = current.filter((i) => taxonomy.slotOf(i) === slot);
  const currentKeys = new Set(current.map((i) => taxonomy.garmentKey(i)));

  let best: SwapResult | null = null;
  for (const cand of ctx.wardrobe) {
    if (!cand || (cand as any).archived) continue;
    if (!isGenderCompatible(ctx.styleProfile?.gender, cand.gender)) continue;
    if (taxonomy.slotOf(cand) !== slot) continue;
    if (currentKeys.has(taxonomy.garmentKey(cand))) continue;
    if (memoryStore.isAvoided(ctx.memory, cand)) continue;
    const outfit = svc.buildOutfitFromIds(
      [...kept.map((i) => i.id), cand.id],
      ctx,
      {},
    );
    if (!outfit) continue;
    if (!best || (outfit.match ?? -1) > (best.outfit.match ?? -1)) {
      best = { outfit, oldItem: inSlot[0] || null, newItem: cand };
    }
  }
  return best;
}

/**
 * A fresh look for a (possibly new) occasion that is guaranteed to differ
 * from the id set currently on the card, or null when the wardrobe cannot
 * produce one.
 */
export function rebuildOutfit(
  svc: StylistContextService,
  ctx: StylistContext,
  currentIds: string[],
  occasion: string | null,
): any | null {
  const target = occasion || ctx.occasion;
  const gen = aiEngine.generateOutfits(ctx.wardrobe, {
    occasion: target,
    weather: ctx.weather,
    styleProfile: ctx.styleProfile,
    memory: ctx.memory,
    count: 8,
  });
  for (const o of gen) {
    const ids: string[] = o?.itemIds || (o?.items || []).map((i: any) => i.id);
    if (ids?.length && !sameIds(ids, currentIds || [])) return { ...o, occasion: target };
  }
  const forced = aiEngine.generateOutfits(ctx.wardrobe, {
    occasion: target,
    weather: ctx.weather,
    styleProfile: ctx.styleProfile,
    memory: ctx.memory,
    count: 1,
    excludeIds: currentIds || [],
  })[0];
  if (forced) {
    const ids: string[] =
      forced?.itemIds || (forced?.items || []).map((i: any) => i.id);
    if (ids?.length && !sameIds(ids, currentIds || [])) {
      return { ...forced, occasion: target };
    }
  }
  return null;
}

// ------------------------------------------------------------- reply notes

const SLOT_LABEL: Record<string, { en: string; ar: string }> = {
  shoes: { en: 'shoes', ar: 'الجزمة' },
  bottom: { en: 'bottom', ar: 'البنطلون' },
  top: { en: 'top', ar: 'القميص' },
  outerwear: { en: 'layer', ar: 'الجاكيت' },
  dress: { en: 'dress', ar: 'الفستان' },
  accessory: { en: 'accessory', ar: 'الإكسسوار' },
};

export function swapNote(result: SwapResult, slot: string, ar: boolean): string {
  const label = SLOT_LABEL[slot] || { en: slot, ar: slot };
  const from = result.oldItem ? result.oldItem.name : null;
  const to = result.newItem.name;
  if (ar) {
    return from
      ? `غيّرت ${label.ar} على الكارت: من «${from}» إلى «${to}».`
      : `ضفت ${label.ar} على الكارت: «${to}».`;
  }
  return from
    ? `Swapped the ${label.en} on the card: ${from} → ${to}.`
    : `Added a ${label.en} to the card: ${to}.`;
}

export function rebuildNote(outfit: any, ar: boolean): string {
  const pieces = (outfit?.pieces || []).join(', ');
  return ar
    ? `لوك جديد على الكارت: ${pieces}.`
    : `New look on the card: ${pieces}.`;
}

export function cannotSwapNote(slot: string, ar: boolean): string {
  const label = SLOT_LABEL[slot] || { en: slot, ar: slot };
  return ar
    ? `تنبيه: مقدرتش أغيّر ${label.ar}، مفيش بديل مناسب في دولابك، فالكارت زي ما هو.`
    : `Heads up: I could not change the ${label.en}, there is no suitable alternative in your wardrobe, so the card stays as it is.`;
}

export function cannotRebuildNote(ar: boolean): string {
  return ar
    ? 'تنبيه: مقدرتش أطلّع لوك مختلف من دولابك، فالكارت زي ما هو.'
    : 'Heads up: I could not build a different outfit from your wardrobe, so the card stays as it is.';
}

/**
 * The whole decision for one turn: given the request and the outfit currently
 * on the card, return the new outfit (or null) plus the note to append to the
 * reply so the text never claims a change that did not happen.
 */
export function resolveChange(
  svc: StylistContextService,
  ctx: StylistContext,
  message: string,
  currentIds: string[],
  language: string,
): { outfit: any | null; note: string | null; requested: boolean } {
  const change = detectChangeRequest(message, ctx);
  if (!change) return { outfit: null, note: null, requested: false };
  const ar = String(language).startsWith('ar');
  if (change.kind === 'swap') {
    const result = swapSlot(svc, ctx, currentIds, change.slot);
    if (result) {
      return {
        outfit: result.outfit,
        note: swapNote(result, change.slot, ar),
        requested: true,
      };
    }
    // No alternative in that slot: try a full rebuild before giving up, so a
    // solvable request still changes the card.
    const rebuilt = rebuildOutfit(svc, ctx, currentIds, null);
    if (rebuilt) {
      return { outfit: rebuilt, note: rebuildNote(rebuilt, ar), requested: true };
    }
    return {
      outfit: null,
      note: cannotSwapNote(change.slot, ar),
      requested: true,
    };
  }
  const rebuilt = rebuildOutfit(svc, ctx, currentIds, change.occasion);
  if (rebuilt) {
    return { outfit: rebuilt, note: rebuildNote(rebuilt, ar), requested: true };
  }
  return { outfit: null, note: cannotRebuildNote(ar), requested: true };
}
