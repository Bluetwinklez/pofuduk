// Run: node relay.test.mjs   (Node 22 or newer, built-ins only, loopback only)
import test from 'node:test';
import assert from 'node:assert/strict';
import net from 'node:net';
import http from 'node:http';
import crypto from 'node:crypto';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { setTimeout as sleep } from 'node:timers/promises';
import { fileURLToPath } from 'node:url';
import { startRelay } from './relay.mjs';

const WAIT_MS = 2000;

// --- Helpers ---

async function relay(t, options = {}) {
  const r = await startRelay({ port: 0, sweepIntervalMs: 10, closeGraceMs: 100, ...options });
  t.after(() => r.close());
  return r;
}

function queue() {
  const items = [];
  const waiting = [];
  return {
    items,
    push(item) {
      if (waiting.length) waiting.shift()(item);
      else items.push(item);
    },
    next(what = 'message') {
      if (items.length) return Promise.resolve(items.shift());
      return new Promise((resolve, reject) => {
        const timer = setTimeout(() => reject(new Error(`no ${what} within ${WAIT_MS} ms`)), WAIT_MS);
        waiting.push((item) => {
          clearTimeout(timer);
          resolve(item);
        });
      });
    },
  };
}

// Client using Node's built-in WebSocket.
async function connect(t, r) {
  const ws = new WebSocket(`ws://127.0.0.1:${r.port}/`);
  ws.binaryType = 'arraybuffer';
  const inbox = queue();
  const closed = queue();
  ws.addEventListener('message', (e) => {
    inbox.push(typeof e.data === 'string' ? JSON.parse(e.data) : Buffer.from(e.data));
  });
  ws.addEventListener('close', (e) => closed.push(e.code));
  t.after(() => ws.close());
  await new Promise((resolve, reject) => {
    ws.addEventListener('open', resolve, { once: true });
    ws.addEventListener('error', () => reject(new Error('connect failed')), { once: true });
  });
  const c = {
    ws,
    inbox,
    send(msg) {
      ws.send(typeof msg === 'string' || Buffer.isBuffer(msg) ? msg : JSON.stringify(msg));
    },
    next: () => inbox.next(),
    async ask(msg) {
      c.send(msg);
      return c.next();
    },
    closeCode: () => closed.next('close'),
    async hello(extra) {
      const reply = await c.ask({ t: 'hello', proto: 2, build: '15.0.0', ...extra });
      assert.equal(reply.ok, true);
      return c;
    },
    // Everything received so far has arrived once the pong-like error comes back.
    async nothingPending() {
      assert.deepEqual(await c.ask({ t: 'nope' }), errorOf('bad_type', 'unknown'));
    },
  };
  return c;
}

const client = async (t, r, extra) => (await connect(t, r)).hello(extra);
const errorOf = (code, re, n) => ({ t: 'error', code, ...(re && { re }), ...(n !== undefined && { n }) });

async function makeRoom(t, r, guests = 1) {
  const a = await client(t, r);
  const room = await a.ask({ t: 'create', place: 'hub' });
  const all = [a];
  const keys = [room.key];
  for (let i = 0; i < guests; i++) {
    const g = await client(t, r);
    const reply = await g.ask({ t: 'join', code: room.code });
    assert.equal(reply.you, i + 1);
    for (const other of all) assert.equal((await other.next()).t, 'room');
    all.push(g);
    keys.push(reply.key);
  }
  return { code: room.code, clients: all, keys };
}

function frame(opcode, payload = Buffer.alloc(0), { fin = true, mask = true, rsv = 0 } = {}) {
  const data = Buffer.from(payload);
  const head = [(fin ? 0x80 : 0) | rsv | opcode];
  const m = mask ? 0x80 : 0;
  if (data.length < 126) head.push(m | data.length);
  else head.push(m | 126, data.length >> 8, data.length & 0xff);
  if (!mask) return Buffer.concat([Buffer.from(head), data]);
  const key = crypto.randomBytes(4);
  for (let i = 0; i < data.length; i++) data[i] ^= key[i & 3];
  return Buffer.concat([Buffer.from(head), key, data]);
}

