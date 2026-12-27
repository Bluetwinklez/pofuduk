"""Desert detail tile: red = sand ripples (ground), green = sandstone blocks (walls), 0.5 = no change."""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SIZE = 256
y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE

# One broad band per repeat along (1, 2): flat light and shade with soft edges between them.
phase = 2 * np.pi * (x + 2 * y + 0.22 * np.sin(2 * np.pi * x) + 0.06 * np.sin(2 * np.pi * (x - y)))
sand = 0.5 + 0.17 * np.tanh(2.0 * np.sin(phase)) / np.tanh(2.0)

# Five courses of two large blocks, staggered; every block has a tone of its own.
wall = np.full_like(sand, 0.29)
tones = [[0.610, 0.465], [0.440, 0.575], [0.645, 0.520], [0.420, 0.555], [0.530, 0.625]]
split = [0.52, 0.44, 0.57, 0.48, 0.54]
for row in range(5):
    along = (x + 0.25 * (row % 2) + row * 0.018) % 1
    across = np.abs((y - (row + 0.5) / 5 + 0.5) % 1 - 0.5)
    for col, (left, right) in enumerate([(0, split[row]), (split[row], 1)]):
        dist_x = np.abs(along - (left + right) / 2) - (right - left) / 2 + 0.021
        dist_y = across - 0.1 + 0.019
        rounded = (np.hypot(np.maximum(dist_x, 0), np.maximum(dist_y, 0))
                   + np.minimum(np.maximum(dist_x, dist_y), 0) - 0.012)
        blend = np.clip(0.5 - rounded / 0.011, 0, 1)
        bevel = 0.022 * np.clip(1 + rounded / 0.036, 0, 1)
        tint = tones[row][col] + bevel - 0.03 * ((y - row / 5) * 5 - 0.5)
        wall = wall * (1 - blend) + tint * blend

rgb = np.stack((sand, wall, np.full_like(sand, 0.5)), axis=-1)
Image.fromarray(np.round(rgb * 255).astype("uint8")).save(ROOT / "textures/detail_desert.png", optimize=True)
