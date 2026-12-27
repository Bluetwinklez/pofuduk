"""Desert scenery. Metres, Y up, market fronts face +Z."""
from math import cos, pi, sin
from pathlib import Path
import json
from struct import pack, unpack_from
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/world"))
from bake import Part, bake


CREAM = "ffe1a4"
SAND = "e9a56a"
CLAY = "cf8354"
SHADE = "ae674b"
TEAL = "249b92"
OCEAN = "22706c"
WOOD = "874e35"
GOLD = "ffc638"


def circle(sides):
    return [(sin(i * 2 * pi / sides), cos(i * 2 * pi / sides)) for i in range(sides)]


class Model:
    def __init__(self):
        self.parts = []

    def surface(self, points, faces, color, masonry=False):
        points = np.asarray(points, dtype=float)
        rgb = np.array([int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)])
        rgb = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
        motion = ("wall", "stone") if masonry else None
        self.parts.append(Part(points, np.tile(rgb, (len(points), 1)), np.asarray(faces), motion, points))

    def loft(self, rings, color, masonry=False):
        rings = np.asarray(rings)
        layers, sides, _ = rings.shape
        points = rings.reshape(-1, 3)
        faces = []
        for row in range(layers - 1):
            for i in range(sides):
                a = row * sides + i
                b = row * sides + (i + 1) % sides
                faces.extend(((a, b, b + sides), (a, b + sides, a + sides)))
        for i in range(1, sides - 1):
            last = (layers - 1) * sides
            faces.extend(((0, i + 1, i), (last, last + i, last + i + 1)))
        faces = np.array(faces)
        a, b, c = points[faces].transpose(1, 0, 2)
        if np.einsum("ij,ij->", a, np.cross(b, c)) < 0:
            faces = faces[:, ::-1]
        self.surface(points, faces, color, masonry)

    def block(self, x, z, lo, hi, width, depth, color, cut=0.0, taper=1.0, masonry=False):
        w, d = width / 2, depth / 2
        if cut:
            corners = [(-w + cut, -d), (w - cut, -d), (w, -d + cut), (w, d - cut),
                       (w - cut, d), (-w + cut, d), (-w, d - cut), (-w, -d + cut)]
        else:
            corners = [(-w, -d), (w, -d), (w, d), (-w, d)]
        self.loft([[(x + u * s, y, z + v * s) for u, v in corners]
                   for y, s in ((lo, 1.0), (hi, taper))], color, masonry)

    def lathe(self, x, z, rows, color, sides=6, depth=1.0):
        self.loft([[(x + r * u, y, z + r * v * depth) for u, v in circle(sides)]
                   for y, r in rows], color)

    def badge(self, outline, back, front, color):
        self.loft([[(x, y, z) for x, y in outline] for z in (back, front)], color)

    def disc(self, x, y, back, front, radius, color, sides=12):
        self.badge([(x + u * radius, y + v * radius) for u, v in circle(sides)], back, front, color)


def canopy(model, width, back, front, height, strips, fall):
    step = width / strips
    for i in range(strips):
        left = -width / 2 + i * step
        right = left + step
        color = TEAL if i % 2 == 0 else CREAM
        model.loft([[(left, y, z), (right, y, z), (right, y - .12, z), (left, y - .12, z)]
                    for z, y in ((back, height), (front, height - fall))], color)
        center = (left + right) / 2
        y = height - fall
        model.badge([(left, y), (left, y - .10), (center - step * .31, y - .26),
                     (center + step * .31, y - .26), (right, y - .10), (right, y)], front - .09, front, color)


def stall():
    m = Model()
    for x in (-1.89, 1.89):
        for z in (-1.21, 1.18):
            m.block(x, z, 0, 2.37, .20, .20, WOOD, .04, .91)
    m.block(0, .55, 0, .81, 3.93, .96, CLAY, .12)
    m.block(0, .55, .78, .94, 4, 1, "b87843", .10)
    canopy(m, 4.2, -1.45, 1.45, 2.5, 6, .04)
    for x, z, color in [(-1.49, .54, "ff9a27"), (-1.13, .69, "e78325"),
                        (-.68, .43, GOLD), (-.32, .67, "b74451"), (.02, .57, "cb5457")]:
        m.lathe(x, z, [(.94, .19), (1.17, .115)], color, 5)
    for x, z, height in [(1.05, .48, .46), (1.49, .64, .33)]:
        m.lathe(x, z, [(.94, .18), (.94 + height * .75, .21), (.94 + height, .135)], "306595", 5)
    return m


