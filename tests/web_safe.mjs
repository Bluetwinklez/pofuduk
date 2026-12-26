// Browser check of the safe area and the sound memory fix in the packed web build.
// Before: godot --export-release Web build/web_safe/index.html && python pack.py build/web_safe_pack build/web_safe
// Usage: node tests/web_safe.mjs
import {createRequire} from 'node:module';
import {createServer} from 'node:http';
import {readFileSync, mkdirSync, existsSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
const {chromium} = createRequire('C:/Users/Administrator/Desktop/noesis-dev/care/package.json')('playwright');
const root = new URL('../build/', import.meta.url);
const shots = new URL('shots/websafe/', root);
mkdirSync(shots, {recursive: true});
const TYPES = {html: 'text/html', js: 'text/javascript', png: 'image/png', webmanifest: 'application/manifest+json'};
const PORT = 47622;
const server = createServer((req, res) => {
  const name = req.url.split('?')[0].replace(/^\/+/, '') || 'index.html';
  const file = new URL('web_safe_pack/' + name, root);
  if (name.includes('..') || !existsSync(file)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, {'Content-Type': TYPES[name.split('.').pop()] ?? 'application/octet-stream', 'Cache-Control': 'no-store'});
  res.end(readFileSync(file));
});
await new Promise((ok, no) => server.once('error', no).listen(PORT, '127.0.0.1', ok));

const INSETS = {top: 0, left: 47, right: 47, bottom: 21};
let fails = 0;
const check = (ok, what) => { console.log(ok ? '  ok   ' : '  FAIL ', what); if (!ok) fails++; };
const browser = await chromium.launch({channel: 'chrome', args: ['--enable-unsafe-swiftshader', '--use-angle=swiftshader', '--autoplay-policy=no-user-gesture-required']});

async function open({patched = true, probe = true} = {}) {
  const page = await browser.newPage({viewport: {width: 844, height: 390}, deviceScaleFactor: 2, hasTouch: false});
  const errors = [];
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text().slice(0, 300)); });
  page.on('pageerror', e => errors.push('PAGEERROR ' + String(e).slice(0, 300)));
  // Hands the engine's audio object to the test; "before" is the engine as exported.
  await page.route('**/index.js', route => {
    const js = readFileSync(new URL((patched ? 'web_safe_pack' : 'web_safe') + '/index.js', root), 'utf8');
    const mark = 'GodotAudio.Sample.create({id:streamObjectId';
    if (!js.includes(mark)) throw new Error('hook text missing');
    route.fulfill({contentType: 'text/javascript', body: js.replace(mark, 'window.__ga=GodotAudio,' + mark)});
  });
  if (!probe) await page.route(`http://127.0.0.1:${PORT}/`, route => route.fulfill({contentType: 'text/html',
    body: readFileSync(new URL('web_safe_pack/index.html', root), 'utf8').replace(/<div id="safe-probe"[^>]*><\/div>/, '')}));
  await page.addInitScript(() => {
    const c = window.__count = {buffers: 0, bytes: 0, starts: 0, probe: 0, used: new Set()};
    const make = BaseAudioContext.prototype.createBuffer;
    BaseAudioContext.prototype.createBuffer = function (channels, length, rate) { c.buffers++; c.bytes += channels * length * 4; return make.call(this, channels, length, rate); };
    const start = AudioBufferSourceNode.prototype.start;
    AudioBufferSourceNode.prototype.start = function (...a) { c.starts++; if (this.buffer) c.used.add(this.buffer); return start.apply(this, a); };
    const byId = Document.prototype.getElementById;
    Document.prototype.getElementById = function (id) { if (id === 'safe-probe') c.probe++; return byId.call(this, id); };
  });
  return {page, errors};
}

async function load(page) {
  await page.goto(`http://127.0.0.1:${PORT}/`);
  await page.waitForFunction(() => !document.querySelector('#status'), null, {timeout: 200000});
  await page.waitForTimeout(4000);
}

