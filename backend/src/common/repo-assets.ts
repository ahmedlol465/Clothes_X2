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
/**
 * Where the bundled images can be, discovered instead of assumed: the compiled
 * depth differs between the monorepo (dist/src/common), a plain nest build
 * (dist/common) and the host's deploy layout, and guessing the number of `../`
 * is how this ended up 404-ing on the server while working locally. Walk up
 * from the compiled file and take the first `assets` folder that has the
 * images in it.
 */
let cachedRoots: string[] | null = null;

function assetRoots(): string[] {
  if (cachedRoots) return cachedRoots;
  const roots: string[] = [];
  let dir = __dirname;
  for (let i = 0; i < 6; i += 1) {
    const candidate = path.join(dir, 'assets');
    if (fs.existsSync(path.join(candidate, 'images'))) roots.push(candidate);
    const parent = path.dirname(dir);
    if (parent === dir) break;
    dir = parent;
  }
  cachedRoots = roots;
  return roots;
}

/** Read `assets/images/<name>`-style path, or null when it is not on disk. */
export function readRepoAsset(relative: string): Buffer | null {
  const rel = String(relative || '').replace(/^assets\//, '');
  if (!rel || rel.includes('..')) return null;
  for (const root of assetRoots()) {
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
  for (const root of assetRoots()) {
    const file = path.join(root, rel);
    if (file.startsWith(root) && fs.existsSync(file)) return file;
  }
  return null;
}
