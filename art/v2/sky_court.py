"""Castle and standard in metres, with their fronts toward +Z."""

from math import cos, pi, sin
from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/world"))
from bake import Part, bake

CREAM = "f6dfd1"
IVORY = "fff0d8"
LILAC = "c7b3d6"
SHADOW = "a28ebd"
BLUE = "5285d8"
CORAL = "d96888"
GOLD = "ffcb63"


def circle(sides):
    return [(sin(2 * pi * i / sides), cos(2 * pi * i / sides)) for i in range(sides)]


class Court:
    def __init__(self):
        self.parts = []

    def surface(self, points, faces, tint, motion=None):
        points = np.asarray(points, dtype=float)
        rgb = np.array([int(tint[i:i + 2], 16) / 255 for i in (0, 2, 4)])
        rgb = np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055) ** 2.4)
        self.parts.append(Part(points, np.tile(rgb, (len(points), 1)), np.asarray(faces), motion, points))

    def shell(self, rings, tint, caps=(True, True)):
        points = np.concatenate(rings)
        sides = len(rings[0])
        faces = []
        for row in range(len(rings) - 1):
            for i in range(sides):
                a, b = row * sides + i, row * sides + (i + 1) % sides
                faces.extend(((a, b, b + sides), (a, b + sides, a + sides)))
        last = len(points) - sides
        for i in range(1, sides - 1):
            faces.extend(((0, i + 1, i), (last, last + i, last + i + 1)))
        faces = np.asarray(faces)
        a, b, c = points[faces].transpose(1, 0, 2)
        if np.sum(a * np.cross(b, c)) < 0:
            faces = faces[:, ::-1]
        if not all(caps):
            side_faces = 2 * sides * (len(rings) - 1)
            ends = faces[side_faces:].reshape(-1, 2, 3)
            faces = np.concatenate([faces[:side_faces], ends[:, np.asarray(caps)].reshape(-1, 3)])
        self.surface(points, faces, tint)

    def shaft(self, x, z, rows, tint, sides=14, caps=(True, True)):
        self.shell([[(x + dx * r, y, z + dz * r) for dx, dz in circle(sides)]
                    for y, r in rows], tint, caps)

    def block(self, x, z, base, top, width, depth, tint, bevel=0):
        u, v = width / 2, depth / 2
        outline = [(-u, -v), (u, -v), (u, v), (-u, v)]
        if bevel:
            q = min(u, v) * bevel
            outline = [(-u + q, -v), (u - q, -v), (u, -v + q), (u, v - q),
                       (u - q, v), (-u + q, v), (-u, v - q), (-u, -v + q)]
        self.shell([[(x + dx, y, z + dz) for dx, dz in outline] for y in (base, top)], tint)

    def panel(self, outline, z, tint):
        # Convex plaques sit flush against the wall.
        self.surface([(x, y, z) for x, y in outline],
                     [(0, i, i + 1) for i in range(1, len(outline) - 1)], tint)

    def arch(self, x, base, spring, radius, z, tint):
        profile = [(x - radius, base), (x + radius, base)]
        profile += [(x + radius * cos(pi * i / 8), spring + radius * sin(pi * i / 8))
                    for i in range(9)]
        self.panel(profile, z, tint)

    def cone(self, x, z, y, radius, height, tint, sides):
        self.shaft(x, z, [(y, radius * .97), (y + .12, radius),
                           (y + height * .34, radius * .68),
                           (y + height, radius * .075)], tint, sides)
        self.shaft(x, z, [(y + height - .05, radius * .10), (y + height + .24, radius * .055)],
                   GOLD, 6)


