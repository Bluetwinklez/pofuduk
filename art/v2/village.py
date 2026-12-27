"""Village scenery. Dimensions are metres, with +Z toward the viewer."""
from math import cos, pi, sin
from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/world"))
from bake import Part, bake


STONE = "ab8f83"
IVORY = "ffe7bc"
WOOD = "834e37"
GOLD = "ffbb42"
CORAL = "c95740"
NAVY = "233c60"
BLUE = "426eaa"
CREAM = "fff2d3"


def circle(count, phase=0):
    return [(sin(2 * pi * i / count + phase), cos(2 * pi * i / count + phase))
            for i in range(count)]


class Model:
    def __init__(self):
        self.parts = []

    def surface(self, points, faces, color, motion=None):
        points = np.asarray(points)
        rgb = np.array([int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)])
        # The swatches are sRGB. The exported vertex colours are linear.
        rgb = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
        self.parts.append(Part(points, np.tile(rgb, (len(points), 1)), np.asarray(faces), motion, points))

    def quad(self, points, color):
        self.surface(points, [(0, 1, 2), (0, 2, 3)], color)

    def solid(self, rings, color, motion=None):
        rings = np.asarray(rings)
        layers, sides, _ = rings.shape
        points = rings.reshape(-1, 3)
        faces = []
        for layer in range(layers - 1):
            for i in range(sides):
                a = layer * sides + i
                b = layer * sides + (i + 1) % sides
                faces.extend(((a, b, b + sides), (a, b + sides, a + sides)))
        for i in range(1, sides - 1):
            last = (layers - 1) * sides
            faces.extend(((0, i + 1, i), (last, last + i, last + i + 1)))
        faces = np.array(faces)
        # Choose outward winding from the signed volume of the closed shell.
        a, b, c = points[faces].transpose(1, 0, 2)
        if np.einsum("ij,ij->", a, np.cross(b, c)) < 0:
            faces = faces[:, ::-1]
        self.surface(points, faces, color, motion)

    def lathe(self, rows, color, sides=8, x=0, z=0, flatten=1.0, phase=0.0, motion=None):
        self.solid([[(x + radius * dx, height, z + radius * dz * flatten)
                     for dx, dz in circle(sides, phase)] for height, radius in rows], color, motion)

    def block(self, x, z, y0, y1, w, d, color, taper=1.0, bevel=0.0):
        u, v = w / 2, d / 2
        if bevel:
            cut = min(u, v) * bevel
            outline = [(-u + cut, -v), (u - cut, -v), (u, -v + cut), (u, v - cut),
                       (u - cut, v), (-u + cut, v), (-u, v - cut), (-u, -v + cut)]
        else:
            outline = [(-u, -v), (u, -v), (u, v), (-u, v)]
        self.solid([[(x + dx * scale, y, z + dz * scale) for dx, dz in outline]
                    for y, scale in ((y0, 1), (y1, taper))], color)

    def badge(self, outline, back, front, color):
        self.solid([[(x, y, z) for x, y in outline] for z in (back, front)], color)

    def disc(self, x, y, back, front, radius, color, sides=8):
        self.badge([(x + dx * radius, y + dy * radius) for dx, dy in circle(sides)], back, front, color)

    def arch_panel(self, x, y, width, spring, back, front, color):
        r = width / 2
        outline = [(x - r, y), (x + r, y)]
        outline += [(x + r * cos(pi * i / 6), y + spring + r * sin(pi * i / 6)) for i in range(7)]
        self.badge(outline, back, front, color)


GATE_THEMES = {
    # Wall, alternating voussoirs, inner reveal, plinth.
    "meadow": ("c59d6b", "f4cd94", "bc8e60", "8a798f"),
    "snow": ("528ec5", "8cd9f6", "4782b6", "536cae"),
    "forest": ("cb9775", "f2c59a", "b68061", "91727d"),
    "desert": ("d88e55", "ffc183", "bc7848", "ad6c57"),
    "sky": ("a39bd4", "dfcdf7", "9184bd", "8374b5"),
    "lantern": ("aa443e", "e78663", "9a4b43", "695383"),
}