def house():
    m = Model()
    # A solid core runs behind the recessed door and window. The facade is built in bays.
    m.block(0, -.17, 0, 3.28, 4.89, 3.86, SAND, .27, .985)
    for side in (-1, 1):
        x = side * 2.50
        m.block(x, -.17, .23, 1.34, .19, 3.72, SAND, .08)
        m.block(x, -.17, 2.18, 3.24, .19, 3.72, SAND, .08)
        for z in (-1.34, .94):
            m.block(x, z, 1.34, 2.18, .19, 1.39, SAND, .08)
        m.block(side * 2.46, -.20, 1.34, 2.18, .044, .94, "6b4952")
        m.block(x, -.20, 1.30, 1.45, .27, 1.08, CREAM, .06)
    m.block(0, 0, 0, .23, 5.20, 4.20, CLAY, .21)
    for x, width in [(-1.87, .96), (.04, 1.37), (1.94, .82)]:
        m.block(x, 1.92, .23, 3.28, width, .36, "efb77d")
    m.block(-.79, 1.92, 2.26, 3.28, 1.17, .36, "efb77d")
    m.block(1.13, 1.92, .23, 1.34, .80, .36, "efb77d")
    m.block(1.13, 1.92, 2.16, 3.28, .80, .36, "efb77d")
    m.block(-.79, 1.79, .23, 2.21, 1.15, .04, OCEAN)
    m.block(-.79, 1.83, .28, .39, 1.18, .48, CREAM)
    m.block(-.42, 1.84, 1.15, 1.29, .12, .09, GOLD)
    m.block(1.13, 1.79, 1.34, 2.16, .81, .04, "6b4952")
    m.block(1.13, 1.93, 1.30, 1.43, .91, .39, CREAM, .04)
    m.block(0, 0, 3.17, 3.49, 5.21, 4.21, TEAL, .28)
    m.block(0, 0, 3.49, 3.60, 5.21, 4.21, CREAM, .26, .99)
    canopy(m, 3.8, 1.95, 2.33, 2.87, 5, .11)
    return m


def palm():
    m = Model()
    trunk = [(0, 0, .24), (0, .35, .22), (.04, 1.02, .21), (.12, 1.65, .20),
             (.22, 2.31, .19), (.32, 2.94, .18), (.41, 3.30, .19)]
    m.loft([[(x + r * u, y, r * v) for u, v in circle(6)] for x, y, r in trunk], WOOD)
    for x, y, radius in (trunk[1], trunk[3], trunk[5]):
        m.lathe(x, 0, [(y - .09, radius * 1.08), (y + .05, radius * 1.16)], CLAY, 6)
    for i in range(6):
        angle = i * pi / 3 + .2
        length = 1.25 + .16 * (i % 2)
        rings = []
        for travel, y, wide, camber in [(0, 3.31, .09, .10), (.3, 3.64, .29, .20), (.6, 3.68, .34, .20),
                                         (.84, 3.45, .25, .15), (1, 3.02, .05, .06)]:
            rings.append([(.41 + sin(angle) * travel * length + cos(angle) * side,
                           y + rise, cos(angle) * travel * length - sin(angle) * side)
                          for side, rise in ((-wide, 0), (0, camber), (wide, 0), (0, -.14))])
        m.loft(rings, "82bb35" if i % 2 == 0 else "629b34")
    return m


def cactus():
    m = Model()
    m.lathe(0, 0, [(0, .28), (.3, .34), (1.51, .34), (1.7, .2)], "599a38", 8)
    for side, reach, y in [(-1, .56, .63), (1, .58, .93)]:
        rings = []
        for x, h, radius in [(side * .21, y, .145), (side * reach, y + .12, .15),
                              (side * (reach + .04), y + .40, .13), (side * (reach + .04), y + .49, .08)]:
            rings.append([(x + u * radius, h, v * radius) for u, v in circle(5)])
        m.loft(rings, "75a93d")
    # A pink bloom on the crown.
    m.lathe(0, 0, [(1.66, .09), (1.82, .19), (1.87, .10)], "e8607c", 6)
    m.lathe(0, 0, [(1.85, .07), (1.93, .04)], GOLD, 5)
    return m


