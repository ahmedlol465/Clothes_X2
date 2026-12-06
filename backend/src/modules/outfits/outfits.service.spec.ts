import { BadRequestException } from '@nestjs/common';

import { aiEngine } from '../../common/legacy/legacy-modules';
import { OutfitsService } from './outfits.service';

function item(id: string, gender: unknown, category = 'Tops') {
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

function makeService(wardrobeItems: any[], dimensions: unknown = { gender: 'male' }) {
  const outfitRepo = {
    find: jest.fn().mockResolvedValue([]),
    create: jest.fn((value) => value),
    save: jest.fn((value) => Promise.resolve({ ...value, id: value.id ?? 'outfit-1' })),
  };
  const outfitItemRepo = {
    create: jest.fn((value) => value),
    save: jest.fn((value) => Promise.resolve(value)),
  };
  const feedbackRepo = {};
  const itemRepo = {
    find: jest.fn().mockResolvedValue(wardrobeItems),
  };
  const wardrobeRepo = {
    findOne: jest.fn().mockResolvedValue({ id: 'wardrobe-1' }),
  };
  const styleProfileRepo = {
    findOne: jest.fn().mockResolvedValue({ dimensions }),
  };

  const service = new OutfitsService(
    outfitRepo as any,
    outfitItemRepo as any,
    feedbackRepo as any,
    itemRepo as any,
    wardrobeRepo as any,
    styleProfileRepo as any,
    { explain: jest.fn().mockResolvedValue('looks right') } as any,
    { parse: jest.fn().mockResolvedValue({}) } as any,
  );

  return { service, outfitRepo, outfitItemRepo, itemRepo, styleProfileRepo };
}

describe('OutfitsService.create gender validation', () => {
  let compatSpy: jest.SpyInstance;

  beforeEach(() => {
    compatSpy = jest
      .spyOn(aiEngine, 'calculateCompatibility')
      .mockReturnValue({ match: 88, breakdown: [] } as any);
  });

  afterEach(() => {
    compatSpy.mockRestore();
  });

  it('accepts items matching the user gender and unisex items', async () => {
    const maleTop = item('m-top', 'Male', 'Tops');
    const unisexBottom = item('u-bottom', 'Unisex', 'Bottoms');
    const { service, outfitRepo, outfitItemRepo } = makeService([maleTop, unisexBottom]);

    const result = await service.create('user-1', {
      name: 'Work look',
      itemIds: [maleTop.id, unisexBottom.id],
    });

    expect(result.outfit.itemIds).toEqual([maleTop.id, unisexBottom.id]);
    expect(outfitRepo.save).toHaveBeenCalledTimes(1);
    expect(outfitItemRepo.save).toHaveBeenCalledTimes(1);
    expect(outfitItemRepo.save.mock.calls[0][0]).toHaveLength(2);
  });

  it('rejects opposite-gender items', async () => {
    const maleTop = item('m-top', 'Male', 'Tops');
    const femaleBottom = item('f-bottom', 'Female', 'Bottoms');
    const { service } = makeService([maleTop, femaleBottom]);

    await expect(
      service.create('user-1', {
        name: 'Mixed look',
        itemIds: [maleTop.id, femaleBottom.id],
      }),
    ).rejects.toBeInstanceOf(BadRequestException);
  });

  // v4.5: a missing gender label no longer blocks saving (analysed photos
  // often carry none). A clearly conflicting or invalid label still does.
  it.each([
    ['null', null],
    ['missing', undefined],
    ['empty', ''],
  ])('accepts items with %s gender', async (_label, gender) => {
    const maleTop = item('m-top', 'Male', 'Tops');
    const looseBottom = item('loose-bottom', gender, 'Bottoms');
    const { service, outfitRepo } = makeService([maleTop, looseBottom]);

    const result = await service.create('user-1', {
      name: 'Unlabelled look',
      itemIds: [maleTop.id, looseBottom.id],
    });

    expect(result.outfit.itemIds).toEqual([maleTop.id, looseBottom.id]);
    expect(outfitRepo.save).toHaveBeenCalledTimes(1);
  });

  it.each([['invalid', 'kids']])('rejects items with %s gender', async (_label, gender) => {
    const maleTop = item('m-top', 'Male', 'Tops');
    const badBottom = item('bad-bottom', gender, 'Bottoms');
    const { service } = makeService([maleTop, badBottom]);

    await expect(
      service.create('user-1', {
        name: 'Bad gender look',
        itemIds: [maleTop.id, badBottom.id],
      }),
    ).rejects.toBeInstanceOf(BadRequestException);
  });

  it('allows only unisex items when the user gender is unknown', async () => {
    const unisexTop = item('u-top', 'Unisex', 'Tops');
    const unisexBottom = item('u-bottom', 'Unisex', 'Bottoms');
    const { service, outfitRepo } = makeService([unisexTop, unisexBottom], {});

    const result = await service.create('user-1', {
      name: 'Unisex look',
      itemIds: [unisexTop.id, unisexBottom.id],
    });

    expect(result.outfit.itemIds).toEqual([unisexTop.id, unisexBottom.id]);
    expect(outfitRepo.save).toHaveBeenCalledTimes(1);
  });

  it('accepts gendered items when the user gender is unknown (v4.5)', async () => {
    const unisexTop = item('u-top', 'Unisex', 'Tops');
    const maleBottom = item('m-bottom', 'Male', 'Bottoms');
    const { service, outfitRepo } = makeService([unisexTop, maleBottom], {});

    const result = await service.create('user-1', {
      name: 'Gendered look',
      itemIds: [unisexTop.id, maleBottom.id],
    });

    expect(result.outfit.itemIds).toEqual([unisexTop.id, maleBottom.id]);
    expect(outfitRepo.save).toHaveBeenCalledTimes(1);
  });

  it('does not save the outfit or item links when validation fails', async () => {
    const maleTop = item('m-top', 'Male', 'Tops');
    const femaleBottom = item('f-bottom', 'Female', 'Bottoms');
    const { service, outfitRepo, outfitItemRepo } = makeService([maleTop, femaleBottom]);

    await expect(
      service.create('user-1', {
        name: 'Rejected look',
        itemIds: [maleTop.id, femaleBottom.id],
      }),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(outfitRepo.create).not.toHaveBeenCalled();
    expect(outfitRepo.save).not.toHaveBeenCalled();
    expect(outfitItemRepo.create).not.toHaveBeenCalled();
    expect(outfitItemRepo.save).not.toHaveBeenCalled();
    expect(compatSpy).not.toHaveBeenCalled();
  });

  it('passes the real user style profile to compatibility scoring', async () => {
    const maleTop = item('m-top', 'Male', 'Tops');
    const unisexBottom = item('u-bottom', 'Unisex', 'Bottoms');
    const dimensions = { gender: 'male', favoriteColors: ['Navy'] };
    const { service } = makeService([maleTop, unisexBottom], dimensions);

    await service.create('user-1', {
      name: 'Profile look',
      itemIds: [maleTop.id, unisexBottom.id],
    });

    expect(compatSpy).toHaveBeenCalledTimes(1);
    const [scoredItems, ctx] = compatSpy.mock.calls[0];
    expect(scoredItems.map((row: any) => row.id)).toEqual([maleTop.id, unisexBottom.id]);
    expect(ctx.styleProfile).toEqual(
      expect.objectContaining({ gender: 'male', favoriteColors: ['Navy'] }),
    );
  });
});