def gate_wall(m, theme):
    stone, trim, reveal, foot = GATE_THEMES[theme]
    # Left to right, from the foot of one post to the foot of the other.
    opening = [(-1.55, 0), (-1.55, .28), (-1.55, 1.62)]
    frame = [(-1.82, 0), (-1.82, .28), (-1.86, 1.62)]
    outside = [(-2.05, 0), (-2.05, .28), (-2.00, 1.62)]
    roof_rise = 1.48 if theme in ("forest", "desert", "lantern") else 1.64
    for i in range(1, 8):
        angle = pi * (1 - i / 8)
        opening.append((1.55 * cos(angle), 1.62 + 1.23 * sin(angle)))
        frame.append((1.86 * cos(angle), 1.62 + 1.50 * sin(angle)))
        outside.append((2.00 * cos(angle), 1.62 + roof_rise * sin(angle) ** .47))
    for profile in (opening, frame, outside):
        profile.extend([(-x, y) for x, y in profile[2::-1]])

    inside = [(x, y, .36) for x, y in opening]
    rim = [(x, y, .60) for x, y in frame]
    front = [(x, y, .47) for x, y in outside]
    cave = [(x * 1.01, y, -.41) for x, y in opening]
    back = [(x, y, -.66) for x, y in outside]
    for i in range(len(front) - 1):
        j = i + 1
        base = i in (0, len(front) - 2)
        m.quad([inside[i], inside[j], rim[j], rim[i]], foot if base else (stone if i % 2 else trim))
        m.quad([rim[i], rim[j], front[j], front[i]], foot if base else stone)
        m.quad([cave[i], cave[j], inside[j], inside[i]], reveal)
        m.quad([front[i], front[j], back[j], back[i]], foot if base else stone)
        m.surface([(0, 1.58, -.66), back[i], back[j]], [(0, 1, 2)], reveal)
    m.surface([(0, 1.58, -.66), back[-1], back[0]], [(0, 1, 2)], reveal)
    m.quad([back[0], back[-1], (1.56, 0, -.41), (-1.56, 0, -.41)], foot)
    m.block(0, -.59, 0, .27, 4.12, .21, foot, .98)
    gate_rear(m, opening, back, stone, trim, foot)
    if theme in ("desert", "lantern"):
        for x in (-1.80, 1.80):
            m.block(x, -.02, 1.49, 1.74, .56, 1.24, "3aafa2" if theme == "desert" else "da6552", .96)


def gate_rear(m, opening, back, stone, trim, foot):
    # A shallow stone frame in the same profile and colours as the front.
    border = [(x, y, -.735) for x, y in opening]
    for i in range(len(back) - 1):
        j = i + 1
        tone = foot if i in (0, len(back) - 2) else (stone if i % 2 else trim)
        m.quad([back[i], back[j], border[j], border[i]], tone)

    # Horizontal courses follow the opening. The original backing shows in the fine joints.
    left = [(x, y) for x, y in opening if x < 0] + [(0, max(y for _, y in opening))]
    ranges = ((.23, .82), (.855, 1.42), (1.455, 2.04), (2.075, 2.52), (2.555, left[-1][1]))
    for i, (low, high) in enumerate(ranges):
        levels = [low] + [y for _, y in left if low < y < high] + [high]
        widths = -np.interp(levels, [y for _, y in left], [x for x, _ in left])
        # Extend just under the raised frame and stop at the peak.
        half = [(w + .025, y, -.70) for w, y in zip(widths, levels)]
        rgb = [int(stone[j:j + 2], 16) for j in (0, 2, 4)]
        tone = "".join(f"{round(v * (0.87 + 0.035 * (i % 3))):02x}" for v in rgb)
        for (a, y0, z), (b, y1, _) in zip(half, half[1:]):
            m.quad([(-a, y0, z), (-b, y1, z), (b, y1, z), (a, y0, z)], tone)


