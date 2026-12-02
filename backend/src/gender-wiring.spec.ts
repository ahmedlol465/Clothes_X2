import { aiEngine, llm, scoring, vision } from './common/legacy/legacy-modules';
import { normalizeItemGender } from './gender';
import { OutfitsService } from './modules/outfits/outfits.service';
import { PlannerService } from './modules/planner/planner.service';
import { ShopService } from './modules/shop/shop.service';
import { StylistService } from './modules/stylist/stylist.service';

function rawItem(id: string, gender: unknown, category = 'Tops') {
  return {
    id,
    name: `${id} garment`,
    category,
    imageUrl: '/test.jpg',
    color: 'Navy',
    style: 'Casual',
    season: 'All Season',
    formality: 'Casual',
    material: 'Cotton',
    gender,
    status: 'active',
    timesWorn: 0,
  } as any;
}

function allowedFor(userGender: unknown, item: any) {
  const itemGender = normalizeItemGender(item?.gender);
  return itemGender !== null && (itemGender === 'unisex' || itemGender === userGender);
}

function outfitsService(dimensions: unknown) {
  return new OutfitsService(
    {} as any,
    {} as any,
    {} as any,
    { find: jest.fn().mockResolvedValue(wardrobe) } as any,
    { findOne: jest.fn().mockResolvedValue({ id: 'w-1' }) } as any,
    { findOne: jest.fn().mockResolvedValue({ dimensions }) } as any,
    { explain: jest.fn().mockResolvedValue('looks right') } as any,
    { parse: jest.fn().mockResolvedValue({}) } as any,
  );
}

const wardrobe = [
  rawItem('m-top', 'Male', 'Tops'),
  rawItem('m-bottom', 'Male', 'Bottoms'),
  rawItem('m-shoes', 'Male', 'Shoes'),
  rawItem('f-top', 'Female', 'Tops'),
  rawItem('f-bottom', 'Female', 'Bottoms'),
  rawItem('f-shoes', 'Female', 'Shoes'),
  rawItem('u-top', 'Unisex', 'Tops'),
  rawItem('u-bottom', 'Unisex', 'Bottoms'),
  rawItem('u-shoes', 'Unisex', 'Shoes'),
  rawItem('x-top', null, 'Tops'),
];

