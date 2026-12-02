import * as aiEngine from './ai-engine';
import * as scoring from './scoring';
import { normalizeItemGender } from './gender';

function garment(
  id: string,
  category: string,
  name: string,
  gender: unknown,
  extra: Record<string, unknown> = {},
) {
  return {
    id,
    name,
    category,
    color: 'Navy',
    style: 'Casual',
    material: 'Cotton',
    season: 'All Season',
    formality: 'Casual',
    pattern: 'Plain',
    brand: 'Test',
    timesWorn: 0,
    gender,
    image: '/test.jpg',
    archived: false,
    ...extra,
  };
}

function trio(prefix: string, gender: unknown, color = 'Navy') {
  return [
    garment(`${prefix}-top`, 'Tops', `${prefix} Cotton Shirt`, gender, { color }),
    garment(`${prefix}-bottom`, 'Bottoms', `${prefix} Tailored Trousers`, gender, { color }),
    garment(`${prefix}-shoes`, 'Shoes', `${prefix} Leather Shoes`, gender, { color }),
  ];
}

const maleOutfit = trio('male', 'Male');
const femaleOutfit = trio('female', 'Female');
const unisexOutfit = trio('unisex', 'Unisex');
const allItems = [...maleOutfit, ...femaleOutfit, ...unisexOutfit];

function allowedItems(outfit: any, userGender: unknown) {
  return outfit.items.every((item: any) => {
    const g = normalizeItemGender(item.gender);
    return g !== null && (g === 'unisex' || g === userGender);
  });
}

