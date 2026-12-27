"""Check baked geometry, vertex colours, budgets and optional presentation sheet."""
import argparse
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image

from bake import (AREA_EPSILON, STILL_ALPHA, WALL_ALPHA, WIND, array, flatten, limit_for,
                  positive_int, read_glb, scene_bounds)

SHEET_SIZE = (1500, 760)
TOLERANCE = 1e-5


def require(ok, message):
    if not ok:
        raise ValueError(message)


def inspect_model(path, limit=None, reference=None, *, authored_origin=False):
    budget = limit_for(path.stem, limit)
    doc, blob = read_glb(path)
    require(len(doc["meshes"]) == len(doc["nodes"]) == 1, "expected one mesh and one node")
    require(len(doc["meshes"][0]["primitives"]) == 1, "expected one primitive")
    require(not any(doc.get(key) for key in ("textures", "images", "animations", "skins", "cameras")),
            "static untextured model required")
    node = doc["nodes"][0]
    require(node.get("mesh") == 0 and doc["scenes"][doc.get("scene", 0)].get("nodes") == [0],
            "the scene must directly contain the mesh node")
    require(not any(key in node for key in ("translation", "rotation", "scale", "matrix", "children")),
            "node must have an identity transform")
    require(len(doc["materials"]) == 1, "expected one material")
    material = doc["materials"][0]
    require(material.get("alphaMode", "OPAQUE") == "OPAQUE" and
            material["pbrMetallicRoughness"].get("baseColorFactor") == [1, 1, 1, 1],
            "use a white opaque material to preserve vertex RGB and metadata")
    primitive = doc["meshes"][0]["primitives"][0]
    require(primitive.get("mode", 4) == 4 and primitive.get("material") == 0, "expected opaque triangles")
    attrs = primitive["attributes"]
    require(set(attrs) == {"POSITION", "NORMAL", "COLOR_0"}, "expected positions, normals and vertex colours")
    points = array(doc, blob, attrs["POSITION"])
    normals = array(doc, blob, attrs["NORMAL"])
    colors = array(doc, blob, attrs["COLOR_0"])
    indices = array(doc, blob, primitive["indices"])
    require(indices.shape[1] == 1 and np.issubdtype(indices.dtype, np.unsignedinteger)
            and len(indices) % 3 == 0, "expected unsigned triangle indices")
    faces = indices.reshape(-1, 3).astype(np.int64)
    require(points.shape == normals.shape == (len(points), 3) and colors.shape == (len(points), 4),
            "invalid position, normal or RGBA counts")
    require(np.all(faces >= 0) and np.all(faces < len(points)), "index out of bounds")
    require(0 < len(faces) <= budget, f"{len(faces)} triangles outside the limit of {budget}")
    require(all(np.isfinite(values).all() for values in (points, normals, colors)), "non-finite vertex data")
    require(np.all((colors >= 0) & (colors <= 1)), "colours must be in the unit interval")
    alpha = colors[:, 3]
    allowed = np.isclose(alpha, STILL_ALPHA, atol=TOLERANCE) | np.isclose(alpha, WALL_ALPHA, atol=TOLERANCE)
    for pinned, free in WIND.values():
        allowed |= (alpha >= free - TOLERANCE) & (alpha <= pinned + TOLERANCE)
    require(np.all(allowed), "vertex alpha outside the still, masonry or wind ranges")
    if path.stem.endswith("_far"):
        require(np.allclose(alpha, WALL_ALPHA, atol=TOLERANCE), "distant mesh must be still and opaque")
    require(np.allclose(np.linalg.norm(normals, axis=1), 1, atol=TOLERANCE), "normals must be unit length")
    low, high = points.min(axis=0), points.max(axis=0)
    if reference is not None:
        expected = scene_bounds(flatten(reference)["main"])
        require(np.allclose((low, high), expected, rtol=0, atol=TOLERANCE),
                "bounds do not match the replacement reference")
    elif not authored_origin:
        require(abs(low[1]) < TOLERANCE and np.allclose((low + high)[[0, 2]], 0, atol=TOLERANCE),
                "origin must be at the ground centre")
    cross = np.cross(points[faces[:, 1]] - points[faces[:, 0]], points[faces[:, 2]] - points[faces[:, 0]])
    lengths = np.linalg.norm(cross, axis=1)
    require(np.all(lengths > AREA_EPSILON), "degenerate triangle")
    axes = cross / lengths[:, None]
    require(np.all(np.sum(axes[:, None, :] * normals[faces], axis=2) > 1.0 - TOLERANCE),
            "each triangle needs constant normals that agree with its winding")
    require(len(np.unique(colors[:, :3], axis=0)) >= 2, "expected more than one vertex colour")
    return points, colors, faces, {
        "triangles": len(faces), "vertices": len(points), "limit": budget,
        "size": np.ptp(points, axis=0).round(3).tolist(),
        "alpha": [round(float(alpha.min()), 5), round(float(alpha.max()), 5)],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model", type=Path)
    parser.add_argument("--limit", type=positive_int)
    parser.add_argument("--sheet", type=Path)
    parser.add_argument("--reference", type=Path)
    parser.add_argument("--authored-origin", action="store_true",
                        help="allow authored placement bounds when no reference is supplied")
    args = parser.parse_args()
    try:
        _, _, _, stats = inspect_model(args.model, args.limit, args.reference, authored_origin=args.authored_origin)
        if args.sheet:
            with Image.open(args.sheet) as image:
                require(image.format == "PNG" and image.size == SHEET_SIZE, "expected a 1500 x 760 PNG sheet")
                image.verify()
        print(json.dumps(stats, indent=2))
        print(f"PASS: {args.model.name}")
    except (ValueError, OSError, KeyError, IndexError, struct.error) as err:
        parser.exit(1, f"FAIL: {err}\n")


if __name__ == "__main__":
    main()