describe('gender filtering service wiring', () => {
  it('loads the stored user gender for outfit recommendations', async () => {
    const service = outfitsService({ gender: 'male' });

    const result = (await service.recommended('user-1', {
      occasion: 'casual',
      count: 3,
    })) as { outfits: any[] };
    expect(result.outfits.length).toBeGreaterThan(0);
    for (const outfit of result.outfits) {
      expect(outfit.items.every((item: any) => allowedFor('male', item))).toBe(true);
    }
  });

  it('passes the user gender into planner packing lists', async () => {
    const contextService = {
      styleProfile: jest.fn().mockResolvedValue({ gender: 'female' }),
    } as any;
    const service = new PlannerService(
      {} as any,
      {} as any,
      {} as any,
      { find: jest.fn().mockResolvedValue(wardrobe) } as any,
      { findOne: jest.fn().mockResolvedValue({ id: 'w-1' }) } as any,
      {} as any,
      {} as any,
      contextService,
    );

    const result = await service.packingList('user-1', { days: 2 });
    expect(contextService.styleProfile).toHaveBeenCalledWith('user-1');
    expect(result.items.length).toBeGreaterThan(0);
    expect(result.items.every((item: any) => allowedFor('female', item))).toBe(true);
  });

  it('uses only compatible wardrobe pieces for before-you-buy matches', async () => {
    const contextService = {
      styleProfile: jest.fn().mockResolvedValue({ gender: 'female' }),
    } as any;
    const service = new ShopService(
      { find: jest.fn().mockResolvedValue(wardrobe) } as any,
      { findOne: jest.fn().mockResolvedValue({ id: 'w-1' }) } as any,
      {} as any,
      {} as any,
      {} as any,
      contextService,
    );
    const spy = jest.spyOn(aiEngine, 'calculateCompatibility');
    try {
      await service.beforeYouBuy('user-1', { productName: 'Navy Shirt', color: 'Navy' });
      expect(contextService.styleProfile).toHaveBeenCalledWith('user-1');
      expect(spy).toHaveBeenCalled();
      for (const call of spy.mock.calls) {
        const base = (call[0] as any[])[1];
        expect(allowedFor('female', base)).toBe(true);
      }
    } finally {
      spy.mockRestore();
    }
  });

  it('filters gendered products from shopping recommendations', async () => {
    const contextService = {
      styleProfile: jest.fn().mockResolvedValue({ gender: 'female' }),
    } as any;
    const productRepo = {
      find: jest.fn().mockResolvedValue([
        { id: 'p-womens', name: "Women's Linen Shirt", reason: null },
        { id: 'p-mens', name: "Men's Oxford Shirt", reason: null },
        { id: 'p-neutral', name: 'Classic Navy Shirt', reason: null },
      ]),
    } as any;
    const service = new ShopService(
      { find: jest.fn().mockResolvedValue([]) } as any,
      { findOne: jest.fn().mockResolvedValue({ id: 'w-1' }) } as any,
      productRepo,
      {} as any,
      {} as any,
      contextService,
    );

    const result = await service.recommended('user-1');
    expect(contextService.styleProfile).toHaveBeenCalledWith('user-1');
    expect(result.picks.map((product: any) => product.id)).toEqual(['p-womens', 'p-neutral']);
  });

  it('drops incompatible items from explicit compatibility checks', async () => {
    const contextService = {
      styleProfile: jest.fn().mockResolvedValue({ gender: 'female' }),
      memory: jest.fn().mockResolvedValue(null),
      resolveWeather: jest.fn().mockReturnValue({ tempC: 24 }),
    } as any;
    const items = [
      rawItem('c-female-top', 'Female', 'Tops'),
      rawItem('c-female-bottom', 'Female', 'Bottoms'),
      rawItem('c-male-top', 'Male', 'Tops'),
      rawItem('c-null-top', null, 'Tops'),
    ];
    const service = new StylistService(
      {
        findOne: jest.fn().mockImplementation(({ where }) =>
          Promise.resolve(items.find((item) => item.id === where.id) ?? null),
        ),
      } as any,
      {} as any,
      {} as any,
      {} as any,
      { create: jest.fn().mockReturnValue({}), save: jest.fn().mockResolvedValue({}) } as any,
      {} as any,
      {} as any,
      {} as any,
      {} as any,
      {} as any,
      {} as any,
      contextService,
      {} as any,
      {} as any,
    );
    const spy = jest.spyOn(scoring, 'scoreOutfit');
    try {
      await service.calculateCompatibility('user-1', {
        itemIds: items.map((item) => item.id),
      });
      expect(spy).toHaveBeenCalled();
      const scored = spy.mock.calls[0][0] as any[];
      expect(scored.map((item) => item.id)).toEqual(['c-female-top', 'c-female-bottom']);
      expect(scored.every((item) => allowedFor('female', item))).toBe(true);
      await expect(
        service.calculateCompatibility('user-1', {
          itemIds: ['c-male-top', 'c-null-top'],
        }),
      ).rejects.toThrow(/gender-compatible/);
    } finally {
      spy.mockRestore();
    }
  });

  it('never matches a photo to an incompatible wardrobe item', async () => {
    const contextService = {
      wardrobe: jest.fn().mockResolvedValue(wardrobe),
      styleProfile: jest.fn().mockResolvedValue({ gender: 'female' }),
      currentWeather: jest.fn().mockReturnValue({ tempC: 24 }),
    } as any;
    const usageRepo = {
      create: jest.fn().mockReturnValue({}),
      save: jest.fn().mockResolvedValue({}),
    } as any;
    const service = new StylistService(
      {} as any,
      {} as any,
      {} as any,
      {} as any,
      usageRepo,
      {} as any,
      {} as any,
      {} as any,
      {} as any,
      {} as any,
      {} as any,
      contextService,
      {} as any,
      {} as any,
    );
    const statusSpy = jest.spyOn(llm, 'status').mockReturnValue({ configured: false } as any);
    const matchSpy = jest.spyOn(vision, 'matchSpec').mockReturnValue({
      reference: { title: 'Reference look', occasion: 'casual', notes: '' },
      matches: [],
      itemIds: [],
      items: [],
      gaps: [],
      exactCount: 0,
      wearable: false,
      similarity: 0,
      averageMatch: 0,
    } as any);
    try {
      await service.matchOutfit('user-1', { filename: 'look.jpg', note: '' });
      expect(matchSpy).toHaveBeenCalled();
      const candidates = matchSpy.mock.calls[0][1] as any[];
      expect(candidates.every((item) => allowedFor('female', item))).toBe(true);
      expect(candidates.some((item) => item.id === 'm-top')).toBe(false);
    } finally {
      matchSpy.mockRestore();
      statusSpy.mockRestore();
    }
  });
});
