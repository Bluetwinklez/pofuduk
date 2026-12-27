"""Bake reduced, linear vertex-colour wear meshes from indexed figure exports."""

import argparse
import json
import struct
from pathlib import Path

import numpy as np


def read(path):
    data = path.read_bytes()
    size = struct.unpack_from('<I', data, 12)[0]
    doc = json.loads(data[20:20 + size])
    binary = data[28 + size:]

    def accessor(index):
        item = doc['accessors'][index]
        view = doc['bufferViews'][item['bufferView']]
        dtype = np.dtype({5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[item['componentType']])
        width = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[item['type']]
        offset = view.get('byteOffset', 0) + item.get('byteOffset', 0)
        values = np.ndarray((item['count'], width), dtype, binary, offset,
                            (view.get('byteStride', width * dtype.itemsize), dtype.itemsize)).copy()
        if item.get('normalized'):
            return values / np.iinfo(dtype).max
        return values

    meshes = {}
    for node in doc['nodes']:
        if 'mesh' not in node:
            continue
        primitive, = doc['meshes'][node['mesh']]['primitives']
        attrs = primitive['attributes']
        meshes[node['name']] = [accessor(attrs[key]) for key in ('POSITION', 'NORMAL', 'COLOR_0')]
        meshes[node['name']].append(accessor(primitive['indices']).reshape(-1, 3))
    return meshes


def to_linear(colors):
    result = colors.copy()
    rgb = result[:, :3]
    result[:, :3] = np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055) ** 2.4)
    return result


def reduce_mesh(points, normals, colors, source_faces, budget):
    """Collapse low-error edges, retaining face-corner shading across hard edges."""
    if len(source_faces) <= budget:
        return points, normals, colors, source_faces
    _, corners, weld = np.unique(np.round(points, 5), axis=0, return_index=True, return_inverse=True)
    verts = points[corners].astype(float)
    faces = weld[source_faces].copy()
    corner_ids = source_faces.copy()
    tri = verts[faces]
    cross = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    area = np.linalg.norm(cross, axis=1)
    normal = cross / np.maximum(area[:, None], 1e-10)
    planes = np.c_[normal, -(normal * tri[:, 0]).sum(axis=1)]
    quadric = np.zeros((len(verts), 4, 4))
    for column in range(3):
        np.add.at(quadric, faces[:, column], planes[:, :, None] * planes[:, None, :])
    while len(faces) > budget:
        edges, counts = np.unique(np.sort(np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]],
                                                           faces[:, [2, 0]]]), axis=1), axis=0, return_counts=True)
        a, b = edges.T
        middle = (verts[a] + verts[b]) * .5
        vec = np.c_[middle, np.ones(len(middle))]
        lengths = ((verts[a] - verts[b]) ** 2).sum(axis=1)
        cost = np.einsum('ij,ijk,ik->i', vec, quadric[a] + quadric[b], vec) + lengths * .14
        # Prefer retaining open silhouettes and preserve small disconnected decorations.
        cost += lengths * .24 * (counts == 1)
        for edge in np.argsort(cost):
            left, right = edges[edge]
            changed = np.any((faces == left) | (faces == right), axis=1)
            removed = np.any(faces == left, axis=1) & np.any(faces == right, axis=1)
            if np.count_nonzero(changed) - np.count_nonzero(removed) < 2:
                continue
            nearby = faces[changed & ~removed]
            before = verts[nearby]
            after = np.where(((nearby == left) | (nearby == right))[:, :, None], middle[edge], before)
            old = np.cross(before[:, 1] - before[:, 0], before[:, 2] - before[:, 0])
            new = np.cross(after[:, 1] - after[:, 0], after[:, 2] - after[:, 0])
            if np.any((old * new).sum(axis=1) <= 0.05 * (old * old).sum(axis=1)):
                continue
            verts[left] = middle[edge]
            quadric[left] += quadric[right]
            faces = faces[~removed]
            corner_ids = corner_ids[~removed]
            faces[faces == right] = left
            break
        else:
            raise ValueError(f'Cannot reach {budget} triangles from {len(faces)}')
    pairs, order = np.unique(np.c_[faces.ravel(), corner_ids.ravel()], axis=0, return_inverse=True)
    return verts[pairs[:, 0]], normals[pairs[:, 1]], colors[pairs[:, 1]], order.reshape(-1, 3)


def write(path, meshes):
    doc = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [],
           'meshes': [], 'bufferViews': [], 'accessors': [], 'buffers': [],
           'materials': [{'pbrMetallicRoughness': {'metallicFactor': 0, 'roughnessFactor': .85}}]}
    binary = bytearray()

    def add(data, dtype, target, shape, component, bounds=False):
        data = data.astype(dtype)
        binary.extend(bytes(-len(binary) % 4))
        view = {'buffer': 0, 'byteOffset': len(binary), 'byteLength': data.nbytes, 'target': target}
        binary.extend(data.tobytes())
        item = {'bufferView': len(doc['bufferViews']), 'componentType': component,
                'count': len(data), 'type': shape}
        if bounds:
            item.update(min=data.min(axis=0).tolist(), max=data.max(axis=0).tolist())
        doc['bufferViews'].append(view)
        doc['accessors'].append(item)
        return len(doc['accessors']) - 1

    for name, (points, normals, colors, faces) in meshes.items():
        attributes = {'POSITION': add(points, '<f4', 34962, 'VEC3', 5126, True),
                      'NORMAL': add(normals, '<f4', 34962, 'VEC3', 5126),
                      'COLOR_0': add(colors, '<f4', 34962, 'VEC4', 5126)}
        index = add(faces.ravel(), '<u2', 34963, 'SCALAR', 5123)
        doc['scenes'][0]['nodes'].append(len(doc['nodes']))
        doc['nodes'].append({'name': name, 'mesh': len(doc['meshes'])})
        doc['meshes'].append({'name': name, 'primitives': [{'attributes': attributes, 'indices': index, 'material': 0}]})
    binary.extend(bytes(-len(binary) % 4))
    doc['buffers'].append({'byteLength': len(binary)})
    header = json.dumps(doc, separators=(',', ':')).encode()
    header += b' ' * (-len(header) % 4)
    path.write_bytes(struct.pack('<4sII I4s', b'glTF', 2, len(header) + len(binary) + 28, len(header), b'JSON')
                     + header + struct.pack('<I4s', len(binary), b'BIN\0') + binary)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    parser.add_argument('budget', type=int)
    parser.add_argument('--blades', type=int, default=0)
    args = parser.parse_args()
    meshes = read(args.source)
    reduced = {}
    for name, (points, normals, colors, faces) in meshes.items():
        limit = args.blades if name == 'Blades' else args.budget - args.blades
        reduced[name] = reduce_mesh(points, normals, to_linear(colors), faces, limit)
        print(f'{args.destination.stem}/{name}: {len(faces)} -> {len(reduced[name][3])}')
    write(args.destination, reduced)


if __name__ == '__main__':
    main()
