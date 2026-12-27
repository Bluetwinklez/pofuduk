import http from 'node:http';
import net from 'node:net';
import crypto from 'node:crypto';
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';

// --- Limits & Constants ---

const WS_GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';

const ROOM_ALPHABET = 'BCDFGHJKLMNPRSTVWXZ23456789';
const ROOM_CODE_LEN = 4;
const ROOM_CAPACITY = 4;

const MAX_MSG_BYTES = 256;
const MAX_FRAGMENTS = 16;
const MAX_OUTBUF_BYTES = 64 * 1024;
const MAX_TCP_CONNECTIONS = 1000;
const CLOSE_SEAT_TAKEN = 4001;

const DEFAULTS = Object.freeze({
  port: 8765,
  bind: '127.0.0.1',
  trustedProxyHeader: '', // off: the address is the TCP peer
  maxConnPerAddr: 4,
  maxJoinPerMin: 5,
  maxCreatePerMin: 5,
  msgPerSec: 30,
  msgBurst: 60, // allowance for messages bunched up by a network stall
  maxRooms: 200,
  seatHoldMs: 60 * 1000,
  roomEmptyTtlMs: 10 * 60 * 1000,
  roomMaxLifeMs: 3 * 60 * 60 * 1000,
  rateWindowMs: 60 * 1000,
  helloTimeoutMs: 15 * 1000,
  pingIntervalMs: 10 * 1000,
  idleTimeoutMs: 30 * 1000,
  closeGraceMs: 1000,
  sweepIntervalMs: 250,
  hostGraceMs: 3000, // host disconnected or silent this long: another player takes over
  hostLoadMs: 15000, // after `place`, silence is allowed this long (level loading)
});

// Options of the running instance (one instance per process).
let cfg = DEFAULTS;

const BIN_TAG_PLAYER = 0x01;
const BIN_PLAYER_LEN = 2 + 12; // tag, slot + place counter and 12-byte player state
const BIN_TAG_BEETLES = 0x02;
const BIN_BEETLE_HEAD_LEN = 2; // tag + place counter
const BIN_BEETLE_ITEM_LEN = 6;

const MAX_ADJ = 19;
const MAX_ANIMAL = 13;
const MAX_WEAR_ID = 255;
const MAX_TRAIL_ID = 63;
const MAX_EMOTE_ID = 7;
const MAX_STOMP_ID = 255;
const MAX_REQUEST_NUMBER = 0x7fffffff;

const RE_BUILD = /^[A-Za-z0-9._-]{1,24}$/;
const RE_PLACE = /^[a-z0-9_]{1,16}$/;
const RE_CODE = /^[BCDFGHJKLMNPRSTVWXZ2-9]{4}$/;
const RE_KEY = /^[0-9a-f]{16}$/;
const RE_WS_KEY = /^[A-Za-z0-9+/]{22}==$/;

const VALID_CLOSE_CODES = new Set([
  1000, 1001, 1002, 1003, 1007, 1008, 1009, 1010, 1011, 1012, 1013, 1014,
]);

const ALLOWED_KEYS = {
  hello: new Set(['t', 'proto', 'build', 'adj', 'animal', 'wear', 'trail', 'n']),
  create: new Set(['t', 'n', 'place', 'adj', 'animal', 'wear', 'trail']),
  join: new Set(['t', 'n', 'code', 'key', 'adj', 'animal', 'wear', 'trail']),
  appearance: new Set(['t', 'n', 'animal']),
  place: new Set(['t', 'n', 'place']),
  leave: new Set(['t', 'n']),
  emote: new Set(['t', 'n', 'id']),
  stomp: new Set(['t', 'n', 'id', 'place', 'pc', 'winner']),
};

const utf8Decoder = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true });

// --- CLI Options ---

function parsePortString(raw) {
  if (typeof raw !== 'string') return NaN;
  const trimmed = raw.trim();
  if (!/^\d+$/.test(trimmed)) return NaN;
  const n = Number(trimmed);
  return Number.isInteger(n) && n >= 0 && n <= 65535 ? n : NaN;
}

const USAGE = 'Usage: node relay.mjs [--port <0-65535>] [--bind <address>]\n' +
  '  [--trusted-proxy-header <name>] [--max-conn-per-address <n>]\n' +
  '  [--max-joins-per-minute <n>] [--max-creates-per-minute <n>]\n';

function fail(text) {
  process.stderr.write(`${text}\n`);
  process.exit(1);
}

function parseArgs(argv) {
  const envPort = parsePortString(process.env.PORT);
  const out = { port: Number.isNaN(envPort) ? DEFAULTS.port : envPort };
  const counts = {
    '--max-conn-per-address': 'maxConnPerAddr',
    '--max-joins-per-minute': 'maxJoinPerMin',
    '--max-creates-per-minute': 'maxCreatePerMin',
  };

  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (arg === '--help' || arg === '-h') {
      process.stdout.write(USAGE);
      process.exit(0);
    }
    const eq = arg.indexOf('=');
    const name = eq === -1 ? arg : arg.slice(0, eq);
    const value = eq === -1 ? argv[++i] : arg.slice(eq + 1);
    if (value === undefined) fail(`Unknown or incomplete argument: ${arg}`);
    if (name === '--port') {
      out.port = parsePortString(value);
      if (Number.isNaN(out.port)) fail('Invalid port: expected integer 0-65535');
    } else if (name === '--bind' || name === '--host') {
      if (!value) fail('Invalid bind address');
      out.bind = value;
    } else if (name === '--trusted-proxy-header') {
      if (!/^[A-Za-z0-9-]+$/.test(value)) fail('Invalid header name');
      out.trustedProxyHeader = value;
    } else if (Object.hasOwn(counts, name)) {
      if (!/^[1-9]\d{0,5}$/.test(value)) fail(`Invalid value for ${name}`);
      out[counts[name]] = Number(value);
    } else {
      fail(`Unknown or incomplete argument: ${arg}`);
    }
  }
  return out;
}

