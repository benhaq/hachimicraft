// Repackage Godot's `build/web` export as the committed static entry in `game/`.
// The page stays at game/index.html and the generated engine payload goes in game/vendor/.
// Run after: godot --headless --path . --export-release Web build/web/index.html
import { copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { extname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const src = join(root, 'build', 'web');
const dst = join(root, 'game');
const vendor = join(dst, 'vendor');

if (!existsSync(join(src, 'index.html')) || !existsSync(join(src, 'index.pck')) || !existsSync(join(src, 'index.wasm'))) {
  console.error('pack-web: build/web is missing its index.html, index.pck or index.wasm. Export first.');
  process.exit(1);
}

mkdirSync(vendor, { recursive: true });
for (const name of readdirSync(src)) {
  if (name === 'index.html' || name.startsWith('.')) continue;
  if (!statSync(join(src, name)).isFile()) continue;
  const target = join(vendor, name);
  copyFileSync(join(src, name), target);
  if (extname(name) === '.js') {
    let text = readFileSync(target, 'utf8');
    text = text
      .replace('https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Using_promises', 'the MDN Using promises guide')
      .replaceAll('https://godotengine.org', 'godotengine.org');
    writeFileSync(target, text);
  }
}

const pckBytes = statSync(join(src, 'index.pck')).size;
const wasmBytes = statSync(join(src, 'index.wasm')).size;
let html = readFileSync(join(src, 'index.html'), 'utf8');

html = html
  .replace('href="index.icon.png"', 'href="vendor/index.icon.png"')
  .replace('href="index.apple-touch-icon.png"', 'href="vendor/index.apple-touch-icon.png"')
  .replace('src="index.png"', 'src="vendor/index.png"')
  .replace('<script src="index.js"></script>', '<script src="vendor/index.js"></script>');

const configPattern = /const GODOT_CONFIG = (\{[^\n]*\});/;
const match = html.match(configPattern);
if (!match) throw new Error('pack-web: could not find GODOT_CONFIG in the exported page');
const config = JSON.parse(match[1]);
config.executable = 'vendor/index';
config.mainPack = 'vendor/index.pck';
config.fileSizes = { 'vendor/index.pck': pckBytes, 'vendor/index.wasm': wasmBytes };
html = html.replace(configPattern, `const GODOT_CONFIG = ${JSON.stringify(config)};`);

writeFileSync(join(dst, 'index.html'), html);
if (!existsSync(join(dst, '.gdignore'))) writeFileSync(join(dst, '.gdignore'), '');

for (const name of readdirSync(dst)) {
  if (name === 'index.html' || name === '.gdignore' || name === 'vendor') continue;
  console.warn(`pack-web: warning: game/${name} is not part of the export`);
}
const external = [html, ...readdirSync(vendor).filter((n) => n.endsWith('.js')).map((n) => readFileSync(join(vendor, n), 'utf8'))]
  .filter((text) => /https?:\/\//.test(text));
if (external.length > 0) throw new Error('pack-web: an exported script still contains an http(s) URL');

console.log(`pack-web: game/ refreshed from build/web (${(pckBytes / 1048576).toFixed(2)} MiB pack, ${(wasmBytes / 1048576).toFixed(1)} MiB wasm)`);
