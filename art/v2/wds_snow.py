"""Snow level v2 scenery models (*_wds.glb), detail texture, and contact sheet.

Run from the project root without arguments:
    python art/v2/wds_snow.py
"""
from math import cos, pi, sin
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/world"))
from bake import Part, bake  # noqa: E402
from sheet import PREVIEW_BACKGROUND, animal, font, render_panel  # noqa: E402
from validate import inspect_model  # noqa: E402


# Palette swatches (sRGB hex; converted to linear on bake).
SNOW_WARM = "f6f6f4"
SNOW_WHITE = "ecf2fc"
SNOW_BLUE = "cce1f8"
SNOW_SHADE = "a9c6ee"
ICE_TOP = "8ee8ff"
ICE_LIGHT = "63d0f2"
ICE_MID = "38a4db"
ICE_DEEP = "2174ba"
ICE_BLOCK = "8fc6f2"
ICE_BLOCK_DEEP = "6aa9e4"
BOULDER = "8fb0dc"
PINE_LIGHT = "389c82"
PINE_DARK = "247566"
TRUNK = "7d5036"
LOG_LIGHT = "9c6642"
LOG_DARK = "75492e"
CABIN_WALL = "825338"
STONE_BASE = "6d7f9e"
CHIMNEY = "c94943"
DOOR_WOOD = "b5683d"
GOLD = "ffca3a"
GOLD_GLOW = "ffe66d"
GOLD_SHADE = "e09428"
ACCENT_RED = "e5484d"
CARROT = "ff8424"
COAL = "22283a"
SLATE = "394e6b"
DARK_HOLE = "1a2742"