// Raw socket client for input a well-behaved client cannot produce.
async function raw(t, r, headers = {}) {
  const socket = net.connect({ port: r.port, host: '127.0.0.1', allowHalfOpen: true });
  t.after(() => socket.destroy());
  const frames = queue();
  const status = queue();
  const ended = queue();
  let buf = Buffer.alloc(0);
  let upgraded = false;
  socket.on('error', () => {});
  socket.on('end', () => ended.push(true));
  socket.on('data', (chunk) => {
    buf = Buffer.concat([buf, chunk]);
    if (!upgraded) {
      const i = buf.indexOf('\r\n\r\n');
      if (i < 0) return;
      status.push(Number(buf.toString('latin1', 9, 12)));
      buf = buf.subarray(i + 4);
      upgraded = true;
    }
    while (buf.length >= 2) {
      let len = buf[1] & 0x7f;
      let at = 2;
      if (len === 126) {
        if (buf.length < 4) return;
        len = buf.readUInt16BE(2);
        at = 4;
      }
      if (buf.length < at + len) return;
      frames.push({ opcode: buf[0] & 0x0f, data: Buffer.from(buf.subarray(at, at + len)) });
      buf = buf.subarray(at + len);
    }
  });
  await once(socket, 'connect');
  const all = {
    Host: 'localhost',
    Upgrade: 'websocket',
    Connection: 'Upgrade',
    'Sec-WebSocket-Version': '13',
    'Sec-WebSocket-Key': crypto.randomBytes(16).toString('base64'),
    ...headers,
  };
  socket.write(`GET / HTTP/1.1\r\n${Object.entries(all).map(([k, v]) => `${k}: ${v}\r\n`).join('')}\r\n`);
  const c = {
    socket,
    status: await status.next('status'),
    ended: () => ended.next('end of stream'),
    write: (b) => socket.write(b),
    text: (s, opts) => socket.write(frame(1, typeof s === 'string' || Buffer.isBuffer(s) ? s : JSON.stringify(s), opts)),
    next: () => frames.next('frame'),
    async json() {
      const f = await c.next();
      assert.equal(f.opcode, 1);
      return JSON.parse(f.data);
    },
    async closeCode() {
      for (;;) {
        const f = await c.next();
        if (f.opcode === 8) return f.data.length >= 2 ? f.data.readUInt16BE(0) : null;
      }
    },
  };
  return c;
}

function playerState(slot, seq, pc = 0) {
  const b = Buffer.alloc(14);
  b[0] = 1;
  b[1] = slot;
  b[2] = pc;
  b[3] = 0x85;
  b.writeInt16LE(-640, 4);
  b.writeUInt16LE(seq, 12);
  return b;
}

// --- Room flows ---

test('create, join and roster', async (t) => {
  const r = await relay(t);
  const a = await client(t, r, { adj: 4, animal: 1, wear: [3, 0, 12, 0], trail: 2 });
  const made = await a.ask({ t: 'create', place: 'hub' });
  assert.match(made.code, /^[BCDFGHJKLMNPRSTVWXZ2-9]{4}$/);
  assert.match(made.key, /^[0-9a-f]{16}$/);
  assert.equal(made.you, 0);
  assert.deepEqual(made.p, [[0, 4, 1, 3, 0, 12, 0, 2, 1]]);
  const b = await client(t, r);
  const joined = await b.ask({ t: 'join', code: made.code.toLowerCase(), animal: 5 });
  assert.equal(joined.you, 1);
  assert.equal(joined.place, 'hub');
  assert.notEqual(joined.key, made.key);
  const seen = await a.next();
  assert.equal(seen.key, undefined);
  assert.equal(seen.you, undefined);
  assert.deepEqual(seen.p[1], [1, 0, 5, 0, 0, 0, 0, 0, 1]);
});

