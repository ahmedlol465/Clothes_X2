#!/usr/bin/env node
/**
 * One-off (idempotent) database provisioning step for a managed deployment.
 *
 * The API used to connect as the MySQL root account with an empty password
 * because nothing overrode the code defaults. This creates a dedicated user
 * that can only touch the app's own schema, so the root account can be
 * retired later without touching the application code.
 *
 * It runs from `start:prod` before the server boots:
 *
 *   DB_PASSWORD=... node scripts/ensure-db-user.js && node dist/main.js
 *
 * Design rules:
 *   • It never prints the password, the user's hash, or the connection string.
 *   • It does nothing at all unless DB_PASSWORD is set, so a deployment that
 *     still runs as root keeps running exactly as before.
 *   • Root is only used to create/grant; it is never modified or disabled.
 *   • Every step is idempotent: a second run just re-asserts the same state.
 *   • A failure is logged and the process exits 0, because the app must still
 *     be allowed to boot with the credentials it already has.
 */

const mysql = require('mysql2/promise');

const HOST = process.env.DB_HOST || '127.0.0.1';
const PORT = Number(process.env.DB_PORT || 3306);
const DATABASE = process.env.DB_NAME || 'smartwardrobe';
const APP_USER = process.env.DB_USERNAME || 'smartwardrobe_app';
const APP_PASSWORD = process.env.DB_PASSWORD || '';

// Root is used only for the CREATE USER / GRANT statements.
const ROOT_USER = process.env.DB_ROOT_USER || 'root';
const ROOT_PASSWORD = process.env.DB_ROOT_PASSWORD || '';

/** Everything the app needs and nothing more, scoped to one schema. */
const PRIVILEGES = [
  'SELECT',
  'INSERT',
  'UPDATE',
  'DELETE',
  'CREATE',
  'ALTER',
  'INDEX',
  'REFERENCES',
  'DROP',
  'CREATE TEMPORARY TABLES',
  'LOCK TABLES',
].join(', ');

/** Both host forms, because MySQL matches the host part literally. */
const APP_HOSTS = ['localhost', '127.0.0.1'];

function log(message) {
  console.log(`[db-user] ${message}`);
}

async function main() {
  if (!APP_PASSWORD) {
    log('DB_PASSWORD is not set - nothing to do, the app keeps its current credentials.');
    return;
  }
  if (APP_PASSWORD === ROOT_PASSWORD) {
    log('refusing to run: the app password matches the root password.');
    return;
  }

  let root;
  try {
    root = await mysql.createConnection({
      host: HOST,
      port: PORT,
      user: ROOT_USER,
      password: ROOT_PASSWORD,
      connectTimeout: 5000,
      multipleStatements: false,
    });
  } catch (error) {
    log(`could not connect as ${ROOT_USER} to provision the app user: ${error.message}`);
    return;
  }

  try {
    for (const host of APP_HOSTS) {
      // CREATE USER IF NOT EXISTS keeps a redeploy from failing, ALTER USER
      // makes the stored password follow DB_PASSWORD if it ever rotates.
      await root.query(
        `CREATE USER IF NOT EXISTS ?@? IDENTIFIED BY ?`,
        [APP_USER, host, APP_PASSWORD],
      );
      await root.query(`ALTER USER ?@? IDENTIFIED BY ?`, [
        APP_USER,
        host,
        APP_PASSWORD,
      ]);
      await root.query(`GRANT ${PRIVILEGES} ON \`${DATABASE}\`.* TO ?@?`, [
        APP_USER,
        host,
      ]);
    }
    await root.query('FLUSH PRIVILEGES');
    log(`granted ${APP_USER} on ${DATABASE} only (root untouched).`);
  } catch (error) {
    log(`provisioning failed: ${error.message}`);
    return;
  } finally {
    await root.end().catch(() => {});
  }

  // Prove the credentials work before anything is switched over to them.
  let app;
  try {
    app = await mysql.createConnection({
      host: HOST,
      port: PORT,
      user: APP_USER,
      password: APP_PASSWORD,
      database: DATABASE,
      connectTimeout: 5000,
    });
    const [rows] = await app.query('SELECT 1 AS ok');
    log(`verified: ${APP_USER} connects to ${DATABASE} (${rows[0].ok === 1 ? 'ok' : 'unexpected'}).`);
  } catch (error) {
    log(`verification failed, the app user cannot connect yet: ${error.message}`);
  } finally {
    if (app) await app.end().catch(() => {});
  }
}

main()
  .catch((error) => log(`unexpected failure: ${error.message}`))
  .finally(() => process.exit(0));
