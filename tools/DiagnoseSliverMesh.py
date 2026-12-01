"""Offline Gmsh diagnosis from traced MESHing area CSVs, without SAP import.

Usage: python tools/DiagnoseSliverMesh.py TRACE_DIRECTORY MAX_SIZE
Writes mesh CSVs, a summary and full/close-up PNGs into TRACE_DIRECTORY.
"""
import csv
import json
import math
import sys
from pathlib import Path

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'SapQuadTransitionPlugin'))
import sap_gmsh_mesher as backend


def main(folder, size):
    folder = Path(folder)
    sources = sorted(folder.glob('area-*-boundary.csv'))
    if not sources:
        raise ValueError('No traced area boundaries in ' + str(folder))
    settings = json.loads((folder / 'manifest-settings.json').read_text(encoding='utf-8-sig'))
    original = backend.validate_sliver_triangles
    backend.validate_sliver_triangles = lambda nodes, elements, max_size: None
    label = 'raw'
    try:
        # Keep the exact batch topology; never alter the source area CSVs.
        pairs = [(str(source), str(folder / (label + '-mesh-' + str(i) + '.csv')))
                 for i, source in enumerate(sources)]
        backend.mesh_areas(pairs, size, settings)
    finally:
        backend.validate_sliver_triangles = original
    # Record area index from the actual output stage, not from a global counter.
    meshes = []
    for i, (_, output) in enumerate(pairs):
        with open(output, newline='') as stream:
            rows = list(csv.reader(stream))
        nodes = {int(row[1]): tuple(map(float, row[2:5])) for row in rows if row[0] == 'N'}
        elements = [tuple(map(int, row[1:])) for row in rows if row[0] == 'E']
        meshes.append((nodes, elements))
    failures = []
    for i, (nodes, elements) in enumerate(meshes):
        for element in elements:
            if len(element) != 3:
                continue
            angle, height = backend.triangle_shape(nodes, element)
            if angle < 2 or (angle < 5 and height < size * .02):
                failures.append({'area': i, 'tags': element,
                                 'vertices': [nodes[tag] for tag in element],
                                 'center': [sum(nodes[tag][axis] for tag in element) / 3 for axis in range(3)],
                                 'minimum_angle': angle, 'minimum_height': height})
    constraints = []
    for source in sources:
        data = backend.read_boundary(source)
        constraints.extend(data[4])
    constraints = list(set(constraints))
    short_pairs = sorted((gap, first, second) for i, first in enumerate(constraints)
                         for second in constraints[i + 1:]
                         if (gap := math.dist(first, second)) < size * .04)
    triangles = [(backend.triangle_shape(nodes, element)[0], backend.triangle_shape(nodes, element)[1])
                 for nodes, elements in meshes for element in elements if len(element) == 3]
    summary = {'size': size, 'elements': [len(mesh[1]) for mesh in meshes], 'failures': failures,
               'minimum_triangle_angle': min(angle for angle, height in triangles),
               'close_selected_pairs': short_pairs[:30], 'close_selected_pair_count': len(short_pairs)}
    (folder / (label + '-summary.json')).write_text(json.dumps(summary, indent=2), encoding='utf-8')
    print(json.dumps(summary, indent=2))
    targets = failures
    for extent, suffix, center in ([(None, 'full', None)] +
                                    [(size * 2, 'detail-' + str(i), failure['center'])
                                     for i, failure in enumerate(targets) if i == 0 or
                                     math.dist(failure['center'][:2], targets[0]['center'][:2]) > size * 3]):
        fig, ax = plt.subplots(figsize=(12, 9), dpi=170)
        for nodes, elements in meshes:
            for sides, color in ((4, '#89c9db'), (3, '#c89cda')):
                polygons = [[nodes[tag][:2] for tag in element] for element in elements
                            if len(element) == sides and (extent is None or
                            any(math.dist(nodes[tag][:2], center[:2]) < extent * 1.6 for tag in element))]
                ax.add_collection(PolyCollection(polygons, facecolors=color, edgecolors='#555555',
                                                  linewidths=.35, alpha=.7))
        for i, source in enumerate(sources):
            data = backend.read_boundary(source)
            explicit = data[4]
            if explicit:
                ax.scatter([p[0] for p in explicit], [p[1] for p in explicit],
                           s=5 if extent is None else 25, color='#176b36', label='Selected joints' if i == 0 else None)
        for failure in failures:
            if extent is None or math.dist(failure['center'][:2], center[:2]) < extent:
                ax.scatter(failure['center'][0], failure['center'][1], s=100,
                           facecolors='none', edgecolors='red', linewidths=2, zorder=5)
        ax.autoscale()
        if extent is not None:
            ax.set_xlim(center[0] - extent, center[0] + extent)
            ax.set_ylim(center[1] - extent, center[1] + extent)
        ax.set_aspect('equal')
        ax.set_xlabel('X [mm]')
        ax.set_ylabel('Y [mm]')
        ax.set_title(f'{label} Gmsh mesh, red = near-collinear triangle, {len(failures)} failures')
        ax.legend(loc='upper right')
        fig.tight_layout()
        fig.savefig(folder / (label + '-mesh-' + suffix + '.png'))
        plt.close(fig)


if __name__ == '__main__':
    main(sys.argv[1], float(sys.argv[2]))