// --- In-Memory State (never persisted, addresses never logged) ---

const rooms = new Map();
const clients = new Set();
const connCountByAddr = new Map();
const joinTimesByAddr = new Map();
const createTimesByAddr = new Map();

// --- Small Helpers ---

// IPv4 as is; IPv6 cut to its /64, the block one household or device gets.
function normalizeAddr(raw) {
  if (!raw || typeof raw !== 'string') return 'unknown';
  const ip = raw.split('%')[0];
  if (!net.isIPv6(ip)) return ip;
  // The URL parser gives the canonical hexadecimal form.
  const [head, tail] = new URL(`http://[${ip}]`).hostname.slice(1, -1).split('::');
  const groups = head ? head.split(':') : [];
  if (tail !== undefined) {
    const last = tail ? tail.split(':') : [];
    while (groups.length + last.length < 8) groups.push('0');
    groups.push(...last);
  }
  if (groups.slice(0, 6).join(':') === '0:0:0:0:0:ffff') {
    const n = (parseInt(groups[6], 16) * 0x10000 + parseInt(groups[7], 16));
    return [24, 16, 8, 0].map((shift) => (n >>> shift) & 0xff).join('.');
  }
  return `${groups.slice(0, 4).join(':')}::/64`;
}

// With a trusted proxy header, the proxy appends the real peer last; anything
// before it was sent by the client and is ignored.
function clientAddress(req, socket) {
  if (cfg.trustedProxyHeader) {
    const value = req.headers[cfg.trustedProxyHeader];
    if (typeof value === 'string') {
      const last = value.split(',').pop().trim();
      if (net.isIP(last)) return normalizeAddr(last);
    }
  }
  return normalizeAddr(socket.remoteAddress);
}

function isIntIn(value, min, max) {
  return Number.isInteger(value) && value >= min && value <= max;
}

function hasOnlyKeys(obj, allowed) {
  for (const k of Object.keys(obj)) {
    if (!allowed.has(k)) return false;
  }
  return true;
}

function isValidCloseCode(code) {
  return VALID_CLOSE_CODES.has(code) || (code >= 3000 && code <= 4999);
}

function isValidWsKey(key) {
  if (typeof key !== 'string' || !RE_WS_KEY.test(key)) return false;
  const decoded = Buffer.from(key, 'base64');
  return decoded.length === 16 && decoded.toString('base64') === key;
}

function generateRoomCode() {
  const limit = 256 - (256 % ROOM_ALPHABET.length); // 243: uniform over 27 chars
  for (let tries = 0; tries < 64; tries++) {
    let code = '';
    while (code.length < ROOM_CODE_LEN) {
      const bytes = crypto.randomBytes(ROOM_CODE_LEN);
      for (let i = 0; i < bytes.length && code.length < ROOM_CODE_LEN; i++) {
        if (bytes[i] < limit) {
          code += ROOM_ALPHABET[bytes[i] % ROOM_ALPHABET.length];
        }
      }
    }
    if (!rooms.has(code)) return code;
  }
  return null;
}

function generateSeatKey() {
  return crypto.randomBytes(8).toString('hex');
}

function keysEqual(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) return false;
  return crypto.timingSafeEqual(Buffer.from(a, 'ascii'), Buffer.from(b, 'ascii'));
}

function parseProfilePatch(msg, base) {
  const out = {
    adj: base ? base.adj : 0,
    animal: base ? base.animal : 0,
    wear: base ? [base.wear[0], base.wear[1], base.wear[2], base.wear[3]] : [0, 0, 0, 0],
    trail: base ? base.trail : 0,
  };
  if (Object.hasOwn(msg, 'adj')) {
    if (!isIntIn(msg.adj, 0, MAX_ADJ)) return null;
    out.adj = msg.adj;
  }
  if (Object.hasOwn(msg, 'animal')) {
    if (!isIntIn(msg.animal, 0, MAX_ANIMAL)) return null;
    out.animal = msg.animal;
  }
  if (Object.hasOwn(msg, 'wear')) {
    if (!Array.isArray(msg.wear) || msg.wear.length !== 4) return null;
    for (let i = 0; i < 4; i++) {
      if (!isIntIn(msg.wear[i], 0, MAX_WEAR_ID)) return null;
      out.wear[i] = msg.wear[i];
    }
  }
  if (Object.hasOwn(msg, 'trail')) {
    if (!isIntIn(msg.trail, 0, MAX_TRAIL_ID)) return null;
    out.trail = msg.trail;
  }
  return out;
}

// --- RFC 6455 Framing ---

function encodeFrame(opcode, payload) {
  const data = payload ? payload : Buffer.alloc(0);
  const len = data.length;
  let header;
  if (len < 126) {
    header = Buffer.allocUnsafe(2);
    header[0] = 0x80 | opcode;
    header[1] = len;
  } else if (len < 65536) {
    header = Buffer.allocUnsafe(4);
    header[0] = 0x80 | opcode;
    header[1] = 126;
    header.writeUInt16BE(len, 2);
  } else {
    header = Buffer.allocUnsafe(10);
    header[0] = 0x80 | opcode;
    header[1] = 127;
    header.writeUInt32BE(Math.floor(len / 0x100000000), 2);
    header.writeUInt32BE(len >>> 0, 6);
  }
  return len === 0 ? header : Buffer.concat([header, data]);
}

