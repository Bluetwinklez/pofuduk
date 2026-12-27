"""Wear pieces built face by face: an open bubble helmet, a checked deerstalker and a snail.

    python art/wear_custom.py [hat_astronaut hat_detective hat_snail]

Metres, Godot axes: y up, front -z, origin in the middle of the lower edge (the helmet: of its
collar). Colours are written as seen on screen and stored linear. Flat shaded, one mesh each.
"""

import sys
from math import cos, pi, radians, sin, sqrt
from pathlib import Path

import numpy as np

from wear_geometry import to_linear, write


class Piece:
    def __init__(self):
        self.points, self.normals, self.colors = [], [], []

    def tri(self, a, b, c, color, out):
        """One face, turned so that it looks along `out`."""
        a, b, c = (np.array(p, float) for p in (a, b, c))
        normal = np.cross(b - a, c - a)
        length = np.linalg.norm(normal)
        if length < 1e-9:
            return
        normal /= length
        if normal.dot(out) < 0:
            b, c, normal = c, b, -normal
        shade = 0.90 + 0.10 * normal[1]
        for point in (a, b, c):
            self.points.append(point)
            self.normals.append(normal)
            self.colors.append([*(np.array(color) * shade), 1.0])

    def quad(self, a, b, c, d, color, out):
        self.tri(a, b, c, color, out)
        self.tri(a, c, d, color, out)

    def strip(self, first, second, colors, inside=None, out=None):
        """Faces between two closed rings; turned away from `inside`, or along `out`."""
        count = len(first)
        for i in range(count):
            j = (i + 1) % count
            face = [first[i], first[j], second[j], second[i]]
            direction = out if out is not None else np.mean(face, axis=0) - np.array(inside)
            self.quad(*face, colors(i), direction)

    def save(self, name):
        points = np.array(self.points)
        faces = np.arange(len(points)).reshape(-1, 3)
        mesh = [points, np.array(self.normals), to_linear(np.array(self.colors)), faces]
        write(Path("models", name + ".glb"), {"Hat": mesh})
        print(name, len(faces))


def plain(color):
    return lambda _i: color


def astronaut():
    ivory, shade, teal, light = (0.97, 0.93, 0.83), (0.62, 0.60, 0.62), (0.05, 0.68, 0.72), (0.55, 0.92, 0.95)
    piece = Piece()
    centre = np.array([0.0, 0.40, 0.0])
    radius = np.array([0.565, 0.52, 0.56])
    segments = 10

    def ring(angle, scale=1.0):
        """Ring round the front axis; `angle` from the front."""
        t = radians(angle)
        return [centre + scale * radius * np.array([sin(t) * cos(2 * pi * (i + 0.5) / segments),
                sin(t) * sin(2 * pi * (i + 0.5) / segments), -cos(t)]) for i in range(segments)]

    # Outside: open in front, closed behind. A teal earpiece on each side.
    angles = [52, 76, 101, 128, 154]
    for k in range(len(angles) - 1):
        piece.strip(ring(angles[k]), ring(angles[k + 1]),
                    lambda i, band=k: teal if band == 1 and i in (4, 9) else ivory, inside=centre)
    pole = centre + np.array([0, 0, radius[2]])
    last = ring(angles[-1])
    for i in range(segments):
        piece.tri(last[i], last[(i + 1) % segments], pole, ivory, pole - centre)
    # Inside, seen past the face.
    inner = [52, 100, 145]
    for k in range(len(inner) - 1):
        a, b = ring(inner[k], 0.95), ring(inner[k + 1], 0.95)
        for i in range(segments):
            j = (i + 1) % segments
            face = [a[i], a[j], b[j], b[i]]
            piece.quad(*face, shade, centre - np.mean(face, axis=0))
    last, back = ring(inner[-1], 0.95), centre + np.array([0, 0, radius[2] * 0.95])
    for i in range(segments):
        piece.tri(last[i], last[(i + 1) % segments], back, shade, centre - back)
    # The rim of the opening.
    lip = [p + np.array([0, 0, -0.03]) for p in ring(52, 1.04)]
    piece.strip(ring(52), lip, plain(teal), out=np.array([0, 0, -1.0]))
    piece.strip(lip, ring(52, 0.95), plain(light), out=np.array([0, 0, -1.0]))
    # The collar it stands on.
    def level(y, grow):
        part = sqrt(max(0.0, 1.0 - ((y - centre[1]) / radius[1]) ** 2))
        return [np.array([grow * radius[0] * part * cos(2 * pi * i / segments), y,
                grow * radius[2] * part * sin(2 * pi * i / segments)]) for i in range(segments)]
    piece.strip(level(-0.015, 0.96), level(0.03, 1.13), plain(teal), inside=(0, 0.06, 0))
    piece.strip(level(0.03, 1.13), level(0.085, 1.01), plain(teal), inside=(0, 0.0, 0))
    piece.save("hat_astronaut")