def pot():
    m = Model()
    m.lathe(0, 0, [(0, .23), (.28, .35), (.51, .34), (.66, .23)], "d87947", 8)
    m.lathe(0, 0, [(.38, .353), (.49, .348)], TEAL, 8)
    m.lathe(0, 0, [(.65, .23), (.72, .28), (.8, .26)], CLAY, 8)
    m.lathe(0, 0, [(.797, .187), (.802, .187)], "633b36", 8)
    return m


def arch():
    m = Model()
    for side in (-1, 1):
        x = side * 3.15
        m.block(x, 0, 0, .45, 1.24, 1.24, CLAY, .13)
        m.block(x, 0, .45, 3.08, 1.10, 1.10, SAND, .10, .98, True)
        m.block(x, 0, 3.08, 3.36, 1.10, 1.10, TEAL, .10)
        m.block(x, 0, 3.36, 4.04, 1.10, 1.10, SAND, .11, .96)
        upper = [(x - side * u, y) for u, y in
                 [(-.51, 3.98), (.51, 3.98), (.78, 4.33), (.32, 4.68), (-.48, 4.41)]]
        m.badge(upper, -.54, .54, SAND)
        if side < 0:
            cap = [(x - side * u, y) for u, y in
                   [(-.48, 4.41), (.32, 4.68), (.78, 4.33), (1.06, 4.67), (.97, 4.96), (.16, 5.15)]]
            m.badge(cap, -.53, .53, CREAM)
    return m


def tower():
    m = Model()
    m.block(0, 0, 0, .55, 2.8, 2.8, SHADE, .10)
    m.block(0, 0, .55, 4.03, 2.79, 2.79, SAND, .10, .99, True)
    m.block(0, 0, 3.83, 4.06, 2.8, 2.8, CREAM, .10)
    m.block(0, 0, 4.06, 5.26, 2.77, 2.77, WOOD, .10)
    for x in (-.84, 0, .84):
        for z in (-1.388, 1.388):
            m.block(x, z, 4.17, 5.17, .52, .025, "613e39")
    m.block(0, 0, 5.25, 5.45, 2.84, 2.84, OCEAN, .16)
    m.block(0, 0, 5.45, 5.70, 2.84, 2.84, TEAL, .16, .92)
    m.block(0, 0, 5.70, 6.13, 2.61, 2.61, "38ad99", .15, .97)
    m.block(0, 0, 6.13, 6.2, 2.53, 2.53, "65c5aa", .14)
    return m


def spout():
    m = Model()
    for side in (-1, 1):
        x = 1.29 * side
        m.block(x, 0, 0, .37, .42, 2.1, SHADE, .07)
        m.block(x, 0, .37, 2.5, .40, 2.1, SAND, .06, .99)
        m.block(x, 0, 1.85, 2.08, .41, 2.12, OCEAN, .06)
    m.block(0, -.90, 0, 2.6, 2.60, .30, "563638")
    m.block(0, 0, 2.50, 2.80, 3.2, 2.30, CLAY, .11)
    m.block(0, 0, 2.80, 3.0, 3.2, 2.30, CREAM, .11, .96)
    for x in (-.86, .86):
        m.disc(x, 2.66, 1.13, 1.16, .12, "e2532b", 6)
    return m


