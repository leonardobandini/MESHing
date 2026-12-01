"""Inspect a Gmsh CSV hole and draw its actual shell connectivity as SVG."""
import argparse
import csv
import math
from pathlib import Path


def inspect(mesh, output, center, radius, extent):
    nodes = {}
    elements = []
    with mesh.open(newline="") as stream:
        for row in csv.reader(stream):
            if row[0] == "N":
                nodes[int(row[1])] = tuple(map(float, row[2:5]))
            elif row[0] == "E":
                elements.append(tuple(map(int, row[1:])))
    cx, cy = center
    nearby = {tag: xyz for tag, xyz in nodes.items()
              if abs(xyz[0] - cx) < extent and abs(xyz[1] - cy) < extent}
    relevant = [element for element in elements if any(tag in nearby for tag in element)]
    used = {tag for element in relevant for tag in element}
    inside = [(tag, math.hypot(xyz[0] - cx, xyz[1] - cy))
              for tag, xyz in nearby.items() if tag in used and
              math.hypot(xyz[0] - cx, xyz[1] - cy) < radius - 1e-7]
    # Look at shell chords, not just Gmsh's curved geometric arcs.
    hole_tags = {tag for tag in used if abs(math.hypot(nodes[tag][0] - cx,
                 nodes[tag][1] - cy) - radius) < 1e-7}
    chords = {tuple(sorted((a, b))) for element in relevant
              for a, b in zip(element, element[1:] + element[:1])
              if a in hole_tags and b in hole_tags}
    short = []
    for i, (a, pos) in enumerate(nearby.items()):
        if a not in used:
            continue
        for b, other in list(nearby.items())[i + 1:]:
            if b not in used:
                continue
            length = math.dist(pos, other)
            if length < radius * .1:
                short.append((length, a, b))
    short.sort()
    print(f"mesh={mesh} nodes={len(nodes)} elements={len(elements)} local_shells={len(relevant)}")
    print(f"hole_boundary_nodes={len(hole_tags)} hole_chords={len(chords)} "
          f"nodes_inside_hole={len(inside)} short_pairs={len(short)}")
    for tag, distance in sorted(inside, key=lambda item: item[1])[:20]:
        print(f"INSIDE node={tag} radius={distance:.9g} xyz={nodes[tag]}")
    for length, a, b in short[:20]:
        print(f"CLOSE nodes={a},{b} distance={length:.9g} xyz={nodes[a]},{nodes[b]}")

    size = 1200
    scale = size / (extent * 2)

    def pixel(point):
        return ((point[0] - cx + extent) * scale,
                (cy + extent - point[1]) * scale)

    lines = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}">',
             '<rect width="1200" height="1200" fill="white"/>',
             f'<circle cx="600" cy="600" r="{radius * scale:.5f}" '
             'fill="#f2f6ff" stroke="#2057ad" stroke-width="3" stroke-dasharray="8 5"/>']
    for element in relevant:
        points = " ".join(f"{x:.3f},{y:.3f}" for x, y in map(pixel, (nodes[tag] for tag in element)))
        bad = any(tag in {tag for tag, _ in inside} for tag in element)
        lines.append(f'<polygon points="{points}" fill="{("#ffbfaa" if bad else "#a6caee")}" '
                     'fill-opacity="0.45" stroke="#282d36" stroke-width="1.7"/>')
    for a, b in chords:
        x1, y1 = pixel(nodes[a]); x2, y2 = pixel(nodes[b])
        lines.append(f'<path d="M{x1:.3f},{y1:.3f} L{x2:.3f},{y2:.3f}" '
                     'fill="none" stroke="#244bc5" stroke-width="4"/>')
    for tag in sorted(used & nearby.keys()):
        x, y = pixel(nodes[tag]); bad = any(item[0] == tag for item in inside)
        lines.append(f'<circle cx="{x:.3f}" cy="{y:.3f}" r="{4 if bad else 2.5}" '
                     f'fill="{("#da1d16" if bad else "#293c53")}"/>')
        if bad or tag in hole_tags:
            lines.append(f'<text x="{x + 5:.3f}" y="{y - 5:.3f}" font-size="12" '
                         f'fill="{("#aa0000" if bad else "#164599")}">{tag}</text>')
    lines.append('</svg>')
    output.write_text("\n".join(lines), encoding="utf-8")
    print(f"svg={output}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("mesh", type=Path)
    parser.add_argument("svg", type=Path)
    parser.add_argument("--center", nargs=2, type=float, required=True)
    parser.add_argument("--radius", type=float, required=True)
    parser.add_argument("--extent", type=float, default=.022)
    args = parser.parse_args()
    inspect(args.mesh, args.svg, args.center, args.radius, args.extent)
