import * as fs from 'node:fs';
import * as path from 'node:path';

/**
 * The bundled demo images, read by the server.
 *
 * They live in two places depending on how the backend was deployed: the
 * monorepo keeps them at `<repo>/assets`, while a deploy whose root is
 * `backend/` only has `<backend>/assets`. Looking in both means try-on and the
 * collage keep working on seeded items either way — before this, every seeded
 * item resolved to nothing on the server and both endpoints answered 404.
 */
// This file compiles to <app>/dist/common, so `../../assets` is <app>/assets
// (a deploy whose root is backend/) and `../../../assets` is <repo>/assets
// (the monorepo layout).
const ASSET_ROOTS = [
  path.resolve(__dirname, '../../assets'),
  path.resolve(__dirname, '../../../assets'),
];

/** Read `assets/images/<name>`-style path, or null when it is not on disk. */
export function readRepoAsset(relative: string): Buffer | null {
  const rel = String(relative || '').replace(/^assets\//, '');
  if (!rel || rel.includes('..')) return null;
  for (const root of ASSET_ROOTS) {
    const file = path.join(root, rel);
    if (!file.startsWith(root)) continue;
    try {
      if (fs.existsSync(file)) return fs.readFileSync(file);
    } catch {
      // Try the next root.
    }
  }
  return null;
}

/** Absolute path of a bundled asset, or null. */
export function repoAssetPath(relative: string): string | null {
  const rel = String(relative || '').replace(/^assets\//, '');
  if (!rel || rel.includes('..')) return null;
  for (const root of ASSET_ROOTS) {
    const file = path.join(root, rel);
    if (file.startsWith(root) && fs.existsSync(file)) return file;
  }
  return null;
}
