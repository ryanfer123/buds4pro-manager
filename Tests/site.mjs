// node Tests/site.mjs path/to/the/published.dmg (Node 20+)
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { basename } from 'node:path';
import { matchesRelease } from '../site/verify.mjs';

const path = process.argv[2];
assert(path, 'Pass the path of the published DMG');
const html = await readFile(new URL('../site/index.html', import.meta.url), 'utf8');
const [, count, hash] = html.match(/id="digest" data-bytes="(\d+)">([a-f0-9]{64})</);
const size = Number(count);
const version = (await readFile(new URL('../Sources/Resources/Info.plist', import.meta.url), 'utf8'))
  .match(/CFBundleShortVersionString<\/key>\s*<string>([\d.]+)</)[1];
const file = 'MyBuds-' + version + '-macOS-arm64.dmg';
assert.equal(basename(path), file);
const url = 'https://github.com/ryanfer123/samsungbuds-manager/releases/download/v' + version + '/' + file;
const links = Array.from(html.matchAll(/class="primary" href="([^"]+)"/g), match => match[1]);
assert.deepEqual(links, [url, url]);
assert(html.includes('href="' + url + '.sha256"'));
const dmg = await readFile(path);
assert(await matchesRelease(new Blob([dmg]), size, hash));
dmg[0] ^= 1;
assert.equal(await matchesRelease(new Blob([dmg]), size, hash), false);
assert.equal(await matchesRelease({ size: size + 1 }, size, hash), false);
console.log('PASS · release links, original file, same-size mismatch and size guard');
