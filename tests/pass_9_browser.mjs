import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { createRequire } from 'node:module';

const run = path.resolve(process.argv[2]);
const dependencies = path.resolve(process.argv[3] ?? 'build/pass-9-browser');
const browserPath = process.argv[4] ?? 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const require = createRequire(path.join(dependencies, 'package.json'));
const { chromium } = require('playwright-core');
const phaser = require.resolve('phaser/dist/phaser.min.js');
const webCSS = 'artwork-samples.css';
const type = { '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json',
  '.png': 'image/png', '.webp': 'image/webp', '.jpg': 'image/jpeg' };

const head = '<!doctype html><html lang="en"><meta charset="utf-8"><style>body{background:#202938;color:#f8e7c6;font:18px system-ui;padding:24px} img{image-rendering:pixelated} canvas{border:1px solid #405269} figure{margin:12px;display:inline-grid;gap:8px;text-align:center}.demo{display:flex;gap:18px}</style>';
const phaserPage = head + `<h1>Artwork loaded by Phaser</h1><p>Split PNG atlases with two movements and independent frame timing</p>
<div id="stage"></div><p id="receipt"></p><script src="/phaser.js"></script>
<script type="module">
const info = await (await fetch('/phaser/bracken-keeper-movements.phaser-animations.json')).json();
window.result = { error: null, frames: [], directions: info.anims.length, origin: info.origin };
new Phaser.Game({ type: Phaser.CANVAS, width: 660, height: 350, parent: 'stage', pixelArt: true,
  backgroundColor: '#2e3c50', render: { antialias: false },
  scene: {
    preload() {
      this.load.on('loaderror', file => window.result.error = file.key);
      for (const item of info.atlases)
        this.load.atlas(item.key, '/phaser/' + item.image, '/phaser/' + item.data);
    },
    create() {
      this.anims.fromJSON(info);
      const animation = this.anims.get(info.anims[0].key);
      const other = this.anims.get(info.anims[1].key);
      window.result.duration = animation.duration;
      window.result.frameDurations = animation.frames.map(frame => animation.msPerFrame + frame.duration);
      window.result.secondLength = other.frames.length;
      window.result.pages = info.atlases.length;
      window.result.frameSize = [animation.frames[0].frame.width, animation.frames[0].frame.height];
      window.result.pivot = [animation.frames[0].frame.pivotX, animation.frames[0].frame.pivotY];
      const icon = this.add.sprite(225, 172, animation.frames[0].textureKey, animation.frames[0].textureFrame).setScale(2.7);
      icon.on('animationupdate', (_animation, frame) => window.result.frames.push(frame.textureFrame));
      icon.play(animation.key);
      const alternate = this.add.sprite(480, 172, other.frames[0].textureKey, other.frames[0].textureFrame).setScale(2.7);
      alternate.play(other.key);
      this.add.text(130, 312, 'Lantern sway · Front');
      this.add.text(355, 312, 'River salute · Facing the river');
      document.getElementById('receipt').textContent = 'Phaser ' + Phaser.VERSION + ' · ' + info.atlases.length + ' PNG atlas pages';
    }
  }
});
</script>`;
const websitePage = head + `<link rel="stylesheet" href="/web/${webCSS}">
<h1>Artwork loaded in a local website example</h1><p>Multiple image sizes, repeating textures, and corner-preserving panels</p>
<div class="demo">
<figure><img src="/web/trail-marker-icon-32x32.webp" width="96" height="96"><figcaption>Transparent WebP · 32 × 32</figcaption></figure>
<figure><img src="/web/trail-marker-icon.jpg" width="96" height="96"><figcaption>JPEG with filled background</figcaption></figure>
<figure><div id="texture" class="texture-bracken-reach-terrain-and-panels-tiles" style="width:210px;height:96px"></div><figcaption>Repeating artwork</figcaption></figure>
</div>
<div class="demo">
<figure><div id="panel" class="panel-bracken-reach-terrain-and-panels-harbor-notice-panel-008" style="width:215px;height:90px">Harbor notice</div><figcaption>CSS resizable border</figcaption></figure>
<figure><img id="resized" src="/web/bracken-reach-terrain-and-panels-harbor-notice-panel-008-74x40.png" width="148" height="80"><figcaption>Separate resized PNG</figcaption></figure>
</div>`;

const server = createServer(async (request, response) => {
  try {
    const url = new URL(request.url, 'http://127.0.0.1');
    if (url.pathname === '/phaser-test' || url.pathname === '/website-test') {
      response.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      response.end(url.pathname === '/phaser-test' ? phaserPage : websitePage);
      return;
    }
    const disk = url.pathname === '/phaser.js' ? phaser : path.join(run, url.pathname.slice(1));
    assert(url.pathname === '/phaser.js' || ((url.pathname.startsWith('/phaser/') || url.pathname.startsWith('/web/')) && path.resolve(disk).startsWith(run + path.sep)));
    response.writeHead(200, { 'Content-Type': type[path.extname(disk)] ?? 'application/octet-stream' });
    response.end(await readFile(disk));
  } catch {
    response.end();
  }
});

await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
let browser;
try {
  browser = await chromium.launch({ executablePath: browserPath, headless: true });
  const page = await browser.newPage({ viewport: { width: 1024, height: 650 } });
  const root = 'http://127.0.0.1:' + server.address().port;
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(root + '/phaser-test');
  await page.waitForFunction(() => window.result?.frames.length > 6, { timeout: 12000 });
  const animation = await page.evaluate(() => window.result);
  assert.equal(animation.error, null);
  assert.equal(animation.directions, 2);
  assert.equal(animation.secondLength, 2);
  assert.equal(animation.pages, 3);
  assert.deepEqual(animation.frameSize, [72, 96]);
  assert.deepEqual(animation.pivot, [animation.origin[0] / 72, animation.origin[1] / 96]);
  assert.deepEqual(animation.frameDurations, [72, 110, 174]);
  assert.equal(new Set(animation.frames).size, 3);
  await page.screenshot({ path: path.join(run, 'phaser-real-browser.jpg'), quality: 92 });
  await page.goto(root + '/website-test');
  const website = await page.evaluate(async () => {
    const images = Array.from(document.images);
    await Promise.all(images.map(img => img.decode()));
    const canvas = document.createElement('canvas');
    const context = canvas.getContext('2d');
    context.drawImage(images[0], 0, 0);
    const panel = getComputedStyle(document.getElementById('panel'));
    const repeat = getComputedStyle(document.getElementById('texture'));
    const [, , resized] = images;
    return { webp: images[0].naturalWidth, jpeg: images[1].naturalWidth,
      alpha: context.getImageData(0, 0, 1, 1).data[3], panel: panel.borderImageSource,
      slices: panel.borderImageSlice, repeat: repeat.backgroundRepeat, texture: repeat.backgroundImage,
      resized: [resized.naturalWidth, resized.naturalHeight] };
  });
  assert.equal(website.webp, 32);
  assert.equal(website.jpeg, 48);
  assert.equal(website.alpha, 0);
  assert.deepEqual(website.resized, [74, 40]);
  assert.match(website.panel, /harbor-notice-panel/);
  assert.match(website.slices, /8.*fill/);
  assert.equal(website.repeat, 'repeat');
  assert.match(website.texture, /tiles\.png/);
  assert.deepEqual(errors, []);
  await page.screenshot({ path: path.join(run, 'website-real-browser.jpg'), quality: 92 });
  console.log(JSON.stringify({ animation, website }, null, 2));
} finally {
  await browser?.close();
  await new Promise(resolve => server.close(resolve));
}