def foliage(m):
    # A continuous vine, with leaf tips breaking the outline on both sides.
    centers = [(-1.91, .18), (-1.83, .65), (-1.86, 1.29), (-1.81, 1.89), (-1.71, 2.48),
               (-1.28, 2.89), (-.67, 3.16), (0, 3.25), (.66, 3.15), (1.24, 2.93),
               (1.69, 2.54), (1.81, 1.90), (1.87, 1.31), (1.83, .74), (1.92, .25)]
    rings = []
    for i, (x, y) in enumerate(centers):
        dx, dy = np.subtract(centers[min(i + 1, len(centers) - 1)], centers[max(i - 1, 0)])
        length = (dx * dx + dy * dy) ** .5
        radius = .19 if i in (0, 14) else .27 + .035 * sin(i * 2.1)
        rings.append([(x - dy / length * radius * u, y + dx / length * radius * u, .50 + .29 * v)
                      for u, v in circle(5)])
    m.solid(rings, "548938")
    for i, (x, y) in enumerate(centers[1:-1]):
        side = -1 if x < 0 else 1
        tail = (x + side * (.41 if i % 2 else .47), y + .12 + .22 * sin(i * 1.8), .71)
        points = [(x - .24, y - .13, .67), (x + .06, y - .25, .83), tail,
                  (x + .03, y + .18, .73), (x + side * .10, y - .02, .99)]
        if side < 0:
            points.reverse()
            points = points[1:] + points[:1]
        # Both broad leaf faces fold along the raised central vein.
        m.surface(points, [(4, 0, 1), (4, 1, 2), (4, 2, 3), (4, 3, 0)],
                  ("6cab40", "83b948", "467f37")[i % 3])
    blooms = [(-1.90, .57, .29, "f78eac"), (-1.82, 1.83, .32, "faabcf"),
              (-1.17, 2.96, .35, "ffcf5c"), (.37, 3.20, .33, "f585ae"),
              (1.57, 2.58, .29, "fff3cb"), (1.91, 1.13, .31, "ffb5cd")]
    for x, y, radius, tint in blooms:
        points = [(x, y, 1.16)]
        for i, (dx, dy) in enumerate(circle(15, x)):
            reach = radius * (.60 if i % 3 == 0 else 1.0)
            points.append((x + reach * dx, y + reach * dy, .94 if i % 3 == 0 else .99))
        m.surface(points, [(0, i % 15 + 1, i) for i in range(1, 16)], tint)
        m.surface([(x, y, 1.17)] + [(x + .11 * dx, y + .11 * dy, 1.11) for dx, dy in circle(6)],
                  [(0, i % 6 + 1, i) for i in range(1, 7)], GOLD)


def snow_cap(m):
    rows = []
    for x, bottom, crown in ((-2.32, 2.66, 2.87), (-1.92, 2.49, 3.13), (-1.40, 2.73, 3.34),
                             (-.82, 2.91, 3.49), (-.26, 2.86, 3.53), (.34, 3.01, 3.53),
                             (.95, 2.83, 3.44), (1.52, 2.62, 3.25), (1.97, 2.53, 3.08), (2.31, 2.62, 2.84)):
        rows.append([(x, bottom, -.43), (x, bottom, .70), (x, bottom + .13, .96),
                     (x, crown - .09, .86), (x, crown, .45), (x, crown - .09, -.40)])
    m.solid(rows, "e2efff")
    for x, y, length, width in ((-2.02, 2.68, .53, .28), (-1.51, 2.81, .37, .20), (-.91, 3.02, .47, .20),
                                 (.82, 2.91, .34, .17), (1.45, 2.79, .54, .29), (1.97, 2.70, .37, .23)):
        m.solid([[(x + dx * width, y, .76 + dz * .20) for dx, dz in circle(3)],
                 [(x + .05 + dx * .013, y - length, .80 + dz * .016) for dx, dz in circle(3)]], "9bddfc")
    for x, z, height, radius in ((-1.96, .52, .46, .43), (-1.60, .69, .27, .26),
                                 (1.62, .57, .33, .29), (1.95, .61, .52, .47)):
        m.lathe([(0, radius), (height * .58, radius * .87), (height, radius * .39)],
                "edf6ff", 5, x, z)


