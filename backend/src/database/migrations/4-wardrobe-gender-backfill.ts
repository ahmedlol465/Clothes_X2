import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Items saved before the gender column (or added by hand) have gender NULL.
 * The recommendation filter keeps only items whose gender is known, so those
 * items silently vanished from outfits, the planner and the stylist. Label
 * them Unisex (compatible with any user); a later photo analysis or edit can
 * still set Male or Female.
 */
export class WardrobeGenderBackfill1700000000004 implements MigrationInterface {
  name = 'WardrobeGenderBackfill1700000000004';

  public async up(queryRunner: QueryRunner): Promise<void> {
    if (!(await queryRunner.hasTable('wardrobe_items'))) return;
    if (!(await queryRunner.hasColumn('wardrobe_items', 'gender'))) return;
    await queryRunner.query(
      "UPDATE `wardrobe_items` SET `gender` = 'Unisex' WHERE `gender` IS NULL OR `gender` = ''",
    );
  }

  public async down(): Promise<void> {
    // Not reversible: the original NULLs are not recorded.
  }
}
