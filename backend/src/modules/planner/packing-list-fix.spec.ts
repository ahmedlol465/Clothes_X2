import {
  honestOutfitsEstimate,
  missingSlots,
  withHonestPackingEstimate,
} from './packing-list-fix';

describe('packing-list-fix', () => {
  const item = (category: string) => ({ name: category, category });

  it('counts real combinations when the wardrobe has no dresses', () => {
    // Regression: the engine multiplied the optional dress slot into the
    // estimate, so a wardrobe with no dresses always reported "0 outfits".
    const items = [
      item('Tops'),
      item('Tops'),
      item('Bottoms'),
      item('Shoes'),
      item('Outerwear'),
    ];
    // (2 tops x 1 bottom) x 1 shoes x (1 outerwear + 1) = 4
    expect(honestOutfitsEstimate(items)).toBe(4);
  });

  it('counts dresses as complete looks on their own', () => {
    const items = [item('Dresses'), item('Shoes')];
    expect(honestOutfitsEstimate(items)).toBe(1);
  });

  it('returns zero only when no complete look is possible', () => {
    expect(honestOutfitsEstimate([item('Tops'), item('Bottoms')])).toBe(0);
    expect(honestOutfitsEstimate([])).toBe(0);
  });

  it('rewrites the engine message with the honest estimate', () => {
    const fixed = withHonestPackingEstimate({
      days: 7,
      items: [item('Tops'), item('Bottoms'), item('Shoes')],
      outfitsEstimate: 0,
      message: '3 pieces cover 0 outfits across 7 days.',
    } as any);
    expect(fixed.outfitsEstimate).toBe(1);
    expect(fixed.message).toBe(
      '3 pieces cover 1 outfit across 7 days without repeating a look.',
    );
  });

  it('names the missing slots when no look is complete', () => {
    const fixed = withHonestPackingEstimate({
      days: 7,
      items: [item('Tops')],
    } as any);
    expect(fixed.outfitsEstimate).toBe(0);
    expect(fixed.message).toContain('a bottom');
    expect(fixed.message).toContain('shoes');
    expect(missingSlots([item('Tops'), item('Bottoms')])).toEqual(['shoes']);
  });
});
