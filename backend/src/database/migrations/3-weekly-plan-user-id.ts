import { MigrationInterface, QueryRunner } from 'typeorm';

import { DEMO_USER_ID } from '../demo-data';

const TABLE = 'weekly_plans';
const USER_TABLE = 'users';
const COLUMN = 'userId';
const INDEX_NAME = 'IDX_weekly_plans_userId';
const FK_NAME = 'FK_weekly_plans_userId';

interface ColumnInfo {
  columnType: string;
  characterSet: string | null;
  collation: string | null;
  isNullable: 'YES' | 'NO';
}

/**
 * Adds ownership to weekly_plans.
 *
 * Existing rows are preserved and assigned to the demo user. The column is
 * introduced as nullable so the backfill can run safely, then tightened to
 * NOT NULL once ownership is verified. Every DDL step checks the current
 * schema first, so the migration can be re-run without creating duplicates.
 */
export class WeeklyPlanUserId1700000000002 implements MigrationInterface {
  name = 'WeeklyPlanUserId1700000000002';

  public async up(queryRunner: QueryRunner): Promise<void> {
    if (!(await queryRunner.hasTable(TABLE))) return;
    if (!(await queryRunner.hasTable(USER_TABLE))) {
      throw new Error(`Cannot add ${TABLE}.${COLUMN}: table \`${USER_TABLE}\` does not exist.`);
    }

    const ownerColumn = await this.getColumn(queryRunner, USER_TABLE, 'id');
    if (!ownerColumn) {
      throw new Error(`Cannot add ${TABLE}.${COLUMN}: \`${USER_TABLE}.id\` does not exist.`);
    }

    const definition = this.columnDefinition(ownerColumn);

    if (!(await queryRunner.hasColumn(TABLE, COLUMN))) {
      await queryRunner.query(
        `ALTER TABLE \`${TABLE}\` ADD COLUMN \`${COLUMN}\` ${definition} NULL`,
      );
    } else {
      const current = await this.getColumn(queryRunner, TABLE, COLUMN);
      if (
        current &&
        (current.columnType !== ownerColumn.columnType ||
          current.characterSet !== ownerColumn.characterSet ||
          current.collation !== ownerColumn.collation)
      ) {
        await queryRunner.query(
          `ALTER TABLE \`${TABLE}\` MODIFY COLUMN \`${COLUMN}\` ${definition} ${
            current.isNullable === 'YES' ? 'NULL' : 'NOT NULL'
          }`,
        );
      }
    }

    const nullsBefore = await this.countNullOwners(queryRunner);
    if (nullsBefore > 0) {
      const demoUser = await queryRunner.query(
        `SELECT \`id\` FROM \`${USER_TABLE}\` WHERE \`id\` = ? LIMIT 1`,
        [DEMO_USER_ID],
      );
      if (demoUser.length === 0) {
        throw new Error(
          `Cannot backfill ${TABLE}.${COLUMN}: demo user ${DEMO_USER_ID} ` +
            `does not exist in \`${USER_TABLE}\`. Seed the demo user before ` +
            'running this migration.',
        );
      }

      await queryRunner.query(
        `UPDATE \`${TABLE}\` SET \`${COLUMN}\` = ? WHERE \`${COLUMN}\` IS NULL`,
        [DEMO_USER_ID],
      );
    }

    const nullsAfter = await this.countNullOwners(queryRunner);
    if (nullsAfter > 0) {
      throw new Error(
        `Refusing to continue: ${nullsAfter} ${TABLE} row(s) still have a ` + `null \`${COLUMN}\`.`,
      );
    }

    if (!(await this.hasOwnerIndex(queryRunner))) {
      await queryRunner.query(`CREATE INDEX \`${INDEX_NAME}\` ON \`${TABLE}\` (\`${COLUMN}\`)`);
    }

    if (!(await this.hasOwnerForeignKey(queryRunner))) {
      const orphans = await queryRunner.query(
        `SELECT COUNT(*) AS count
           FROM \`${TABLE}\` plan
           LEFT JOIN \`${USER_TABLE}\` owner ON owner.\`id\` = plan.\`${COLUMN}\`
          WHERE plan.\`${COLUMN}\` IS NOT NULL AND owner.\`id\` IS NULL`,
      );
      if (Number(orphans[0]?.count ?? 0) > 0) {
        throw new Error(
          `Cannot add foreign key ${FK_NAME}: ${orphans[0].count} ` +
            `${TABLE} row(s) reference users that do not exist.`,
        );
      }

      await queryRunner.query(
        `ALTER TABLE \`${TABLE}\` ADD CONSTRAINT \`${FK_NAME}\` ` +
          `FOREIGN KEY (\`${COLUMN}\`) REFERENCES \`${USER_TABLE}\` (\`id\`) ` +
          'ON DELETE CASCADE',
      );
    }

    const owner = await this.getColumn(queryRunner, TABLE, COLUMN);
    if (owner && owner.isNullable === 'YES') {
      await queryRunner.query(
        `ALTER TABLE \`${TABLE}\` MODIFY COLUMN \`${COLUMN}\` ${definition} NOT NULL`,
      );
    }
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    if (!(await queryRunner.hasTable(TABLE))) return;

    const foreignKeys = await queryRunner.query(
      `SELECT CONSTRAINT_NAME AS name
         FROM information_schema.KEY_COLUMN_USAGE
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = ?
          AND COLUMN_NAME = ?
          AND REFERENCED_TABLE_NAME = ?
          AND REFERENCED_COLUMN_NAME = 'id'`,
      [TABLE, COLUMN, USER_TABLE],
    );
    for (const foreignKey of foreignKeys) {
      await queryRunner.query(`ALTER TABLE \`${TABLE}\` DROP FOREIGN KEY \`${foreignKey.name}\``);
    }

    const index = await queryRunner.query(
      `SELECT 1
         FROM information_schema.STATISTICS
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = ?
          AND INDEX_NAME = ?
        LIMIT 1`,
      [TABLE, INDEX_NAME],
    );
    if (index.length > 0) {
      await queryRunner.query(`ALTER TABLE \`${TABLE}\` DROP INDEX \`${INDEX_NAME}\``);
    }

    if (await queryRunner.hasColumn(TABLE, COLUMN)) {
      await queryRunner.query(`ALTER TABLE \`${TABLE}\` DROP COLUMN \`${COLUMN}\``);
    }
  }

