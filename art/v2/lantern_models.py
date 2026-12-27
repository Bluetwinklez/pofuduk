"""Fener Vadisi props, authored in metres with +Z toward the front."""
import json
from math import cos, pi, sin
from pathlib import Path
import struct
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/world"))
from bake import Part, bake


LACQUER = "bb4549"
RED_EDGE = "df6352"
DARK_RED = "733747"
SLATE = "716091"
ROOF = "685394"
FASCIA = "4a396e"
TEAL = "367b88"
GOLD = "f5b752"
PAPER = "ffcd63"


def radial(sides):
    return [(sin(i * 2 * pi / sides), cos(i * 2 * pi / sides)) for i in range(sides)]


class Model:
    def __init__(self):
        self.parts = []
        self.smooth_parts = set()

    def shell(self, rings, palette, motion=None, fan=False, smooth=False):
        layers, sides, _ = np.shape(rings)
        points = np.asarray(rings).reshape(-1, 3)
        faces = []
        for row in range(layers - 1):
            for i in range(sides):
                a = row * sides + i
                b = row * sides + (i + 1) % sides
                faces.extend(((a, b, b + sides), (a, b + sides, a + sides)))
        upper = (layers - 1) * sides
        if fan:
            foot, crown = len(points), len(points) + 1
            points = np.vstack((points, np.mean(rings[0], axis=0), np.mean(rings[-1], axis=0)))
            for i in range(sides):
                nxt = (i + 1) % sides
                faces.extend(((foot, nxt, i), (crown, upper + i, upper + nxt)))
        else:
            for i in range(1, sides - 1):
                faces.extend(((0, i + 1, i), (upper, upper + i, upper + i + 1)))
        faces = np.asarray(faces)
        a, b, c = points[faces].transpose(1, 0, 2)
        if np.einsum("ij,ij->", a, np.cross(b, c)) < 0:
            faces = faces[:, ::-1]
        palette = [palette] * layers if isinstance(palette, str) else palette
        srgb = np.array([[int(tone[i:i+2], 16) / 255 for i in (0, 2, 4)] for tone in palette])
        rgb = np.where(srgb <= .04045, srgb / 12.92, ((srgb + .055) / 1.055) ** 2.4)
        colors = np.repeat(rgb, sides, axis=0)
        if fan:
            colors = np.vstack((colors, rgb[0], rgb[-1]))
        if smooth:
            self.smooth_parts.add(len(self.parts))
        self.parts.append(Part(points, colors, faces, motion, points))

    def lathe(self, rows, palette, sides=8, motion=None, smooth=False):
        # Each row supplies centre, height and two radii.
        self.shell([[(x + u * rx, y, z + v * rz) for u, v in radial(sides)]
                    for x, y, z, rx, rz in rows], palette, motion, smooth=smooth)

    def column(self, profile, palette, sides=8):
        self.lathe([(0, y, 0, r, r) for y, r in profile], palette, sides)

    def block(self, x, z, bottom, top, wide, deep, palette, taper=.94, lean=0, bevel=.13):
        u, v = wide / 2, deep / 2
        cut = bevel * min(u, v)
        outline = [(-u + cut, -v), (u - cut, -v), (u, -v + cut), (u, v - cut),
                   (u - cut, v), (-u + cut, v), (-u, v - cut), (-u, -v + cut)]
        self.shell([[(x + shift + dx * scale, y, z + dz * scale) for dx, dz in outline]
                    for y, scale, shift in ((bottom, 1, 0), (top, taper, lean))], palette)

    def eaves(self, y, wide, deep, climb, colors):
        # Quarter points let the eaves rise at each corner while the roof sags between ridge and lip.
        edge = [(1, 1), (.30, 1), (-.30, 1), (-1, 1), (-1, .30), (-1, -.30),
                (-1, -1), (-.30, -1), (.30, -1), (1, -1), (1, -.30), (1, .30)]
        rows = ((.58, -.19, .02), (.97, -.16, .37), (1, 0, .42),
                (.69, .12, .12), (.31, .46, .02), (.14, 1, 0))
        self.shell([[(x * wide * width, y + climb * (rise + curl * abs(x*z)**2), z * deep * width)
                     for x, z in edge] for width, rise, curl in rows], colors, fan=True)


