"""Bake an exported GLB scene into one opaque mesh with flat normals and RGBA colours."""
import argparse
from dataclasses import dataclass
import json
from pathlib import Path
import re
import struct

import numpy as np

LIMITS = {
    "snow_cabin": 700, "snow_pond": 250, "forest_giant": 600, "forest_glow": 120,
    "desert_column": 160, "desert_column_broken": 160, "desert_temple": 500,
    "lantern_tower": 700, "sky_castle": 900,
    "path_stone_a": 40, "path_stone_b": 40, "path_stone_c": 40,
}
AREA_EPSILON = 1e-8
FOOT_SHADE = np.array([0.80, 0.81, 0.88])
TOP_SHADE = np.array([1.08, 1.06, 1.02])
WIND = {"sway": (0.97, 0.50), "cloth": (0.97, 0.50), "grass": (0.48, 0.01)}
STILL_ALPHA = 0.98
WALL_ALPHA = 1.0
DTYPES = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
DIMENSIONS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


@dataclass
class Part:
    points: np.ndarray
    colors: np.ndarray
    faces: np.ndarray
    motion: tuple | None
    coordinates: np.ndarray | None


def positive_int(value):
    number = int(value)
    if number <= 0:
        raise argparse.ArgumentTypeError("must be positive")
    return number


def limit_for(name, limit):
    budget = limit if limit is not None else LIMITS.get(name)
    if budget is None:
        raise ValueError(f"{name}: supply an explicit triangle limit")
    return budget


def read_glb(path):
    data = path.read_bytes()
    if len(data) < 12:
        raise ValueError("incomplete GLB header")
    magic, version, size = struct.unpack_from("<4sII", data)
    if magic != b"glTF" or version != 2 or size != len(data):
        raise ValueError("expected a complete version 2 GLB")
    offset = 12
    doc = blob = None
    while offset < size:
        length, kind = struct.unpack_from("<II", data, offset)
        start = offset + 8
        offset = start + length
        if offset > size or length % 4:
            raise ValueError("invalid GLB chunk length")
        if kind == 0x4E4F534A:
            doc = json.loads(data[start:offset])
        elif kind == 0x004E4942:
            blob = data[start:offset]
    if doc is None or blob is None:
        raise ValueError("missing GLB JSON or binary chunk")
    return doc, blob


def array(doc, blob, index):
    accessor = doc["accessors"][index]
    if "sparse" in accessor or "bufferView" not in accessor:
        raise ValueError("only dense GLB accessors are supported")
    view = doc["bufferViews"][accessor["bufferView"]]
    if view["buffer"] != 0:
        raise ValueError("only embedded GLB data is supported")
    dtype = np.dtype(DTYPES[accessor["componentType"]])
    dimensions = DIMENSIONS[accessor["type"]]
    packed_size = dtype.itemsize * dimensions
    stride = view.get("byteStride", packed_size)
    start = view.get("byteOffset", 0)
    end = start + view["byteLength"]
    skip = accessor.get("byteOffset", 0)
    count = accessor["count"]
    needed = skip + max(0, count - 1) * stride + packed_size
    if min(start, skip) < 0 or end > len(blob) or count <= 0 or stride < packed_size or needed > view["byteLength"]:
        raise ValueError("invalid GLB accessor bounds")
    values = np.ndarray(
        (count, dimensions), dtype=dtype, buffer=blob, offset=start + skip,
        strides=(stride, dtype.itemsize),
    ).copy()
    if accessor.get("normalized"):
        if not np.issubdtype(dtype, np.integer):
            raise ValueError("normalization requires an integer accessor")
        values = np.maximum(values / np.iinfo(dtype).max, -1.0)
    return values


def node_matrix(node):
    if "matrix" in node:
        return np.array(node["matrix"], dtype=float).reshape(4, 4).T
    matrix = np.eye(4)
    x, y, z, w = node.get("rotation", (0, 0, 0, 1))
    matrix[:3, :3] = [
        [1 - 2*y*y - 2*z*z, 2*x*y - 2*z*w, 2*x*z + 2*y*w],
        [2*x*y + 2*z*w, 1 - 2*x*x - 2*z*z, 2*y*z - 2*x*w],
        [2*x*z - 2*y*w, 2*y*z + 2*x*w, 1 - 2*x*x - 2*y*y],
    ]
    matrix[:3, :3] = matrix[:3, :3] @ np.diag(node.get("scale", (1, 1, 1)))
    matrix[:3, 3] = node.get("translation", (0, 0, 0))
    return matrix


def transformed(points, matrix):
    return (np.c_[points, np.ones(len(points))] @ matrix.T)[:, :3]


