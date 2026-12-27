"""Render a front, three-quarter and distant sheet from a baked GLB."""
import argparse
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from bake import positive_int
from validate import inspect_model, SHEET_SIZE


def font(size):
    try:
        return ImageFont.truetype("DejaVuSans.ttf", size)
    except OSError:
        return ImageFont.load_default(size=size)


PREVIEW_BACKGROUND = (237, 242, 249)
PANEL_WIDTH = 500
PANEL_HEIGHT = 600
PANEL_TOP = 118
VIEWS = [
    ("FRONT", math.pi, 0.11, 1.0),
    ("THREE-QUARTER", math.pi + 0.64, 0.32, 1.0),
    ("DISTANT", math.pi + 0.38, 0.18, 0.33),
]


def animal():
    # Preview-only original chick, 1.3 m from sole to crest.
    vertices = []
    colors = []
    faces = []

    def ellipsoid(center, radii, color, rings=3, sides=8):
        first = len(vertices)
        vertices.append(np.array(center) + [0, -radii[1], 0])
        colors.append(color)
        for ring in range(1, rings):
            pitch = math.pi * ring / rings
            for side in range(sides):
                yaw = 2 * math.pi * side / sides
                unit = np.array([math.sin(pitch) * math.cos(yaw), -math.cos(pitch), math.sin(pitch) * math.sin(yaw)])
                vertices.append(np.asarray(center) + unit * radii)
                colors.append(color)
        last = len(vertices)
        vertices.append(np.array(center) + [0, radii[1], 0])
        colors.append(color)
        for side in range(sides):
            next_side = (side + 1) % sides
            faces.append([first, first + 1 + side, first + 1 + next_side])
            faces.append([last, last - sides + next_side, last - sides + side])
        for ring in range(rings - 2):
            for side in range(sides):
                a = first + 1 + ring * sides + side
                b = first + 1 + ring * sides + (side + 1) % sides
                faces.extend([[a, b + sides, b], [a, a + sides, b + sides]])

    yellow = [1, 0.76, 0.05, 1]
    orange = [1, 0.34, 0.04, 1]
    ellipsoid([0, 0.61, 0], [0.39, 0.49, 0.32], yellow, rings=4)
    ellipsoid([0, 1.0, 0], [0.30, 0.25, 0.28], yellow)
    for side in (-1, 1):
        ellipsoid([0.23 * side, 0.09, 0.09], [0.17, 0.09, 0.22], orange)
        ellipsoid([0.39 * side, 0.61, 0], [0.14, 0.23, 0.12], yellow)
        ellipsoid([0.13 * side, 1.06, 0.25], [0.038, 0.047, 0.032], [0.1, 0.07, 0.13, 1])
    ellipsoid([0, 1.23, 0], [0.09, 0.07, 0.07], yellow)
    ellipsoid([0, 0.95, 0.31], [0.12, 0.07, 0.15], orange)
    return np.array(vertices), np.array(colors), np.array(faces)


def project(vertices, angle, elevation):
    direction = np.array([
        math.sin(angle) * math.cos(elevation), math.sin(elevation), math.cos(angle) * math.cos(elevation),
    ])
    right = np.array([math.cos(angle), 0, -math.sin(angle)])
    up = np.cross(direction, right)
    return np.c_[vertices @ right, vertices @ up, vertices @ direction]


