// Turns a Sculta export into a small game model with baked shading.
//
//   node art/bake_characters.mjs in.glb out.glb [--one NAME] [--far N]
//
// Objects called <Part> or <Part>_<detail> become one mesh per part. Triangles hidden inside other
// objects of the same part are dropped. The vertex colours (screen colours, not linear) hold the
// material colour, soft contact shadows and a light gradient. With --one everything becomes a
// single mesh NAME plus a mesh Far made of a few soft blobs (at most N, else 12), for friends that
// stand still.
import { readFileSync, writeFileSync } from "node:fs";

const RAYS = 48;
const REACH = 0.34;
const SKIP = 0.035; // nearer hits are colour patches lying on the same surface
const SHADE = [0.68, 0.59, 0.74]; // colour a fully covered corner is multiplied with
const PATCH = /_(belly|stripe|side|blush|in|mask|spot|patch)/; // colour patches: their side walls go too
const FLAT = new Set(["white", "ink", "iris", "light"]); // eyes keep their exact colours

const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const unit = (a) => { const l = Math.hypot(...a) || 1; return a.map((x) => x / l); };
const clamp = (x) => Math.min(1, Math.max(0, x));

// Matrices are three rows of four.
const apply = (m, p, w) => m.map((r) => r[0] * p[0] + r[1] * p[1] + r[2] * p[2] + r[3] * w);
const times = (a, b) => a.map((r) => [0, 1, 2, 3].map((k) => r[0] * b[0][k] + r[1] * b[1][k] + r[2] * b[2][k] + (k === 3 ? r[3] : 0)));
function turnNormal(m, n) { // by the cofactors, right for any scale
  const [x, y, z] = [0, 1, 2].map((k) => m.map((r) => r[k]));
  const c = [cross(y, z), cross(z, x), cross(x, y)];
  const s = Math.sign(x[0] * c[0][0] + x[1] * c[0][1] + x[2] * c[0][2]) || 1;
  return [0, 1, 2].map((k) => s * (c[0][k] * n[0] + c[1][k] * n[1] + c[2][k] * n[2]));
}
function nodeMatrix(node) {
  if (node.matrix) return [0, 1, 2].map((r) => [0, 1, 2, 3].map((c) => node.matrix[c * 4 + r]));
  const [x, y, z, w] = node.rotation || [0, 0, 0, 1], s = node.scale || [1, 1, 1], t = node.translation || [0, 0, 0];
  return [
    [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
    [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
    [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
  ].map((r, i) => [...r.map((v, k) => v * s[k]), t[i]]);
}

function readGlb(path) {
  const data = readFileSync(path);
  const size = data.readUInt32LE(12);
  const doc = JSON.parse(data.subarray(20, 20 + size));
  const bin = data.subarray(28 + size);
  const reader = { 5121: ["readUInt8", 1], 5123: ["readUInt16LE", 2], 5125: ["readUInt32LE", 4], 5126: ["readFloatLE", 4] };
  const accessor = (index) => {
    const a = doc.accessors[index], view = doc.bufferViews[a.bufferView];
    const n = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 }[a.type], [read, bytes] = reader[a.componentType];
    const start = (view.byteOffset || 0) + (a.byteOffset || 0), step = view.byteStride || n * bytes;
    return Array.from({ length: a.count }, (_, i) => Array.from({ length: n }, (_, k) => bin[read](start + i * step + k * bytes)));
  };
  const things = [];
  const walk = (index, above) => {
    const node = doc.nodes[index];
    const here = times(above, nodeMatrix(node));
    if (node.mesh !== undefined) {
      const thing = { name: node.name, pos: [], nor: [], col: [], flat: [], tri: [] };
      for (const prim of doc.meshes[node.mesh].primitives) {
        const mat = doc.materials?.[prim.material] || {};
        const color = (mat.pbrMetallicRoughness?.baseColorFactor || [1, 1, 1]).slice(0, 3)
          .map((c) => (c <= 0.0031308 ? c * 12.92 : 1.055 * c ** (1 / 2.4) - 0.055));
        const base = thing.pos.length;
        for (const p of accessor(prim.attributes.POSITION)) {
          thing.pos.push(apply(here, p, 1));
          thing.col.push(color);
          thing.flat.push(FLAT.has(mat.name));
        }
        for (const n of accessor(prim.attributes.NORMAL)) thing.nor.push(unit(turnNormal(here, n)));
        const order = accessor(prim.indices).map((x) => x[0] + base);
        for (let i = 0; i < order.length; i += 3) thing.tri.push([order[i], order[i + 1], order[i + 2]]);
      }
      things.push(thing);
    }
    for (const child of node.children || []) walk(child, here);
  };
  for (const root of doc.scenes[doc.scene || 0].nodes) walk(root, [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0]]);
  return things;
}

// Triangles as corner, edge, edge in one flat array, for fast ray tests.
function solid(things) {
  const out = [];
  for (const t of things) for (const [a, b, c] of t.tri) out.push(...t.pos[a], ...sub(t.pos[b], t.pos[a]), ...sub(t.pos[c], t.pos[a]));
  return new Float64Array(out);
}

// Calls found(distance, frontSide) for every triangle the ray meets.
function trace(tris, o, d, found) {
  const [ox, oy, oz] = o, [dx, dy, dz] = d;
  for (let i = 0; i < tris.length; i += 9) {
    const e1x = tris[i + 3], e1y = tris[i + 4], e1z = tris[i + 5], e2x = tris[i + 6], e2y = tris[i + 7], e2z = tris[i + 8];
    const px = dy * e2z - dz * e2y, py = dz * e2x - dx * e2z, pz = dx * e2y - dy * e2x;
    const det = e1x * px + e1y * py + e1z * pz;
    if (Math.abs(det) < 1e-13) continue;
    const tx = ox - tris[i], ty = oy - tris[i + 1], tz = oz - tris[i + 2];
    const u = (tx * px + ty * py + tz * pz) / det;
    if (u < 0 || u > 1) continue;
    const qx = ty * e1z - tz * e1y, qy = tz * e1x - tx * e1z, qz = tx * e1y - ty * e1x;
    const v = (dx * qx + dy * qy + dz * qz) / det;
    if (v < 0 || u + v > 1) continue;
    const dist = (e2x * qx + e2y * qy + e2z * qz) / det;
    if (dist > 1e-6) found(dist, det > 0);
  }
}

function bounds(points) {
  const low = [Infinity, Infinity, Infinity], high = [-Infinity, -Infinity, -Infinity];
  for (const p of points) for (let k = 0; k < 3; k++) { low[k] = Math.min(low[k], p[k]); high[k] = Math.max(high[k], p[k]); }
  return { low, high, size: sub(high, low), mid: low.map((x, k) => (x + high[k]) / 2) };
}

function inside(point, thing) {
  if (point.some((x, k) => x < thing.box.low[k] || x > thing.box.high[k])) return false;
  let count = 0;
  trace(thing.solid, point, [0.5321, 0.7713, 0.3491], () => count++);
  return count % 2 === 1;
}

// The normal of a shape at the place nearest to a point: patches are lit like the shape they lie on.
function normalOn(point, thing) {
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  let best = Infinity, normal = [0, 1, 0];
  for (const tri of thing.tri) {
    const [a, b, c] = tri.map((v) => thing.pos[v]);
    const ab = sub(b, a), ac = sub(c, a), ap = sub(point, a);
    const d1 = dot(ab, ab), d2 = dot(ab, ac), d3 = dot(ac, ac), d4 = dot(ap, ab), d5 = dot(ap, ac);
    const det = d1 * d3 - d2 * d2 || 1e-12;
    let w = [0, clamp((d3 * d4 - d2 * d5) / det), clamp((d1 * d5 - d2 * d4) / det)];
    if (w[1] + w[2] > 1) { const s = w[1] + w[2]; w[1] /= s; w[2] /= s; }
    w[0] = 1 - w[1] - w[2];
    const near = [0, 1, 2].map((k) => a[k] * w[0] + b[k] * w[1] + c[k] * w[2]);
    const gap = Math.hypot(...sub(point, near));
    if (gap < best) {
      best = gap;
      normal = unit([0, 1, 2].map((k) => tri.reduce((sum, v, i) => sum + thing.nor[v][k] * w[i], 0)));
    }
  }
  return normal;
}

function dropHidden(things) {
  const spots = [];
  for (let i = 0; i <= 6; i++) for (let j = 0; j <= 6 - i; j++) spots.push([i, j, 6 - i - j].map((x) => x / 6 * 0.96 + 0.04 / 3));
  for (const thing of things) {
    const order = new Map(), small = { pos: [], nor: [], col: [], flat: [], tri: [] };
    for (const tri of thing.tri) {
      const points = spots.map((s) => [0, 1, 2].map((k) => tri.reduce((sum, v, i) => sum + thing.pos[v][k] * s[i], 0)));
      if (points.every((p) => things.some((other) => other !== thing && inside(p, other)))) continue;
      // A patch lies on the part's main shape, the object called just <Part>.
      if (PATCH.test(thing.name) && points.filter((p) => things.some((base) => base.name === thing.name.split("_")[0] && inside(p, base))).length > spots.length / 2) continue;
      small.tri.push(tri.map((v) => {
        if (!order.has(v)) {
          order.set(v, small.pos.length);
          for (const key of ["pos", "nor", "col", "flat"]) small[key].push(thing[key][v]);
        }
        return order.get(v);
      }));
    }
    const base = PATCH.test(thing.name) && things.find((other) => other.name === thing.name.split("_")[0]);
    if (base) small.nor = small.pos.map((p) => normalOn(p, base));
    thing.small = small;
  }
}

function shade(things) {
  const all = solid(things), box = bounds(things.flatMap((t) => t.pos)), scale = Math.max(...box.size) / 1.3;
  const local = Array.from({ length: RAYS }, (_, i) => {
    const r = Math.sqrt((i + 0.5) / RAYS), a = i * 2.399963;
    return [r * Math.cos(a), r * Math.sin(a), Math.sqrt(1 - (i + 0.5) / RAYS)];
  });
  const known = new Map();
  for (const { small } of things) {
    small.col = small.col.map((color, i) => {
      if (small.flat[i]) return color;
      const p = small.pos[i], n = small.nor[i], key = [...p, ...n].map((x) => x.toFixed(3)).join();
      if (!known.has(key)) {
        const side = unit(cross(n, Math.abs(n[0]) < 0.8 ? [1, 0, 0] : [0, 1, 0])), other = cross(n, side);
        const from = p.map((x, k) => x + n[k] * 0.003);
        let dark = 0;
        for (const l of local) {
          let near = Infinity;
          trace(all, from, [0, 1, 2].map((k) => side[k] * l[0] + other[k] * l[1] + n[k] * l[2]),
            (dist, front) => { if (front && dist > SKIP * scale && dist < near) near = dist; });
          dark += clamp(1 - near / (REACH * scale));
        }
        known.set(key, clamp(dark / RAYS * 1.7));
      }
      const height = (p[1] - box.low[1]) / box.size[1];
      const cover = clamp(known.get(key) + 0.16 * (1 - clamp(height / 0.35)));
      const glow = clamp(n[1] * 0.5 + 0.5) * height * 0.10;
      return color.map((c, k) => { const x = c * (1 - cover * (1 - SHADE[k])); return x + (1 - x) * glow; });
    });
  }
}

function join(items) {
  const out = { pos: [], nor: [], col: [], tri: [] };
  for (const item of items) {
    const base = out.pos.length;
    for (const key of ["pos", "nor", "col"]) out[key].push(...item[key]);
    out.tri.push(...item.tri.map((t) => t.map((v) => v + base)));
  }
  return out;
}

function ball(mid, size, color, n = 7, m = 5) {
  const out = { pos: [], nor: [], col: [], tri: [] };
  for (let j = 0; j <= m; j++) for (let i = 0; i < n; i++) {
    const a = Math.PI * j / m, b = 2 * Math.PI * i / n;
    const p = [Math.sin(a) * Math.cos(b), Math.cos(a), Math.sin(a) * Math.sin(b)];
    out.pos.push(p.map((x, k) => mid[k] + x * size[k] / 2));
    out.nor.push(unit(p.map((x, k) => x / size[k])));
    out.col.push(color);
    if (j === m) continue;
    const q = [j * n + i, j * n + (i + 1) % n, (j + 1) * n + i, (j + 1) * n + (i + 1) % n];
    if (j > 0) out.tri.push([q[0], q[1], q[2]]);
    if (j < m - 1) out.tri.push([q[1], q[3], q[2]]);
  }
  return out;
}

// A ball for every big object: what is left of the friend at 20 m.
function farBlobs(things) {
  const bulk = (t) => t.box.size.reduce((a, b) => a * b, 1);
  return join(things.filter((t) => Math.max(...t.box.size) > 0.16 && (/_belly/.test(t.name) || !PATCH.test(t.name)) && !/ink|white|iris|pupil|light|mouth|smile|line/.test(t.name))
    .sort((a, b) => bulk(b) - bulk(a)).slice(0, farLimit)
    .map((t, i) => ball(t.box.mid, t.box.size.map((x) => Math.max(x, 0.03) * (/_belly/.test(t.name) ? 1.08 : 1)), t.col[0], i < 2 ? 7 : 6, i < 2 ? 5 : 4)));
}

function writeGlb(path, meshes, linear) {
  const doc = {
    asset: { version: "2.0" }, scene: 0, scenes: [{ nodes: [] }], nodes: [], meshes: [],
    accessors: [], bufferViews: [], buffers: [{}],
    materials: [{ name: "vertex", pbrMetallicRoughness: { metallicFactor: 0, roughnessFactor: 0.85 } }],
  };
  const chunks = [];
  let length = 0;
  const add = (array, target, extra) => {
    const raw = Buffer.from(array.buffer), pad = Buffer.alloc((4 - raw.length % 4) % 4);
    doc.bufferViews.push({ buffer: 0, byteOffset: length, byteLength: raw.length, target });
    doc.accessors.push({ bufferView: doc.bufferViews.length - 1, ...extra });
    chunks.push(raw, pad);
    length += raw.length + pad.length;
    return doc.accessors.length - 1;
  };
  for (const [name, mesh] of Object.entries(meshes)) {
    const box = bounds(mesh.pos), count = mesh.pos.length;
    doc.meshes.push({ name, primitives: [{
      attributes: {
        POSITION: add(new Float32Array(mesh.pos.flat()), 34962, { count, componentType: 5126, type: "VEC3", min: box.low.map(Math.fround), max: box.high.map(Math.fround) }),
        NORMAL: add(new Float32Array(mesh.nor.flat()), 34962, { count, componentType: 5126, type: "VEC3" }),
        COLOR_0: linear
          ? add(new Float32Array(mesh.col.flatMap((c) => [...c.map((x) => srgbToLinear(clamp(x))), 1])), 34962, { count, componentType: 5126, type: "VEC4" })
          : add(new Uint8Array(mesh.col.flatMap((c) => [...c.map((x) => Math.round(clamp(x) * 255)), 255])), 34962, { count, componentType: 5121, type: "VEC4", normalized: true }),
      },
      indices: add(new Uint16Array(mesh.tri.flat()), 34963, { count: mesh.tri.length * 3, componentType: 5123, type: "SCALAR" }),
      material: 0,
    }] });
    doc.nodes.push({ name, mesh: doc.meshes.length - 1 });
    doc.scenes[0].nodes.push(doc.nodes.length - 1);
  }
  doc.buffers[0].byteLength = length;
  let head = Buffer.from(JSON.stringify(doc));
  head = Buffer.concat([head, Buffer.alloc((4 - head.length % 4) % 4, " ")]);
  const intro = Buffer.alloc(20), middle = Buffer.alloc(8);
  intro.write("glTF"); intro.writeUInt32LE(2, 4); intro.writeUInt32LE(28 + head.length + length, 8);
  intro.writeUInt32LE(head.length, 12); intro.write("JSON", 16);
  middle.writeUInt32LE(length, 0); middle.write("BIN\0", 4);
  writeFileSync(path, Buffer.concat([intro, head, middle, ...chunks]));
}

const [source, target, ...options] = process.argv.slice(2);
const srgbToLinear = (value) => value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
const option = (name) => options.includes(name) ? options[options.indexOf(name) + 1] : undefined;
const one = option("--one"), farLimit = Number(option("--far") ?? 12);
const things = readGlb(source);
const groups = {};
for (const thing of things) {
  thing.box = bounds(thing.pos);
  thing.solid = solid([thing]);
  (groups[one || thing.name.split("_")[0]] ||= []).push(thing);
}
for (const group of Object.values(groups)) dropHidden(group);
shade(things);
const meshes = Object.fromEntries(Object.entries(groups).map(([name, group]) => [name, join(group.map((t) => t.small))]));
if (one) meshes.Far = farBlobs(things);
writeGlb(target, meshes, options.includes("--linear"));
const count = Object.entries(meshes).map(([name, m]) => `${name} ${m.tri.length}`);
const near = Object.entries(meshes).reduce((sum, [name, m]) => sum + (name === "Far" ? 0 : m.tri.length), 0);
console.log(`${target.split(/[\\/]/).pop()}: ${near} triangles (${count.join(", ")})`);
if (process.env.DETAIL) console.log(things.map((t) => `${t.name} ${t.small.tri.length}/${t.tri.length}`).join("  "));
