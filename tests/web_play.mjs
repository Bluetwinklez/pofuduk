// Browser check of the packed web build. Usage: node tests/web_play.mjs <url> <step>
import {createRequire} from 'node:module';
const {chromium} = createRequire('C:/Users/Administrator/Desktop/noesis-dev/care/package.json')('playwright');
const url = process.argv[2], step = process.argv[3] ?? 'title';
const out = 'C:/Users/Administrator/Desktop/pofuduk/build/shots/';
const b = await chromium.launch({channel: 'chrome', args: ['--enable-unsafe-swiftshader', '--use-angle=swiftshader', '--autoplay-policy=no-user-gesture-required']});
const [vw, vh] = (process.env.VP ?? '844x390').split('x').map(Number);
const p = await b.newPage({viewport: {width: vw, height: vh}});
const log = [];
p.on('console', m => { log.push(m.text().slice(0, 300)); });
p.on('pageerror', e => log.push('PAGEERROR ' + String(e).slice(0, 300)));
const t0 = Date.now();
try {
await p.goto(url);
await p.waitForFunction(() => { const s = document.querySelector('#status'); return !s || !s.isConnected || getComputedStyle(s).display === 'none' || getComputedStyle(s).visibility === 'hidden'; }, null, {timeout: 150000}).catch(() => log.push('still loading'));
console.log('loaded in', Date.now() - t0, 'ms');
await p.waitForTimeout(4000);
await p.screenshot({path: out + 'title.png'});
if (step !== 'title') {
  const acts = JSON.parse(process.argv[4]);
  let n = 0;
  for (const a of acts) {
    if (a.tap) { await p.mouse.click(a.tap[0], a.tap[1]); }
    if (a.down) { await p.mouse.move(a.down[0], a.down[1]); await p.mouse.down(); }
    if (a.move) { await p.mouse.move(a.move[0], a.move[1], {steps: 5}); }
    if (a.up) { await p.mouse.up(); }
    if (a.key) { await p.keyboard.down(a.key); }
    if (a.keyup) { await p.keyboard.up(a.keyup); }
    if (a.wait) { await p.waitForTimeout(a.wait); }
    if (a.shot) { await p.screenshot({path: out + a.shot + '.png', timeout: 25000}).then(() => n++, e => log.push('SHOT FAILED ' + a.shot)); console.log('shot', a.shot); }
  }
  console.log('shots', n);
}
} catch (e) { log.push('FAILED ' + String(e).slice(0, 200)); }
const bad = log.filter(t => /PAGEERROR|SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR|SHOT FAILED|^FAILED/.test(t));
console.log('errors', JSON.stringify(log.filter(t => !/GPU stall/.test(t)).slice(0, 40), null, 1));
await b.close().catch(() => {});
process.exit(bad.length ? 1 : log.includes('still loading') ? 2 : 0);