function sendFrame(client, opcode, payload) {
  if (client.closed || client.socket.destroyed || !client.socket.writable) return false;
  if (client.socket.writableLength > MAX_OUTBUF_BYTES) {
    destroyClient(client);
    return false;
  }
  client.socket.write(encodeFrame(opcode, payload));
  return true;
}

function sendJson(client, obj) {
  if (client.closed || client.closing) return false;
  return sendFrame(client, 0x01, Buffer.from(JSON.stringify(obj), 'utf8'));
}

// client.req names the request being handled; it is null otherwise.
function sendError(client, code) {
  return sendJson(client, { t: 'error', code, ...client.req });
}

function sendCloseFrame(client, code) {
  if (code === undefined) {
    sendFrame(client, 0x08, Buffer.alloc(0));
    return;
  }
  const payload = Buffer.allocUnsafe(2);
  payload.writeUInt16BE(code, 0);
  sendFrame(client, 0x08, payload);
}

// After this, nothing more is read from the client (see the 'data' handler).
function closeClient(client, code) {
  if (client.closed || client.closing) return;
  client.closing = true;
  client.closeDeadline = Date.now() + cfg.closeGraceMs;
  client.buf = Buffer.alloc(0);
  client.fragChunks = [];
  detachClient(client, false);
  sendCloseFrame(client, code);
  if (!client.socket.destroyed) client.socket.end();
}

function destroyClient(client) {
  if (!client.closed) {
    cleanupClient(client);
  }
  if (!client.socket.destroyed) {
    client.socket.destroy();
  }
}

function cleanupClient(client) {
  if (client.closed) return;
  client.closed = true;
  client.closing = true;
  detachClient(client, false);
  clients.delete(client);
  const count = connCountByAddr.get(client.addr) || 0;
  if (count <= 1) {
    connCountByAddr.delete(client.addr);
  } else {
    connCountByAddr.set(client.addr, count - 1);
  }
}

// --- Room Management ---

function connectedCount(room) {
  let n = 0;
  for (let i = 0; i < ROOM_CAPACITY; i++) {
    if (room.seats[i] && room.seats[i].client) n++;
  }
  return n;
}

function heardRecently(client, now) {
  return now - client.lastSeen < cfg.hostGraceMs;
}

// Someone arriving gives the host time to start sending again.
function allowQuiet(room, now) {
  room.quietUntil = Math.max(room.quietUntil, now + cfg.hostGraceMs);
}

function lowestSlot(room, accept) {
  for (let i = 0; i < ROOM_CAPACITY; i++) {
    const s = room.seats[i];
    if (s && s.client && accept(s.client, i)) return i;
  }
  return null;
}

// The host keeps the role until it leaves, or has been disconnected or silent
// for cfg.hostGraceMs. A returning player never takes the role back.
function updateHost(room, now) {
  const seat = room.host === null ? null : room.seats[room.host];
  if (seat && seat.client) {
    if (now < room.quietUntil || heardRecently(seat.client, now)) return;
    const next = lowestSlot(room, (c, i) => i !== room.host && heardRecently(c, now));
    if (next !== null) room.host = next; // nobody better: keep the silent one
    return;
  }
  if (seat && now - seat.lostAt < cfg.hostGraceMs) return;
  room.host = lowestSlot(room, () => true);
}

function buildPlayersTuple(room) {
  const list = [];
  for (let i = 0; i < ROOM_CAPACITY; i++) {
    const s = room.seats[i];
    if (!s) continue;
    list.push([
      i,
      s.profile.adj,
      s.profile.animal,
      s.profile.wear[0],
      s.profile.wear[1],
      s.profile.wear[2],
      s.profile.wear[3],
      s.profile.trail,
      s.client ? 1 : 0,
    ]);
  }
  return list;
}

function buildRoomPayload(room, you, key) {
  const msg = {
    t: 'room',
    code: room.code,
    place: room.place,
    host: room.host,
    pc: room.pc,
    p: buildPlayersTuple(room),
  };
  if (you !== undefined && key !== undefined) {
    msg.you = you;
    msg.key = key;
  }
  return msg;
}

// Slow receivers are dropped after the loop, so that the roster change they
// cause is never sent ahead of the message being broadcast.
function broadcastFrame(room, frame, excludeClient) {
  const slow = [];
  for (let i = 0; i < ROOM_CAPACITY; i++) {
    const s = room.seats[i];
    if (!s || !s.client || s.client === excludeClient) continue;
    const target = s.client;
    if (target.closed || target.closing || target.socket.destroyed || !target.socket.writable) continue;
    if (target.socket.writableLength > MAX_OUTBUF_BYTES) {
      slow.push(target);
      continue;
    }
    target.socket.write(frame);
  }
  for (const target of slow) destroyClient(target);
}

function broadcastJson(room, obj, excludeClient) {
  broadcastFrame(room, encodeFrame(0x01, Buffer.from(JSON.stringify(obj), 'utf8')), excludeClient);
}

function broadcastBinary(room, buf, excludeClient) {
  broadcastFrame(room, encodeFrame(0x02, buf), excludeClient);
}

function syncRoomAfterMembershipChange(room, prevHost, excludeClient) {
  updateHost(room, Date.now());
  const nextHost = room.host;
  if (connectedCount(room) === 0) {
    if (room.emptySince === null) room.emptySince = Date.now();
  } else {
    room.emptySince = null;
  }
  broadcastJson(room, buildRoomPayload(room), excludeClient);
  if (nextHost !== prevHost) {
    broadcastJson(room, { t: 'host', host: nextHost }, null);
  }
}