test('appearance changes only the sender and preserves the place', async (t) => {
  const r = await relay(t);
  const a = await client(t, r);
  const b = await client(t, r);
  const made = await a.ask({ t: 'create', place: 'cave', animal: 6 });
  await b.ask({ t: 'join', code: made.code, animal: 1, wear: [1, 2, 3, 4] });
  await a.next();
  assert.deepEqual(await b.ask({ t: 'appearance', animal: 14 }), errorOf('bad_message', 'appearance'));
  assert.deepEqual(await b.ask({ t: 'appearance', animal: 9, s: 0 }), errorOf('bad_message', 'appearance'));
  const changed = await b.ask({ t: 'appearance', animal: 9 });
  assert.deepEqual(await a.next(), changed);
  assert.equal(changed.pc, 0);
  assert.equal(changed.place, 'cave');
  assert.equal(changed.key, undefined);
  assert.deepEqual(changed.p, [[0, 0, 6, 0, 0, 0, 0, 0, 1], [1, 0, 9, 1, 2, 3, 4, 0, 1]]);
});

test('wrong code, full room, version mismatch, wrong state', async (t) => {
  const r = await relay(t, { maxConnPerAddr: 20, maxJoinPerMin: 50 });
  const { code, clients } = await makeRoom(t, r, 3);
  const late = await client(t, r);
  assert.deepEqual(await late.ask({ t: 'join', code }), errorOf('room_full', 'join'));
  const other = code === 'BBBB' ? 'CCCC' : 'BBBB';
  assert.deepEqual(await late.ask({ t: 'join', code: other }), errorOf('room_not_found', 'join'));
  assert.deepEqual(await late.ask({ t: 'join', code: 'AEIO' }), errorOf('bad_code', 'join'));
  assert.deepEqual(await late.ask({ t: 'join' }), errorOf('bad_code', 'join'));
  assert.deepEqual(await late.ask({ t: 'join', code, key: null }), errorOf('bad_key', 'join'));
  const old = await client(t, r, { build: '14.9.0' });
  assert.deepEqual(await old.ask({ t: 'join', code }), errorOf('version_mismatch', 'join'));
  await old.hello({ build: '15.0.0', proto: 1 });
  assert.deepEqual(await old.ask({ t: 'join', code }), errorOf('version_mismatch', 'join'));
  const silent = await connect(t, r);
  assert.deepEqual(await silent.ask({ t: 'create', place: 'hub' }), errorOf('no_hello', 'create'));
  assert.deepEqual(await late.ask({ t: 'leave' }), errorOf('not_in_room', 'leave'));
  assert.deepEqual(await late.ask(playerState(0, 1)), errorOf('not_in_room', 'state'));
  assert.deepEqual(await clients[0].ask({ t: 'create', place: 'hub' }), errorOf('already_in_room', 'create'));
});

test('same-place restart rejects old requests and decisions, then allows a new defeat', async (t) => {
  const r = await relay(t);
  const { clients: [host, guest] } = await makeRoom(t, r);
  const hit = { t: 'stomp', id: 3, place: 'hub', pc: 0 };
  host.send({ ...hit, winner: 0 });
  assert.deepEqual(await guest.next(), { ...hit, s: 0, winner: 0 });
  host.send({ t: 'place', place: 'hub' });
  for (const player of [host, guest]) assert.equal((await player.next()).pc, 1);
  guest.send({ ...hit, id: 4 });
  host.send({ ...hit, id: 4, winner: 0 });
  await guest.nothingPending();
  await host.nothingPending();
  await guest.nothingPending();
  const current = { ...hit, pc: 1 };
  guest.send(current);
  assert.deepEqual(await host.next(), { ...current, s: 1 });
  host.send({ ...current, winner: 1 });
  assert.deepEqual(await guest.next(), { ...current, s: 0, winner: 1 });
});

