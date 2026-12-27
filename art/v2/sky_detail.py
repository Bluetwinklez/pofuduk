"""Paint the red ground channel of the sky detail atlas, leaving the wall relief intact."""

from pathlib import Path

import numpy as np
from PIL import Image

ATLAS = Path(__file__).resolve().parents[2] / "textures/detail_sky.png"


def smooth(low, high, value):
    share = np.clip((value - low) / (high - low), 0.0, 1.0)
    return share * share * (3.0 - 2.0 * share)


def courtyard(width, height):
    y, x = np.mgrid[0:height, 0:width].astype(float)
    x = (x + 0.5) * 3 / width
    y = (y + 0.5) * 2 / height
    distance = np.full_like(x, np.inf)
    tone = np.zeros_like(x)
    variation = ((0.01, -0.027, 0.051), (-0.035, 0.043, 0.0))
    for row in range(-1, 3):
        for column in range(3):
            u = (x - column - 0.5 - 0.5 * (row % 2) + 1.5) % 3 - 1.5
            v = y - row - 0.5
            # Metre-scale slabs with broad, rounded bevels and no fine grain.
            corner = 0.12
            dx, dy = abs(u) - 0.5 + corner, abs(v) - 0.5 + corner
            slab = np.hypot(np.maximum(dx, 0), np.maximum(dy, 0))
            slab += np.minimum(np.maximum(dx, dy), 0) - corner
            tone = np.where(slab < distance, variation[row % 2][column], tone)
            distance = np.minimum(distance, slab)
    bevel = smooth(0.0, 0.105, -distance)
    return 0.245 + bevel * (0.307 + tone)


if __name__ == "__main__":
    detail = np.array(Image.open(ATLAS))
    height, width = detail.shape[:2]
    detail[:, :, 0] = np.rint(courtyard(width, height) * 255).astype(np.uint8)
    Image.fromarray(detail).save(ATLAS)
