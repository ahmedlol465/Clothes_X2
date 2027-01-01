#!/usr/bin/env node
/**
 * Copy the bundled demo images into the build output.
 *
 * try-on and the collage read the same photos the app shows for seeded items.
 * They used to resolve those files relative to the compiled file, which works
 * in the monorepo and silently fails on the host: the deploy has no assets
 * folder anywhere near the code, so both endpoints answered
 * "No readable item photos to compose." Shipping them inside dist makes the
 * lookup independent of how the project was laid out on the server.
 */
const fs = require('node:fs');
const path = require('node:path');

const backendRoot = path.resolve(__dirname, '..');
const source = path.join(backendRoot, 'assets');
const dist = path.join(backendRoot, 'dist');

if (!fs.existsSync(source)) {
  console.warn('[copy-assets] no backend/assets directory, nothing to copy');
  process.exit(0);
}

const targets = [path.join(dist, 'assets')];
if (fs.existsSync(path.join(dist, 'src'))) targets.push(path.join(dist, 'src', 'assets'));

for (const target of targets) {
  fs.cpSync(source, target, { recursive: true });
  console.log(`[copy-assets] ${path.relative(backendRoot, target)}`);
}
