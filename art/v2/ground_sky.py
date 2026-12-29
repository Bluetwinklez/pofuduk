"""Paints the ground details and the sky clouds of the game by code alone (numpy + Pillow, fixed
seeds, no input picture). Run from anywhere:  python art/v2/ground_sky.py [name ...]

textures/detail_<place>.png: red = ground, green = wall, 0.5 = no change (shaders/world_grass.gdshader).
textures/clouds.png: red = light on the clouds, green = how much cloud; wraps sideways.
textures/cloud_sea.png: the same seen from above, repeats both ways (shaders/sky.gdshader)."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/world"))
sys.path.insert(0, str(ROOT / "art/v2"))
from stone_tile import stones
from sky_detail import courtyard

SIZE = 256
BIG = 3  # drawn larger, then scaled down, for smooth edges


def periodic_blur(a, s):
    f = np.fft.fft2(a)
    y = np.fft.fftfreq(a.shape[0])[:, None]
    x = np.fft.fftfreq(a.shape[1])[None]
    return np.fft.ifft2(f * np.exp(-2 * (np.pi * s) ** 2 * (x * x + y * y))).real


def level(a, wide, spread):
    """Large blotches out (they would show the repetition), no single loud spot, mean 0.5."""
    d = a - periodic_blur(a, wide)
    d = np.tanh(d / d.std() * 0.7)
    d -= d.mean()
    return np.clip(0.5 + d / d.std() * spread, 0, 1)


def shapes(seed, cells, draw_one, ground):
    """One shape group per cell of a jittered grid, drawn so that it wraps at every edge."""
    rng = np.random.default_rng(seed)
    n = SIZE * BIG
    canvas = Image.new("L", (n, n), ground)
    pen = ImageDraw.Draw(canvas)
    spots = [((c + 0.5 * (r % 2) + rng.uniform(-0.32, 0.32)) * n / cells,
              (r + 0.5 + rng.uniform(-0.32, 0.32)) * n / cells) for r in range(cells) for c in range(cells)]
    for i in rng.permutation(len(spots)):
        for polygon, tone in draw_one(rng, n / cells):
            for dx in (-n, 0, n):
                for dy in (-n, 0, n):
                    pen.polygon([(spots[i][0] + px + dx, spots[i][1] + py + dy) for px, py in polygon], fill=int(tone))
    return np.asarray(canvas.resize((SIZE, SIZE), Image.LANCZOS)).astype(float) / 255


def leaf(angle, long, wide, bend=0.0, foot=(0.0, 0.0)):
    """A pointed leaf: its two halves, so that one can be a little lighter."""
    t = np.linspace(0, 1, 12)
    along = np.array([np.sin(angle), -np.cos(angle)])
    across = np.array([np.cos(angle), np.sin(angle)])
    spine = np.array(foot) + np.outer(t * long, along) + np.outer(bend * long * t * t, across)
    half = np.outer(wide * np.sin(np.pi * np.clip(t * 0.86 + 0.07, 0, 1)) * (1 - t ** 3), across)
    return [np.vstack([spine, (spine + half)[::-1]]), np.vstack([spine, (spine - half)[::-1]])]


def grass(rng, cell):
    """A tuft of blades fanning out from one foot."""
    turn = rng.uniform(-0.5, 0.5)
    base = rng.uniform(105, 165)
    out = []
    count = rng.integers(4, 7)
    for k in range(count):
        angle = turn + (k / (count - 1) - 0.5) * 2.3 + rng.uniform(-0.18, 0.18)
        a, b = leaf(angle, cell * rng.uniform(0.62, 0.95), cell * rng.uniform(0.08, 0.12),
                    rng.uniform(-0.2, 0.2), (0.0, cell * 0.3))
        tone = base + rng.uniform(-28, 40)
        out += [(a, tone + 28), (b, tone - 22)]
    return out


def clover(rng, cell):
    """Small round-leaved plants of the forest floor."""
    turn = rng.uniform(0, 2 * np.pi)
    base = rng.uniform(100, 180)
    lobes = int(rng.integers(3, 6))
    reach = cell * rng.uniform(0.34, 0.54)
    out = []
    for k in range(lobes):
        a = turn + 2 * np.pi * k / lobes
        t = np.linspace(0, 2 * np.pi, 20)
        along, across = reach * 0.5 * (1 + np.cos(t)), reach * 0.36 * np.sin(t) * (0.55 + 0.45 * (1 + np.cos(t)) / 2)
        points = np.stack([along * np.cos(a) - across * np.sin(a), along * np.sin(a) + across * np.cos(a)], 1)
        out.append((points, base + rng.uniform(-18, 30)))
    dot = np.linspace(0, 2 * np.pi, 10)
    out.append((np.stack([np.cos(dot), np.sin(dot)], 1) * cell * 0.08, base + 60))
    return out


def dabs(rng, cell):
    """Soft brush dabs of a mown lawn: a few short strokes side by side."""
    base = rng.uniform(70, 185)
    lean = rng.uniform(-0.9, 0.9)
    out = []
    for k in range(5):
        foot = (cell * (rng.uniform(-0.45, 0.45)), cell * (rng.uniform(-0.1, 0.55)))
        a, b = leaf(lean + rng.uniform(-0.3, 0.3), cell * rng.uniform(0.45, 0.75), cell * rng.uniform(0.09, 0.14),
                    rng.uniform(-0.15, 0.15), foot)
        tone = base + rng.uniform(-30, 45)
        out += [(a, tone + 12), (b, tone - 12)]
    return out


def save_rgb(path, red, green, blue):
    channels = [np.broadcast_to(np.rint(np.asarray(c) * 255), red.shape) for c in (red, green, blue)]
    Image.fromarray(np.dstack(channels).astype(np.uint8)).save(path)


def wall(columns, rows, seed, spread):
    """The big rounded stones of tools/world/stone_tile.py."""
    w = stones(SIZE, columns, rows, seed)
    return w if spread is None else np.clip(0.5 + (w - w.mean()) / w.std() * spread, 0, 1)


# ground: painter, seed, cells per side; wall: columns, rows, seed, spread (None: as stone_tile gives it)
PLACES = {
    "meadow": (grass, 2612, 9, (3, 4, 7, None)),
    "forest": (clover, 4177, 10, (2, 3, 11, None)),
    "village": (dabs, 5903, 10, (3, 4, 19, None)),
}


def sky():
    """Bulut Satosu: the courtyard slabs of sky_detail.py, and faint stones on the walls."""
    ground = courtyard(SIZE, SIZE)
    save_rgb(ROOT / "textures/detail_sky.png", ground, wall(3, 4, 29, 12.2 / 255), 128 / 255)


def detail(place):
    painter, seed, cells, stone = PLACES[place]
    ground = level(shapes(seed, cells, painter, 92), 16, 0.17)
    save_rgb(ROOT / ("textures/detail_%s.png" % place), ground, wall(*stone), 0.0)


# ---------------------------------------------------------------- clouds

W, H = 1024, 640
LIGHT = np.array([-0.52, -0.66, 0.54])  # from the upper left, toward the viewer
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def puff(light, cover, cx, cy, r, floor, tall, shade, lift):
    """One round ball of a cloud, cut flat at `floor`, wrapping sideways. Painted flat: the tone grows
    with the height in the cloud, a bright crescent on the upper left, a soft shade opposite."""
    h, w = light.shape
    x = np.arange(int(cx - r - 2), int(cx + r + 3))
    y = np.arange(max(int(cy - r - 2), 0), min(int(min(cy + r, floor) + 3), h))
    if not len(y):
        return
    u = (x[None] - cx) / r
    v = (y[:, None] - cy) / r
    d = np.hypot(u, v)
    edge = np.clip((1 - d) * r + 0.5, 0, 1) * np.clip(floor - y[:, None] + 0.5, 0, 1)
    up = smooth(0.0, 0.85, (floor - y[:, None]) / tall)
    tone = shade + lift * up * np.ones_like(u)
    crescent = smooth(-0.04, 0.04, np.hypot(u - 0.17, v - 0.22) - 0.86)
    tone += crescent * (0.10 + 0.17 * up)
    tone -= 0.12 * smooth(0.15, 1.1, u * 0.6 + v * 0.8)
    where = np.ix_(y, x % w)
    light[where] = light[where] * (1 - edge) + np.clip(tone, 0, 1) * edge
    cover[where] = cover[where] + edge * (1 - cover[where])


def cloud(rng, light, cover, cx, floor, wide, tall, shade, lift):
    """A heap of balls: a few large ones make the crown, small ones fringe them and the foot."""
    balls = []
    crown = max(int(wide / tall * 2.6), 3)
    for k in range(crown):
        t = (k + 0.5) / crown * 2 - 1
        r = tall * rng.uniform(0.21, 0.31) * (1 - 0.35 * t * t)
        top = tall * (1 - 0.55 * t * t) * rng.uniform(0.72, 1.0)
        x = cx + t * wide * 0.42 + rng.uniform(-0.05, 0.05) * wide
        y = floor - top + r
        balls.append((x, y, r))
        balls.append((cx + t * wide * 0.40, floor - top * 0.45, r * rng.uniform(0.9, 1.3)))
        for _ in range(4):  # bumps on the outline
            a = rng.uniform(-2.9, -0.25)
            balls.append((x + np.cos(a) * r * 0.82, y + np.sin(a) * r * 0.82, r * rng.uniform(0.32, 0.52)))
    foot = max(int(wide / tall * 3.5), 5)
    for k in range(foot):
        t = (k + 0.5) / foot * 2 - 1
        r = tall * rng.uniform(0.13, 0.24) * (1 - 0.45 * t * t)
        balls.append((cx + t * wide * 0.52, floor - r * rng.uniform(0.25, 0.75), r))
    for x, y, r in sorted(balls, key=lambda b: b[1] + b[2] * 0.6):
        puff(light, cover, x, y, r, floor, tall, shade + rng.uniform(-0.04, 0.04), lift)


def clouds():
    rng = np.random.default_rng(8231)
    k = 2
    light = np.full((H * k, W * k), 0.6)
    cover = np.zeros_like(light)
    # far to near: (centre x, flat base y, width, height, shade tone, light step)
    heaps = [(330, 428, 230, 170, 0.34, 0.42), (760, 420, 200, 150, 0.36, 0.40), (1010, 440, 200, 210, 0.36, 0.60),
             (80, 446, 300, 300, 0.34, 0.66), (520, 452, 330, 330, 0.34, 0.64), (820, 462, 290, 310, 0.36, 0.64),
             (270, 455, 210, 235, 0.38, 0.60), (665, 478, 250, 150, 0.22, 0.64), (135, 484, 180, 90, 0.20, 0.55),
             (930, 488, 230, 110, 0.30, 0.68), (415, 492, 250, 105, 0.38, 0.62), (200, 528, 270, 72, 0.44, 0.56),
             (595, 512, 190, 54, 0.24, 0.50), (810, 538, 130, 36, 0.44, 0.52), (385, 548, 100, 28, 0.55, 0.44),
             (50, 512, 110, 32, 0.40, 0.45)]
    for cx, floor, wide, tall, shade, lift in heaps:
        cloud(rng, light, cover, cx * k, floor * k, wide * k, tall * k, shade, lift)
    # Where no cloud is, the light holds the average, so that filtering at the rim stays clean.
    light = np.where(cover > 0.004, light, 0.72)
    size = (W, H)
    red = Image.fromarray((np.clip(light, 0, 1) * 255).astype(np.uint8)).resize(size, Image.LANCZOS)
    green = Image.fromarray((np.clip(cover, 0, 1) * 255).astype(np.uint8)).resize(size, Image.LANCZOS)
    Image.merge("RGB", (red, green, Image.new("L", size, 0))).save(ROOT / "textures/clouds.png", optimize=True)


def cloud_sea():
    rng = np.random.default_rng(1907)
    n = SIZE * BIG
    y, x = np.mgrid[0:n, 0:n] / n
    height = np.zeros((n, n))
    facing = np.full((n, n), LIGHT[2] * 0.55)
    for r in range(6):
        for c in range(6):
            cx = (c + 0.5 * (r % 2) + rng.uniform(-0.4, 0.4)) / 6
            cy = (r + 0.5 + rng.uniform(-0.4, 0.4)) / 6
            big = rng.uniform(0.058, 0.118)
            balls = [(cx, cy, big)]
            for i in range(5):
                a = rng.uniform(0, 2 * np.pi)
                balls.append((cx + np.cos(a) * big * 0.85, cy + np.sin(a) * big * 0.85, big * rng.uniform(0.35, 0.6)))
            for bx, by, radius in balls:
                u = ((x - bx + 0.5) % 1 - 0.5) / radius
                v = ((y - by + 0.5) % 1 - 0.5) / radius
                z = np.sqrt(np.clip(1 - u * u - v * v, 0, None))
                top = z * radius
                higher = top > height
                height = np.where(higher, top, height)
                facing = np.where(higher, u * LIGHT[0] + v * LIGHT[1] + z * LIGHT[2], facing)
    cover = smooth(0.0, 0.035, periodic_blur(height, 5.0 * BIG))
    light = smooth(-0.35, 1.0, facing) * (0.72 + 0.28 * smooth(0.0, 0.09, height))
    light = periodic_blur(light, 1.2 * BIG)

    def down(a):
        return a.reshape(SIZE, BIG, SIZE, BIG).mean((1, 3))

    light, cover = down(light), down(cover)
    light = np.clip(0.66 + (light - light.mean()) / light.std() * 0.21, 0, 1)
    save_rgb(ROOT / "textures/cloud_sea.png", light, cover, 0.0)


if __name__ == "__main__":
    for name in sys.argv[1:] or list(PLACES) + ["sky", "clouds", "cloud_sea"]:
        detail(name) if name in PLACES else {"sky": sky, "clouds": clouds, "cloud_sea": cloud_sea}[name]()
        print("painted", name)
