import {
  IsArray,
  IsIn,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
  MaxLength,
} from 'class-validator';

export class WishlistEntryDto {
  @IsOptional()
  @IsString()
  shoppingItemId?: string;

  @IsString()
  @MaxLength(200)
  name: string;

  @IsOptional()
  @IsNumber()
  @IsPositive()
  price?: number;

  @IsOptional()
  @IsString()
  imageUrl?: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  category?: string;
}

export class BeforeYouBuyDto {
  @IsString()
  @MaxLength(200)
  productName: string;

  @IsOptional()
  @IsString()
  @MaxLength(60)
  color?: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  category?: string;
}

export class OutfitBuilderDto {
  @IsNumber()
  @IsPositive()
  budget: number;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  occasion?: string;

  @IsOptional()
  @IsString()
  @MaxLength(3)
  currency?: string;

  /** Preferred style; matching products are tried first within each slot. */
  @IsOptional()
  @IsString()
  @MaxLength(40)
  style?: string;

  /** Gender from the user's style profile; filters obviously-gendered
   * products (keyword heuristic, unknown/unisex items stay eligible). */
  @IsOptional()
  @IsIn(['male', 'female'])
  gender?: 'male' | 'female';

  /** Product ids to skip, used by "swap this piece" to rebuild without the
   * item being replaced. */
  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  excludeIds?: string[];
}

export class CheckoutLineDto {
  @IsString()
  shoppingItemId: string;

  @IsOptional()
  @IsNumber()
  @IsPositive()
  qty?: number;

  /** Required when the product has a size list; must be one of them. */
  @IsOptional()
  @IsString()
  @MaxLength(40)
  size?: string;
}

export class CheckoutDto {
  @IsArray()
  items: CheckoutLineDto[];

  @IsOptional()
  @IsString()
  @MaxLength(120)
  name?: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  phone?: string;

  @IsOptional()
  @IsString()
  @MaxLength(255)
  address?: string;
  @IsOptional()
  @IsString()
  @MaxLength(80)
  city?: string;
}