function detachClient(client, explicitLeave) {
  if (client.roomCode === null) return;
  const room = rooms.get(client.roomCode);
  const slot = client.slot;
  client.roomCode = null;
  client.slot = -1;
  if (!room || slot < 0 || slot >= ROOM_CAPACITY) return;
  const seat = room.seats[slot];
  if (!seat || seat.client !== client) return;

  const prevHost = room.host;
  if (explicitLeave) {
    room.seats[slot] = null;
  } else {
    seat.client = null;
    seat.lostAt = Date.now();
    seat.heldUntil = seat.lostAt + cfg.seatHoldMs;
  }
  syncRoomAfterMembershipChange(room, prevHost, null);
}

function expireRoom(room) {
  rooms.delete(room.code);
  for (let i = 0; i < ROOM_CAPACITY; i++) {
    const seat = room.seats[i];
    if (!seat || !seat.client) continue;
    const target = seat.client;
    seat.client = null;
    target.roomCode = null;
    target.slot = -1;
    sendError(target, 'room_expired');
  }
}

// --- Rate Limits ---

// Token bucket: cfg.msgPerSec sustained, up to cfg.msgBurst at once.
function checkMsgRate(client, now) {
  const elapsed = Math.max(0, now - client.tokenAt);
  client.tokens = Math.min(cfg.msgBurst, client.tokens + (elapsed * cfg.msgPerSec) / 1000);
  client.tokenAt = now;
  if (client.tokens < 1) {
    closeClient(client, 1008);
    return false;
  }
  client.tokens -= 1;
  return true;
}

function pruneTimes(times, now) {
  while (times.length > 0 && now - times[0] >= cfg.rateWindowMs) {
    times.shift();
  }
}

// Sliding window per address; false when the address has used up its tries.
function takeTry(map, addr, limit, now) {
  let times = map.get(addr);
  if (!times) {
    times = [];
    map.set(addr, times);
  }
  pruneTimes(times, now);
  if (times.length >= limit) return false;
  times.push(now);
  return true;
}

// The slot that a join with this code and key would take back, or -1.
function reclaimableSlot(client, room, key, now) {
  if (!room || now >= room.expiresAt) return -1;
  if (client.proto !== room.proto || client.build !== room.build) return -1;
  if (typeof key !== 'string' || !RE_KEY.test(key)) return -1;
  for (let i = 0; i < ROOM_CAPACITY; i++) {
    const s = room.seats[i];
    if (s && keysEqual(s.key, key)) return s.client !== null || now < s.heldUntil ? i : -1;
  }
  return -1;
}

// --- Message Handlers ---

function handleHello(client, msg) {
  if (!hasOnlyKeys(msg, ALLOWED_KEYS.hello)) return sendError(client, 'bad_message');
  if (!Number.isInteger(msg.proto) || msg.proto < 1 || msg.proto > 0x7fffffff) {
    return sendError(client, 'bad_message');
  }
  if (typeof msg.build !== 'string' || !RE_BUILD.test(msg.build)) {
    return sendError(client, 'bad_message');
  }
  const profile = parseProfilePatch(msg, client.profile);
  if (!profile) return sendError(client, 'bad_message');

  client.hello = true;
  client.proto = msg.proto;
  client.build = msg.build;
  client.profile = profile;

  sendJson(client, { t: 'hello', ok: true, proto: client.proto, build: client.build });
}

function handleCreate(client, msg) {
  if (!client.hello) return sendError(client, 'no_hello');
  if (client.roomCode !== null) return sendError(client, 'already_in_room');
  if (!hasOnlyKeys(msg, ALLOWED_KEYS.create)) return sendError(client, 'bad_message');
  if (typeof msg.place !== 'string' || !RE_PLACE.test(msg.place)) {
    return sendError(client, 'bad_message');
  }
  const profile = parseProfilePatch(msg, client.profile);
  if (!profile) return sendError(client, 'bad_message');
  if (rooms.size >= cfg.maxRooms) return sendError(client, 'server_full');
  if (!takeTry(createTimesByAddr, client.addr, cfg.maxCreatePerMin, Date.now())) {
    return sendError(client, 'create_rate_limit');
  }

  const code = generateRoomCode();
  if (!code) return sendError(client, 'server_full');

  const now = Date.now();
  const key = generateSeatKey();
  const room = {
    code,
    place: msg.place,
    proto: client.proto,
    build: client.build,
    host: 0,
    pc: 0,
    defeated: new Set(),
    quietUntil: 0, // until then a connected host is not judged by its silence
    createdAt: now,
    expiresAt: now + cfg.roomMaxLifeMs,
    emptySince: null,
    seats: [
      { client, key, heldUntil: 0, lostAt: 0, profile },
      null,
      null,
      null,
    ],
  };
  rooms.set(code, room);
  client.roomCode = code;
  client.slot = 0;
  client.profile = profile;

  sendJson(client, buildRoomPayload(room, 0, key));
}