def mushroom_roof(m):
    rows = []
    for x, base, top in ((-2.36, 2.50, 2.64), (-1.99, 2.49, 2.97), (-1.42, 2.59, 3.20),
                         (-.72, 2.70, 3.33), (0, 2.73, 3.37), (.73, 2.70, 3.33),
                         (1.45, 2.59, 3.20), (2.00, 2.49, 2.97), (2.36, 2.50, 2.64)):
        rows.append([(x, base + .07, -.58), (x, base, .79), (x, base + .11, 1.07),
                     (x, top - .08, .86), (x, top, .37), (x, top - .11, -.51)])
    m.solid(rows, "df4144")
    for a, b in zip(rows, rows[1:]):
        m.quad([(x, y - .013, z + .009) for x, y, z in (a[1], b[1], b[2], a[2])], "ef9667")
    for i in range(1, 7):
        # Fold each spot onto the sloping brim, using the same two edges as the cap.
        a, b = np.array(rows[i]), np.array(rows[i + 1])
        band = 3 if i % 3 == 0 else 2
        points = []
        for dx, dy in [(0, 0)] + circle(7):
            u, v = .49 + .34 * dx, .53 + .32 * dy
            low = a[band] * (1 - u) + b[band] * u
            high = a[band + 1] * (1 - u) + b[band + 1] * u
            points.append(low * (1 - v) + high * v + [0, 0, .025])
        m.surface(points, [(0, j % 7 + 1, j) for j in range(1, 8)], "ffdec0")
    for x, scale in ((-1.97, 1.0), (2.00, .84)):
        m.lathe([(0, .20 * scale), (.66 * scale, .15 * scale)], CREAM, 5, x, .64)
        m.lathe([(.50 * scale, .41 * scale), (.69 * scale, .46 * scale),
                 (1.02 * scale, .18 * scale), (1.06 * scale, .08 * scale)], "ed7058", 7, x, .64)
        m.disc(x + .07, .76 * scale, .98, 1.03, .095 * scale, CREAM, 5)


def sandstone(m):
    m.block(0, .06, 2.89, 3.07, 3.76, 1.17, "fabc7a", .96)
    m.block(0, .07, 3.06, 3.17, 3.16, 1.17, "3aafa2", .97)
    m.block(0, .04, 3.16, 3.29, 2.74, 1.12, "f4a864", .95)
    m.block(0, .03, 3.28, 3.37, 1.65, 1.04, "ffd098", .95)
    for x, height in ((-1.94, 2.96), (1.96, 2.75)):
        m.lathe([(.19, .35), (1.92, .29), (height - .12, .32)], "eda46a", 6, x, .32)
        shards = [(x - .35, height - .23), (x + .34, height - .23), (x + .31, height - .06),
                  (x + .08, height - .11), (x - .04, height + .10), (x - .30, height + .03)]
        # The sloping split face is supported by the shaft behind it.
        m.surface([(px, py, .64) for px, py in shards],
                  [(0, 1, 3), (1, 2, 3), (0, 3, 4), (0, 4, 5)], "ffd19a")
    x = 1.92
    m.lathe([(0, .19), (1.14, .19), (1.33, .13)], "4e9942", 6, x, .72)
    for side, y in ((-1, .55), (1, .43)):
        rows = []
        for dx, dy, slide, rise in ((.04, .09, 0, .11), (.28, .14, .08, .08),
                                    (.35, .32, .105, .02), (.35, .49, .065, 0)):
            rows.append([(x + side * (dx + u * slide), y + dy + u * rise, .73 + .11 * v)
                         for u, v in circle(4)])
        m.solid(rows, "68b74e")


def cloud_towers(m):
    for x in (-1.89, 1.89):
        m.lathe([(.18, .42), (.44, .36), (2.86, .37), (2.96, .44)], "b2a1e2", 6, x, .38)
        m.lathe([(2.93, .45), (3.03, .43), (3.53, .027)], "ffbe48", 6, x, .38)
        for width, height, bottom, z, tint in ((.17, .37, 2.15, .762, "e79259"),
                                               (.106, .29, 2.20, .768, "ffda73")):
            outline = [(x - width, bottom, z), (x + width, bottom, z),
                       (x + width, bottom + height * .70, z), (x, bottom + height, z),
                       (x - width, bottom + height * .70, z)]
            m.surface(outline, [(0, 1, 2), (0, 2, 3), (0, 3, 4)], tint)
        for off, y, radius in ((-.25, .44, .33), (.23, .51, .36), (.01, .73, .37)):
            m.lathe([(.02, radius), (y * .66, radius * .94), (y, radius * .37)],
                    "eee6ff" if off else "faf4ff", 5, x + off, .66, phase=pi / 5)


