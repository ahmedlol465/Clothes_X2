import {
  IsArray,
  IsIn,
  IsOptional,
  IsString,
  MaxLength,
} from 'class-validator';

export class ChatDto {
  @IsString()
  @MaxLength(2000)
  message: string;

  @IsOptional()
  @IsArray()
  history?: Record<string, any>[];

  @IsOptional()
  @IsString()
  @MaxLength(80)
  conversationId?: string;

  /** Reply language override from AI Stylist Settings; omit for auto-detect. */
  @IsOptional()
  @IsIn(['ar', 'en'])
  language?: 'ar' | 'en';

  /**
   * Ids of the outfit currently on the user's card (v4.2). "Swap the shoes"
   * only makes sense against what the user is looking at; the client sends
   * these so the backend can change exactly one slot.
   */
  @IsOptional()
  @IsArray()
  currentItemIds?: string[];
}