def detective():
    tan, brown, dark, bow = (0.70, 0.50, 0.29), (0.47, 0.29, 0.16), (0.34, 0.20, 0.11), (0.55, 0.16, 0.12)
    piece = Piece()
    segments = 14

    def ring(radius, y):
        return [np.array([radius * cos(2 * pi * i / segments), y,
                radius * 0.94 * sin(2 * pi * i / segments)]) for i in range(segments)]

    # The crown, checked.
    profile = [(0.285, 0.0), (0.292, 0.085), (0.245, 0.180), (0.150, 0.250)]
    for k in range(len(profile) - 1):
        piece.strip(ring(*profile[k]), ring(*profile[k + 1]),
                    lambda i, row=k: brown if (i + row) % 2 else tan, inside=(0, 0.02, 0))
    top, last = np.array([0, 0.275, 0]), ring(*profile[-1])
    for i in range(segments):
        piece.tri(last[i], last[(i + 1) % segments], top, brown if (i + 3) % 2 else tan, (0, 1, 0))
    # A peak in front and one behind.
    for side in (-1.0, 1.0):
        steps = 6
        angles = [radians(-62 + 124 * i / steps) for i in range(steps + 1)]
        root = [np.array([0.285 * sin(a), 0.052, side * 0.27 * cos(a)]) for a in angles]
        edge = [np.array([0.245 * sin(a), 0.012 if i not in (0, steps) else 0.045,
                side * (0.285 * cos(a) + 0.175 * cos(a * 1.45))]) for i, a in enumerate(angles)]
        under = np.array([0, -0.028, 0])
        for i in range(steps):
            piece.quad(root[i], root[i + 1], edge[i + 1], edge[i], dark if i % 2 else brown, (0, 1, 0))
            piece.quad(root[i] + under, root[i + 1] + under, edge[i + 1] + under, edge[i] + under, dark, (0, -1, 0))
            piece.quad(edge[i], edge[i + 1], edge[i + 1] + under, edge[i] + under, dark,
                       (edge[i] + edge[i + 1]) * np.array([1, 0, 1]))
    # The bow of the tied ear flaps.
    knot = np.array([0, 0.295, 0])
    for side in (-1.0, 1.0):
        tip = [knot + np.array([side * 0.125, y, z]) for y, z in ((0.062, 0), (-0.004, -0.045), (-0.004, 0.045))]
        piece.tri(*tip, bow, (side, 0, 0))
        for i in range(3):
            a, b = tip[i], tip[(i + 1) % 3]
            piece.tri(knot, a, b, bow, (a + b + knot) / 3 - np.mean(tip + [knot], axis=0))
    ends = [knot + np.array(p) for p in ((0.04, 0, 0), (0, 0, -0.038), (-0.04, 0, 0), (0, 0, 0.038))]
    for i in range(4):
        for apex in (knot + np.array([0, 0.038, 0]), knot + np.array([0, -0.03, 0])):
            face = [ends[i], ends[(i + 1) % 4], apex]
            piece.tri(*face, bow, np.mean(face, axis=0) - knot)
    piece.save("hat_detective")