test('state, beetles, emote, stomp and place', async (t) => {
  const r = await relay(t);
  const { clients: [a, b, c] } = await makeRoom(t, r, 2);
  b.send(playerState(3, 7)); // claims slot 3, really slot 1
  assert.deepEqual(await a.next(), playerState(1, 7));
  assert.deepEqual(await c.next(), playerState(1, 7));

  const beetles = Buffer.from([2, 0, 9, 1, 10, 0, 20, 0]);
  b.send(beetles); // not the host: dropped without an error
  await b.nothingPending();
  await a.nothingPending();
  a.send(beetles);
  assert.deepEqual(await b.next(), beetles);
  assert.deepEqual(await c.next(), beetles);

  b.send({ t: 'emote', id: 3 });
  assert.deepEqual(await a.next(), { t: 'emote', s: 1, id: 3 });
  assert.deepEqual(await c.next(), { t: 'emote', s: 1, id: 3 });
  const request = { t: 'stomp', id: 5, place: 'hub', pc: 0 };
  c.send(request);
  assert.deepEqual(await a.next(), { ...request, s: 2 });
  await b.nothingPending();
  assert.deepEqual(await c.ask({ ...request, winner: 2 }), errorOf('not_host', 'stomp'));
  const decision = { ...request, winner: 2 };
  a.send(decision);
  for (const guest of [b, c]) assert.deepEqual(await guest.next(), { ...decision, s: 0 });
  a.send({ ...decision, winner: 0 }); // already decided
  await a.nothingPending();
  await b.nothingPending();
  c.send({ ...request, id: 6, place: 'snow' }); // stale
  await c.nothingPending();
  await a.nothingPending();

  assert.deepEqual(await b.ask({ t: 'place', place: 'snow' }), errorOf('not_host', 'place'));
  a.send({ t: 'place', place: 'meadow' });
  for (const x of [a, b, c]) assert.deepEqual(await x.next(), { t: 'place', place: 'meadow', pc: 1, from: 0 });

  b.send(playerState(1, 8, 0)); // old counter: dropped
  a.send(beetles);
  await b.nothingPending();
  await a.nothingPending();
  await c.nothingPending();
  b.send(playerState(1, 9, 1));
  assert.deepEqual(await a.next(), playerState(1, 9, 1));
  assert.deepEqual(await c.next(), playerState(1, 9, 1));

  for (const [bad, re] of [
    [{ t: 'emote', id: 8 }, 'emote'],
    [{ t: 'emote', id: 1, s: 0 }, 'emote'],
    [{ ...request, id: 256 }, 'stomp'],
    [{ t: 'stomp', id: 1, place: 'hub' }, 'stomp'],
    [{ ...request, pc: 256 }, 'stomp'],
    [{ ...request, pc: 0.5 }, 'stomp'],
    [{ t: 'stomp', id: 1, s: 0 }, 'stomp'],
    [Buffer.from([1, 0, 0]), 'state'],
    [Buffer.from([2, 1]), 'beetles'],
    [Buffer.from([2, 1, 0]), 'beetles'],
    [Buffer.from([9]), 'unknown'],
  ]) assert.deepEqual(await b.ask(bad), errorOf('bad_message', re));
  assert.deepEqual(await b.ask({ t: 'place', place: 'snow', n: 41 }), errorOf('not_host', 'place', 41));
  assert.deepEqual(await b.ask({ t: 'emote', id: 1, n: -1 }), errorOf('bad_message', 'emote'));
  assert.deepEqual(await b.ask({ t: 'zzz', n: 7 }), errorOf('bad_type', 'unknown', 7));
  assert.deepEqual(await b.ask({ t: 'host', host: 1 }), errorOf('bad_type', 'unknown'));
  await a.nothingPending();
});

test('the host is kept for a grace time, then replaced for good', async (t) => {
  const r = await relay(t, { hostGraceMs: 200, maxJoinPerMin: 2 });
  const { code, clients: [a, b], keys } = await makeRoom(t, r, 1);
  a.ws.close();
  const dropped = await b.next();
  assert.equal(dropped.host, 0); // still the host during the grace time
  assert.equal(dropped.p[0][8], 0);
  const changed = await b.next();
  assert.equal(changed.host, 1);
  assert.deepEqual(await b.next(), { t: 'host', host: 1 });

  const back = await client(t, r);
  const again = await back.ask({ t: 'join', code, key: keys[0] });
  assert.equal(again.you, 0);
  assert.equal(again.key, keys[0]);
  assert.equal(again.host, 1); // the role is not given back
  assert.equal((await b.next()).host, 1);
  await back.nothingPending();
  assert.deepEqual(await back.ask({ t: 'place', place: 'snow' }), errorOf('not_host', 'place'));
});