function handleJoin(client, msg) {
  if (!client.hello) return sendError(client, 'no_hello');
  if (client.roomCode !== null) return sendError(client, 'already_in_room');
  if (!hasOnlyKeys(msg, ALLOWED_KEYS.join)) return sendError(client, 'bad_message');

  const now = Date.now();
  const wanted = typeof msg.code === 'string' ? rooms.get(msg.code.toUpperCase()) : undefined;
  // Taking one's own seat back is free; every other join is a counted try.
  if (reclaimableSlot(client, wanted, msg.key, now) === -1 &&
      !takeTry(joinTimesByAddr, client.addr, cfg.maxJoinPerMin, now)) {
    return sendError(client, 'join_rate_limit');
  }

  if (typeof msg.code !== 'string') return sendError(client, 'bad_code');
  const code = msg.code.toUpperCase();
  if (!RE_CODE.test(code)) return sendError(client, 'bad_code');

  const hasKey = Object.hasOwn(msg, 'key') && msg.key !== undefined;
  if (hasKey && (typeof msg.key !== 'string' || !RE_KEY.test(msg.key))) {
    return sendError(client, 'bad_key');
  }

  const profilePatch = parseProfilePatch(msg, null);
  if (!profilePatch) return sendError(client, 'bad_message');

  const room = rooms.get(code);
  if (!room || now >= room.expiresAt) {
    if (room) expireRoom(room);
    return sendError(client, 'room_not_found');
  }
  if (client.proto !== room.proto || client.build !== room.build) {
    return sendError(client, 'version_mismatch');
  }

  const prevHost = room.host;

  if (hasKey) {
    let matchedSlot = -1;
    for (let i = 0; i < ROOM_CAPACITY; i++) {
      const s = room.seats[i];
      if (s && keysEqual(s.key, msg.key)) {
        matchedSlot = i;
        break;
      }
    }
    if (matchedSlot === -1) return sendError(client, 'bad_key');
    const seat = room.seats[matchedSlot];
    if (seat.client === null && now >= seat.heldUntil) {
      room.seats[matchedSlot] = null;
      syncRoomAfterMembershipChange(room, prevHost, null);
      return sendError(client, 'bad_key');
    }

    const updatedProfile = parseProfilePatch(msg, seat.profile);
    if (!updatedProfile) return sendError(client, 'bad_message');
    // The key proves ownership: a connection still in the seat is usually a
    // dead one that has not timed out yet, so the new one replaces it.
    const old = seat.client;
    if (old !== null) {
      old.roomCode = null;
      old.slot = -1;
      seat.client = null;
      closeClient(old, CLOSE_SEAT_TAKEN);
    }
    seat.profile = updatedProfile;
    seat.client = client;
    seat.heldUntil = 0;
    allowQuiet(room, now);
    client.roomCode = code;
    client.slot = matchedSlot;
    client.profile = updatedProfile;

    updateHost(room, now);
    room.emptySince = null;
    sendJson(client, buildRoomPayload(room, matchedSlot, seat.key));
    broadcastJson(room, buildRoomPayload(room), client);
    if (room.host !== prevHost) {
      broadcastJson(room, { t: 'host', host: room.host }, null);
    }
    return;
  }

  let freeSlot = -1;
  for (let i = 0; i < ROOM_CAPACITY; i++) {
    if (room.seats[i] === null) {
      freeSlot = i;
      break;
    }
  }
  if (freeSlot === -1) return sendError(client, 'room_full');

  const profile = parseProfilePatch(msg, client.profile);
  if (!profile) return sendError(client, 'bad_message');
  const key = generateSeatKey();
  allowQuiet(room, now);
  room.seats[freeSlot] = { client, key, heldUntil: 0, lostAt: 0, profile };
  client.roomCode = code;
  client.slot = freeSlot;
  client.profile = profile;

  updateHost(room, now);
  room.emptySince = null;
  sendJson(client, buildRoomPayload(room, freeSlot, key));
  broadcastJson(room, buildRoomPayload(room), client);
  if (room.host !== prevHost) {
    broadcastJson(room, { t: 'host', host: room.host }, null);
  }
}

function handlePlace(client, msg) {
  if (client.roomCode === null) return sendError(client, 'not_in_room');
  if (!hasOnlyKeys(msg, ALLOWED_KEYS.place)) return sendError(client, 'bad_message');
  const room = rooms.get(client.roomCode);
  if (!room) return sendError(client, 'not_in_room');
  if (room.host !== client.slot) return sendError(client, 'not_host');
  if (typeof msg.place !== 'string' || !RE_PLACE.test(msg.place)) {
    return sendError(client, 'bad_message');
  }
  room.place = msg.place;
  room.pc = (room.pc + 1) & 0xff;
  room.defeated.clear();
  room.quietUntil = Date.now() + cfg.hostLoadMs;
  broadcastJson(room, { t: 'place', place: room.place, pc: room.pc, from: client.slot }, null);
}

function handleLeave(client, msg) {
  if (client.roomCode === null) return sendError(client, 'not_in_room');
  if (!hasOnlyKeys(msg, ALLOWED_KEYS.leave)) return sendError(client, 'bad_message');
  detachClient(client, true);
  sendJson(client, { t: 'leave', ok: true });
}

function handleAppearance(client, msg) {
  const room = rooms.get(client.roomCode);
  const seat = room?.seats[client.slot];
  if (!seat || seat.client !== client) return sendError(client, 'not_in_room');
  if (!hasOnlyKeys(msg, ALLOWED_KEYS.appearance) || !isIntIn(msg.animal, 0, MAX_ANIMAL)) {
    return sendError(client, 'bad_message');
  }
  if (seat.profile.animal === msg.animal) return;
  seat.profile.animal = msg.animal;
  client.profile.animal = msg.animal;
  broadcastJson(room, buildRoomPayload(room), null);
}

function handleEmote(client, msg) {
  if (client.roomCode === null) return sendError(client, 'not_in_room');
  if (!hasOnlyKeys(msg, ALLOWED_KEYS.emote)) return sendError(client, 'bad_message');
  if (!isIntIn(msg.id, 0, MAX_EMOTE_ID)) return sendError(client, 'bad_message');
  const room = rooms.get(client.roomCode);
  if (!room) return sendError(client, 'not_in_room');
  broadcastJson(room, { t: 'emote', s: client.slot, id: msg.id }, client);
}

