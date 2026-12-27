"""Build the repeating moss and wall detail for Fener Vadisi."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/world"))
from stone_tile import SCALE, smooth


def wall(size, columns=3, rows=4, seed=3149):
    rng = np.random.default_rng(seed)
    n = size * SCALE
    y, x = np.mgrid[0:n, 0:n] / n
    best = np.full((n, n), np.inf)
    second = best.copy()
    height = np.zeros_like(y)
    shade = np.zeros_like(y)
    for row in range(rows):
        for col in range(columns):
            cx = (col + 0.5 * (row % 2) + rng.uniform(-0.23, 0.23)) / columns
            cy = (row + 0.5 + rng.uniform(-0.18, 0.18)) / rows
            scale = rng.uniform(0.73, 1.25)
            u = ((x - cx + 0.5) % 1 - 0.5) * columns / scale
            v = ((y - cy + 0.5) % 1 - 0.5) * rows / scale
            distance = (abs(u) ** 2.4 + abs(v) ** 2.4) ** (1 / 2.4)
            take = distance < best
            second = np.where(take, best, np.minimum(second, distance))
            best = np.minimum(best, distance)
            height = np.where(take, -v, height)
            shade = np.where(take, rng.uniform(-0.055, 0.055), shade)
    gap = second - best
    body = smooth(0.0, 0.085, gap)
    shoulder = smooth(0.04, 0.24, height) * (1 - smooth(0.32, 0.68, height))
    value = 0.5 + shade * body + 0.10 * shoulder * body
    value -= 0.075 * (1 - smooth(0.004, 0.060, gap))
    value -= 0.050 * smooth(0.05, 0.55, -height) * body
    return value.reshape(size, SCALE, size, SCALE).mean((1, 3))


def moss(size):
    y, x = np.mgrid[0:size, 0:size] * (2 * np.pi / size)
    # Periodic brush shapes with broad soft edges and a little variation inside each patch.
    u = x + 0.43 * np.sin(y - 0.7)
    v = y + 0.37 * np.cos(x + 0.4)
    shapes = 0.55 * np.cos(u + v) + 0.32 * np.sin(2 * u - v) + 0.13 * np.cos(u - 2 * v)
    patches = smooth(-0.65, 0.68, shapes)
    grain = np.cos(3 * u + v + 0.32 * np.sin(v))
    return 0.19 + 0.62 * patches + 0.027 * grain


if __name__ == "__main__":
    size = 256
    detail = np.stack((moss(size), wall(size), np.full((size, size), 0.5)), axis=2)
    Image.fromarray(np.rint(detail * 255).astype(np.uint8)).save(ROOT / "textures/detail_lantern.png")