def render_panel(vertices, colors, faces, angle, elevation, distance):
    projection = project(vertices, angle, elevation)
    planar = projection[:, :2] * [1, -1]
    low, high = planar.min(axis=0), planar.max(axis=0)
    width, height = np.maximum(high - low, 0.1)
    scale = min(442 / width, 480 / height) * distance
    pixels = (planar - (low + high) / 2) * scale + [PANEL_WIDTH / 2, 330]
    image = np.full((PANEL_HEIGHT, PANEL_WIDTH, 3), PREVIEW_BACKGROUND, dtype=float)
    depth = np.full((PANEL_HEIGHT, PANEL_WIDTH), -np.inf)
    light = np.array([math.sin(angle) - 0.4, 0.8, math.cos(angle)])
    light /= np.linalg.norm(light)
    for face in faces:
        triangle = pixels[face]
        x0, y0 = np.maximum(np.floor(triangle.min(axis=0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(triangle.max(axis=0)).astype(int), [PANEL_WIDTH - 1, PANEL_HEIGHT - 1])
        if x0 > x1 or y0 > y1:
            continue
        a, b, c = triangle
        denominator = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(denominator) < 1e-7:
            continue
        yy, xx = np.mgrid[y0:y1 + 1, x0:x1 + 1] + 0.5
        wa = ((b[1] - c[1]) * (xx - c[0]) + (c[0] - b[0]) * (yy - c[1])) / denominator
        wb = ((c[1] - a[1]) * (xx - c[0]) + (a[0] - c[0]) * (yy - c[1])) / denominator
        weights = np.stack([wa, wb, 1 - wa - wb], axis=-1)
        target = depth[y0:y1 + 1, x0:x1 + 1]
        zz = weights @ projection[face, 2]
        mask = np.all(weights >= -1e-6, axis=-1) & (zz > target)
        normal = np.cross(vertices[face[1]] - vertices[face[0]], vertices[face[2]] - vertices[face[0]])
        normal /= max(np.linalg.norm(normal), 1e-9)
        linear = np.clip((weights[mask] @ colors[face, :3]) * (0.73 + 0.27 * max(0, normal @ light)), 0, 1)
        rgb = np.where(linear <= 0.0031308, 12.92 * linear, 1.055 * linear ** (1 / 2.4) - 0.055)
        image[y0:y1 + 1, x0:x1 + 1][mask] = rgb * 255
        target[mask] = zz[mask]
    return Image.fromarray(image.astype("uint8"))


def sheet(output, name, points, colors, faces, stats, *, fitted=False, authored_origin=False, front="-z"):
    result = Image.new("RGB", SHEET_SIZE, PREVIEW_BACKGROUND)
    draw = ImageDraw.Draw(result)
    draw.text((32, 22), name, fill="#233650", font=font(30))
    x, y, z = stats["size"]
    caption = f"{stats['triangles']} / {stats['limit']} triangles   |   X {x:.2f}  Y {y:.2f}  Z {z:.2f} m"
    draw.text((32, 64), caption, fill="#52647a", font=font(17))
    reference, reference_colors, reference_faces = animal()
    if front == "-z":
        reference[:, [0, 2]] *= -1
        reference[:, 0] += points[:, 0].max() + 0.65
    else:
        reference[:, 0] += points[:, 0].min() - 0.65
    if authored_origin and not fitted:
        reference[:, 1] += min(0, points[:, 1].min())
    all_points = np.concatenate([points, reference])
    all_colors = np.concatenate([colors, reference_colors])
    all_faces = np.concatenate([faces, reference_faces + len(points)])
    for index, (title, angle, elevation, distance) in enumerate(VIEWS):
        panel_x = index * PANEL_WIDTH
        panel = render_panel(all_points, all_colors, all_faces,
                             angle + (math.pi if front == "+z" else 0), elevation, distance)
        result.paste(panel, (panel_x, PANEL_TOP))
        draw.text((panel_x + 24, 125), title, fill="#344c69", font=font(18))
        draw.text((panel_x + 24, 700), "Reference height 1.3 m", fill="#65768c", font=font(14))
    origin = "legacy placement origin" if fitted else "ground-centred origin"
    if authored_origin and not fitted:
        origin = "authored origin"
    draw.text((32, 734), f"Metres   |   Y up   |   front {front.upper()}   |   {origin}", fill="#52647a", font=font(14))
    result.save(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model", type=Path)
    parser.add_argument("--limit", type=positive_int)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--reference", type=Path)
    parser.add_argument("--authored-origin", action="store_true",
                        help="allow authored placement bounds when no reference is supplied")
    parser.add_argument("--front", choices=("+z", "-z"), default="-z")
    args = parser.parse_args()
    try:
        if args.model.resolve() == args.output.resolve():
            raise ValueError("sheet output would replace the model")
        p, c, f, stats = inspect_model(args.model, args.limit, args.reference, authored_origin=args.authored_origin)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        sheet(args.output, args.model.stem, p, c, f, stats,
              fitted=args.reference is not None, authored_origin=args.authored_origin, front=args.front)
    except (ValueError, OSError, KeyError) as err:
        parser.exit(1, f"FAIL: {err}\n")


if __name__ == "__main__":
    main()