def keep():
    court = Court()
    # The gatehouse follows the front and deck of the existing box.
    court.block(0, -3.60, 0, 8.40, 14.60, 8.40, "dfc5df")
    court.block(0, -3.60, .04, .45, 14.72, 8.49, SHADOW)
    court.block(0, -3.60, 7.17, 7.52, 14.92, 8.62, CREAM, .05)
    for i in range(7):
        court.block((i - 3) * 2.02, .54, 7.52, 8.42, 1.20, .52, IVORY)
    court.arch(0, .03, 3.64, 2.89, .62, IVORY)
    court.arch(0, .06, 3.60, 2.48, .64, "88709d")
    court.arch(0, .10, 3.55, 2.22, .66, "d79846")
    for i in range(-4, 5):
        x = i * .49
        head = 3.55 + (2.17 ** 2 - x ** 2) ** .5
        court.block(x, .66, .15, head - .10, .105, .10, "ffe79e")
    for y in (1.27, 3.17):
        court.block(0, .69, y, y + .19, 4.40, .12, "ffc85c")
    for i in range(7):
        lo, hi = pi * (i + .035) / 7, pi * (i + .965) / 7
        stone = [(2.49 * cos(lo), 3.60 + 2.49 * sin(lo)),
                 (2.89 * cos(lo), 3.64 + 2.89 * sin(lo)),
                 (2.89 * cos(hi), 3.64 + 2.89 * sin(hi)),
                 (2.49 * cos(hi), 3.60 + 2.49 * sin(hi))]
        court.panel(stone, .67, "f5d6ce" if i % 2 else IVORY)
    for x in (-5.15, 5.15):
        court.arch(x, 2.13, 3.22, .40, .616, "a18bbb")
        court.panel([(x - .51, 2.05), (x + .51, 2.05), (x + .51, 2.24), (x - .51, 2.24)],
                    .626, IVORY)
    for sign in (-1, 1):
        x = sign * 9
        court.shaft(x, -3.24, [(0, 2.90), (16, 2.90)], CREAM)
        court.shaft(x, -3.24, [(.02, 3), (.48, 3), (.64, 2.9)], LILAC, caps=(True, False))
        court.shaft(x, -3.24, [(15.14, 2.9), (15.65, 3.12), (16, 3.12)], IVORY, caps=(False, False))
        court.cone(x, -3.24, 16, 3.46, 4.75 if sign < 0 else 5.6, CORAL if sign < 0 else BLUE, 10)
        court.arch(x, 11.10, 12.00, .39, -.324, SHADOW)
    # The high crown rises behind the gate parapet, at the rear of the arena.
    court.shaft(-1.10, -3.85, [(8.35, 3.65), (18.12, 3.65)], CREAM, 12)
    court.shaft(-1.10, -3.85, [(17.7, 3.69), (18.24, 3.96)], IVORY, 12, caps=(True, False))
    court.cone(-1.10, -3.85, 18.24, 4.38, 5.54, GOLD, 12)
    for angle in (-.51, .51):
        x, z = -1.10 + 3.72 * sin(angle), -3.85 + 3.72 * cos(angle)
        y = 16.60
        def banner_point(u, v, depth):
            return (x + u * cos(angle) + depth * sin(angle), y + v,
                    z - u * sin(angle) + depth * cos(angle))
        drape = [(-.72, 0), (-.72, -3.96), (0, -4.64), (.72, -3.96), (.72, 0)]
        court.surface([banner_point(u, v, lift) for (u, v), lift in zip(drape, (.01, .07, .14, .07, .01))],
                      [(0, 1, 2), (0, 2, 4), (2, 3, 4)], BLUE)
        emblem = [(0, -1.51), (.27, -1.19), (0, -.86), (-.27, -1.19)]
        court.surface([banner_point(u, v, .08) for u, v in emblem], [(0, 1, 2), (0, 2, 3)], IVORY)
        court.surface([banner_point(u, v, .03) for u, v in [(-.82, -.04), (.82, -.04), (.82, .09), (-.82, .09)]],
                      [(0, 1, 2), (0, 2, 3)], GOLD)
    return court


def turret():
    court = Court()
    court.shaft(0, 0, [(0, 1.05), (4.00, 1.05)], CREAM)
    court.shaft(0, 0, [(.02, 1.13), (.38, 1.051)], LILAC)
    court.shaft(0, 0, [(3.67, 1.051), (4, 1.16)], IVORY)
    court.cone(0, 0, 4, 1.22, 1.63, BLUE, 9)
    court.arch(0, 2.11, 2.65, .19, 1.054, SHADOW)
    return court


def standard():
    court = Court()
    court.shaft(0, 0, [(0, .21), (.20, .21), (.29, .12)], LILAC, 6)
    court.shaft(0, 0, [(.25, .064), (3.49, .053)], IVORY, 6)
    court.shaft(0, 0, [(3.41, .11), (3.58, .068)], GOLD, 6)
    # Folded cloth and stitched lozenge share the same weight range.
    columns = [(0.04, 0, 3.27, 2.40), (.48, .062, 3.26, 2.38),
               (.94, .123, 3.19, 2.36), (1.40, .103, 3.17, 2.30)]
    points = [(x, y, z) for x, z, hi, lo in columns for y in (lo, hi)]
    # Two tips share a single notch, edged by the front and rear cloth.
    points += [(1.52, 2.72, .069), (1.86, 3.13, .010), (1.86, 2.28, .010)]
    faces = [(i, i + 2, i + 1) for i in range(0, 6, 2)]
    faces += [(i + 1, i + 2, i + 3) for i in range(0, 6, 2)]
    faces += [(6, 8, 7), (7, 8, 9), (6, 10, 8)]
    mark = [(.72, 2.80, .094), (.94, 2.59, .123), (1.16, 2.80, .114), (.94, 3.03, .123)]
    for sign in (1, -1):
        cloth = [(x, y, z + sign * .012) for x, y, z in points]
        crest = [(x, y, z + sign * .017) for x, y, z in mark]
        # Both sets have the same pinned left edge and free right edge.
        start = len(cloth)
        cloth += crest
        front = faces + [(start, start + 1, start + 3), (start + 1, start + 2, start + 3)]
        if sign < 0:
            front = [face[::-1] for face in front]
        court.surface(cloth, front[:-2], BLUE, ("cloth", "cloth"))
        court.surface(cloth, front[-2:], IVORY, ("cloth", "cloth"))
    return court


if __name__ == "__main__":
    for name, make, limit in (("sky_royal_keep", keep, 1200), ("sky_watch_tower", turret, 280),
                              ("sky_court_standard", standard, 150)):
        data, stats = bake(name, make().parts, limit, "-x", keep_origin=True)
        (ROOT / "models" / f"{name}.glb").write_bytes(data)
        print(name, stats)