function handleStomp(client, msg) {
  if (client.roomCode === null) return sendError(client, 'not_in_room');
  if (!hasOnlyKeys(msg, ALLOWED_KEYS.stomp)) return sendError(client, 'bad_message');
  if (!isIntIn(msg.id, 0, MAX_STOMP_ID)) return sendError(client, 'bad_message');
  const room = rooms.get(client.roomCode);
  if (!room) return sendError(client, 'not_in_room');
  if (!isIntIn(msg.pc, 0, 255) || typeof msg.place !== 'string' || !RE_PLACE.test(msg.place)) {
    return sendError(client, 'bad_message');
  }
  if (msg.place !== room.place || msg.pc !== room.pc || room.defeated.has(msg.id)) return;
  const event = { t: 'stomp', s: client.slot, id: msg.id, place: room.place, pc: room.pc };
  if (client.slot !== room.host) {
    if (Object.hasOwn(msg, 'winner')) return sendError(client, 'not_host');
    const host = room.seats[room.host]?.client;
    if (host) sendJson(host, event);
    return;
  }
  if (!isIntIn(msg.winner, 0, 3) || !room.seats[msg.winner]?.client) {
    return sendError(client, 'bad_message');
  }
  room.defeated.add(msg.id);
  broadcastJson(room, { ...event, winner: msg.winner }, client);
}

function handleTextMessage(client, payload) {
  let text;
  try {
    text = utf8Decoder.decode(payload);
  } catch {
    closeClient(client, 1007);
    return;
  }
  let msg;
  client.req = { re: 'unknown' };
  try {
    msg = JSON.parse(text);
  } catch {
    sendError(client, 'bad_message');
    return;
  }
  if (msg === null || typeof msg !== 'object' || Array.isArray(msg)) {
    sendError(client, 'bad_message');
    return;
  }
  if (typeof msg.t !== 'string') {
    sendError(client, 'bad_message');
    return;
  }
  // Only known kinds are named back; client text is never echoed.
  if (Object.hasOwn(ALLOWED_KEYS, msg.t)) client.req.re = msg.t;
  if (Object.hasOwn(msg, 'n')) {
    if (!isIntIn(msg.n, 0, MAX_REQUEST_NUMBER)) {
      sendError(client, 'bad_message');
      return;
    }
    client.req.n = msg.n;
  }
  switch (msg.t) {
    case 'hello': handleHello(client, msg); break;
    case 'create': handleCreate(client, msg); break;
    case 'join': handleJoin(client, msg); break;
    case 'appearance': handleAppearance(client, msg); break;
    case 'place': handlePlace(client, msg); break;
    case 'leave': handleLeave(client, msg); break;
    case 'emote': handleEmote(client, msg); break;
    case 'stomp': handleStomp(client, msg); break;
    default: sendError(client, 'bad_type'); break;
  }
}

function handleBinaryMessage(client, payload) {
  const tag = payload.length > 0 ? payload[0] : 0;
  client.req = { re: tag === BIN_TAG_PLAYER ? 'state' : tag === BIN_TAG_BEETLES ? 'beetles' : 'unknown' };
  if (client.roomCode === null) {
    sendError(client, 'not_in_room');
    return;
  }
  const room = rooms.get(client.roomCode);
  if (!room) {
    sendError(client, 'not_in_room');
    return;
  }
  if (tag === BIN_TAG_PLAYER) {
    if (payload.length !== BIN_PLAYER_LEN) {
      sendError(client, 'bad_message');
      return;
    }
    if (payload[2] !== room.pc) return; // sent before the last place change
    const out = Buffer.from(payload);
    out[1] = client.slot;
    broadcastBinary(room, out, client);
  } else if (tag === BIN_TAG_BEETLES) {
    const bodyLen = payload.length - BIN_BEETLE_HEAD_LEN;
    if (bodyLen <= 0 || bodyLen % BIN_BEETLE_ITEM_LEN !== 0) {
      sendError(client, 'bad_message');
      return;
    }
    if (payload[1] !== room.pc || room.host !== client.slot) return;
    broadcastBinary(room, payload, client);
  } else {
    sendError(client, 'bad_message');
  }
}

function handleMessage(client, opcode, payload) {
  if (opcode === 0x1) handleTextMessage(client, payload);
  else handleBinaryMessage(client, payload);
  client.req = null;
}

function handleCloseFrame(client, payload) {
  if (payload.length === 1) {
    closeClient(client, 1002);
    return;
  }
  let replyCode;
  if (payload.length >= 2) {
    const code = payload.readUInt16BE(0);
    if (!isValidCloseCode(code)) {
      closeClient(client, 1002);
      return;
    }
    try {
      utf8Decoder.decode(payload.subarray(2));
    } catch {
      closeClient(client, 1007);
      return;
    }
    replyCode = code;
  }
  closeClient(client, replyCode);
}

// --- Frame Parser ---

