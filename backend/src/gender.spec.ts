import {
  filterGenderCompatible,
  isGenderCompatible,
  normalizeItemGender,
  normalizeUserGender,
} from './gender';

describe('gender normalization and compatibility', () => {
  it('normalizes stored profile and item gender formats safely', () => {
    expect(normalizeUserGender('male')).toBe('male');
    expect(normalizeUserGender(' FEMALE ')).toBe('female');
    expect(normalizeItemGender(' Male ')).toBe('male');
    expect(normalizeItemGender('female')).toBe('female');
    expect(normalizeItemGender('UNISEX')).toBe('unisex');
  });

  it('never guesses a gender from unknown, null or malformed values', () => {
    expect(normalizeUserGender(null)).toBeNull();
    expect(normalizeUserGender('')).toBeNull();
    expect(normalizeUserGender('unisex')).toBeNull();
    expect(normalizeUserGender('non-binary')).toBeNull();
    expect(normalizeItemGender(null)).toBeNull();
    expect(normalizeItemGender(undefined)).toBeNull();
    expect(normalizeItemGender('')).toBeNull();
    expect(normalizeItemGender('unknown')).toBeNull();
    expect(normalizeItemGender(42)).toBeNull();
  });

  it('allows only matching gender and unisex items', () => {
    expect(isGenderCompatible('male', 'Male')).toBe(true);
    expect(isGenderCompatible('male', 'unisex')).toBe(true);
    expect(isGenderCompatible('male', ' FEMALE ')).toBe(false);
    expect(isGenderCompatible('female', 'MALE')).toBe(false);
    expect(isGenderCompatible('female', 'Unisex')).toBe(true);
  });

  it('restricts users with unknown gender to unisex items', () => {
    expect(isGenderCompatible(null, 'unisex')).toBe(true);
    expect(isGenderCompatible(null, 'male')).toBe(false);
    expect(isGenderCompatible('invalid', 'female')).toBe(false);
    expect(isGenderCompatible(undefined, null)).toBe(false);
  });

  it('filters before any caller can score or rank the items', () => {
    const items = [
      { id: 'm', gender: 'Male' },
      { id: 'f', gender: ' Female ' },
      { id: 'u', gender: 'UNISEX' },
      { id: 'x', gender: null },
      { id: 'bad', gender: 'ladies' },
    ];
    expect(filterGenderCompatible(items, 'male').map((i) => i.id)).toEqual(['m', 'u']);
    expect(filterGenderCompatible(items, 'female').map((i) => i.id)).toEqual(['f', 'u']);
    expect(filterGenderCompatible(items, null).map((i) => i.id)).toEqual(['u']);
    expect(filterGenderCompatible(items, 'other').map((i) => i.id)).toEqual(['u']);
  });

  it('can read gender from a custom field without mutating the source', () => {
    const items = [{ gender: 'Male', productCategory: 'unisex' }];
    expect(filterGenderCompatible(items, 'female', (i) => i.productCategory)).toEqual(items);
    expect(items[0].gender).toBe('Male');
  });
});