def _to_linear(hex_color):
    rgb = np.array([int(hex_color[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], dtype=float)
    return np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)


def circle(count, phase=0.0):
    return [(sin(2 * pi * i / count + phase), cos(2 * pi * i / count + phase))
            for i in range(count)]


class Model:
    def __init__(self):
        self.parts = []

    def surface(self, points, faces, color, motion=None):
        pts = np.asarray(points, dtype=float)
        fcs = np.asarray(faces, dtype=np.int64)
        rgb = _to_linear(color)
        self.parts.append(Part(pts, np.tile(rgb, (len(pts), 1)), fcs, motion, pts))

    def solid(self, rings, color, motion=None, caps=(True, True)):
        rings = np.asarray(rings, dtype=float)
        layers, sides, _ = rings.shape
        points = rings.reshape(-1, 3)
        faces = []
        for layer in range(layers - 1):
            for i in range(sides):
                a = layer * sides + i
                b = layer * sides + (i + 1) % sides
                faces.extend(((a, b, b + sides), (a, b + sides, a + sides)))
        last = (layers - 1) * sides
        for i in range(1, sides - 1):
            if caps[0]:
                faces.append((0, i + 1, i))
            if caps[1]:
                faces.append((last, last + i, last + i + 1))
        faces = np.asarray(faces, dtype=np.int64)
        center = points.mean(axis=0)
        p0 = points[faces[:, 0]] - center
        e1 = points[faces[:, 1]] - points[faces[:, 0]]
        e2 = points[faces[:, 2]] - points[faces[:, 0]]
        if np.einsum("ij,ij->", p0, np.cross(e1, e2)) < 0:
            faces = faces[:, ::-1]
        self.surface(points, faces, color, motion)

    def lathe(self, rows, color, sides=6, x=0.0, z=0.0, flatten=1.0, phase=0.0, motion=None, wobble=None, caps=(True, True)):
        rings = []
        for r_idx, (height, radius) in enumerate(rows):
            ring = []
            for s_idx, (dx, dz) in enumerate(circle(sides, phase)):
                scale = wobble(r_idx, s_idx) if wobble else 1.0
                ring.append((x + radius * scale * dx, height, z + radius * scale * dz * flatten))
            rings.append(ring)
        self.solid(rings, color, motion, caps)

    def block(self, x, z, y0, y1, w, d, color, taper=1.0, bevel=0.0, motion=None):
        u, v = w * 0.5, d * 0.5
        if bevel > 0.0:
            cut = min(u, v) * bevel
            outline = [
                (-u + cut, -v), (u - cut, -v), (u, -v + cut), (u, v - cut),
                (u - cut, v), (-u + cut, v), (-u, v - cut), (-u, -v + cut),
            ]
        else:
            outline = [(-u, -v), (u, -v), (u, v), (-u, v)]
        self.solid([[(x + dx * s, y, z + dz * s) for dx, dz in outline]
                    for y, s in ((y0, 1.0), (y1, taper))], color, motion)

    def prism_tilted(self, foot, top, r_bot, r_top, sides, color, phase=0.0, motion=None):
        fx, fy, fz = foot
        tx, ty, tz = top
        axis = np.array([tx - fx, ty - fy, tz - fz], dtype=float)
        length = np.linalg.norm(axis)
        if length < 1e-6:
            raise ValueError("prism_tilted zero length")
        up = axis / length
        ref = np.array([1.0, 0.0, 0.0]) if abs(up[0]) < 0.8 else np.array([0.0, 0.0, 1.0])
        side_x = np.cross(up, ref)
        side_x /= np.linalg.norm(side_x)
        side_z = np.cross(side_x, up)
        pts = circle(sides, phase)
        ring_bot = [np.array(foot) + (side_x * dx + side_z * dz) * r_bot for dx, dz in pts]
        ring_top = [np.array(top) + (side_x * dx + side_z * dz) * r_top for dx, dz in pts]
        self.solid([ring_bot, ring_top], color, motion)

    def spire_crystal(self, foot, top, r_bot, r_shoulder, sides, color_bot, color_tip, phase=0.0, motion=None):
        f = np.asarray(foot, dtype=float)
        t = np.asarray(top, dtype=float)
        axis = t - f
        up = axis / np.linalg.norm(axis)
        ref = np.array([1.0, 0.0, 0.0]) if abs(up[0]) < 0.8 else np.array([0.0, 0.0, 1.0])
        sx = np.cross(up, ref)
        sx /= np.linalg.norm(sx)
        sz = np.cross(sx, up)
        pts = circle(sides, phase)
        shoulder = f + axis * 0.72
        tip = f + axis * 0.985
        r0 = [f + (sx * dx + sz * dz) * r_bot for dx, dz in pts]
        r1 = [shoulder + (sx * dx + sz * dz) * r_shoulder for dx, dz in pts]
        r2 = [tip + (sx * dx + sz * dz) * (r_shoulder * 0.14) for dx, dz in pts]
        self.solid([r0, r1], color_bot, motion)
        self.solid([r1, r2], color_tip, motion)


def build_snow_beacon():
    m = Model()
    # Stepped icy plinth base
    m.lathe([(0.0, 2.25), (1.05, 1.75)], ICE_DEEP, sides=6, phase=0.2)
    m.lathe([(0.95, 1.82), (1.30, 1.65)], SNOW_WHITE, sides=6, phase=0.2)
    # Three chunky flanking ice crystals with snow caps on outer shoulders
    buttresses = [
        ((-1.45, 0.3, 0.55), (-1.10, 5.4, 0.35), 0.72, 0.48, ICE_MID, ICE_LIGHT, True),
        ((1.48, 0.3, 0.45), (1.12, 6.2, 0.25), 0.76, 0.50, ICE_MID, ICE_TOP, True),
        ((0.0, 0.4, -1.25), (0.0, 4.8, -0.95), 0.65, 0.42, ICE_DEEP, ICE_MID, False),
    ]
    for foot, top, rb, rs, c_bot, c_tip, has_snow in buttresses:
        m.spire_crystal(foot, top, rb, rs, 4, c_bot, c_tip, phase=0.3)
        if has_snow:
            sx = foot[0] * 0.92
            sz = foot[2] * 1.05
            m.lathe([(1.55, 0.46), (2.08, 0.24)], SNOW_WHITE, sides=4, x=sx, z=sz)
    # Tall central faceted ice spire
    m.lathe([
        (0.8, 1.38), (6.0, 0.92), (11.2, 0.50),
    ], ICE_LIGHT, sides=6, phase=pi / 6,
        wobble=lambda r, s: 1.0 + 0.08 * sin(r * 2.1 + s * 1.7))
    # Golden lantern collar and two hanging lanterns
    m.lathe([(10.65, 0.56), (11.05, 0.88), (11.45, 0.52)], GOLD_SHADE, sides=6)
    for side in (-1.0, 1.0):
        # Bracket arm
        m.prism_tilted((side * 0.68, 11.05, 0.0), (side * 1.48, 11.35, 0.0), 0.09, 0.08, 3, GOLD_SHADE)
        m.prism_tilted((side * 1.48, 11.35, 0.0), (side * 1.48, 10.65, 0.0), 0.06, 0.05, 3, GOLD_SHADE)
        # Hanging glowing lantern
        lx = side * 1.48
        m.lathe([(9.85, 0.14), (10.22, 0.30), (10.60, 0.16)], GOLD_GLOW, sides=4, x=lx)
        m.lathe([(10.56, 0.36), (10.74, 0.10)], ACCENT_RED, sides=4, x=lx)
    # Pedestal cup and 3D faceted 5-pointed star on top
    m.lathe([(11.40, 0.38), (11.80, 0.44)], GOLD, sides=4)
    star_cy = 12.95
    outer_r, inner_r, depth_z = 1.32, 0.56, 0.34
    ring_pts = []
    for i in range(10):
        ang = pi * i / 5.0
        rad = outer_r if i % 2 == 0 else inner_r
        ring_pts.append((rad * sin(ang), star_cy + rad * cos(ang), 0.0))
    verts = ring_pts + [(0.0, star_cy, depth_z), (0.0, star_cy, -depth_z)]
    faces = []
    for i in range(10):
        nxt = (i + 1) % 10
        faces.append((10, nxt, i))
        faces.append((11, i, nxt))
    m.surface(verts, faces, GOLD_GLOW)
    return m


def build_snow_pine():
    m = Model()
    # Caps that sit inside the next layer are left out.
    # Visible brown trunk (stays still: motion=None)
    m.lathe([(0.0, 0.36), (1.35, 0.22)], TRUNK, sides=5, caps=(False, False))
    motion = ("sway", "crown")
    # Tier 1 (bottom, 8-sided alternating drooping boughs + thick snow)
    w_bot = lambda r, s: (1.14 if s % 2 == 0 else 0.80)
    m.lathe([(0.90, 1.48), (1.72, 0.62)], PINE_DARK, sides=8, motion=motion, wobble=w_bot, caps=(True, False))
    m.lathe([(1.20, 1.38), (1.84, 0.58)], SNOW_WHITE, sides=8, phase=0.05, motion=motion, wobble=w_bot, caps=(False, False))
    # Tier 2 (middle, 6-sided shifted phase)
    w_mid = lambda r, s: (1.12 if s % 2 == 0 else 0.82)
    m.lathe([(1.70, 1.18), (2.56, 0.44)], PINE_LIGHT, sides=6, phase=pi / 6, motion=motion, wobble=w_mid, caps=(True, False))
    m.lathe([(1.98, 1.10), (2.68, 0.42)], SNOW_WHITE, sides=6, phase=pi / 6 + 0.06, motion=motion, wobble=w_mid, caps=(False, False))
    # Tier 3 (top bough + pointed snow cap)
    m.lathe([(2.50, 0.88), (3.38, 0.26)], PINE_LIGHT, sides=6, motion=motion, wobble=w_mid, caps=(True, False))
    m.lathe([(2.80, 0.82), (4.22, 0.06)], SNOW_WARM, sides=6, motion=motion, wobble=w_mid, caps=(False, True))
    return m


def build_snow_pine_far():
    m = Model()
    m.lathe([(0.0, 0.34), (1.10, 0.22)], TRUNK, sides=3)
    m.lathe([(0.85, 1.42), (2.25, 0.65)], PINE_DARK, sides=4)
    m.lathe([(1.60, 1.16), (4.10, 0.08)], SNOW_WHITE, sides=4, phase=pi / 4)
    return m


def build_snow_arch():
    m = Model()
    # Inner width 4.4 m, pillar centers at +/-2.7 m, clear arch underside >= 3.6 m.
    reach = 2.70
    # Two stacked ice blocks per pillar with a visible joint, a snow collar at the foot.
    for side in (-1.0, 1.0):
        px = side * reach
        m.block(px, 0.0, 0.0, 0.72, 1.14, 1.20, ICE_BLOCK_DEEP)
        m.block(px, 0.0, 0.80, 1.50, 1.06, 1.12, ICE_BLOCK)
        m.lathe([(0.0, 0.90), (0.34, 0.62)], SNOW_BLUE, sides=6, x=px, flatten=1.05)

    def voussoir(a0, a1, r_in, r_out, depth, color):
        ring = []
        for ang in (a0, a1):
            cx, cy = reach * cos(ang), 1.56 + 2.44 * sin(ang)
            nx, ny = cos(ang), sin(ang)
            ring.append([(cx + nx * r, cy + ny * r, z) for r, z in
                         ((r_in, -depth), (r_out, -depth), (r_out, depth), (r_in, depth))])
        m.solid(ring, color)

    # Seven single blocks, the gaps between them are the joints.
    segs, gap = 7, 0.028
    for i in range(segs):
        a0 = pi * (1.0 - i / segs) - (gap if i else 0.0)
        a1 = pi * (1.0 - (i + 1) / segs) + (gap if i < segs - 1 else 0.0)
        voussoir(a0, a1, -0.44, 0.50, 0.46, ICE_BLOCK if i % 2 == 0 else ICE_BLOCK_DEEP)
        # A snow cap on every block of the upper part.
        if 0 < i < segs - 1:
            voussoir(a0 - 0.02, a1 + 0.02, 0.46, 0.74, 0.54, SNOW_WARM)
    for side in (-1.0, 1.0):
        m.block(side * (reach + 0.16), 0.0, 1.46, 1.66, 1.20, 1.26, SNOW_WHITE, taper=0.8)
    return m


def build_snow_cabin():
    m = Model()
    # Keep authored origin matching solid_turned(4.3, 2.7, 3.7) + roof, front +Z, windows aligned with WindowLight.
    m.block(0.0, 0.0, 0.0, 0.34, 4.30, 3.70, STONE_BASE, taper=0.98)
    m.block(0.0, 0.0, 0.32, 2.52, 3.84, 3.24, CABIN_WALL, taper=0.99)
    # Gable triangles (front and back)
    gable_front = [(-1.92, 2.50, 1.62), (1.92, 2.50, 1.62), (0.0, 4.10, 1.62)]
    gable_back = [(-1.92, 2.50, -1.62), (1.92, 2.50, -1.62), (0.0, 4.10, -1.62)]
    m.solid([gable_back, gable_front], CABIN_WALL)
    # Corner-notched horizontal log courses (front, back, left, right)
    for ly in (0.62, 1.24, 1.86, 2.40):
        for lz in (-1.62, 1.62):
            m.block(0.0, lz, ly - 0.14, ly + 0.14, 4.26, 0.30, LOG_LIGHT if ly > 1.3 else LOG_DARK)
        for lx in (-1.92, 1.92):
            m.block(lx, 0.0, ly - 0.13, ly + 0.13, 0.30, 3.66, LOG_LIGHT if ly > 1.3 else LOG_DARK)
    # Sloped timber eaves + thick overhanging snow roof
    for s in (-1.0, 1.0):
        eave_pts = [
            (s * 0.02, 4.12, -2.14), (s * 2.38, 2.26, -2.14), (s * 2.38, 2.48, -2.14), (s * 0.02, 4.34, -2.14),
        ]
        eave_front = [(x, y, 2.14) for x, y, _ in eave_pts]
        m.solid([eave_pts, eave_front], LOG_DARK)
        snow_pts = [
            (s * 0.0, 4.32, -2.22), (s * 2.42, 2.46, -2.22), (s * 2.38, 2.78, -2.22), (s * 0.0, 4.68, -2.22),
        ]
        snow_front = [(x, y, 2.22) for x, y, _ in snow_pts]
        m.solid([snow_pts, snow_front], SNOW_WARM)
    # Chimney + snow cap
    m.block(1.18, -0.82, 3.00, 4.86, 0.64, 0.64, CHIMNEY, taper=0.95)
    m.block(1.18, -0.82, 4.82, 5.14, 0.80, 0.80, SNOW_WHITE, taper=0.88)
    # Door (-X side of front wall) + curved red snow-topped hood + porch step
    m.block(-0.76, 1.72, 0.34, 1.88, 0.94, 0.24, DOOR_WOOD)
    m.block(-0.76, 1.98, 1.86, 2.12, 1.18, 0.56, ACCENT_RED, taper=0.92)
    m.block(-0.76, 1.98, 2.10, 2.26, 1.24, 0.60, SNOW_WHITE, taper=0.85)
    m.block(-0.76, 2.02, 0.0, 0.30, 1.28, 0.68, STONE_BASE, taper=0.96)
    # Lit warm windows aligned with WindowLight (front right, left/right sides, upper gable)
    for wx, wz, wy, ww, wd in (
        (0.90, 1.76, 1.55, 0.86, 0.20),
        (2.02, -0.10, 1.55, 0.20, 0.86),
        (-2.02, -0.10, 1.55, 0.20, 0.86),
        (0.00, 1.66, 3.10, 0.64, 0.18),
    ):
        m.block(wx, wz, wy - 0.38, wy + 0.38, ww, wd, GOLD_GLOW)
    return m


def build_igloo():
    m = Model()
    # Built at unit radius 1.0 (parts_snow scales by radius=2.0), origin at dome center y=0, front +Z.
    m.lathe([
        (0.0, 1.00), (0.38, 0.95), (0.76, 0.72), (1.02, 0.16),
    ], SNOW_BLUE, sides=8, wobble=lambda r, s: 1.0 + (0.02 if (r + s) % 2 == 0 else -0.02))
    # Upper snow crown cap
    m.lathe([
        (0.70, 0.76), (1.04, 0.16),
    ], SNOW_WARM, sides=8, phase=pi / 8)
    # Protruding arched tunnel on +Z
    arch_profile = [
        (-0.46, 0.0), (0.46, 0.0), (0.44, 0.34), (0.24, 0.56), (-0.24, 0.56), (-0.44, 0.34),
    ]
    m.solid([[(x, y, 0.78) for x, y in arch_profile], [(x, y, 1.32) for x, y in arch_profile]], SNOW_BLUE)
    # Outer arched snow collar
    collar_profile = [(x * 1.14, y * 1.12) for x, y in arch_profile]
    m.solid([[(x, y, 1.24) for x, y in collar_profile], [(x, y, 1.40) for x, y in collar_profile]], SNOW_WHITE)
    # Dark tunnel doorway shadow
    door_profile = [(x * 0.70, y * 0.78) for x, y in arch_profile]
    m.solid([[(x, y, 1.30) for x, y in door_profile], [(x, y, 1.41) for x, y in door_profile]], DARK_HOLE)
    return m


def build_snowman():
    m = Model()
    # Authored origin centered on body (y=0..2.65), front +Z.
    m.lathe([(0.0, 0.52), (0.22, 0.70), (0.58, 0.77), (0.94, 0.65), (1.18, 0.38)], SNOW_BLUE, sides=10)
    m.lathe([(1.12, 0.38), (1.34, 0.50), (1.60, 0.53), (1.86, 0.43), (2.04, 0.24)], SNOW_WARM, sides=10)
    # Red scarf + hanging tail
    m.lathe([(1.10, 0.46), (1.28, 0.44)], ACCENT_RED, sides=6)
    m.block(0.24, 0.36, 0.80, 1.24, 0.16, 0.14, ACCENT_RED, taper=1.15)
    # Red knit hat + pom-pom
    m.lathe([(1.92, 0.44), (2.46, 0.16)], ACCENT_RED, sides=6)
    m.lathe([(2.44, 0.14), (2.66, 0.05)], SNOW_WARM, sides=3)
    # Carrot nose pointing +Z
    m.prism_tilted((0.0, 1.56, 0.42), (0.0, 1.52, 0.84), 0.09, 0.025, 3, CARROT)
    # Coal eyes + two buttons (3-sided)
    for ex in (-0.16, 0.16):
        m.prism_tilted((ex, 1.68, 0.44), (ex, 1.76, 0.48), 0.06, 0.04, 3, COAL)
    for by in (0.64, 0.90):
        m.prism_tilted((0.0, by - 0.05, 0.68), (0.0, by + 0.05, 0.72), 0.06, 0.05, 3, COAL)
    # Brown twig arms
    for side in (-1.0, 1.0):
        m.prism_tilted((side * 0.55, 0.96, 0.0), (side * 1.12, 1.32, 0.12), 0.055, 0.035, 3, TRUNK)
    return m


def build_snow_boulder():
    m = Model()
    # Unit radius and height; parts_snow scales it. Faceted stone with a clean snow cap.
    rough = lambda r, s: 1.0 + 0.05 * sin(r * 2.3 + s * 2.9) * (1.0 if r < 3 else 0.4)
    m.lathe([(0.0, 0.74), (0.24, 0.94), (0.52, 0.90), (0.76, 0.66)], BOULDER, sides=9, wobble=rough)
    drop = lambda s: 0.07 if s % 2 else 0.0
    rings = []
    for y, radius, hang in ((0.60, 0.99, 1.0), (0.80, 0.80, 0.0), (0.97, 0.52, 0.0), (1.04, 0.16, 0.0)):
        rings.append([(radius * dx, y - drop(i) * hang, radius * dz) for i, (dx, dz) in enumerate(circle(9))])
    m.solid(rings, SNOW_WARM)
    return m


def build_snow_lamp():
    m = Model()
    m.lathe([(0.0, 0.30), (0.28, 0.22)], STONE_BASE, sides=5)
    m.lathe([(0.22, 0.11), (2.44, 0.08)], SLATE, sides=4, phase=pi / 4)
    m.lathe([(2.38, 0.14), (2.54, 0.26)], SLATE, sides=4, phase=pi / 4)
    m.lathe([(2.50, 0.22), (2.94, 0.30)], GOLD_GLOW, sides=4, phase=pi / 4)
    m.lathe([(2.92, 0.38), (3.10, 0.16)], SLATE, sides=4, phase=pi / 4)
    m.lathe([(3.06, 0.30), (3.24, 0.10)], SNOW_WARM, sides=4, phase=pi / 4)
    return m


def build_snow_crystal():
    m = Model()
    m.lathe([(0.0, 0.88), (0.32, 0.40)], SNOW_WHITE, sides=5)
    m.spire_crystal((0.0, 0.10, 0.0), (0.04, 2.75, 0.02), 0.46, 0.34, 4, ICE_MID, ICE_TOP, phase=0.2)
    m.spire_crystal((0.40, 0.08, 0.24), (0.98, 1.68, 0.55), 0.32, 0.24, 3, ICE_DEEP, ICE_LIGHT, phase=0.4)
    m.spire_crystal((-0.42, 0.08, 0.10), (-0.95, 1.42, 0.34), 0.28, 0.20, 3, ICE_DEEP, ICE_LIGHT, phase=0.8)
    return m


def write_detail_texture():
    """Soft snow wind-drifts in R and subtle facet variation in G (both centered at 0.5)."""
    size = 256
    y, x = np.mgrid[0:size, 0:size] / float(size)
    tau = 2.0 * pi
    # Soft diagonal wind-drifts (seamless periodic waves).
    drift = (
        0.48 * np.sin(tau * (x * 2.0 + y * 1.0) + 0.5 * np.sin(tau * (y * 2.0 - x * 1.0)))
        + 0.32 * np.sin(tau * (x * 3.0 - y * 2.0) + 0.4)
        + 0.20 * np.cos(tau * (x * 5.0 + y * 4.0))
    )
    red = 0.5 + 0.14 * drift
    red = np.clip(red - red.mean() + 0.5, 0.0, 1.0)
    # Subtle glacial facet sheen for walls (no dark brick lines).
    facet = (
        0.55 * np.sin(tau * (x * 2.0 - y * 3.0))
        + 0.30 * np.cos(tau * (x * 4.0 + y * 2.0) + 0.7)
        + 0.15 * np.sin(tau * (x * 6.0 - y * 5.0))
    )
    green = 0.5 + 0.12 * facet
    green = np.clip(green - green.mean() + 0.5, 0.0, 1.0)
    blue = np.full((size, size), 128, dtype=np.uint8)
    rgb = np.stack([
        np.round(red * 255.0).astype(np.uint8),
        np.round(green * 255.0).astype(np.uint8),
        blue,
    ], axis=-1)
    out = ROOT / "textures" / "detail_snow.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgb, mode="RGB").save(out, optimize=True)


def render_contact_sheet(entries):
    row_h = 360
    sheet_w = 1500
    panel_w = sheet_w // 3
    header_h = 64
    sheet_img = Image.new("RGB", (sheet_w, header_h + row_h * len(entries)), PREVIEW_BACKGROUND)
    draw = ImageDraw.Draw(sheet_img)
    draw.text((28, 18), "WD-snow models (*_wds.glb)   |   front +Z   |   scale chick 1.3 m",
              fill="#233650", font=font(24))
    ref_p, ref_c, ref_f = animal()
    views = [("FRONT", pi + pi, 0.11, 1.0), ("3/4", pi + pi + 0.64, 0.32, 1.0), ("FAR", pi + pi + 0.38, 0.18, 0.33)]
    for idx, (name, p, c, f, stats, keep_origin) in enumerate(entries):
        y0 = header_h + idx * row_h
        ref = ref_p.copy()
        ref[:, 0] += p[:, 0].min() - 0.65
        if keep_origin:
            ref[:, 1] += min(0.0, float(p[:, 1].min()))
        all_p = np.concatenate([p, ref])
        all_c = np.concatenate([c, ref_c])
        all_f = np.concatenate([f, ref_f + len(p)])
        for v_idx, (label, ang, elev, dist) in enumerate(views):
            panel = render_panel(all_p, all_c, all_f, ang, elev, dist)
            panel = panel.resize((panel_w, row_h - 44), Image.Resampling.BILINEAR)
            sheet_img.paste(panel, (v_idx * panel_w, y0 + 36))
            draw.text((v_idx * panel_w + 18, y0 + 40), label, fill="#344c69", font=font(14))
        sx, sy, sz = stats["size"]
        title = f"{name}   {stats['triangles']}/{stats['limit']} tris   |   {sx:.2f} x {sy:.2f} x {sz:.2f} m"
        draw.text((24, y0 + 8), title, fill="#233650", font=font(18))
    out = ROOT / "build" / "wds_sheet.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet_img.save(out)
    print(f"sheet: {out}")


MODELS = {
    "snow_beacon_wds": (build_snow_beacon, 420, False, False),
    "snow_pine_wds": (build_snow_pine, 165, False, False),
    "snow_pine_far_wds": (build_snow_pine_far, 36, True, False),
    "snow_arch_wds": (build_snow_arch, 260, False, False),
    "snow_cabin_wds": (build_snow_cabin, 400, False, True),
    "igloo_wds": (build_igloo, 180, False, True),
    "snowman_wds": (build_snowman, 340, False, True),
    "snow_lamp_wds": (build_snow_lamp, 100, False, False),
    "snow_crystal_wds": (build_snow_crystal, 75, False, False),
    "snow_boulder_wds": (build_snow_boulder, 140, False, False),
}


def main():
    models_dir = ROOT / "models"
    models_dir.mkdir(parents=True, exist_ok=True)
    write_detail_texture()
    sheet_entries = []
    for name, (builder, limit, is_far, keep_origin) in MODELS.items():
        model = builder()
        raw, stats = bake(name, model.parts, limit, "+x", far=is_far, keep_origin=keep_origin)
        out_path = models_dir / f"{name}.glb"
        out_path.write_bytes(raw)
        if is_far:
            # Validate far model alpha == 1.0 even though filename ends with _wds rather than _far.
            p, c, f, vstats = inspect_model(out_path, limit, authored_origin=keep_origin)
            if not np.allclose(c[:, 3], 1.0, atol=1e-5):
                raise ValueError(f"{name}: far model alpha must be 1.0")
        else:
            p, c, f, vstats = inspect_model(out_path, limit, authored_origin=keep_origin)
        print(f"{name}: {vstats['triangles']} tris, {vstats['vertices']} verts, size={vstats['size']}, alpha={vstats['alpha']}")
        sheet_entries.append((name, p, c, f, vstats, keep_origin))
    render_contact_sheet(sheet_entries)


if __name__ == "__main__":
    main()
