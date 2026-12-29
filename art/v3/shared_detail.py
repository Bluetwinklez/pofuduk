from pathlib import Path
import numpy as np
from PIL import Image


def grain(rng, width, height):
    # Periodic brush strokes with two scales. Wrap the control points before filtering.
    noise = rng.normal(size=(height, width)).astype("float32")
    tile = Image.fromarray(np.tile(noise, (3, 3)))
    result = tile.resize((768, 768), Image.Resampling.BICUBIC)
    return np.asarray(result)[256:512, 256:512]


def brush(rng, width, height):
    marks = grain(rng, width, height) + 0.45 * grain(rng, width*2, height*2)
    return np.rint(128 + 14 * np.tanh(marks * 0.7)).astype("uint8")


def courses(rng, place):
    rows, cols = (5, 3) if place in ("snow", "palm", "desert") else (4, 3)
    if place == "forest":
        rows, cols = 3, 5
    y, x = np.mgrid[:256, :256] / 256
    if place == "forest":
        x, y = y, x
    u = x * cols + 0.027 * np.sin(2*np.pi*y*3)
    v = y * rows + 0.019 * np.sin(2*np.pi*x*2)
    row = np.floor(v).astype(int)
    u += (row % 2) * 0.5
    col = np.floor(u).astype(int)
    dx = np.abs(u % 1 - 0.5)
    dy = np.abs(v % 1 - 0.5)
    edge = np.maximum(dx, dy) + 0.56 * np.maximum(0, dx + dy - 0.84)
    joint = np.clip((edge - 0.445) * 24, 0, 1)
    faces = rng.uniform(-5, 5, (rows, cols))[row % rows, col % cols]
    relief = 146 + faces + 10 * (0.5 - v % 1) + grain(rng, 19, 25)*2
    return np.rint(np.clip(relief - 65*joint, 80, 160)).astype("uint8")


def generate():
    places = {
        "meadow": (34, 60), "snow": (24, 44), "forest": (30, 54),
        "desert": (26, 66), "sky": (22, 40), "lantern": (33, 52),
        "palm": (36, 62), "cave": (32, 46), "hub": (28, 56),
    }
    folder = Path(__file__).resolve().parents[2] / "textures"
    for index, (place, size) in enumerate(places.items()):
        rng = np.random.default_rng(1800 + index)
        ground = brush(rng, *size)
        if place == "desert":
            y, x = np.mgrid[:256, :256] / 256
            ripple = np.sin(2*np.pi*(5*y + 0.24*np.sin(2*np.pi*x)))
            ground = np.rint(128 + 12*ripple + (ground.astype(float)-128)*0.15).astype("uint8")
        wall = brush(rng, *reversed(size)) if place == "cave" else courses(rng, place)
        paint = Image.fromarray(np.stack([ground, wall, ground], axis=2))
        paint.save(folder / f"detail_{place}.png")


if __name__ == "__main__":
    generate()