def temple():
    m = Model()
    for side in (-1, 1):
        x = 11.5 * side
        m.block(x, -4, 0, 2, 10, 8.4, CLAY, .48)
        m.block(x, -4, 2, 10.5, 10, 8.4, SAND, .48, .962, True)
        m.block(x, -4, 10.5, 11.05, 10, 8.4, CREAM, .49)
        m.block(x, -4, 11.05, 18.5, 9.81, 8.22, SAND, .54, .98, True)
        for y in (3.4, 13.8):
            m.block(x, -4, y, y + .83, 9.99, 8.42, TEAL, .40)
        m.block(x, -4, 18.5, 19.1, 9.91, 8.4, CLAY, .52)
        m.block(x, -4, 19.1, 20, 10, 8.4, CREAM, .51, .97)
    m.block(0, -3.2, 0, 12, 16, 3.4, SAND, .25, 1.0, True)
    m.block(0, -3.2, 11.05, 12, 16.1, 3.6, CREAM, .25, .99)
    tiers = [(12, 14.3, 16, 6.9, CLAY), (14.3, 15.1, 15, 6.5, TEAL),
             (15.1, 17.45, 14.3, 6.15, SAND), (17.45, 18.05, 12.5, 5.65, CREAM),
             (18.05, 21.8, 11.5, 5.25, SAND), (21.8, 22.45, 9.6, 4.85, TEAL),
             (22.45, 25.1, 8.7, 4.45, SAND), (25.1, 26.0, 6.9, 4.0, CREAM)]
    for lo, hi, width, depth, color in tiers:
        m.block(0, -4.63, lo, hi, width, depth, color, .32, .97)
    for x in (-3.06, 3.06):
        m.block(x, -1.46, 0, 7.3, 1.08, .54, CLAY, .12)
    m.block(0, -1.46, 7.13, 8.05, 7.32, .58, CREAM, .14)
    for x in (-1.29, 1.29):
        m.block(x, -1.47, 0, 7.13, 2.53, .13, OCEAN)
    m.disc(0, 4.05, -1.41, -1.24, .64, GOLD, 10)
    center = 15.4
    m.disc(0, center, -.86, -.53, 3.82, "e79426", 16)
    m.disc(0, center, -.55, -.32, 3.45, GOLD, 16)
    m.disc(0, center, -.34, -.18, 2.83, "ffdc5a", 16)
    for i in range(8):
        angle = i * pi / 4
        x, y = sin(angle), cos(angle)
        outline = [(x * r + y * w, center + y * r - x * w)
                   for r, w in [(4.19, -.60), (5.49, -.42), (5.49, .42), (4.19, .60)]]
        m.badge(outline, -.79, -.48, GOLD)
    return m


MODELS = {
    "stall": (stall, 510), "house": (house, 750), "palm": (palm, 400),
    "cactus": (cactus, 180), "pot": (pot, 160), "arch": (arch, 320),
    "tower": (tower, 300), "spout": (spout, 320), "temple": (temple, 1250),
}


def export(name):
    build, limit = MODELS[name]
    stem = "wc2_desert_" + name
    blob, stats = bake(stem, build().parts, limit, "+y", keep_origin=True)
    (ROOT / "models" / (stem + ".glb")).write_bytes(indexed_mesh(blob))
    print(stem, stats["triangles"])


def indexed_mesh(glb):
    """Share identical corners on coplanar faces while retaining hard edges and colour seams."""
    json_size = unpack_from("<I", glb, 12)[0]
    doc = json.loads(glb[20:20 + json_size])
    data = glb[28 + json_size:]
    primitive = doc["meshes"][0]["primitives"][0]
    attributes = [primitive["attributes"][key] for key in ("POSITION", "NORMAL", "COLOR_0")]
    columns = (3, 3, 4)
    arrays = []
    for index, width in zip(attributes, columns):
        info = doc["accessors"][index]
        source = doc["bufferViews"][info["bufferView"]]
        offset = source.get("byteOffset", 0)
        arrays.append(np.frombuffer(data, "<f4", info["count"] * width, offset).reshape(-1, width))
    corners, order = np.unique(np.column_stack(arrays), axis=0, return_inverse=True)
    payload = bytearray()
    values = [corners[:, :3], corners[:, 3:6], corners[:, 6:], order.astype("<u4")]
    for index, values_at_index in zip(attributes + [primitive["indices"]], values):
        info = doc["accessors"][index]
        view = doc["bufferViews"][info["bufferView"]]
        encoded = values_at_index.tobytes()
        view.update(byteOffset=len(payload), byteLength=len(encoded))
        info["count"] = len(values_at_index)
        payload.extend(encoded)
    doc["buffers"][0]["byteLength"] = len(payload)
    header = json.dumps(doc, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    chunks = pack("<I4s", len(header), b"JSON") + header + pack("<I4s", len(payload), b"BIN\0") + payload
    return pack("<4sII", b"glTF", 2, 12 + len(chunks)) + chunks


if __name__ == "__main__":
    for name in MODELS:
        export(name)