def snail():
    shell, rim, spiral = (1.0, 0.66, 0.25), (0.90, 0.45, 0.16), (0.55, 0.17, 0.10)
    skin, under, ink, white = (0.62, 0.84, 0.42), (0.48, 0.70, 0.32), (0.10, 0.07, 0.12), (1.0, 1.0, 0.98)
    piece = Piece()
    # The shell stands upright, its spiral turned a little to the side.
    yaw = radians(32)
    across = np.array([cos(yaw), 0, -sin(yaw)])
    front = np.array([-sin(yaw), 0, -cos(yaw)])
    up = np.array([0, 1.0, 0])
    middle = np.array([0.075, 0.265, 0.04])

    def at(u, v, w):
        return middle + across * u + up * v + front * w

    segments = 10

    def ring(radius, depth):
        return [at(radius * cos(2 * pi * i / segments), radius * sin(2 * pi * i / segments), depth)
                for i in range(segments)]

    profile = [(0.175, 0.095), (0.232, 0.045), (0.232, -0.045), (0.175, -0.095)]
    for k in range(3):
        piece.strip(ring(*profile[k]), ring(*profile[k + 1]), plain(rim if k == 1 else shell), inside=middle)
    for side in (1.0, -1.0):
        face = ring(0.175, 0.095 * side)
        for i in range(segments):
            piece.tri(face[i], face[(i + 1) % segments], at(0, 0, 0.115 * side), shell, front * side)
        # The coil: a band that winds out from the middle.
        steps = 15
        inner, outer = [], []
        for i in range(steps + 1):
            t = i / steps
            angle = 2 * pi * 2.05 * t * side - pi / 2
            radius = 0.016 + 0.182 * t
            width = 0.020 + 0.022 * t
            depth = (0.131 - 0.028 * t) * side
            inner.append(at((radius - width / 2) * cos(angle), (radius - width / 2) * sin(angle), depth))
            outer.append(at((radius + width / 2) * cos(angle), (radius + width / 2) * sin(angle), depth))
        for i in range(steps):
            piece.quad(inner[i], inner[i + 1], outer[i + 1], outer[i], spiral, front * side)
    # The animal: a soft foot along the brim with its head up at one end.
    sections = [(0.30, 0.025, 0.012, 0.030), (0.14, 0.045, 0.045, 0.085), (-0.12, 0.050, 0.050, 0.095),
                (-0.23, 0.120, 0.085, 0.085), (-0.25, 0.225, 0.062, 0.062)]
    sides = 6
    loops = [[np.array([x + (0.0 if k < 3 else h * 0.75 * cos(2 * pi * i / sides)),
              y + (h * sin(2 * pi * i / sides) if k < 3 else 0.0),
              -0.035 + d * (cos(2 * pi * i / sides) if k < 3 else sin(2 * pi * i / sides))])
              for i in range(sides)] for k, (x, y, h, d) in enumerate(sections)]
    for k in (3, 4):
        x, y, h, d = sections[k]
        loops[k] = [np.array([x - h * 0.9 * cos(2 * pi * i / sides), y, -0.035 + d * sin(2 * pi * i / sides)])
                    for i in range(sides)]
    loops[3] = [np.array([-0.23 - 0.085 * cos(2 * pi * i / sides), 0.12 + 0.02 * cos(2 * pi * i / sides),
                -0.035 - 0.085 * sin(2 * pi * i / sides)]) for i in range(sides)]
    loops[4] = [np.array([-0.245 - 0.07 * cos(2 * pi * i / sides), 0.215,
                -0.035 - 0.07 * sin(2 * pi * i / sides)]) for i in range(sides)]
    loops[2] = [np.array([-0.12, 0.050 + 0.050 * sin(2 * pi * i / sides),
                -0.035 - 0.095 * cos(2 * pi * i / sides)]) for i in range(sides)]
    for k in (0, 1):
        x, y, h, d = sections[k]
        loops[k] = [np.array([x, y + h * sin(2 * pi * i / sides), -0.035 - d * cos(2 * pi * i / sides)])
                    for i in range(sides)]
    for k in range(len(loops) - 1):
        core = (np.mean(loops[k], axis=0) + np.mean(loops[k + 1], axis=0)) / 2
        piece.strip(loops[k], loops[k + 1], lambda i: under if i in (3, 4) else skin, inside=core)
    crown = np.array([-0.248, 0.272, -0.035])
    for i in range(sides):
        face = [loops[4][i], loops[4][(i + 1) % sides], crown]
        piece.tri(*face, skin, np.mean(face, axis=0) - np.array([-0.245, 0.20, -0.035]))
    tail = np.array([0.325, 0.02, -0.035])
    for i in range(sides):
        piece.tri(loops[0][i], loops[0][(i + 1) % sides], tail, under, (1, 0, 0))
    # Two eyes on stalks.
    for side in (-1.0, 1.0):
        foot = np.array([-0.245 + 0.035 * side, 0.245, -0.055])
        eye = np.array([-0.245 + 0.075 * side, 0.355, -0.075])
        a = [foot + np.array(p) for p in ((0.016, 0, 0.009), (-0.016, 0, 0.009), (0, 0, -0.018))]
        b = [eye + np.array(p) for p in ((0.011, 0, 0.006), (-0.011, 0, 0.006), (0, 0, -0.012))]
        piece.strip(a, b, plain(skin), inside=(foot + eye) / 2)
        ends = [eye + np.array(p) for p in ((0.042, 0, 0), (0, 0, -0.042), (-0.042, 0, 0), (0, 0, 0.042))]
        for i in range(4):
            for apex, color in ((eye + np.array([0, 0.042, 0]), white), (eye + np.array([0, -0.042, 0]), white)):
                face = [ends[i], ends[(i + 1) % 4], apex]
                piece.tri(*face, color, np.mean(face, axis=0) - eye)
        piece.quad(eye + np.array([-0.014, 0, -0.045]), eye + np.array([0, 0.018, -0.042]),
                   eye + np.array([0.014, 0, -0.045]), eye + np.array([0, -0.018, -0.042]), ink, (0, 0, -1))
    piece.save("hat_snail")


BUILDERS = {"hat_astronaut": astronaut, "hat_detective": detective, "hat_snail": snail}

if __name__ == "__main__":
    for name in sys.argv[1:] or BUILDERS:
        BUILDERS[name]()