def torii(m):
    rows = []
    for x, y in ((-2.46, 3.43), (-2.32, 3.26), (-1.89, 3.15), (-1.31, 3.09),
                 (0, 3.09), (1.31, 3.09), (1.89, 3.15), (2.32, 3.26), (2.46, 3.43)):
        rows.append([(x, y - .16, -.55), (x, y - .16, .64), (x, y - .05, .83),
                     (x, y + .10, .79), (x, y + .10, -.62)])
    m.solid(rows, "d8433f")
    m.block(0, -.08, 2.83, 3.00, 3.92, 1.25, "b83539", .97)
    for x in (-1.97, 1.97):
        m.lathe([(2.40, .060), (3.15, .060)], "6e3c40", 3, x, .82)
        m.lathe([(1.80, .12), (1.99, .31), (2.26, .32), (2.45, .15)], "ffcf5d", 6, x, .82)
        m.lathe([(1.71, .10), (1.84, .15)], "c45339", 4, x, .82)
        m.lathe([(2.42, .17), (2.50, .14)], "b64c37", 4, x, .82)


def gate(theme):
    m = Model()
    gate_wall(m, theme)
    {"meadow": foliage, "snow": snow_cap, "forest": mushroom_roof, "desert": sandstone,
     "sky": cloud_towers, "lantern": torii}[theme](m)
    return m



def cottage(far=False):
    m = Model()
    m.lathe([(0, 1.95), (.27, 1.95)], STONE, 7)
    m.lathe([(.22, 1.95), (2.29, 1.91)], CREAM, 7)
    m.lathe([(2.25, 2.55), (2.41, 2.40), (3, 1.65), (3.75, .72)], "d88444", 7)
    m.block(1.03, -.15, 3.02, 3.75, .60, .55, CORAL, .92)
    m.arch_panel(0, .10, 1.10, 1.09, 1.64, 1.94, WOOD)
    if far:
        return m
    m.lathe([(2.71, 2.06), (2.79, 1.96)], "efac5d", 7)

    m.block(1.03, -.15, 3.65, 3.75, .74, .66, "edab72", .96)
    m.disc(.33, .88, 1.92, 2.03, .084, GOLD, 6)
    for x in (-1.07, 1.07):
        m.arch_panel(x, .94, .70, .31, 1.15, 1.57, WOOD)
        m.arch_panel(x, 1.02, .48, .24, 1.55, 1.62, GOLD)
        m.block(x, 1.46, .75, 1.00, .86, .40, CORAL, 1.09)
        for offset, tint in ((-.20, "f47f81"), (.20, "ffb6a6")):
            m.disc(x + offset, 1.01 + abs(offset) * .15, 1.57, 1.68, .13, tint, 5)
    return m


def fountain():
    m = Model()
    m.lathe([(0, 2.20), (.12, 2.19), (.28, 1.99)], "bd9d86", 14)
    m.lathe([(.24, 1.98), (.36, 2.08)], IVORY, 14)
    # Closed annular rim with a centre opening for the existing water.
    rings = [[(dx * r, y, dz * r) for r, y in ((1.82, .35), (2.08, .35), (2.19, .58), (2.12, .60), (1.88, .60))] for dx, dz in circle(14)]
    for i, here in enumerate(rings):
        m.solid([here, rings[(i + 1) % len(rings)]], CORAL if i % 2 else "db835d")
    m.lathe([(.43, .83), (.62, .86), (1.13, .71), (1.52, .76)], "c19b83", 10)
    m.lathe([(1.46, .75), (1.61, .87), (1.72, .90)], IVORY, 12)
    m.lathe([(1.65, .31), (1.89, .23), (2.12, .33), (2.28, .18)], IVORY, 8)
    return m


def stall():
    m = Model()
    m.block(0, .19, 0, .86, 4.10, 2.06, WOOD, .96, .18)
    m.block(0, .43, .85, 1.00, 4.12, 1.55, "c78755", .98, .12)
    m.block(0, -.72, .90, 2.70, 3.90, .25, "bb8053")
    m.block(0, -.55, 1.49, 1.59, 3.73, .52, "d39a62")
    for x in (-1.89, 1.89):
        m.block(x, .88, .93, 2.65, .22, .22, WOOD, .94)
        m.block(x, .14, .95, 2.55, .22, 1.79, WOOD, .96)
    for i in range(6):
        x = (i - 2.5) * .7
        outline = [(x - .35, 2.54), (x - .22, 2.45), (x + .22, 2.45),
                   (x + .35, 2.54), (x + .35, 2.67), (x - .35, 2.67)]
        m.solid([[(px, py + dy, z) for px, py in outline] for z, dy in ((-1.20, .66), (.95, .04), (1.22, -.04))],
                CORAL if i % 2 == 0 else CREAM)
    return m


