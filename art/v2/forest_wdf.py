"""Forest meshes. Coordinates are in metres or in the existing cap's unit space."""
from math import cos, pi, sin, sqrt
from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "world"))
from bake import Part, bake
from validate import inspect_model
from sheet import sheet


def rgb(tone):
    srgb = np.array([int(tone[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(srgb <= 0.04045, srgb / 12.92, ((srgb + 0.055) / 1.055) ** 2.4)


def circle(sides, phase=0):
    return [(sin(phase + 2 * pi * i / sides), cos(phase + 2 * pi * i / sides))
            for i in range(sides)]


class Mesh:
    def __init__(self):
        self.parts = []

    def surface(self, points, faces, tone, motion=None):
        points = np.asarray(points, dtype=float)
        tones = rgb(tone) if isinstance(tone, str) else np.asarray(tone)
        self.parts.append(Part(points, np.broadcast_to(tones, (len(points), 3)).copy(),
                               np.asarray(faces), motion, points))

    def lathe(self, rows, sides, *, x=0, z=0, squash=1, phase=0, ripple=0, motion=None, closed_foot=True):
        """Closed profile from the foot upwards, with one colour per ring."""
        ring = circle(sides, phase)
        points, colors, faces = [], [], []
        for y, radius, bend, tone in rows:
            for i, (dx, dz) in enumerate(ring):
                offset = radius * (1 + ripple * sin(i * 2.6))
                points.append((x + bend + dx * offset, y, z + dz * offset * squash))
                colors.append(rgb(tone))
        for k in range(len(rows) - 1):
            for i in range(sides):
                a, b = k * sides + i, k * sides + (i + 1) % sides
                if rows[k][1] > 0:
                    faces.append((a, b, b + sides))
                if rows[k + 1][1] > 0:
                    faces.append((a, b + sides, a + sides))
        for i in range(1, sides - 1):
            if closed_foot and rows[0][1] > 0:
                faces.append((0, i + 1, i))
            if rows[-1][1] > 0:
                start = (len(rows) - 1) * sides
                faces.append((start, start + i, start + i + 1))
        self.surface(points, faces, colors, motion)

    def panel(self, outline, depth, tone, angle=0):
        s, c = sin(angle), cos(angle)
        points = [(u * c + depth * s, y, depth * c - u * s) for u, y in outline]
        self.surface(points, [(0, i, i + 1) for i in range(1, len(points) - 1)], tone)

    def spot(self, x, z, radius, y, tone, sides=6, phase=0):
        points = [(x + radius * dx, y, z + radius * dz) for dx, dz in circle(sides, phase)]
        self.surface(points, [(0, i, i + 1) for i in range(1, sides - 1)], tone)


def stump(wall=True):
    m = Mesh()
    m.lathe([(-.06, .84, .0, "63404b"), (.18, .82, -.02, "895245"),
             (.83, .73, .01, "a36751"), (.96, .80, .0, "b87b59"),
             (1.02, .74, .0, "cd8b61"), (1.02, .57, .0, "edb17a"),
             (1.022, .38, .03, "c78054"), (1.023, .21, .04, "edb17a")],
            7 if wall else 8, ripple=.08)
    if not wall:
        for angle in (0, 2.2, 4.4):
            m.lathe([(-.035, .27, 0, "814b43"), (.22, .19, -.04, "b16b4f"),
                     (.48, .08, -.14, "ad694d")], 4, x=.69 * sin(angle), z=.69 * cos(angle),
                    squash=.8, phase=angle)
    return m


def fern():
    m = Mesh()
    for k, angle in enumerate((.2, 2.25, 4.3)):
        forward = np.array([sin(angle), 0, cos(angle)])
        sideways = np.array([cos(angle), 0, -sin(angle)])
        origin = np.array([0, -.02, 0])
        elbow = forward * .20 + [0, .35 + .05 * k, 0]
        tip = forward * (.57 - .06 * k) + [0, .55 + .085 * k, 0]
        points = [origin, elbow + sideways * .094, tip, elbow - sideways * .094, elbow]
        faces = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
        for at, side in ((.17, 1), (.24, -1), (.49, 1), (.57, -1), (.75, 1), (.81, -1)):
            base = elbow * (1 - at) + tip * at
            leaf = base + sideways * side * (.31 - at * .17) + forward * .11 + [0, .04, 0]
            points += [base + forward * .083, leaf, base - forward * .065]
            index = len(points) - 3
            faces.append((index, index + 1, index + 2) if side > 0 else (index + 2, index + 1, index))
        for face in faces:
            # Both sides are visible as a frond curls away from the viewer.
            tone = ("469354", "64aa57", "85bc63")[k]
            patch = [points[i] for i in face]
            reverse = [p - [0, .004, 0] for p in patch]
            m.surface(patch + reverse, [(0, 1, 2), (5, 4, 3)], tone, ("grass", "fern"))
    return m


def glow_cluster(caps):
    m = Mesh()
    for x, z, height, width in ((-.12, .04, .28, .105), (.105, -.06, .36, .12)):
        if caps:
            m.lathe([(height - .08, width * .86, .0, "48cfae"),
                     (height - .05, width, .0, "71edc8"),
                     (height, 0, .02, "bcffe0")], 5, x=x, z=z)
        else:
            m.lathe([(-.02, .04, .0, "91bd95"), (height - .06, .031, .0, "e2efbf")],
                    4, x=x, z=z)
    return m


def platform(kind):
    colors = {"spin": ("4388d2", "60bce6", "244989", "ffdfa2"),
              "amber": ("e27c37", "ffa749", "a54454", "feedbd"),
              "violet": ("8f4dc2", "bc79e4", "603c88", "fff0cb"),
              "red": ("d5526d", "fa87a0", "a33865", "fff0cb")}
    rim, crown, shadow, mark = colors[kind]
    m = Mesh()
    rows = [(-.324, .86, 0, "dab5ab"), (-.272, .932, 0, shadow),
            (-.126, .996, 0, rim), (-.040, .978, 0, crown),
            (0, .93, 0, crown)]
    if kind != "spin":
        # A slightly darker band inside the rim of the caps one walks on.
        band = {"amber": "ef8b3c", "violet": "a566cc", "red": "e86c89"}[kind]
        rows[-1:] = [(0, .93, 0, band), (0, .80, 0, band), (0, .77, 0, crown)]
    m.lathe(rows, 14)
    if kind == "spin":
        points = [(-.56, .006, -.54), (.52, .006, -.58), (.59, .006, -.43), (-.59, .006, -.39)]
        m.surface(points, [(0, 2, 1), (0, 3, 2)], "b7edf1")
        for x, z in ((.68, .23), (-.68, .24), (0, .66)):
            m.spot(x, z, .094, .006, mark)
    else:
        for i, (x, z, r) in enumerate(((-.48, -.36, .14), (.37, -.47, .115), (.60, .20, .10),
                                        (-.26, .40, .13), (.12, .69, .075))):
            m.spot(x, z, r, .007, mark if i % 2 else "fff5d4", 6, i)
    return m


DOME = ("ec6d96", "fba0b8", "a75080")
BONNET = ("ec7847", "ffbb6d", "b95b59")
BELL = ("955ab9", "ce8fdb", "703b94")
RED = ("e75b58", "fa8a79", "af4057")


def mushroom(m, height, radius, stem, palette, form, sides, lean, x=0, z=0):
    color, high, rim = palette
    crown = radius * (1.12 if form == 2 else .63 if form == 1 else .79)
    brim = height - crown
    m.lathe([(0, stem * 1.44, 0, "cc9b89"), (brim * .19, stem * 1.04, -lean * .72, "f2c8a6"),
             (brim * .58, stem * .78, -lean * .38, "f6dfbb"),
             (brim + .14 * radius, stem * .85, lean, "f0ceb5")],
            max(5, sides - 3), x=x, z=z)
    m.lathe([(brim + radius * .085, .04 * radius, lean, "d9ae96"),
             (brim - radius * .055, radius * .82, lean, "f1bf9f"),
             (brim + radius * .025, radius, lean, rim),
             (brim + crown * (.26 if form == 2 else .38),
              radius * (.94 if form < 2 else .81), lean * 1.03, color),
             (brim + crown * (.67 if form == 0 else .83),
              radius * (.70 if form == 0 else .52 if form == 1 else .45), lean * 1.12, high),
             (height, radius * (.30 if form == 0 else .10), lean * 1.17, high)],
            sides, x=x, z=z, squash=.94, ripple=.033, motion=("sway", "cap"))


def tall(kind):
    m = Mesh()
    palette, form, lean = {"pink": (DOME, 0, .23), "orange": (BONNET, 1, -.30),
                           "violet": (BELL, 2, .24), "red": (RED, 0, -.22)}[kind]
    mushroom(m, 3.76, 1.26, .228, palette, form, 10, lean)
    return m


def twin():
    m = Mesh()
    for x, z, h, r, stem, palette, lean in ((0, 0, 1.53, .66, .19, BELL, -.10),
                                            (.58, -.19, 1.15, .38, .118, DOME, .12),
                                            (-.46, -.28, .82, .30, .11, RED, -.10)):
        mushroom(m, h, r, stem, palette, 2 if x == 0 else 0, 6, lean, x, z)
    return m


def house():
    m = Mesh()
    mushroom(m, 3.65, 2.15, .78, RED, 0, 8, .10)
    m.panel([(-.31, .02), (.31, .02), (.31, .76), (.15, .98),
             (-.15, .98), (-.31, .76)], 1.04, "824857")
    m.panel([(.38, .93), (.72, .93), (.72, 1.33), (.38, 1.33)], 1.11, "ffe4a4")
    return m


def mother():
    m = Mesh()
    m.lathe([(-12.2, 7.1, 0, "786180"), (-2.2, 6.55, 0, "b58a91"),
             (.3, 5.89, 0, "deb098"), (4.8, 5.81, 0, "f1c6a7"),
             (10.5, 5.83, 0, "f6d9b5"), (16.3, 5.88, 0, "e9c0ac"),
             (22.1, 5.83, 0, "bd878e")], 20)
    m.lathe([(14.15, 28.40, -.05, "a3314b"), (15.15, 30, 0, "ba384f"),
             (17.4, 29.85, .10, "dd464f"), (23.6, 25.65, .28, "ef5b59"),
             (29.65, 19.5, .5, "f8736d"), (33.42, 11.2, .82, "fa9490"),
             (35, .05, 1.0, "ffc0ab")], 24, closed_foot=False)
    # Cream flecks follow each sloping cap panel, including the front of the low brim.
    for i, (angle, y, span, slope, r, bend) in enumerate((
            (-1.07, 20.2, 2.1, .67, 28.15, .18), (-.62, 25.1, 2.8, 1.01, 24.16, .33),
            (-.18, 18.8, 2.5, .69, 29.03, .14), (.37, 22.3, 2.9, .67, 26.68, .24),
            (.84, 25.5, 2.2, 1.05, 23.76, .35), (1.3, 19.65, 2.7, .67, 28.49, .17),
            (-.42, 31.05, 2.05, 2.2, 16.42, .62), (.58, 30.95, 2.3, 2.2, 16.64, .60),
            (2.4, 21.4, 2.5, .68, 27.33, .22), (-2.4, 22, 2.6, .68, 27.08, .24),
            (3.0, 28, 2.7, 1.05, 21.25, .45), (1.7, 30.9, 2.3, 2.2, 16.80, .60))):
        s, c = sin(angle), cos(angle)
        points = []
        for u, v in circle(9, i * .31):
            h = v * span * .61
            run = r - h * slope + .12
            points.append((bend + s * run + c * u * span, y + h, c * run - s * u * span))
        m.surface(points, [(0, j + 1, j) for j in range(1, len(points) - 1)], "ffddbd" if i % 2 else "fff3d7")

    door = [(-1.84, -.05), (1.84, -.05), (1.84, 2.75)]
    door += [(cos(a * pi / 8) * 1.84, 2.75 + sin(a * pi / 8) * 1.78) for a in range(1, 9)]
    m.panel(door, 5.88, "92584f")
    m.panel([(u * .87, .06 + y * .91) for u, y in door], 5.94, "cf875b")
    for i in range(5):
        x = (i - 2) * .57
        y = 2.49 + 1.58 * sqrt(1 - (x / 1.54) ** 2)
        m.panel([(x - .25, .08), (x + .25, .08), (x + .25, y - .12), (x, y), (x - .25, y - .12)],
                5.97, ("bb714c", "d99060", "d38b5a")[i % 3])
    m.panel([(.61 + dx * .19, 1.79 + dy * .19) for dx, dy in reversed(circle(8))], 6.06, "f8c358")
    for angle, y, r in WINDOWS:
        m.panel([(dx * r, y + dy * r) for dx, dy in reversed(circle(12))], 5.88, "a56756", angle)
        for u, v, w, h in ((-.095, -r * .73, .21, r * 1.46), (-r * .73, -.10, r * 1.46, .20)):
            m.panel([(u, y + v), (u + w, y + v), (u + w, y + v + h), (u, y + v + h)],
                    5.99, "a76e57", angle)
    return m


WINDOWS = [(-.62, 6.45, 1.48), (.66, 7.7, 1.44), (0, 11.1, 1.38),
           (-1.85, 8.7, 1.1), (1.85, 9.8, 1.1), (3.05, 9.3, 1.05)]


def mother_light():
    m = Mesh()
    rings = [(5.76, 19.85), (11.0, 18.66), (20.8, 16.22), (28.43, 14.16)]
    edge = circle(24)
    directions = []
    for i, (dx, dz) in enumerate(edge):
        ex, ez = edge[(i + 1) % len(edge)]
        directions.extend(((dx, dz), ((dx + ex) / 2, (dz + ez) / 2)))
    for row, ((inner, high), (outer, low)) in enumerate(zip(rings, rings[1:])):
        for i, (dx, dz) in enumerate(directions):
            ex, ez = directions[(i + 1) % len(directions)]
            d = .37 if i % 2 else 0
            e = .37 - d
            points = [(dx * inner, high + d, dz * inner), (ex * inner, high + e, ez * inner),
                      (ex * outer, low + e * .38, ez * outer), (dx * outer, low + d * .38, dz * outer)]
            colors = [rgb(("b3ffdc", "83f9cd", "6addb5")[row]).copy() for _ in points]
            for offset in (0, 2):
                colors[offset] *= .40 if i % 2 else 1
                colors[offset + 1] *= 1 if i % 2 else .40
            m.surface(points, [(0, 1, 2), (0, 2, 3)], colors)
    for angle, y, radius in WINDOWS:
        m.panel([(dx * radius * .78, y + dy * radius * .78)
                 for dx, dy in reversed(circle(12))], 5.94, "ffe89e" if y > 8 else "fff2b3", angle)
    return m


FIRST = {
    "forest_wall": (stump, 112), "forest_fern": (fern, 60),
    "forest_glow_stem": (lambda: glow_cluster(False), 28),
    "forest_glow_cap": (lambda: glow_cluster(True), 36),
    "forest_spin": (lambda: platform("spin"), 158),
}
REST = {
    "forest_stump": (lambda: stump(False), 190),
    "forest_cap_amber": (lambda: platform("amber"), 220),
    "forest_cap_violet": (lambda: platform("violet"), 220),
    "forest_cap_red": (lambda: platform("red"), 220),
    "forest_tall_pink": (lambda: tall("pink"), 200),
    "forest_tall_orange": (lambda: tall("orange"), 200),
    "forest_tall_violet": (lambda: tall("violet"), 200),
    "forest_tall_red": (lambda: tall("red"), 200),
    "forest_twin": (twin, 330), "forest_house": (house, 170),
    "forest_mother": (mother, 1050), "forest_mother_light": (mother_light, 350),
}


if __name__ == "__main__":
    # Export the named assets only. The optional folder receives the review sheets.
    names = FIRST if "--first" in sys.argv else FIRST | REST
    for stem, (make, limit) in names.items():
        name = stem + "_wdf"
        path = ROOT / "models" / (name + ".glb")
        data, _ = bake(name, make().parts, limit, "+x", keep_origin=True)
        path.write_bytes(data)
        points, colors, faces, stats = inspect_model(path, limit, authored_origin=True)
        print(f"{name:28} {stats['triangles']:4} triangles  {stats['vertices']:4} vertices")
        if "--sheets" in sys.argv:
            folder = ROOT / "build" / "wdf_review"
            folder.mkdir(exist_ok=True)
            sheet(folder / (name + ".png"), name, points, colors, faces, stats,
                  authored_origin=True, front="+z")