describe('outfit generation gender filtering', () => {
  it('never gives a male user a female item', () => {
    const outfits = aiEngine.generateOutfits(allItems, {
      styleProfile: { gender: 'male' },
      count: 8,
    });
    expect(outfits.length).toBeGreaterThan(0);
    for (const outfit of outfits) {
      expect(allowedItems(outfit, 'male')).toBe(true);
      for (const id of outfit.itemIds) {
        const item = allItems.find((candidate) => candidate.id === id);
        expect(['male', 'unisex']).toContain(normalizeItemGender(item.gender));
      }
    }
  });

  it('never gives a female user a male item', () => {
    const outfits = aiEngine.generateOutfits(allItems, {
      styleProfile: { gender: 'female' },
      count: 8,
    });
    expect(outfits.length).toBeGreaterThan(0);
    for (const outfit of outfits) {
      expect(allowedItems(outfit, 'female')).toBe(true);
      for (const id of outfit.itemIds) {
        const item = allItems.find((candidate) => candidate.id === id);
        expect(['female', 'unisex']).toContain(normalizeItemGender(item.gender));
      }
    }
  });

  it('lets male and female users receive unisex items', () => {
    for (const gender of ['male', 'female']) {
      const outfits = aiEngine.generateOutfits(unisexOutfit, {
        styleProfile: { gender },
        count: 2,
      });
      expect(outfits.length).toBeGreaterThan(0);
      expect(outfits[0].items).toHaveLength(3);
      expect(outfits.every((outfit: any) => allowedItems(outfit, gender))).toBe(true);
    }
  });

  it('restricts unknown or missing user gender to unisex items', () => {
    for (const styleProfile of [{}, { gender: null }, { gender: 'other' }]) {
      const outfits = aiEngine.generateOutfits(allItems, { styleProfile, count: 5 });
      expect(outfits.length).toBeGreaterThan(0);
      for (const outfit of outfits) {
        expect(outfit.items.every((item: any) => normalizeItemGender(item.gender) === 'unisex')).toBe(true);
      }
    }
  });

  it('excludes items with null, unknown or invalid gender', () => {
    const invalid = [...trio('null', null), ...trio('unknown', 'ladies')];
    const outfits = aiEngine.generateOutfits([...invalid, ...unisexOutfit], {
      styleProfile: { gender: 'male' },
      count: 5,
    });
    expect(outfits.length).toBeGreaterThan(0);
    expect(outfits.every((outfit: any) => allowedItems(outfit, 'male'))).toBe(true);
    expect(aiEngine.generateOutfits(invalid, { styleProfile: { gender: 'male' } })).toEqual([]);
    expect(aiEngine.generateOutfits(invalid, { styleProfile: {} })).toEqual([]);
  });

  it('ignores an anchor item that is not gender-compatible', () => {
    const outfits = aiEngine.generateOutfits(allItems, {
      styleProfile: { gender: 'male' },
      anchorItemId: 'female-top',
      count: 3,
    });
    expect(outfits.length).toBeGreaterThan(0);
    expect(outfits.every((outfit: any) => !outfit.itemIds.includes('female-top'))).toBe(true);
    expect(outfits.every((outfit: any) => allowedItems(outfit, 'male'))).toBe(true);
  });

  it('handles case differences and whitespace without treating invalid values as valid', () => {
    const mixed = [...trio('male', ' MALE '), ...trio('female', ' Female ')];
    const maleOutfits = aiEngine.generateOutfits(mixed, {
      styleProfile: { gender: ' MALE ' },
      count: 5,
    });
    const femaleOutfits = aiEngine.generateOutfits(mixed, {
      styleProfile: { gender: ' female ' },
      count: 5,
    });
    expect(maleOutfits.every((outfit: any) => allowedItems(outfit, 'male'))).toBe(true);
    expect(femaleOutfits.every((outfit: any) => allowedItems(outfit, 'female'))).toBe(true);
  });

  it('filters the candidate pool before any compatibility scoring happens', () => {
    const spy = jest.spyOn(scoring, 'scoreOutfit');
    try {
      const outfits = aiEngine.generateOutfits(allItems, {
        styleProfile: { gender: 'male' },
        count: 3,
      });
      expect(outfits.length).toBeGreaterThan(0);
      expect(spy).toHaveBeenCalled();
      for (const call of spy.mock.calls) {
        const scoredItems = call[0] as any[];
        expect(
          scoredItems.every((item) =>
            ['male', 'unisex'].includes(normalizeItemGender(item.gender)),
          ),
        ).toBe(true);
      }
    } finally {
      spy.mockRestore();
    }
  });

  it('filters packing lists before counting outfit combinations', () => {
    for (const styleProfile of [{ gender: 'male' }, { gender: 'female' }, {}]) {
      const list = aiEngine.packingList(allItems, { days: 4, styleProfile });
      expect(list.items.length).toBeGreaterThan(0);
      expect(list.items.every((item: any) => allowedItems({ items: [item] }, styleProfile.gender))).toBe(true);
    }
    const invalid = [...trio('null', null), ...trio('unknown', 'ladies')];
    expect(aiEngine.packingList(invalid, { styleProfile: { gender: 'male' } }).items).toEqual([]);
  });

  it('excludes incompatible items from wardrobe gap analysis', () => {
    expect(aiEngine.wardrobeGap(allItems, { styleProfile: { gender: 'male' } }).totalItems).toBe(6);
    expect(aiEngine.wardrobeGap(allItems, { styleProfile: { gender: 'female' } }).totalItems).toBe(6);
    expect(aiEngine.wardrobeGap(allItems, { styleProfile: {} }).totalItems).toBe(3);
    expect(
      aiEngine.wardrobeGap(
        [...trio('null', null), ...trio('unknown', 'ladies')],
        { styleProfile: { gender: 'male' } },
      ).totalItems,
    ).toBe(0);
  });

  it('does not introduce an incompatible item when remixing an outfit', () => {
    const result = aiEngine.remixOutfit(allItems, {
      itemIds: femaleOutfit.map((item) => item.id),
      variant: 'casual',
      weather: { tempC: 24, condition: 'partly cloudy' },
      styleProfile: { gender: 'male' },
      memory: null,
    });
    expect(result.outfit.items.length).toBeGreaterThan(0);
    expect(allowedItems(result.outfit, 'male')).toBe(true);
  });

  it('does not anchor chat replies on incompatible items', () => {
    const blouse = garment('female-blouse', 'Tops', 'female Blouse', 'Female');
    const wardrobe = [...unisexOutfit, blouse];
    const reply = aiEngine.chatReply('wear my female Blouse', {
      wardrobe,
      styleProfile: { gender: 'male' },
      weather: { tempC: 24, condition: 'partly cloudy', summary: '24°C' },
    });
    expect(reply.text.toLowerCase()).not.toContain('blouse');
    expect(allowedItems(reply.outfit || { items: [] }, 'male')).toBe(true);
  });

  it('preserves descending match ranking and the outfit response shape', () => {
    const outfits = aiEngine.generateOutfits(
      [...trio('navy', 'unisex', 'Navy'), ...trio('red', 'unisex', 'Red')],
      { styleProfile: { gender: 'female' }, count: 3 },
    );
    expect(outfits.length).toBeGreaterThan(0);
    expect(outfits.map((outfit: any) => outfit.match)).toEqual(
      [...outfits.map((outfit: any) => outfit.match)].sort((a, b) => b - a),
    );
    for (const outfit of outfits) {
      expect(outfit).toEqual(
        expect.objectContaining({
          id: expect.any(String),
          name: expect.any(String),
          match: expect.any(Number),
          itemIds: expect.any(Array),
          pieces: expect.any(Array),
          items: expect.any(Array),
        }),
      );
    }
  });
});