function processBuffer(client) {
  while (!client.closed && !client.closing && client.buf.length >= 2) {
    const buf = client.buf;
    const b0 = buf[0];
    const b1 = buf[1];
    const fin = (b0 & 0x80) !== 0;
    const rsv = b0 & 0x70;
    const opcode = b0 & 0x0f;
    const masked = (b1 & 0x80) !== 0;
    const len7 = b1 & 0x7f;

    if (rsv !== 0) {
      closeClient(client, 1002);
      return;
    }
    if (!masked) {
      closeClient(client, 1002);
      return;
    }
    const isControl = (opcode & 0x08) !== 0;
    if (opcode !== 0x0 && opcode !== 0x1 && opcode !== 0x2 &&
        opcode !== 0x8 && opcode !== 0x9 && opcode !== 0xa) {
      closeClient(client, 1002);
      return;
    }
    if (isControl && (!fin || len7 > 125)) {
      closeClient(client, 1002);
      return;
    }

    let offset = 2;
    let payloadLen = len7;
    if (len7 === 126) {
      if (buf.length < 4) return;
      payloadLen = buf.readUInt16BE(2);
      if (payloadLen < 126) {
        closeClient(client, 1002);
        return;
      }
      offset = 4;
    } else if (len7 === 127) {
      if (buf.length < 10) return;
      const hi = buf.readUInt32BE(2);
      const lo = buf.readUInt32BE(6);
      if ((hi & 0x80000000) !== 0) {
        closeClient(client, 1002);
        return;
      }
      if (hi === 0 && lo < 65536) {
        closeClient(client, 1002);
        return;
      }
      closeClient(client, 1009);
      return;
    }

    if (!isControl) {
      if (opcode === 0x0) {
        if (client.fragOpcode === null) {
          closeClient(client, 1002);
          return;
        }
      } else if (client.fragOpcode !== null) {
        closeClient(client, 1002);
        return;
      }
      const projected = (opcode === 0x0 ? client.fragLen : 0) + payloadLen;
      if (projected > MAX_MSG_BYTES) {
        closeClient(client, 1009);
        return;
      }
    }

    const totalLen = offset + 4 + payloadLen;
    if (buf.length < totalLen) return;

    const mask = buf.subarray(offset, offset + 4);
    const dataStart = offset + 4;
    const payload = Buffer.allocUnsafe(payloadLen);
    for (let i = 0; i < payloadLen; i++) {
      payload[i] = buf[dataStart + i] ^ mask[i & 3];
    }

    client.buf = totalLen === buf.length ? Buffer.alloc(0) : Buffer.from(buf.subarray(totalLen));
    client.lastSeen = Date.now();
    client.pingSent = false;

    if (isControl) {
      if (opcode === 0x8) {
        handleCloseFrame(client, payload);
        return;
      }
      if (!checkMsgRate(client, client.lastSeen)) return;
      if (opcode === 0x9) {
        sendFrame(client, 0xa, payload);
      }
      continue;
    }

    if (opcode === 0x1 || opcode === 0x2) {
      if (fin) {
        if (!checkMsgRate(client, client.lastSeen)) return;
        handleMessage(client, opcode, payload);
      } else {
        client.fragOpcode = opcode;
        client.fragChunks = [payload];
        client.fragLen = payloadLen;
      }
    } else {
      client.fragChunks.push(payload);
      client.fragLen += payloadLen;
      if (client.fragChunks.length > MAX_FRAGMENTS) {
        closeClient(client, 1008);
        return;
      }
      if (fin) {
        const msgOpcode = client.fragOpcode;
        const full = Buffer.concat(client.fragChunks, client.fragLen);
        client.fragOpcode = null;
        client.fragChunks = [];
        client.fragLen = 0;
        if (!checkMsgRate(client, client.lastSeen)) return;
        handleMessage(client, msgOpcode, full);
      }
    }
  }
}

// --- Periodic Sweep ---

function sweep() {
  const now = Date.now();

  for (const room of rooms.values()) {
    if (now >= room.expiresAt) {
      expireRoom(room);
      continue;
    }
    if (room.emptySince !== null && now >= room.emptySince + cfg.roomEmptyTtlMs) {
      expireRoom(room);
      continue;
    }
    let expiredSeat = false;
    for (let i = 0; i < ROOM_CAPACITY; i++) {
      const seat = room.seats[i];
      if (seat && seat.client === null && now >= seat.heldUntil) {
        room.seats[i] = null;
        expiredSeat = true;
      }
    }
    const prevHost = room.host;
    updateHost(room, now);
    if (expiredSeat || room.host !== prevHost) {
      syncRoomAfterMembershipChange(room, prevHost, null);
    }
  }

  for (const client of clients) {
    if (client.closed) continue;
    if (client.closing) {
      if (now >= client.closeDeadline) destroyClient(client);
      continue;
    }
    if (!client.hello && now - client.connectedAt >= cfg.helloTimeoutMs) {
      closeClient(client, 1008);
      continue;
    }
    if (now - client.lastSeen >= cfg.idleTimeoutMs) {
      destroyClient(client);
      continue;
    }
    if (!client.pingSent && now - client.lastSeen >= cfg.pingIntervalMs) {
      sendFrame(client, 0x9, Buffer.alloc(0));
      client.pingSent = true;
    }
  }

  for (const map of [joinTimesByAddr, createTimesByAddr]) {
    for (const [addr, times] of map) {
      pruneTimes(times, now);
      if (times.length === 0) map.delete(addr);
    }
  }
}

// --- HTTP Server & Upgrade ---

function rejectUpgrade(socket, status, reason, extraHeaders) {
  if (socket.destroyed || !socket.writable) return;
  let res = `HTTP/1.1 ${status} ${reason}\r\nConnection: close\r\nContent-Length: 0\r\n`;
  if (extraHeaders) res += extraHeaders;
  res += '\r\n';
  // The upgraded socket allows half-open: destroy it, or it lingers until the peer closes.
  socket.end(res, () => socket.destroy());
}

