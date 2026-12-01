"""Compare two saved SAP $2k models after normalizing renamed area identities.

Used only on disposable benchmark results. Matching joint names and ordered
connectivity establish the area-name mapping; GUIDs generated in independent
mesh transactions are nondeterministic and are excluded from row comparisons.
"""

from __future__ import annotations

import argparse
from collections import Counter
from decimal import Decimal
from pathlib import Path
import re


TABLE = re.compile(r'^TABLE:\s+"([^"]+)"')
AREA = re.compile(r'\bArea=("[^"]*"|\S+)')
JOINT = re.compile(r'\bJoint\d+=("[^"]*"|\S+)')
GUID = re.compile(r'\s+GUID=("[^"]*"|\S+)')
LABEL = re.compile(r'\bObjectLabel=("[^"]*"|\S+)')
TENDON_NOTE = re.compile(r'Notes="Tendon added [^"]*"')
JOINT_NAME = re.compile(r'\bJoint=("[^"]*"|\S+)')
COORDINATE = re.compile(r'\b(XorR|Y|Z)=("[^"]*"|\S+)')


def tables(path: Path):
    contents = {}
    current = None
    with path.open(encoding="utf-8-sig", errors="replace") as source:
        for line in source:
            match = TABLE.match(line)
            if match:
                current = match.group(1)
                contents.setdefault(current, [])
            elif current and line.strip() and not line.startswith("END TABLE DATA"):
                contents[current].append(" ".join(line.split()))
    return contents


def area_connectivity(rows):
    result = {}
    for row in rows:
        name = AREA.search(row)
        if not name:
            raise ValueError("Area connectivity row has no area: " + row)
        joints = tuple(item.group(0) for item in JOINT.finditer(row))
        if len(joints) < 3 or name.group(1) in result:
            raise ValueError("Missing joints or repeated area: " + row)
        result[name.group(1)] = joints
    return result


def joint_coordinates(rows):
    result = {}
    for row in rows:
        name = JOINT_NAME.search(row)
        coordinates = dict(COORDINATE.findall(row))
        if not name or any(key not in coordinates for key in ("XorR", "Y", "Z")):
            raise ValueError("Cannot map a joint coordinate: " + row)
        if "CoordType=Cartesian" not in row or "CoordSys=GLOBAL" not in row:
            # Such original nodes retain their existing names in both models.
            coordinates = ("original", name.group(1))
        else:
            coordinates = tuple(Decimal(coordinates[key]).quantize(Decimal("0.00000001"))
                                for key in ("XorR", "Y", "Z"))
        result[name.group(1)] = coordinates
    return result


def compare(first: Path, second: Path):
    before, after = tables(first), tables(second)
    if before.keys() != after.keys():
        raise ValueError("Exported table keys differ: " + str(before.keys() ^ after.keys()))
    old_joints = joint_coordinates(before["JOINT COORDINATES"])
    new_joints = joint_coordinates(after["JOINT COORDINATES"])
    if len(old_joints) != len(new_joints):
        raise ValueError("Applied model joint counts differ")
    joint_map = {name: name for name, xyz in old_joints.items()
                 if name in new_joints and new_joints[name] == xyz}
    occupied = set(joint_map.values())
    by_coordinate = {}
    for name, xyz in new_joints.items():
        if name not in occupied:
            by_coordinate.setdefault(xyz, []).append(name)
    for name, xyz in old_joints.items():
        if name in joint_map:
            continue
        candidates = by_coordinate.get(xyz, [])
        if len(candidates) != 1:
            raise ValueError("Joint geometry cannot be mapped uniquely: " + name + " " + str(xyz))
        joint_map[name] = candidates.pop()
    if len(set(joint_map.values())) != len(joint_map):
        raise ValueError("Joint mapping is not bijective")
    first_areas = area_connectivity(before["CONNECTIVITY - AREA"])
    second_areas = area_connectivity(after["CONNECTIVITY - AREA"])
    if len(first_areas) != len(second_areas):
        raise ValueError("Applied model area counts differ")
    second_by_vertices = {vertices: area for area, vertices in second_areas.items()}
    if len(second_by_vertices) != len(second_areas):
        raise ValueError("Duplicate area connectivity cannot establish a unique rename map")
    rename = {old: second_by_vertices[tuple(JOINT.sub(
        lambda item: item.group(0).split("=")[0] + "=" +
            joint_map[item.group(0).split("=")[1]], field) for field in vertices)]
        for old, vertices in first_areas.items()}
    if len(set(rename.values())) != len(rename):
        raise ValueError("Area mapping is not bijective")

    def normalized(key, rows, remap, remap_joints):
        result = []
        for raw in rows:
            row = GUID.sub("", raw)
            if key == "MATERIAL PROPERTIES 01 - GENERAL":
                row = TENDON_NOTE.sub('Notes="Tendon added at session startup"', row)
            if remap and (key.startswith("AREA ") or key == "CONNECTIVITY - AREA" or
                          key.startswith("OVERWRITES - ")):
                row = AREA.sub(lambda match: "Area=" + remap.get(match.group(1), match.group(1)), row)
            if remap and key == "GROUPS 2 - ASSIGNMENTS" and "ObjectType=Area" in row:
                row = LABEL.sub(lambda match: "ObjectLabel=" + remap.get(match.group(1), match.group(1)), row)
            if remap_joints and key == "JOINT COORDINATES":
                row = JOINT_NAME.sub(lambda match: "Joint=" + remap_joints.get(match.group(1), match.group(1)), row)
            if key == "JOINT COORDINATES":
                row = COORDINATE.sub(lambda match: match.group(1) + "=" +
                    str(Decimal(match.group(2)).quantize(Decimal("0.00000001"))), row)
            if remap_joints and key == "CONNECTIVITY - AREA":
                row = JOINT.sub(lambda match: match.group(0).split("=")[0] + "=" +
                                remap_joints.get(match.group(0).split("=")[1], match.group(0).split("=")[1]), row)
            result.append(row)
        return Counter(result)

    differences = []
    for key in sorted(before):
        a, b = normalized(key, before[key], rename, joint_map), normalized(key, after[key], None, None)
        if a != b:
            only_before, only_after = a - b, b - a
            differences.append((key, sum(only_before.values()), sum(only_after.values()),
                                next(iter(only_before), ""), next(iter(only_after), "")))
    print("TABLES=", len(before), "AREAS=", len(rename), "JOINTS=", len(joint_map),
          "RENAMED_AREAS=", sum(old != new for old, new in rename.items()),
          "RENAMED_JOINTS=", sum(old != new for old, new in joint_map.items()))
    for key, old_count, new_count, old_sample, new_sample in differences:
        print("DIFFERENCE", key, old_count, new_count)
        print("  reference:", old_sample[:230])
        print("  candidate:", new_sample[:230])
    print("DIFFERING_TABLES=", len(differences))
    return not differences


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path)
    parser.add_argument("candidate", type=Path)
    arguments = parser.parse_args()
    raise SystemExit(0 if compare(arguments.reference, arguments.candidate) else 1)
