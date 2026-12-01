"""Count SAP shell edges on every circular opening in a traced multi-area mesh."""
import argparse
import csv
import math
from pathlib import Path


def main(directory, expected):
    total = 0
    for boundary in sorted(directory.glob("area-*-boundary.csv")):
        name = boundary.name.removesuffix("-boundary.csv")
        mesh = directory / (name + "-mesh.csv")
        with boundary.open(newline="") as stream:
            holes = [row for row in csv.reader(stream) if row[0] == "HOLE"]
        with mesh.open(newline="") as stream:
            rows = list(csv.reader(stream))
        nodes = {int(row[1]): tuple(map(float, row[2:5])) for row in rows if row[0] == "N"}
        elements = [tuple(map(int, row[1:])) for row in rows if row[0] == "E"]
        for hole in holes:
            center = tuple(map(float, hole[-3:]))
            radius = float(hole[3]) / 2
            on_hole = {tag for element in elements for tag in element
                       if abs(math.dist(nodes[tag], center) - radius) < 1e-7}
            chords = {tuple(sorted((a, b))) for element in elements
                      for a, b in zip(element, element[1:] + element[:1])
                      if a in on_hole and b in on_hole}
            if len(chords) != expected or len(on_hole) != expected:
                raise ValueError(f"{name} {center}: nodes={len(on_hole)}, chords={len(chords)}; expected={expected}")
            print(f"HOLE=PASS area={name} center={center} chords={len(chords)}")
            total += 1
    if not total:
        raise ValueError("No circular holes in the traced model")
    print(f"CIRCULAR_HOLES=PASS total={total} chords_each={expected}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("trace", type=Path)
    parser.add_argument("expected_chords", type=int)
    args = parser.parse_args()
    main(args.trace, args.expected_chords)