def flatten(path):
    doc, binary = read_glb(path)
    for key in ("textures", "images", "animations", "skins"):
        if doc.get(key):
            raise ValueError(f"static untextured scene required ({key} present)")
    groups = {"main": [], "far": []}

    def visit(index, parent, group, wind, ancestry):
        if index in ancestry:
            raise ValueError("cycle in the scene graph")
        node = doc["nodes"][index]
        matrix = parent @ node_matrix(node)
        label = node.get("name", "").casefold()
        if label.startswith("far_"):
            group = "far"
        suffix = label.rsplit("_", 1)[-1]
        if suffix in WIND or suffix == "wall":
            wind = (suffix, index, np.linalg.inv(matrix))
        if "mesh" in node:
            for primitive in doc["meshes"][node["mesh"]]["primitives"]:
                if primitive.get("mode", 4) != 4 or primitive.get("targets"):
                    raise ValueError("only static triangle primitives can be baked")
                attrs = primitive["attributes"]
                points = array(doc, binary, attrs["POSITION"])
                if points.shape[1] != 3:
                    raise ValueError("positions must be VEC3")
                points = transformed(points, matrix)
                indices = (array(doc, binary, primitive["indices"]).ravel()
                           if "indices" in primitive else np.arange(len(points)))
                if (not np.issubdtype(indices.dtype, np.unsignedinteger)
                        and "indices" in primitive):
                    raise ValueError("primitive indices must be unsigned integers")
                if len(indices) % 3 or len(indices) == 0 or np.any(indices >= len(points)):
                    raise ValueError("invalid triangle indices")
                faces = indices.reshape(-1, 3).astype(np.int64)
                if np.linalg.det(matrix[:3, :3]) < 0:
                    faces = faces[:, [0, 2, 1]]
                material = doc["materials"][primitive["material"]] if "material" in primitive else {}
                base = material.get("pbrMetallicRoughness", {}).get("baseColorFactor", (1, 1, 1, 1))
                colors = np.tile(np.asarray(base, dtype=float)[:3], (len(points), 1))
                if "COLOR_0" in attrs:
                    colors *= array(doc, binary, attrs["COLOR_0"])[:, :3]
                motion = wind[:2] if wind else None
                local = transformed(points, wind[2]) if wind else None
                groups[group].append(Part(points, colors, faces, motion, local))
        for child in node.get("children", ()):
            visit(child, matrix, group, wind, (*ancestry, index))

    for root in doc["scenes"][doc.get("scene", 0)]["nodes"]:
        visit(root, np.eye(4), "main", None, ())
    if not groups["main"]:
        raise ValueError("the active scene has no main mesh")
    return groups


def scene_bounds(parts):
    points = np.concatenate([part.points[part.faces].reshape(-1, 3) for part in parts])
    return points.min(axis=0), points.max(axis=0)


def flatten_parts(parts, cloth_pin, bounds=None, *, keep_origin=False):
    if bounds is not None and keep_origin:
        raise ValueError("cannot fit reference bounds and keep the authored origin")
    axis = "xyz".index(cloth_pin[1])
    sign = -1 if cloth_pin[0] == "-" else 1
    ranges = {}
    for part in parts:
        if part.motion is None or part.motion[0] == "wall":
            continue
        kind, _ = part.motion
        values = part.coordinates[:, axis] * sign if kind == "cloth" else part.coordinates[:, 1]
        low, high = ranges.get(part.motion, (np.inf, -np.inf))
        ranges[part.motion] = (min(low, float(values.min())), max(high, float(values.max())))
    positions = np.concatenate([part.points[part.faces] for part in parts]).reshape(-1, 3)
    low, high = positions.min(axis=0), positions.max(axis=0)
    origin = np.array([(low[0] + high[0]) / 2, low[1], (low[2] + high[2]) / 2])
    height = np.clip((positions[:, 1] - low[1]) / max(high[1] - low[1], AREA_EPSILON), 0, 1)
    scale = np.ones(3)
    if keep_origin:
        origin = np.zeros(3)
    elif bounds is not None:
        target_low, target_high = bounds
        source_size = high - low
        target_size = target_high - target_low
        if np.any(source_size <= AREA_EPSILON) or np.any(target_size <= AREA_EPSILON):
            raise ValueError("fitting a replacement requires nonzero bounds on each axis")
        scale = target_size / source_size
        origin = low - target_low / scale
    positions = (positions - origin) * scale
    shades = np.ones_like(positions)
    shades[height < 1/3] = FOOT_SHADE
    shades[height > 2/3] = TOP_SHADE
    colors = []
    for part in parts:
        alpha = np.full(len(part.points), STILL_ALPHA)
        if part.motion is not None:
            kind, _ = part.motion
            if kind == "wall":
                alpha.fill(WALL_ALPHA)
            else:
                low, high = ranges[part.motion]
                if kind == "cloth":
                    values = part.coordinates[:, axis] * sign
                    weight = (high - values) / max(high - low, AREA_EPSILON)
                else:
                    pivot = max(low, 0)
                    weight = (part.coordinates[:, 1] - pivot) / max(high - pivot, AREA_EPSILON)
                    weight = np.clip(weight, 0, 1) ** 2
                pinned, free = WIND[kind]
                alpha = pinned + (free - pinned) * np.clip(weight, 0, 1)
        colors.append(np.c_[part.colors, alpha][part.faces].reshape(-1, 4))
    colors = np.concatenate(colors)
    colors[:, :3] = np.clip(colors[:, :3] * shades, 0, 1)
    return positions, colors, -origin * scale, scale