def pagoda():
    m = Model()
    m.column([(0, 6.4), (.94, 6.4), (1.2, 6.4)], ["645381", SLATE, "a18daf"], 14)
    m.column([(1.19, 5), (1.63, 5.05), (1.86, 5)], [DARK_RED, LACQUER, RED_EDGE], 14)
    for bottom, top, radius in ((5.72, 6.45, 5.05), (11.40, 12.08, 4.10), (16.14, 16.88, 3.32)):
        m.column([(bottom, radius), (top, radius * .99)], [DARK_RED, RED_EDGE], 10)
    for y, wide, deep, height in ((6.25, 6.02, 5.85, 2.55), (11.8, 5.10, 4.95, 2.40),
                                   (16.5, 4.17, 4.07, 3.24)):
        m.eaves(y, wide, deep, height, [DARK_RED, FASCIA, "9b7eb9", ROOF, "7762a2", "8d78ae"])
    for x, z in ((-4.9, 0), (4.9, 0), (0, -4.9), (0, 4.9)):
        m.block(x, z, 1.64, 6.04, .43, .43, [LACQUER, RED_EDGE])
    m.column([(19.55, .78), (19.89, .76), (20.36, .22)], ["be713d", GOLD, "ffd576"], 6)
    return m


def pagoda_paper():
    m = Model()
    for bottom, top, radius in ((1.84, 5.73, 5.01), (7.42, 11.41, 4.11), (12.92, 16.15, 3.33)):
        band = top - bottom
        m.column([(bottom, radius - .025), (bottom + band * .57, radius), (top, radius - .025)],
                 ["efa24a", "ffebac", "f7ac4e"], 14)
    return m


def stone():
    m = Model()
    m.column([(0, .46), (.10, .52), (.24, .43), (.38, .30), (.70, .37), (.88, .46)],
             [FASCIA, SLATE, "a08dba", SLATE, "8f7dac", "b5a0c6"], 8)
    m.column([(1.26, .38), (1.34, .60), (1.44, .53), (1.64, .19)],
             [FASCIA, "8871ac", "ac94c5", "c7aed7"], 8)
    for x, z in ((-.39, 0), (.39, 0), (0, -.39), (0, .39)):
        m.shell([[(x + u, y, z + v) for u, v in ((-.066, -.066), (.066, -.066),
                                                 (.066, .066), (-.066, .066))]
                 for y in (.83, 1.34)], [DARK_RED, LACQUER])
    return m


def stone_paper():
    m = Model()
    m.column([(.86, .39), (1.05, .42), (1.31, .37)], ["e69345", "ffea9c", PAPER], 8)
    return m


def blossom():
    m = Model()
    m.lathe([(0, 0, 0, .42, .42), (-.13, 1.54, .03, .39, .38),
             (.15, 3.55, -.06, .27, .28)], ["59374d", "76485c", "956377"], 10, smooth=True)
    for side in (-1, 1):
        m.lathe([(-.08, 1.96, 0, .27, .28), (side * .83, 3.13, -.05, .17, .19)],
                ["6a3e55", "975767"], 4, smooth=True)
    for x, y, z, wide, high, deep, tint in (
        (-.83, 3.28, -.05, .93, .65, .76, "e675a8"),
        (.78, 3.42, -.16, .99, .69, .83, "eb83b3"),
        (.25, 4.04, -.08, .95, .75, .81, "f392bb"),
        (-.17, 3.43, .49, .87, .62, .73, "f796bb"),
    ):
        m.lathe([(x, y-high, z, wide * .46, deep * .48),
                 (x, y-.11, z, wide, deep),
                 (x-.08, y+high*.62, z, wide*.73, deep*.72),
                 (x-.09, y+high, z, wide*.32, deep*.37)],
                ["b66197", tint, "fba1c8", "ffc4da"], 7, ("sway", "petals"), smooth=True)
    return m