  private async getColumn(
    queryRunner: QueryRunner,
    table: string,
    column: string,
  ): Promise<ColumnInfo | null> {
    const rows = await queryRunner.query(
      `SELECT COLUMN_TYPE AS columnType,
              CHARACTER_SET_NAME AS characterSet,
              COLLATION_NAME AS collation,
              IS_NULLABLE AS isNullable
         FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = ?
          AND COLUMN_NAME = ?
        LIMIT 1`,
      [table, column],
    );
    return rows.length > 0 ? (rows[0] as ColumnInfo) : null;
  }

  private columnDefinition(column: ColumnInfo): string {
    let definition = column.columnType;
    if (column.characterSet) {
      definition += ` CHARACTER SET ${column.characterSet}`;
    }
    if (column.collation) {
      definition += ` COLLATE ${column.collation}`;
    }
    return definition;
  }

  private async countNullOwners(queryRunner: QueryRunner): Promise<number> {
    const rows = await queryRunner.query(
      `SELECT COUNT(*) AS count FROM \`${TABLE}\` WHERE \`${COLUMN}\` IS NULL`,
    );
    return Number(rows[0]?.count ?? 0);
  }

  private async hasOwnerIndex(queryRunner: QueryRunner): Promise<boolean> {
    const rows = await queryRunner.query(
      `SELECT 1
         FROM information_schema.STATISTICS
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = ?
          AND COLUMN_NAME = ?
          AND SEQ_IN_INDEX = 1
        LIMIT 1`,
      [TABLE, COLUMN],
    );
    return rows.length > 0;
  }

  private async hasOwnerForeignKey(queryRunner: QueryRunner): Promise<boolean> {
    const rows = await queryRunner.query(
      `SELECT 1
         FROM information_schema.KEY_COLUMN_USAGE
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = ?
          AND COLUMN_NAME = ?
          AND REFERENCED_TABLE_NAME = ?
          AND REFERENCED_COLUMN_NAME = 'id'
        LIMIT 1`,
      [TABLE, COLUMN, USER_TABLE],
    );
    return rows.length > 0;
  }
}