const count = page => page.evaluate(() => ({buffers: __count.buffers, bytes: __count.bytes, starts: __count.starts, probe: __count.probe, used: __count.used.size}));
const shot = (page, name) => page.screenshot({path: new URL(name + '.png', shots).pathname.slice(1), timeout: 30000});

// Private memory of the browser's page processes, in MB.
async function memory() {
  const cdp = await browser.newBrowserCDPSession();
  const ids = (await cdp.send('SystemInfo.getProcessInfo')).processInfo.filter(p => p.type === 'renderer').map(p => p.id);
  await cdp.detach();
  const out = execFileSync('powershell', ['-NoProfile', '-Command', `(Get-Process -Id ${ids.join(',')} -ErrorAction SilentlyContinue | Measure-Object PrivateMemorySize64 -Sum).Sum`]);
  return Math.round(Number(String(out).trim()) / 1048576);
}

// Start buttons of the title screen and in the game, in CSS pixels, for insets 0 and INSETS.
const PLAY = JSON.parse(process.env.PLAY ?? '[422,300]');

async function sounds(patched) {
  console.log(`[sound, ${patched ? 'patched' : 'as exported'}]`);
  const {page, errors} = await open({patched});
  await load(page);
  await page.mouse.click(PLAY[0], PLAY[1]);
  await page.waitForTimeout(3000);
  await page.keyboard.down('Space'); await page.waitForTimeout(150); await page.keyboard.up('Space');
  await page.waitForTimeout(1500);
  // The music is put together over many frames, so it can take a while on a slow machine.
  await page.waitForFunction(() => [...(window.__ga?.samples.values() ?? [])].some(s => s.loopMode === 'forward'), null, {timeout: 180000});
  await page.waitForTimeout(1000);
  const game = await count(page);
  check(game.starts >= 2, `the game started ${game.starts} sounds by itself`);
  const picked = await page.evaluate(() => {
    const all = [...__ga.samples.values()];
    const music = all.find(s => s.loopMode === 'forward');
    const effect = all.filter(s => s.loopMode !== 'forward').sort((a, b) => b._audioBuffer.length - a._audioBuffer.length)[0];
    window.__options = (pitch) => ({offset: 0, volume: new Float32Array(8).fill(0.05), playbackRate: 1, pitchScale: pitch, start: true});
    return {effect: effect.id, effectSeconds: effect._audioBuffer.duration, music: music?.id, musicSeconds: music?._audioBuffer.duration};
  });
  const before = await count(page), memBefore = await memory();
  const N = 400;
  await page.evaluate(async ([id, n]) => {
    for (let i = 0; i < n; i++) {
      __ga.start_sample('t' + i, id, 0, __options(1));
      if (i % 20 === 19) { await new Promise(r => setTimeout(r, 30)); }
    }
  }, [picked.effect, N]);
  const memAfter = await memory(), after = await count(page);
  console.log(`  ${N} plays of a ${picked.effectSeconds.toFixed(2)} s effect: createBuffer ${after.buffers - before.buffers} calls, ${((after.bytes - before.bytes) / 1048576).toFixed(1)} MB of samples; page processes ${memBefore} -> ${memAfter} MB`);
  check(after.starts - before.starts >= N, `${after.starts - before.starts} sources started`);
  check(after.buffers - before.buffers === (patched ? 0 : N) || !patched && after.buffers - before.buffers >= N, `createBuffer calls: ${after.buffers - before.buffers}`);
  await page.evaluate(n => { for (let i = 0; i < n; i++) __ga.stop_sample('t' + i); }, N);

  // A looped sound starts itself again when it ends; pause and resume start a new source too.
  check(!!picked.music, `looped music of ${picked.musicSeconds?.toFixed(1)} s`);
  // Started half a second before its end. (Not by raising the pitch: the engine drops it on a restart.)
  const from = picked.musicSeconds - 0.5;
  const l0 = await count(page);
  await page.evaluate(([id, p]) => __ga.start_sample('loop', id, 0, {...__options(1), offset: p}), [picked.music, from]);
  await page.waitForTimeout(2600);
  const l1 = await count(page);
  check(l1.starts - l0.starts >= 4, `loop: ${l1.starts - l0.starts} starts in 2.6 s at 0.5 s a round`);
  await page.evaluate(() => __ga.sample_set_pause('loop', true));
  await page.waitForTimeout(800);
  const l2 = await count(page);
  await page.waitForTimeout(800);
  const l3 = await count(page);
  await page.evaluate(() => __ga.sample_set_pause('loop', false));
  await page.waitForTimeout(1600);
  const l4 = await count(page);
  // The game's own sounds may start meanwhile; only the loop runs at this rate.
  check(l3.starts - l2.starts === 0, `paused loop starts nothing (${l3.starts - l2.starts})`);
  check(l4.starts - l3.starts >= 3, `resumed loop keeps looping (${l4.starts - l3.starts} starts in 1.6 s)`);
  console.log(`  loop: createBuffer ${l4.buffers - l0.buffers} calls in ${l4.starts - l0.starts} starts`);
  if (patched) check(l4.buffers - l0.buffers === 0, 'no copy when the loop starts again');
  await page.evaluate(() => __ga.stop_sample('loop'));
  check(errors.length === 0, `no page errors ${JSON.stringify(errors.slice(0, 5))}`);
  await page.close();
}

