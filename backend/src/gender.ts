export type UserGender = 'male' | 'female';
export type ItemGender = UserGender | 'unisex';

const USER_GENDERS: readonly string[] = ['male', 'female'];
const ITEM_GENDERS: readonly string[] = ['male', 'female', 'unisex'];

function canonical(value: unknown, allowed: readonly string[]): string | null {
  if (typeof value !== 'string') return null;
  const normalized = value.trim().toLowerCase();
  return allowed.includes(normalized) ? normalized : null;
}

export function normalizeUserGender(value: unknown): UserGender | null {
  return canonical(value, USER_GENDERS) as UserGender | null;
}

export function normalizeItemGender(value: unknown): ItemGender | null {
  return canonical(value, ITEM_GENDERS) as ItemGender | null;
}

export function isGenderCompatible(
  userGender: unknown,
  itemGender: unknown,
): boolean {
  const user = normalizeUserGender(userGender);
  const item = normalizeItemGender(itemGender);
  if (item === null) return false;
  if (item === 'unisex') return true;
  return user !== null && user === item;
}

export function filterGenderCompatible<T>(
  items: readonly T[] | null | undefined,
  userGender: unknown,
  genderOf: (item: T) => unknown = (item: any) => item?.gender,
): T[] {
  if (!Array.isArray(items)) return [];
  return items.filter((item) => isGenderCompatible(userGender, genderOf(item)));
}