test('a host that returns within the grace time stays host', async (t) => {
  const r = await relay(t, { hostGraceMs: 400 });
  const { code, clients: [a, b], keys } = await makeRoom(t, r, 1);
  a.ws.close();
  assert.equal((await b.next()).host, 0);
  const back = await client(t, r);
  assert.equal((await back.ask({ t: 'join', code, key: keys[0] })).host, 0);
  assert.equal((await b.next()).host, 0);
  await sleep(500);
  b.send({ t: 'emote', id: 1 });
  back.send({ t: 'emote', id: 2 });
  assert.equal((await back.next()).t, 'emote');
});

test('a silent host is replaced, except while a place loads', async (t) => {
  const r = await relay(t, { hostGraceMs: 250, hostLoadMs: 700 });
  const { clients: [a, b] } = await makeRoom(t, r, 1);
  const chatter = setInterval(() => b.send(playerState(1, 1, 1)), 40);
  t.after(() => clearInterval(chatter));
  const started = Date.now();
  a.send({ t: 'place', place: 'snow' });
  assert.equal((await b.next()).t, 'place');
  assert.equal((await b.next()).host, 1);
  assert.ok(Date.now() - started >= 600, 'not replaced while loading');
  assert.deepEqual(await b.next(), { t: 'host', host: 1 });
});

test('a key replaces a connection that has not timed out yet', async (t) => {
  const r = await relay(t);
  const { code, clients: [a, b], keys } = await makeRoom(t, r, 1);
  const again = await client(t, r);
  assert.equal((await again.ask({ t: 'join', code, key: keys[0] })).you, 0);
  assert.equal(await a.closeCode(), 4001);
  assert.equal((await b.next()).p[0][8], 1);
  await b.nothingPending(); // the host did not change
  b.send({ t: 'emote', id: 1 });
  assert.deepEqual(await again.next(), { t: 'emote', s: 1, id: 1 });
});

test('wrong key, expired seat, leaving', async (t) => {
  const r = await relay(t, { seatHoldMs: 150, maxJoinPerMin: 50, maxConnPerAddr: 20 });
  const { code, clients: [a, b, c], keys } = await makeRoom(t, r, 2);
  const d = await client(t, r);
  assert.deepEqual(await d.ask({ t: 'join', code, key: '0'.repeat(16) }), errorOf('bad_key', 'join'));

  assert.deepEqual(await c.ask({ t: 'leave' }), { t: 'leave', ok: true });
  assert.equal((await a.next()).p.length, 2);
  await b.next();
  assert.deepEqual(await c.ask({ t: 'leave' }), errorOf('not_in_room', 'leave'));
  assert.deepEqual(await d.ask({ t: 'join', code, key: keys[2] }), errorOf('bad_key', 'join'));

  b.ws.close();
  assert.equal((await a.next()).p[1][8], 0);
  assert.equal((await a.next()).p.length, 1); // hold ran out
  assert.deepEqual(await d.ask({ t: 'join', code, key: keys[1] }), errorOf('bad_key', 'join'));

  // The host leaving hands over to the next slot.
  assert.equal((await d.ask({ t: 'join', code })).you, 1);
  await a.next();
  a.send({ t: 'leave' });
  assert.equal((await a.next()).t, 'leave');
  assert.equal((await d.next()).host, 1);
  assert.deepEqual(await d.next(), { t: 'host', host: 1 });
});

test('room life: empty time and maximum age', async (t) => {
  await t.test('empty', async (s) => {
    const r = await relay(s, { roomEmptyTtlMs: 100 });
    const a = await client(s, r);
    const { code } = await a.ask({ t: 'create', place: 'hub' });
    await a.ask({ t: 'leave' });
    await sleep(200);
    assert.deepEqual(await a.ask({ t: 'join', code }), errorOf('room_not_found', 'join'));
  });
  await t.test('old age', async (s) => {
    const r = await relay(s, { roomMaxLifeMs: 150 });
    const { code, clients: [a, b] } = await makeRoom(s, r, 1);
    assert.deepEqual(await a.next(), errorOf('room_expired'));
    assert.deepEqual(await b.next(), errorOf('room_expired'));
    assert.deepEqual(await a.ask({ t: 'join', code }), errorOf('room_not_found', 'join'));
  });
});

