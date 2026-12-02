import { DataSource } from 'typeorm';

/**
 * Additive schema repair for databases created by an older version.
 *
 * The app runs with DB_SYNCHRONIZE=false because a full synchronize on
 * MySQL/MariaDB rewrites json columns. That left a gap: a table or column
 * added to an entity after the database was first created was never created
 * (GET /shop/orders answered 500 "shop_orders doesn't exist").
 *
 * This asks TypeORM for the statements it WOULD run and executes only the
 * additive ones: CREATE TABLE and ALTER TABLE ... ADD <column>. It never
 * drops, renames, retypes or rewrites anything that already exists.
 */
export async function ensureSchema(ds: DataSource): Promise<string[]> {
  const sqlInMemory = await ds.driver.createSchemaBuilder().log();
  const applied: string[] = [];
  for (const q of sqlInMemory.upQueries) {
    const sql = q.query.trim();
    const createTable = /^CREATE TABLE /i.test(sql);
    const addColumn =
      /^ALTER TABLE `[^`]+` ADD `[^`]+` /i.test(sql) &&
      !/^ALTER TABLE `[^`]+` ADD (CONSTRAINT|PRIMARY|UNIQUE|INDEX|FULLTEXT|SPATIAL|FOREIGN)/i.test(sql);
    if (!createTable && !addColumn) continue;
    try {
      await ds.query(sql);
      applied.push(sql.slice(0, 80));
    } catch (e) {
      // TypeORM proposes DROP + ADD for json columns it cannot compare; we
      // skip the DROP, so the ADD finds the column already there. Harmless.
      const code = (e as { errno?: number }).errno;
      if (code === 1060 || code === 1050) continue;
      throw e;
    }
  }
  return applied;
}