def bake(name, parts, limit, cloth_pin, *, far=False, bounds=None, keep_origin=False):
    triangles = sum(len(part.faces) for part in parts)
    if not 0 < triangles <= limit:
        raise ValueError(f"{name}: {triangles} triangles exceed limit {limit} or scene is empty")
    points, colors, shift, scale = flatten_parts(parts, cloth_pin, bounds, keep_origin=keep_origin)
    if far:
        colors[:, 3] = WALL_ALPHA
    points = points.astype("<f4")
    corners = points.reshape(-1, 3, 3)
    cross = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    lengths = np.linalg.norm(cross, axis=1)
    if not np.isfinite(points).all() or not np.isfinite(colors).all() or np.any(lengths <= AREA_EPSILON):
        raise ValueError(f"{name}: non-finite data or degenerate triangles")
    normals = np.repeat(cross / lengths[:, None], 3, axis=0)
    blob = bytearray()
    views = []
    accessors = []

    def put(values, kind, component=5126):
        data = np.asarray(values, dtype=DTYPES[component]).tobytes()
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
        blob.extend(data)
        accessors.append({
            "bufferView": len(views) - 1, "componentType": component,
            "count": len(values), "type": kind,
        })
        return len(accessors) - 1

    position = put(points, "VEC3")
    accessors[position].update(min=points.min(axis=0).tolist(), max=points.max(axis=0).tolist())
    normal = put(normals, "VEC3")
    color = put(colors, "VEC4")
    indices = put(np.arange(len(points)), "SCALAR", 5125)
    primitive = {
        "attributes": {"POSITION": position, "NORMAL": normal, "COLOR_0": color},
        "indices": indices, "material": 0, "mode": 4,
    }
    doc = {
        "asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
        "nodes": [{"name": name, "mesh": 0}], "meshes": [{"name": name, "primitives": [primitive]}],
        "materials": [{"name": "vertex_colour", "alphaMode": "OPAQUE", "pbrMetallicRoughness": {
            "baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 1,
        }}],
        "buffers": [{"byteLength": len(blob)}], "bufferViews": views, "accessors": accessors,
    }
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    payload = struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + blob
    data = struct.pack("<4sII", b"glTF", 2, 12 + len(payload)) + payload
    stats = {"triangles": triangles, "limit": limit, "size": np.ptp(points, axis=0).round(3).tolist(),
             "source_to_baked_translation": shift.round(6).tolist(),
             "source_to_baked_scale": scale.round(6).tolist()}
    return data, stats


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("name", help="output basename")
    parser.add_argument("source", type=Path)
    parser.add_argument("--out-dir", type=Path, required=True)
    parser.add_argument("--limit", type=positive_int)
    parser.add_argument("--far-limit", type=positive_int)
    origins = parser.add_mutually_exclusive_group()
    origins.add_argument("--reference", type=Path, help="fit a replacement to the old scene's bounds and pivot")
    origins.add_argument("--keep-origin", action="store_true", help="preserve the main mesh's authored placement origin")
    parser.add_argument("--cloth-pin", choices=("+x", "-x", "+y", "-y", "+z", "-z"), default="+y",
                        help="edge to pin in the named cloth part's local axes")
    args = parser.parse_args()
    try:
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", args.name):
            raise ValueError("name must be a simple model basename")
        groups = flatten(args.source)
        budget = limit_for(args.name, args.limit)
        bounds = scene_bounds(flatten(args.reference)["main"]) if args.reference else None
        baked = {args.name: bake(args.name, groups["main"], budget, args.cloth_pin,
                                bounds=bounds, keep_origin=args.keep_origin)}
        if groups["far"]:
            far_name = args.name + "_far"
            baked[far_name] = bake(far_name, groups["far"], limit_for(far_name, args.far_limit),
                                   args.cloth_pin, far=True, bounds=bounds)
        elif args.far_limit is not None:
            raise ValueError("--far-limit supplied and no far_ parts found")
        for name in baked:
            output = (args.out_dir / (name + ".glb")).resolve()
            if output == args.source.resolve() or (args.reference and output == args.reference.resolve()):
                raise ValueError("output would replace the source or reference scene")
        args.out_dir.mkdir(parents=True, exist_ok=True)
        for name, (payload, _) in baked.items():
            (args.out_dir / (name + ".glb")).write_bytes(payload)
        print(json.dumps({name: stats for name, (_, stats) in baked.items()}, indent=2))
    except (ValueError, OSError, KeyError, IndexError, struct.error, np.linalg.LinAlgError) as err:
        parser.exit(1, f"FAIL: {err}\n")


if __name__ == "__main__":
    main()