test('largest room message stays within 256 bytes', async (t) => {
  const r = await relay(t);
  const look = { adj: 19, animal: 13, wear: [255, 255, 255, 255], trail: 63 };
  const a = await client(t, r, look);
  const { code } = await a.ask({ t: 'create', place: 'a'.repeat(16) });
  let last;
  for (let i = 0; i < 3; i++) last = await (await client(t, r, look)).ask({ t: 'join', code });
  assert.ok(last.p.every((profile) => profile[2] === 13));
  assert.ok(Buffer.byteLength(JSON.stringify(last)) <= 256);
});

// --- Limits ---

test('join tries are limited, reconnects are not counted', async (t) => {
  const r = await relay(t, { maxJoinPerMin: 2, rateWindowMs: 500 });
  const { code, clients: [a, b], keys } = await makeRoom(t, r, 1); // one try used
  const c = await client(t, r);
  const wrong = code === 'BBBB' ? 'CCCC' : 'BBBB';
  assert.deepEqual(await c.ask({ t: 'join', code: wrong }), errorOf('room_not_found', 'join'));
  assert.deepEqual(await c.ask({ t: 'join', code }), errorOf('join_rate_limit', 'join'));
  assert.deepEqual(await c.ask({ t: 'join', code, key: '0'.repeat(16) }), errorOf('join_rate_limit', 'join'));
  b.ws.close();
  await a.next();
  assert.equal((await c.ask({ t: 'join', code, key: keys[1] })).you, 1);
  await sleep(600);
  const d = await client(t, r);
  assert.equal((await d.ask({ t: 'join', code })).you, 2);
});

test('room creation is limited per address and per server', async (t) => {
  await t.test('per address', async (s) => {
    const r = await relay(s, { maxCreatePerMin: 2 });
    const a = await client(s, r);
    for (let i = 0; i < 2; i++) {
      assert.equal((await a.ask({ t: 'create', place: 'hub' })).t, 'room');
      await a.ask({ t: 'leave' });
    }
    assert.deepEqual(await a.ask({ t: 'create', place: 'hub' }), errorOf('create_rate_limit', 'create'));
  });
  await t.test('per server', async (s) => {
    const r = await relay(s, { maxRooms: 1 });
    await makeRoom(s, r, 0);
    const b = await client(s, r);
    assert.deepEqual(await b.ask({ t: 'create', place: 'hub' }), errorOf('server_full', 'create'));
  });
});

test('four connections per address; a trusted header is off by default', async (t) => {
  const r = await relay(t);
  const open = [];
  for (let i = 0; i < 4; i++) open.push(await raw(t, r, { 'X-Forwarded-For': `10.0.0.${i}` }));
  assert.deepEqual(open.map((c) => c.status), [101, 101, 101, 101]);
  const extra = await raw(t, r, { 'X-Forwarded-For': '10.0.0.9' });
  assert.equal(extra.status, 429);
  await extra.ended();
  open[0].socket.end(); // half-close only: the server must free the place
  await open[0].ended();
  assert.equal((await raw(t, r)).status, 101);
});

test('trusted proxy header: the last entry is the address', async (t) => {
  const r = await relay(t, { trustedProxyHeader: 'X-Forwarded-For', maxConnPerAddr: 1 });
  assert.equal((await raw(t, r, { 'X-Forwarded-For': '10.0.0.1' })).status, 101);
  assert.equal((await raw(t, r, { 'X-Forwarded-For': '10.0.0.2' })).status, 101);
  assert.equal((await raw(t, r, { 'X-Forwarded-For': '10.9.9.9, 10.0.0.1' })).status, 429);
  assert.equal((await raw(t, r, { 'X-Forwarded-For': 'junk' })).status, 101); // falls back
  assert.equal((await raw(t, r)).status, 429);
});

test('IPv6 is limited by /64, mapped IPv4 as IPv4', async (t) => {
  const r = await relay(t, { trustedProxyHeader: 'x-forwarded-for', maxConnPerAddr: 1 });
  const status = async (ip) => (await raw(t, r, { 'X-Forwarded-For': ip })).status;
  assert.equal(await status('2001:db8:1:2::1'), 101);
  assert.equal(await status('2001:0DB8:0001:0002:ffff:ffff:ffff:ffff'), 429);
  assert.equal(await status('2001:db8:1:3::1'), 101);
  assert.equal(await status('10.0.0.1'), 101);
  assert.equal(await status('::ffff:10.0.0.1'), 429);
  assert.equal(await status('::ffff:a00:2'), 101);
  assert.equal(await status('10.0.0.2'), 429);
});

