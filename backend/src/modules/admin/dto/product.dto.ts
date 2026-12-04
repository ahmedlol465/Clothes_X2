import { PartialType } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsNumber,
  IsOptional,
  IsString,
  Length,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

/** Fields an admin may set on a catalog product. Create needs name, category and price. */
export class AdminProductDto {
  @IsString()
  @Length(1, 200)
  name: string;

  @IsString()
  @Length(1, 40)
  category: string;

  /** Store price in the product's currency, before the shop markup. */
  @IsNumber()
  @Min(0)
  price: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  originalPrice?: number | null;

  @IsOptional()
  @IsString()
  @MaxLength(255)
  imageUrl?: string | null;

  @IsOptional()
  @IsString()
  @Length(3, 3)
  currency?: string;

  @IsOptional()
  @IsString()
  @MaxLength(120)
  brand?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(80)
  store?: string;

  @IsOptional()
  @IsString()
  @MaxLength(60)
  color?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(60)
  style?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  season?: string | null;

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(20)
  @IsString({ each: true })
  sizes?: string[] | null;

  @IsOptional()
  @IsBoolean()
  inStock?: boolean;

  @IsOptional()
  @IsString()
  @MaxLength(255)
  productUrl?: string | null;

  @IsOptional()
  @IsNumber()
  @Min(0)
  @Max(1)
  compatibilityScore?: number;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  reason?: string | null;
}

export class UpdateAdminProductDto extends PartialType(AdminProductDto) {}