def tent():
    m = Model()
    m.lathe([(0, 1.93), (1.95, 1.95)], "6677b7", 14)
    for i in range(14):
        xy = circle(14)
        a, b = xy[i], xy[(i + 1) % 14]
        rows = []
        for y, radius in ((1.94, 2.27), (2.14, 2.12), (2.76, 1.46), (3.80, .27), (3.99, .25)):
            rows.append([(radius * a[0], y, radius * a[1]), (radius * b[0], y, radius * b[1])])
        color = "7c76be" if i % 2 else CREAM
        # Canopy strips meet at their radial seams.
        for low, high in zip(rows, rows[1:]):
            m.parts.append(Part(np.array(low + high), np.tile(np.array(
                [int(color[j:j+2], 16) / 255 for j in (0, 2, 4)]), (4, 1)),
                np.array([(0, 1, 2), (1, 3, 2)]), None, None))
    m.arch_panel(0, 0, 1.90, .92, 1.95, 1.98, NAVY)
    for x in (-.69, .69):
        m.lathe([(0, .27), (.76, .16), (1.76, .35)], CREAM, 5, x, 2.04, .54)
        m.lathe([(.72, .22), (.87, .24)], GOLD, 5, x, 2.04, .62)
    m.lathe([(3.82, .23), (3.98, .22), (4.09, .27), (4.23, .13)], GOLD, 7)
    return m


def lamp():
    m = Model()
    m.lathe([(0, .32), (.27, .24)], STONE, 6)
    m.lathe([(.21, .18), (2.40, .12)], NAVY, 6)
    m.lathe([(2.30, .15), (2.48, .30)], WOOD, 6)
    m.lathe([(2.43, .24), (2.91, .34)], "ffdb80", 6)
    for x, z in circle(6):
        m.block(x * .24, z * .24, 2.43, 2.91, .074, .074, WOOD, 1.20)
    m.lathe([(2.89, .39), (3.01, .37), (3.23, .11)], CORAL, 6)
    return m


def board(goals=False):
    m = Model()
    # Clear of the papers and their text, which reach 1.58 to each side.
    for x in (-1.78, 1.78):
        m.block(x, 0, 0, 3.35, .40, .46, WOOD, .88)
    # The row of stamps lies low on the goal board: its lower rail must stay under it.
    low = .22 if goals else .60
    m.block(0, -.085, low - .05, 3.24, 3.88, .26, WOOD, .97, .12)
    m.block(0, .025, low + .07, 3.03, 3.39, .09, "946343" if goals else NAVY, 1, .10)
    for y in (low, 3.12):
        m.block(0, .05, y, y + .16, 3.89, .38, "bd7d49", .99, .20)
    cap = [(-1.97, 3.21), (0, 3.52), (1.97, 3.21), (1.89, 3.35), (0, 3.72), (-1.89, 3.35)]
    # The two sloped caps share one ridge.
    m.badge([cap[i] for i in (0, 1, 4, 5)], -.27, .27, BLUE if goals else CORAL)
    m.badge([cap[i] for i in (1, 2, 3, 4)], -.27, .27, BLUE if goals else CORAL)
    return m


def hedge():
    m = Model()
    for x, y, radius in ((-.0, .86, 1.09), (-1.13, .75, .92), (1.13, .76, .92)):
        m.lathe([(0, radius * .88), (.30, radius), (y - .13, radius * .82), (y, radius * .44)],
                "548c39" if x else "71a541", 6, x, flatten=.34, phase=pi / 6)
    return m


def flowers():
    m = Model()
    for x, z, y, color in ((-.34, .10, .40, "f07677"), (.0, -.20, .55, "ffb799"), (.34, .07, .35, "ed6788")):
        m.lathe([(0, .035), (y, .031)], "529344", 3, x, z, motion=("sway", "flowers"))
        for i, (dx, dz) in enumerate(circle(5)):
            m.lathe([(y - .025, .07), (y + .035, .102)], color if i % 3 else "ffaeaa",
                    4, x + dx * .10, z + dz * .10, motion=("sway", "flowers"))
        m.lathe([(y + .025, .078), (y + .06, .06)], GOLD, 5, x, z, motion=("sway", "flowers"))
    return m


