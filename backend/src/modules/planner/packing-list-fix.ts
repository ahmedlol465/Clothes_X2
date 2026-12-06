// v4.3 glue: honest packing-list outfit estimate.
//
// Ahmed's `packingList` in ai-engine.ts multiplies a per-slot count product
// where ANY empty slot (including the optional `dress` slot) zeroes the
// estimate, then derives `bases` from `perSlot[1]` (the dress count) without
// a Math.max(1, …) guard — so a wardrobe with no dresses always reports
// "N pieces cover 0 outfits". We do not edit his engine; we recompute the
// estimate from the items he already picked and rewrite the message.

import { slotOf } from '../../taxonomy';

interface PackingLike {
  destination?: string;
  days?: number;
  items?: any[];
  outfitsEstimate?: number;
  message?: string;
  [key: string]: any;
}

/** Count the items filling each outfit slot. */
export function slotCounts(items: any[] = []): Record<string, number> {
  const counts: Record<string, number> = {
    outerwear: 0,
    dress: 0,
    top: 0,
    bottom: 0,
    shoes: 0,
    accessory: 0,
  };
  for (const item of items) {
    const slot = slotOf(item);
    if (slot && slot in counts) counts[slot] += 1;
  }
  return counts;
}

/**
 * Realistic combination count for a packing list:
 * (top × bottom + dress) × shoes, with outerwear multiplying every base look.
 * Zero only when no complete look is possible at all.
 */
export function honestOutfitsEstimate(items: any[] = []): number {
  const c = slotCounts(items);
  if (c.shoes === 0 || (c.dress === 0 && (c.top === 0 || c.bottom === 0))) {
    return 0;
  }
  const bases = c.top * c.bottom + c.dress;
  return bases * c.shoes * (c.outerwear + 1);
}

/** Slots still missing from the list, in plain words, for an honest message. */
export function missingSlots(items: any[] = []): string[] {
  const c = slotCounts(items);
  const missing: string[] = [];
  if (c.dress === 0 && c.top === 0) missing.push('a top');
  if (c.dress === 0 && c.bottom === 0) missing.push('a bottom');
  if (c.shoes === 0) missing.push('shoes');
  return missing;
}

/** Post-process Ahmed's packing-list result with a truthful estimate/message. */
export function withHonestPackingEstimate<T extends PackingLike>(result: T): T {
  const items = Array.isArray(result?.items) ? result.items : [];
  if (!items.length) return result;
  const days = Number(result.days) || 0;
  const estimate = honestOutfitsEstimate(items);
  const message = estimate > 0
    ? `${items.length} pieces cover ${estimate} outfit${estimate === 1 ? '' : 's'} across ${days} days without repeating a look.`
    : `${items.length} pieces, but ${missingSlots(items).join(' and ')} are missing, so no complete outfit yet — add one to cover the trip.`;
  return { ...result, outfitsEstimate: estimate, message };
}
