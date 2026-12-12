"""Run in Blender with -- model.glb pose_folder. Data stays next to the local poses."""
import json
from pathlib import Path
import struct
import sys

from mathutils.bvhtree import BVHTree
import numpy as np


def load_skin(path):
    # The project exporter writes one uncompressed, indexed mesh and one skin.
    blob = path.read_bytes()
    length = struct.unpack_from("<I", blob, 12)[0]
    doc = json.loads(blob[20:20+length])
    skin = doc["skins"][0]
    names = np.array([doc["nodes"][i]["name"] for i in skin["joints"]])
    fields = {"SCALAR":1, "VEC3":3, "VEC4":4, "MAT4":16}
    formats = {5126:"<f4", 5123:"<u2", 5121:"u1", 5125:"<u4"}

    def accessor(index):
        entry = doc["accessors"][index]
        source = doc["bufferViews"][entry["bufferView"]]
        assert "byteStride" not in source and "sparse" not in entry
        offset = 28 + length + source.get("byteOffset", 0) + entry.get("byteOffset", 0)
        count = entry["count"] * fields[entry["type"]]
        return np.frombuffer(blob, formats[entry["componentType"]], count, offset).reshape(entry["count"], -1)

    rest = np.linalg.inv(accessor(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))
    positions, joints, weights, faces = [], [], [], []
    offset = 0
    for primitive in doc["meshes"][0]["primitives"]:
        attributes = primitive["attributes"]
        points = accessor(attributes["POSITION"])
        positions.append(points)
        joints.append(accessor(attributes["JOINTS_0"]))
        weights.append(accessor(attributes["WEIGHTS_0"]))
        faces.append(accessor(primitive["indices"]).astype(int).reshape(-1, 3) + offset)
        offset += len(points)
    return names, rest, np.vstack(positions), np.vstack(joints), np.vstack(weights), np.vstack(faces)


def angle(u, v):
    return round(float(np.degrees(np.arctan2(np.linalg.norm(np.cross(u, v)), u @ v))), 3)


def inspect(directory, model):
    names, rest, points, joints, weights, faces = load_skin(model)
    owner = names[joints[np.arange(len(points)), weights.argmax(axis=1)]]
    groups = {
        "rifle":["Emitter"], "shield":["シールド"], "body":["Chassis", "Visor"],
        "shoulders":["左肩", "右肩", "UpperArm_L", "UpperArm_R"],
        "left":["左腕捩", "ForeArm_L", "左ひじオプション", "Hand_L"],
        "right":["右腕捩", "ForeArm_R", "右ひじオプション", "Hand_R"],
        "digits":[n for n in names if "指" in n],
    }
    indices = {}
    for name, members in groups.items():
        subset = faces[np.isin(owner[faces[:, 0]], members)]
        ids, local = np.unique(subset, return_inverse=True)
        indices[name] = ids, local.reshape(-1, 3).tolist()
    joint_id = {name:i for i, name in enumerate(names)}
    finger_indices = {
        side: [np.flatnonzero(np.char.startswith(owner, label + digit + "指")) for digit in "親人中薬小"]
        for side, label in (("L","左"), ("R","右"))
    }
    results = {}
    for path in sorted(directory.glob("[0-9]*.json")):
        pose = json.loads(path.read_bytes())["skin"]
        rotations = np.array([pose[n]["basis"] for n in names])
        offsets = np.array([pose[n]["origin"] for n in names])
        moved = np.zeros_like(points)
        for slot in range(weights.shape[1]):
            ids = joints[:, slot]
            transformed = np.einsum("ni,nij->nj", points, rotations[ids]) + offsets[ids]
            moved += transformed * weights[:, slot:slot+1]
        trees = {k:BVHTree.FromPolygons(moved[ids].tolist(), tris, all_triangles=True)
                 for k, (ids, tris) in indices.items()}
        pairs = [("rifle", k) for k in groups if k != "rifle"]
        pairs += [("shield", k) for k in ("body", "shoulders", "left", "right", "digits")]
        pairs += [("left", "right"), ("left", "body"), ("right", "body")]
        overlaps = {}
        for first, second in pairs:
            count = len(trees[first].overlap(trees[second]))
            if count:
                overlaps[first + "/" + second] = count
        record = {"intersections":overlaps}
        # Joint alignment alone cannot show if any finger reaches the surface.
        for side, digits in finger_indices.items():
            record["finger_gap_m_" + side] = [
                min((trees["rifle"].find_nearest(v)[3] for v in moved[ids]), default=None)
                for ids in digits
            ]
        for side, sign in (("L",-1), ("R",1)):
            ids = [joint_id[k+side] for k in ("UpperArm_", "ForeArm_", "Hand_")]
            shoulder, elbow, wrist = [rest[i,:3,3] @ rotations[i] + offsets[i] for i in ids]
            record[side] = [angle(shoulder-elbow, wrist-elbow),
                            angle(wrist-elbow, rotations[ids[2],0]*sign)]
        results[path.name] = record
    assert results
    (directory/"clearance.json").write_text(json.dumps(results, indent=2), encoding="utf-8")
    print(len(results), "samples,", sum(bool(v["intersections"]) for v in results.values()), "with intersections")


if __name__ == "__main__":
    model_path, pose_dir = map(Path, sys.argv[sys.argv.index("--")+1:])
    inspect(pose_dir, model_path)