def horizon():
    m = Model()
    # Island and silhouettes are positioned relative to the island directly below the mill.
    for x, y, z, radius in ((0, 0, 0, 10), (-24, -1, 13, 7), (23, -1, 8, 8),
                            (-49, -4, 30, 8), (52, -4, 28, 8), (-72, -5, 62, 8), (75, -5, 64, 8)):
        m.lathe([(y - 6, radius * .24), (y - 2, radius * .84), (y - .7, radius)], "8baccb", 8, x, z, .62)
        m.lathe([(y - .72, radius), (y, radius * .90)], "87bc9a", 8, x, z, .62)
    pale, light = "8eb1d8", "b7d1eb"
    # The centre island carries the mill. Each flanking island has a single signature.
    m.lathe([(0, 2.1), (6.5, 1.55)], pale, 7)
    m.lathe([(6.4, 2.05), (8.9, .18)], light, 7)
    for i in range(4):
        angle = .58 + pi * i / 2
        c, s = cos(angle), sin(angle)
        panel = [(u*c - v*s, 6.15 + u*s + v*c) for u,v in ((.40,-.30),(5.9,-.62),(5.7,.64),(.4,.33))]
        m.badge(panel, 1.53, 1.78, light)
    # Oak and ice beacon
    m.lathe([(-5, 1.35), (-.8, .98)], pale, 6, -72, 62)
    m.lathe([(-1.7, 2.1), (-.4, 4.35), (1.7, 4.0), (3.25, 2.1)], light, 7, -72, 62)
    m.lathe([(-4, 2.5), (-1.0, 1.85), (4.2, .46)], pale, 5, -49, 30)
    m.disc(-49, 4.7, 30.0, 30.38, .77, light, 7)
    # Mother mushroom and stepped sun gate
    m.lathe([(-1, 1.41), (2.22, 1.06)], pale, 6, -24, 13)
    m.lathe([(1.55, 2.21), (2.31, 3.36), (3.86, 2.41), (4.45, .83)], light, 7, -24, 13)
    for side in (-1, 1):
        m.block(23 + side * 1.89, 8, -1, 2.31, 1.75, 2.15, pale, .89)
    m.block(23, 8, 1.90, 3.04, 5.75, 2.15, pale, .92)
    m.block(23, 8, 3.04, 4.11, 4.27, 2.14, light, .88)
    m.disc(23, 3.09, 9.1, 9.32, 1.03, light, 8)
    # Keep and pagoda
    for off, height in ((-2.4, 2.9), (0, 4.5), (2.4, 2.3)):
        m.lathe([(-4, 1.28), (height - 2, 1.18)], pale, 6, 52 + off, 28)
        m.lathe([(height - 2.2, 1.52), (height, .10)], light, 6, 52 + off, 28)
    m.lathe([(-5, 2.1), (1.8, 1.68)], pale, 6, 75, 64)
    for y, radius in ((-3.0, 3.40), (-.47, 2.80), (1.83, 2.23)):
        m.lathe([(y, radius), (y + .36, radius * .74), (y + 1.3, radius * .38)], light, 4, 75, 64, phase=pi/4)
    return m


MODELS = {
    **{f"village_gate_{name}": (lambda theme=name: gate(theme), 500) for name in GATE_THEMES},
    "village_cottage": (cottage, 420),
    "village_cottage_far": (lambda: cottage(far=True), 160),
    "village_fountain": (fountain, 560),
    "village_stall": (stall, 390),
    "village_tent": (tent, 450),
    "village_lamp": (lamp, 230),
    "village_board": (board, 170),
    "village_goals": (lambda: board(goals=True), 170),
    "village_hedge": (hedge, 215),
    "village_flowers": (flowers, 310),
    "village_horizon": (horizon, 1530),
}


if __name__ == "__main__":
    for name, (make, limit) in MODELS.items():
        raw, stats = bake(name, make().parts, limit, "+x", far=name.endswith("_far") or
                          name == "village_horizon", keep_origin=True)
        (ROOT / "models" / f"{name}.glb").write_bytes(raw)
        print(name, stats["triangles"])
