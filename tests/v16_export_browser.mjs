import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { readFile, readdir } from 'node:fs/promises';
import path from 'node:path';
import { createRequire } from 'node:module';

const exportsRoot = path.resolve(process.argv[2], 'exports');
const dependencies = path.resolve(process.argv[3] ?? 'build/pass-9-browser');
const chrome = process.argv[4] ?? 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const require = createRequire(path.join(dependencies, 'package.json'));
const { chromium } = require('playwright-core');
const served = new Map();
const add = async (route, file, mime) => served.set(route, [await readFile(file), mime]);
await add('/phaser.js', require.resolve('phaser/dist/phaser.min.js'), 'text/javascript');
const atlasDir = path.join(exportsRoot, 'phaser');
const atlasNames = await readdir(atlasDir);
const infoPath = atlasNames.find(name => name.endsWith('.phaser-animations.json'));
const info = JSON.parse(await readFile(path.join(atlasDir, infoPath)));
for (const item of info.atlases) {
  assert.equal(item.image, path.basename(item.image));
  assert.equal(item.data, path.basename(item.data));
  await add('/atlas/' + item.image, path.join(atlasDir, item.image), 'image/png');
  await add('/atlas/' + item.data, path.join(atlasDir, item.data), 'application/json');
}
const websiteDir = path.join(exportsRoot, 'website');
const websiteFile = (await readdir(websiteDir)).find(name => name.endsWith('.png'));
await add('/walking.png', path.join(websiteDir, websiteFile), 'image/png');
served.set('/', ['<!doctype html><meta charset="utf-8"><title>Export check</title><script src="/phaser.js"></script><div id="stage"></div>', 'text/html']);
const server = createServer((request, response) => {
  const record = served.get(request.url);
  response.writeHead(record ? 200 : 404, { 'Content-Type': record?.[1] ?? 'text/plain' });
  response.end(record?.[0]);
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
let browser;
try {
  browser = await chromium.launch({ executablePath: chrome, headless: true });
  const page = await browser.newPage({ viewport: { width: 700, height: 570 } });
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto('http://127.0.0.1:' + server.address().port);
  const setup = await page.evaluate(async config => {
    const website = new Image();
    website.src = '/walking.png';
    await website.decode();
    const canvas = document.createElement('canvas');
    canvas.width = website.naturalWidth;
    canvas.height = website.naturalHeight;
    const context = canvas.getContext('2d');
    context.drawImage(website, 0, 0);
    const alpha = context.getImageData(0, 0, 1, 1).data[3];
    const motion = await new Promise((resolve, reject) => {
      new Phaser.Game({
        type: Phaser.CANVAS, width: 390, height: 530, parent: 'stage',
        pixelArt: true, backgroundColor: '#242b33',
        scene: {
          preload() {
            this.load.on('loaderror', file => reject(new Error(file.key)));
            for (const entry of config.atlases) this.load.atlas(entry.key, '/atlas/' + entry.image, '/atlas/' + entry.data);
          },
          create() {
            this.anims.fromJSON(config);
            const animation = this.anims.get(config.anims[0].key);
            const frame = animation.frames[0];
            const sprite = this.add.sprite(195, 260, frame.textureKey, frame.textureFrame);
            const played = [frame.textureFrame];
            sprite.on('animationupdate', (_animation, current) => played.push(current.textureFrame));
            sprite.once('animationcomplete', () => resolve({
              repeat: animation.repeat, count: animation.frames.length, played,
              durations: animation.frames.map(current => animation.msPerFrame + current.duration),
              pivot: [frame.frame.pivotX, frame.frame.pivotY],
            }));
            sprite.play(animation.key);
          },
        },
      });
    });
    return { motion, website: [website.naturalWidth, website.naturalHeight, alpha] };
  }, info);
  assert.deepEqual(errors, []);
  assert.deepEqual(setup.website, [256, 512, 0]);
  assert.deepEqual(setup.motion.durations, [175, 130, 130, 130, 130, 130, 130]);
  assert.deepEqual(setup.motion.pivot, [128 / 256, 460 / 512]);
  assert.equal(setup.motion.count, 7);
  assert.equal(new Set(setup.motion.played).size, 7);
  assert.equal(setup.motion.repeat, 2);
  console.log(JSON.stringify(setup));
} finally {
  await browser?.close();
  server.close();
}