async function safeArea() {
  console.log('[safe area]');
  const {page, errors} = await open();
  const cdp = await page.context().newCDPSession(page);
  await load(page);
  check((await count(page)).probe > 0, 'the game reads the probe');
  await shot(page, 'title_zero');
  let how = 'DevTools Emulation.setSafeAreaInsetsOverride';
  try { await cdp.send('Emulation.setSafeAreaInsetsOverride', {insets: INSETS}); }
  catch (e) {
    how = 'test-only style override';
    await page.addStyleTag({content: `#safe-probe{padding:${INSETS.top}px ${INSETS.right}px ${INSETS.bottom}px ${INSETS.left}px !important}`});
  }
  const padding = await page.evaluate(() => getComputedStyle(document.getElementById('safe-probe')).padding);
  check(padding === '0px 47px 21px', `insets by ${how}: probe padding ${padding}`);
  await page.waitForTimeout(2500);
  await shot(page, 'title_insets');  // moved without any resize: the timer saw it
  await page.mouse.click(PLAY[0], PLAY[1]);
  await page.waitForTimeout(4000);
  await shot(page, 'play_insets');
  await page.keyboard.press('Escape');
  await page.waitForTimeout(1500);
  await shot(page, 'pause_insets');
  await page.keyboard.press('Escape');
  await page.setViewportSize({width: 932, height: 430});
  await page.waitForTimeout(2500);
  await shot(page, 'play_insets_resized');
  await page.setViewportSize({width: 844, height: 390});
  await cdp.send('Emulation.setSafeAreaInsetsOverride', {insets: {}}).catch(() => {});
  await page.waitForTimeout(2500);
  await shot(page, 'play_zero');
  check(errors.length === 0, `no page errors ${JSON.stringify(errors.slice(0, 5))}`);
  await page.close();

  console.log('[page without the probe]');
  const bare = await open({probe: false});
  await load(bare.page);
  check(await bare.page.evaluate(() => !document.getElementById('safe-probe')), 'no probe in the page');
  await shot(bare.page, 'title_no_probe');
  check(bare.errors.length === 0, `no page errors ${JSON.stringify(bare.errors.slice(0, 5))}`);
  await bare.page.close();
}

try {
  if (process.env.ONLY !== 'safe') { await sounds(false); await sounds(true); }
  if (process.env.ONLY !== 'sound') await safeArea();
} catch (e) { check(false, String(e).slice(0, 400)); }
console.log(`RESULT web_safe: ${fails === 0 ? 'ok' : fails + ' FAIL'}`);
await browser.close().catch(() => {});
server.close();
process.exit(fails ? 1 : 0);