test('a flood is closed, a short burst is not', async (t) => {
  const r = await relay(t);
  const a = await client(t, r);
  for (let i = 0; i < 45; i++) a.send({ t: 'nope' });
  for (let i = 0; i < 45; i++) assert.deepEqual(await a.next(), errorOf('bad_type', 'unknown'));
  for (let i = 0; i < 40; i++) a.send({ t: 'nope' });
  assert.equal(await a.closeCode(), 1008);
  const p = await raw(t, r);
  for (let i = 0; i < 80; i++) p.write(frame(9));
  assert.equal(await p.closeCode(), 1008);
});

test('hello timeout, ping and idle drop', async (t) => {
  await t.test('no hello', async (s) => {
    const r = await relay(s, { helloTimeoutMs: 100 });
    assert.equal(await (await raw(s, r)).closeCode(), 1008);
  });
  await t.test('silence', async (s) => {
    const r = await relay(s, { pingIntervalMs: 50, idleTimeoutMs: 200 });
    const c = await raw(s, r);
    assert.equal((await c.next()).opcode, 9);
    await c.ended();
  });
});

// --- Bad input ---

test('framing errors close with the right code', async (t) => {
  const r = await relay(t, { maxConnPerAddr: 100 });
  const huge = Buffer.from([0x82, 0xff, 0, 0, 0, 1, 0, 0, 0, 0]);
  const cases = [
    ['unmasked', frame(1, '{}', { mask: false }), 1002],
    ['reserved bit', frame(1, '{}', { rsv: 0x40 }), 1002],
    ['unknown opcode', frame(3, 'x'), 1002],
    ['fragmented ping', frame(9, 'x', { fin: false }), 1002],
    ['long ping', frame(9, Buffer.alloc(126)), 1002],
    ['stray continuation', frame(0, 'x'), 1002],
    ['text inside a message', Buffer.concat([frame(1, 'a', { fin: false }), frame(1, 'b')]), 1002],
    ['non-minimal 16-bit', Buffer.from([0x81, 0xfe, 0, 5]), 1002],
    ['non-minimal 64-bit', Buffer.from([0x81, 0xff, 0, 0, 0, 0, 0, 0, 0, 5]), 1002],
    ['64-bit high bit', Buffer.from([0x81, 0xff, 0x80, 0, 0, 0, 0, 0, 0, 0]), 1002],
    ['64-bit length', huge, 1009],
    ['16-bit length, header only', Buffer.from([0x82, 0xfe, 0xff, 0xff]), 1009],
    ['257 bytes', frame(1, 'x'.repeat(257)), 1009],
    ['257 in fragments', Buffer.concat([frame(2, Buffer.alloc(200), { fin: false }), frame(0, Buffer.alloc(57))]), 1009],
    ['17 fragments', Buffer.concat([frame(1, '', { fin: false }), ...Array(16).fill(frame(0, '', { fin: false }))]), 1008],
    ['bad UTF-8', frame(1, Buffer.from([0xff, 0xfe])), 1007],
    ['close of 1 byte', frame(8, Buffer.from([3])), 1002],
    ['close code 1005', frame(8, Buffer.from([0x03, 0xed])), 1002],
    ['bad UTF-8 reason', frame(8, Buffer.from([0x03, 0xe8, 0xff])), 1007],
    ['normal close', frame(8, Buffer.from([0x03, 0xe8])), 1000],
    ['empty close', frame(8), null],
  ];
  for (const [name, bytes, expected] of cases) {
    const c = await raw(t, r);
    c.write(bytes);
    assert.equal(await c.closeCode(), expected, name);
    await c.ended();
  }
});