def pine():
    m = Model()
    m.lathe([(0, 0, 0, .42, .42), (-.19, 1.67, .10, .37, .39),
             (.18, 3.54, -.06, .26, .25)], ["50374d", "64475d", "815b70"], 8, smooth=True)
    m.lathe([(-.18, 1.53, .1, .22, .21), (-.44, 2.40, 0, .13, .15)],
            ["61435a", "75546b"], 5, smooth=True)
    for x, y, z, wide, deep, high in ((-.32, 2.27, 0, 1.53, 1.14, 1.20),
                                      (.04, 3.18, -.03, 1.05, .90, 1.50)):
        m.lathe([(x, y-.24, z, wide*.55, deep*.60), (x, y-.08, z, wide, deep),
                 (x+.05, y+.23, z, wide*.89, deep*.86),
                 (x+.13, y+high*.49, z, wide*.54, deep*.55),
                 (x+.20, y+high*.76, z, wide*.13, deep*.16)],
                ["1f525c", "266b73", "328488", "4c9c92", "79b5a2"], 8, ("sway", "needles"), smooth=True)
    return m


def post():
    m = Model()
    m.block(0, 0, 0, .29, .72, .65, SLATE, .80)
    m.block(-.08, 0, .25, 2.38, .49, .54, [DARK_RED, LACQUER], .94, .02)
    m.block(.15, 0, 2.13, 2.38, .96, .31, [LACQUER, RED_EDGE])
    m.block(-.08, 0, .30, .48, .55, .58, [TEAL, "5095a1"])
    m.block(-.08, 0, 2.38, 2.53, .41, .44, [GOLD, "ffd274"], .84)
    return m


def switch_paper():
    m = Model()
    m.column([(-.44, .26), (-.36, .26), (-.23, .39), (.09, .40), (.25, .39),
              (.38, .25), (.47, .24), (.51, .11)],
             [DARK_RED, "a95a41", "f6aa39", "ffe58c", "ffd461", "eea540", DARK_RED, FASCIA], 8)
    return m


def torii():
    m = Model()
    for x in (-1.13, 1.13):
        m.block(x, 0, 0, .24, .30, .68, [FASCIA, SLATE], .96)
        m.block(x, 0, .22, 3.05, .29, .54, ["a32d35", "de6250"], .94, -.055*x)
    m.block(0, 0, 2.59, 2.78, 2.94, .50, ["a02d33", "e76649"])
    m.shell([[(x, y + dy, z) for dy, z in ((0, -.37), (0, .37), (.28, .37), (.28, -.37))]
             for x, y in ((-1.74, 3.14), (-.86, 2.97), (.86, 2.97), (1.74, 3.14))],
            ["e76649", "c7453c", "c7453c", "e76649"])
    return m


def tea_house():
    m = Model()
    m.block(0, 0, 0, .48, 3.9, 3.5, [FASCIA, SLATE])
    m.block(0, 0, .45, 2.44, 3.35, 3.04, [DARK_RED, LACQUER])
    m.eaves(2.50, 2.37, 2.14, 1.17, [DARK_RED, FASCIA, "9171a4", ROOF, "7c66aa", "9780be"])
    for x in (-1.04, 1.04):
        m.block(x, 1.44, .86, 1.88, .58, .25, ["ed9955", PAPER])
    return m


def blossom_far():
    m = Model()
    m.column([(0, .38), (3.3, .27)], ["584766", "8d617a"], 5)
    for x, y, z, r in ((-.69, 3.12, 0, .96), (.76, 3.42, 0, .96), (0, 3.95, .23, 1.19)):
        m.lathe([(x, y-.52, z, r*.52, r*.53), (x, y, z, r, r*.82),
                 (x, y+.53, z, r*.53, r*.52)], ["ae6295", "df82b3", "ffb8d4"], 5)
    return m