function createServer() {
  const limits = { headersTimeout: 10000, requestTimeout: 15000, connectionsCheckingInterval: 5000 };
  const server = http.createServer(limits, (req, res) => {
    if (req.method === 'GET' && req.url === '/health') {
      res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8', 'Content-Length': 2 });
      res.end('ok');
      return;
    }
    if (req.method !== 'GET') {
      res.writeHead(405, { 'Content-Length': 0 });
      res.end();
      return;
    }
    res.writeHead(404, { 'Content-Length': 0 });
    res.end();
  });

  server.on('clientError', (_err, socket) => {
    if (!socket.destroyed && socket.writable) {
      socket.end('HTTP/1.1 400 Bad Request\r\nConnection: close\r\nContent-Length: 0\r\n\r\n');
    } else if (!socket.destroyed) {
      socket.destroy();
    }
  });

  server.on('upgrade', (req, socket, head) => {
    let client = null;
    socket.on('error', () => {
      if (client) cleanupClient(client);
    });
    if (req.method !== 'GET') {
      rejectUpgrade(socket, 405, 'Method Not Allowed');
      return;
    }
    if (req.httpVersionMajor < 1 || (req.httpVersionMajor === 1 && req.httpVersionMinor < 1)) {
      rejectUpgrade(socket, 400, 'Bad Request');
      return;
    }
    try {
      new URL(req.url || '/', 'http://localhost');
    } catch {
      rejectUpgrade(socket, 400, 'Bad Request');
      return;
    }

    const upgradeHdr = req.headers.upgrade;
    const connHdr = req.headers.connection;
    const versionHdr = req.headers['sec-websocket-version'];
    const keyHdr = req.headers['sec-websocket-key'];

    if (typeof upgradeHdr !== 'string' || upgradeHdr.toLowerCase() !== 'websocket') {
      rejectUpgrade(socket, 426, 'Upgrade Required', 'Sec-WebSocket-Version: 13\r\n');
      return;
    }
    const connTokens = typeof connHdr === 'string'
      ? connHdr.toLowerCase().split(',').map((t) => t.trim())
      : [];
    if (!connTokens.includes('upgrade')) {
      rejectUpgrade(socket, 400, 'Bad Request');
      return;
    }
    if (typeof versionHdr !== 'string' || versionHdr.trim() !== '13') {
      rejectUpgrade(socket, 426, 'Upgrade Required', 'Sec-WebSocket-Version: 13\r\n');
      return;
    }
    if (!isValidWsKey(keyHdr)) {
      rejectUpgrade(socket, 400, 'Bad Request');
      return;
    }

    if (socket.destroyed) return;
    const addr = clientAddress(req, socket);
    const currentConns = connCountByAddr.get(addr) || 0;
    if (currentConns >= cfg.maxConnPerAddr) {
      rejectUpgrade(socket, 429, 'Too Many Requests');
      return;
    }
    connCountByAddr.set(addr, currentConns + 1);

    const accept = crypto.createHash('sha1').update(keyHdr + WS_GUID, 'ascii').digest('base64');
    socket.setNoDelay(true);
    socket.write(
      'HTTP/1.1 101 Switching Protocols\r\n' +
      'Upgrade: websocket\r\n' +
      'Connection: Upgrade\r\n' +
      `Sec-WebSocket-Accept: ${accept}\r\n` +
      '\r\n',
    );

    const now = Date.now();
    client = {
      socket,
      addr,
      connectedAt: now,
      lastSeen: now,
      pingSent: false,
      hello: false,
      proto: 0,
      build: '',
      profile: { adj: 0, animal: 0, wear: [0, 0, 0, 0], trail: 0 },
      roomCode: null,
      slot: -1,
      req: null,
      buf: Buffer.alloc(0),
      fragOpcode: null,
      fragChunks: [],
      fragLen: 0,
      tokens: cfg.msgBurst,
      tokenAt: now,
      closing: false,
      closed: false,
      closeDeadline: 0,
    };
    clients.add(client);

    socket.on('data', (chunk) => {
      if (client.closed || client.closing) return;
      client.buf = client.buf.length === 0 ? Buffer.from(chunk) : Buffer.concat([client.buf, chunk]);
      processBuffer(client);
    });
    // 'end' alone leaves a half-open socket behind; destroy it as well.
    socket.on('end', () => destroyClient(client));
    socket.on('close', () => cleanupClient(client));

    if (head && head.length > 0) {
      client.buf = Buffer.from(head);
      processBuffer(client);
    }
  });

  server.maxConnections = MAX_TCP_CONNECTIONS;
  return server;
}

// --- Start & Stop ---

let running = false;

// Starts the relay; resolves with { port, close() }. Options override DEFAULTS.
export function startRelay(options = {}) {
  if (running) return Promise.reject(new Error('relay already running'));
  running = true;
  cfg = { ...DEFAULTS, ...options };
  cfg.trustedProxyHeader = cfg.trustedProxyHeader.toLowerCase();

  const sockets = new Set();
  const server = createServer();
  server.on('connection', (socket) => {
    sockets.add(socket);
    socket.on('close', () => sockets.delete(socket));
  });
  let sweepTimer = null;
  let closing = null;

  function close() {
    if (closing) return closing;
    clearInterval(sweepTimer);
    rooms.clear();
    for (const client of clients) closeClient(client, 1001);
    closing = new Promise((resolve) => {
      const force = setTimeout(() => {
        for (const socket of sockets) socket.destroy();
      }, cfg.closeGraceMs);
      server.close(() => {
        clearTimeout(force);
        clients.clear();
        connCountByAddr.clear();
        joinTimesByAddr.clear();
        createTimesByAddr.clear();
        running = false;
        resolve();
      });
    });
    return closing;
  }

  return new Promise((resolve, reject) => {
    const onListenError = (err) => {
      running = false;
      reject(err);
    };
    server.once('error', onListenError);
    server.listen(cfg.port, cfg.bind, () => {
      server.off('error', onListenError);
      // A failed accept (for example out of descriptors) must not stop the relay.
      server.on('error', (err) => process.stderr.write(`relay error: ${err.code || 'unknown'}\n`));
      sweepTimer = setInterval(sweep, cfg.sweepIntervalMs);
      resolve({ port: server.address().port, close });
    });
  });
}

// --- Entrypoint ---

function isMain() {
  try {
    return fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(import.meta.url));
  } catch {
    return false;
  }
}

if (isMain()) {
  let relay;
  try {
    relay = await startRelay(parseArgs(process.argv.slice(2)));
  } catch (err) {
    fail(`relay error: ${err && err.code ? err.code : 'unknown'}`);
  }
  const shutdown = () => relay.close().then(() => process.exit(0));
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
  process.stdout.write(`relay ready (port ${relay.port})\n`);
}