test('nothing sent after a rejected frame is acted on', async (t) => {
  const r = await relay(t);
  const c = await raw(t, r);
  c.write(Buffer.from([0x82, 0xfe, 0xff, 0xff]));
  assert.equal(await c.closeCode(), 1009);
  c.write(Buffer.alloc(256 * 1024));
  c.text({ t: 'hello', proto: 1, build: 'x' });
  await c.ended();
  await assert.rejects(c.next(), /no frame/);
});

test('fragments, interleaved ping, split delivery, 16-bit length', async (t) => {
  const r = await relay(t);
  const c = await raw(t, r);
  const hello = JSON.stringify({ t: 'hello', proto: 1, build: 'x' });
  const bytes = Buffer.concat([
    frame(1, hello.slice(0, 5), { fin: false }),
    frame(9, 'hi'),
    frame(0, hello.slice(5)),
  ]);
  for (const byte of bytes) c.write(Buffer.from([byte]));
  assert.deepEqual(await c.next(), { opcode: 10, data: Buffer.from('hi') });
  assert.equal((await c.json()).ok, true);
  c.text(hello.padEnd(200, ' '));
  assert.equal((await c.json()).ok, true);
});

test('garbage JSON and odd values get an error, not a crash', async (t) => {
  const r = await relay(t);
  const c = await raw(t, r);
  const bad = [
    '{', 'null', '[]', '1', '"x"', '{}', '{"t":5}', '\ufeff{}',
    '{"t":"hello","proto":1,"build":"a b"}',
    '{"t":"hello","proto":1.5,"build":"a"}',
    '{"t":"hello","proto":1,"build":"a","name":"x"}',
    '{"t":"hello","proto":1,"build":"a","wear":[1,2,3]}',
    '{"t":"hello","proto":1,"build":"a","__proto__":{}}',
    `{"t":${'['.repeat(100)}${']'.repeat(100)}}`,
  ];
  for (const text of bad) {
    c.text(text);
    const re = text.includes('"hello"') ? 'hello' : 'unknown';
    assert.deepEqual(await c.json(), errorOf('bad_message', re), text);
  }
  for (const type of ['constructor', 'toString', '__proto__', 'room', 'error']) {
    c.text({ t: type });
    assert.deepEqual(await c.json(), errorOf('bad_type', 'unknown'));
  }
});

test('random bytes do not stop the relay', async (t) => {
  const r = await relay(t, { maxConnPerAddr: 100 });
  for (let i = 0; i < 30; i++) {
    const c = await raw(t, r);
    c.write(crypto.randomBytes(1 + crypto.randomInt(600)));
    c.socket.destroy();
  }
  await client(t, r);
});

test('HTTP endpoints', async (t) => {
  const r = await relay(t);
  const get = (path, method = 'GET') => new Promise((resolve, reject) => {
    http.request({ port: r.port, host: '127.0.0.1', path, method, agent: false }, (res) => {
      let body = '';
      res.on('data', (d) => { body += d; });
      res.on('end', () => resolve([res.statusCode, body]));
    }).on('error', reject).end();
  });
  assert.deepEqual(await get('/health'), [200, 'ok']);
  assert.equal((await get('/'))[0], 404);
  assert.equal((await get('/health', 'POST'))[0], 405);
  assert.equal((await raw(t, r, { 'Sec-WebSocket-Version': '8' })).status, 426);
  assert.equal((await raw(t, r, { 'Sec-WebSocket-Key': 'short' })).status, 400);
});

test('command line starts and serves', async (t) => {
  const script = fileURLToPath(new URL('./relay.mjs', import.meta.url));
  const child = spawn(process.execPath, [script, '--port', '0', '--max-joins-per-minute', '20'],
    { stdio: ['ignore', 'pipe', 'inherit'] });
  t.after(() => child.kill());
  const [line] = await once(child.stdout, 'data');
  const port = Number(/^relay ready \(port (\d+)\)/.exec(line)[1]);
  await client(t, { port });
});

test('a guest arriving does not unseat a host that was silent while alone', async (t) => {
  const r = await relay(t, { hostGraceMs: 200 });
  const a = await client(t, r);
  const { code } = await a.ask({ t: 'create', place: 'hub' });
  await sleep(300);
  const b = await client(t, r);
  assert.equal((await b.ask({ t: 'join', code })).host, 0);
});