def flowers():
    m = Model()
    for x, y, z, s in ((-.27, .29, -.10, .85), (.17, .39, .11, 1), (.43, .23, -.07, .63)):
        m.lathe([(x * .58, -.04, z, .13 * s, .11 * s),
                 (x, y * .72, z, .19 * s, .145 * s),
                 (x + .035, y, z, .105 * s, .092 * s)],
                ["3b7b79", "6baf91", "e88dab"], 4, ("sway", "flowers"))
    return m


MODELS = {
    "lantern_flowers": (flowers, 60),
    "lantern_pagoda": (pagoda, 860),
    "lantern_pagoda_paper": (pagoda_paper, 450),
    "lantern_stone_v2": (stone, 205),
    "lantern_stone_paper": (stone_paper, 50),
    "lantern_blossom_v2": (blossom, 310),
    "lantern_pine_v2": (pine, 225),
    "lantern_post_v2": (post, 145),
    "lantern_switch_paper": (switch_paper, 125),
    "lantern_torii": (torii, 170),
    "lantern_house": (tea_house, 260),
    "lantern_blossom_far": (blossom_far, 110),
}


def index_corners(raw, model):
    """Share coplanar corners without welding across a colour or normal crease."""
    json_size = struct.unpack_from("<I", raw, 12)[0]
    scene = json.loads(raw[20:20 + json_size])
    binary = memoryview(raw)[28 + json_size:]
    views = scene["bufferViews"]
    accessors = scene["accessors"]
    streams = [np.frombuffer(binary, "<f4", accessor["count"] * width,
                             offset=view["byteOffset"]).reshape(-1, width)
               for accessor, view, width in zip(accessors, views, (3, 3, 4))]
    points, normals, colors = streams
    normals = normals.copy()
    cursor = 0
    for part_index, part in enumerate(model.parts):
        faces = part.faces
        end = cursor + faces.size
        if part_index in model.smooth_parts:
            face_normals = normals[cursor:end:3].copy()
            vertex_normals = np.zeros_like(part.points)
            for corner in range(3):
                i = faces[:, corner]
                a = part.points[faces[:, (corner + 1) % 3]] - part.points[i]
                b = part.points[faces[:, (corner + 2) % 3]] - part.points[i]
                angles = np.arctan2(np.linalg.norm(np.cross(a, b), axis=1), np.sum(a * b, axis=1))
                np.add.at(vertex_normals, i, face_normals * angles[:, None])
            vertex_normals /= np.linalg.norm(vertex_normals, axis=1)[:, None]
            corners = vertex_normals[faces]
            cosines = np.sum(corners * face_normals[:, None, :], axis=2)
            # Keep the crease where a buried cap or tight shoulder turns away from the shell.
            corners = np.where(cosines[:, :, None] > 0.16, corners, face_normals[:, None, :])
            normals[cursor:end] = corners.reshape(-1, 3)
        cursor = end
    identity = np.column_stack((points, normals.round(6), colors))
    _, first, indices = np.unique(identity, axis=0, return_index=True, return_inverse=True)
    blob = bytearray()
    for i, stream in enumerate([points[first], normals[first], colors[first], indices.astype("<u4")]):
        data = stream.tobytes()
        views[i].update(byteOffset=len(blob), byteLength=len(data))
        accessors[i]["count"] = len(stream)
        blob.extend(data)
    scene["buffers"][0]["byteLength"] = len(blob)
    header = json.dumps(scene, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    chunks = struct.pack("<I4s", len(header), b"JSON") + header
    chunks += struct.pack("<I4s", len(blob), b"BIN\0") + blob
    return struct.pack("<4sII", b"glTF", 2, 12 + len(chunks)) + chunks, len(first)


if __name__ == "__main__":
    for name, (make, limit) in MODELS.items():
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        model = make()
        raw, counts = bake(name, model.parts, limit, "+x", far=name.endswith("_far"), keep_origin=True)
        raw, vertices = index_corners(raw, model)
        (ROOT / "models" / f"{name}.glb").write_bytes(raw)
        print(name, counts["triangles"], vertices)
