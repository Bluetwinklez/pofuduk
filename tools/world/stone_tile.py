"""Writes the wall half (green channel) of a detail texture: big rounded stones laid on each other.
Usage: python stone_tile.py <detail.png in> <detail.png out> [columns rows seed]
The tile repeats without a seam. 0.5 means no change; the red channel (ground) stays as it is."""
import sys
import numpy as np
from PIL import Image

SCALE = 3


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def stones(size, columns, rows, seed):
    rng = np.random.default_rng(seed)
    n = size * SCALE
    y, x = np.mgrid[0:n, 0:n] / n
    centres = []
    for r in range(rows):
        for c in range(columns):
            centres.append(((c + 0.5 * (r % 2) + rng.uniform(-0.2, 0.2)) / columns,
                            (r + 0.5 + rng.uniform(-0.16, 0.16)) / rows,
                            rng.uniform(0.82, 1.2), rng.uniform(-1, 1)))
    best = np.full((n, n), 9.0)
    second = best.copy()
    low = np.zeros((n, n))
    side = np.zeros((n, n))
    tone = np.zeros((n, n))
    for cx, cy, grow, t in centres:
        dx = (x - cx + 0.5) % 1 - 0.5
        dy = (y - cy + 0.5) % 1 - 0.5
        u, v = dx * columns / grow, dy * rows / grow
        d = (np.abs(u) ** 2.5 + np.abs(v) ** 2.5) ** 0.4
        near = d < best
        second = np.where(near, best, np.minimum(second, d))
        best = np.where(near, d, best)
        low = np.where(near, v, low)
        side = np.where(near, u, side)
        tone = np.where(near, t, tone)
    gap = second - best
    body = smooth(0.02, 0.42, gap)
    value = 0.5 + 0.045 * tone + 0.05 * (body - 0.5)
    value -= 0.17 * np.clip(low, -0.7, 0.7) * (1.25 - 0.4 * body)   # lit from above, dark below
    value -= 0.03 * np.clip(side, -0.7, 0.7)
    value += 0.07 * smooth(0.10, 0.22, gap) * smooth(0.18, 0.42, -low) # a clear light on the shoulder
    value -= 0.23 * (1 - smooth(0.0, 0.2, gap))                        # the joint
    value -= 0.12 * smooth(0.46, 0.75, best)                           # corners fall back
    value = value.reshape(size, SCALE, size, SCALE).mean((1, 3))
    return np.clip(value - value.mean() + 0.5, 0, 1)


if __name__ == "__main__":
    source, target = sys.argv[1:3]
    columns, rows, seed = (int(v) for v in (sys.argv[3:6] or (3, 4, 7)))
    image = np.asarray(Image.open(source).convert("RGB")).copy()
    image[..., 1] = np.round(stones(image.shape[0], columns, rows, seed) * 255)
    Image.fromarray(image).save(target, optimize=True)
