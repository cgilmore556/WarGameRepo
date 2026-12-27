#!/usr/bin/env python3
"""Prepare the attached M1 Abrams and AH-64E GLBs for Desert Valley RTS.

The Abrams source mesh is a single combined hull/turret/barrel. This script
bakes transforms, orients the gun along +Z, and splits hull / turret / gun so
the existing UnitActor turret aim and muzzle logic can drive it.

The Apache already has MainRotor_Pivot and TailRotor_Pivot. This script
renames those nodes to main_rotor / tail_rotor and merges static body meshes
by material so several helicopters stay affordable to draw.
"""
from __future__ import annotations

import json
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SRC_ABRAMS = Path("/tmp/import-models/abrams_goyko_m1.glb")
SRC_APACHE = Path("/tmp/import-models/ah64e_apache_v2_decoded.glb")
OUT_TANK = ROOT / "assets" / "models" / "tank_mbt.glb"
OUT_APACHE = ROOT / "assets" / "models" / "apache.glb"

COMP = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
CSIZE = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def load_glb(path: Path):
    data = path.read_bytes()
    offset = 12
    gltf = None
    blob = b""
    while offset < len(data):
        clen, ctype = struct.unpack_from("<I4s", data, offset)
        offset += 8
        chunk = data[offset : offset + clen]
        offset += clen
        if ctype == b"JSON":
            gltf = json.loads(chunk.decode("utf-8"))
        elif ctype == b"BIN\x00":
            blob = chunk
    if gltf is None:
        raise RuntimeError(f"No JSON chunk in {path}")
    return gltf, blob


def accessor_np(gltf, blob, idx):
    acc = gltf["accessors"][idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    ctype = acc["componentType"]
    n = NCOMP[acc["type"]]
    count = acc["count"]
    start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = bv.get("byteStride", CSIZE[ctype] * n)
    dtype = np.dtype(COMP[ctype]).newbyteorder("<")
    if stride == CSIZE[ctype] * n:
        raw = bytes(blob[start : start + count * stride])
        arr = np.frombuffer(raw, dtype=dtype, count=count * n).reshape(count, n).copy()
    else:
        arr = np.empty((count, n), dtype=dtype)
        for i in range(count):
            raw = bytes(blob[start + i * stride : start + i * stride + CSIZE[ctype] * n])
            arr[i] = np.frombuffer(raw, dtype=dtype, count=n)
    if ctype == 5126:
        return arr.astype(np.float32)
    return arr.astype(np.int64)


def quat_to_mat(q):
    x, y, z, w = q
    n = x * x + y * y + z * z + w * w
    s = 2.0 / n
    xx, yy, zz = x * x * s, y * y * s, z * z * s
    xy, xz, yz = x * y * s, x * z * s, y * z * s
    wx, wy, wz = w * x * s, w * y * s, w * z * s
    return np.array(
        [
            [1 - (yy + zz), xy - wz, xz + wy],
            [xy + wz, 1 - (xx + zz), yz - wx],
            [xz - wy, yz + wx, 1 - (xx + yy)],
        ],
        dtype=np.float64,
    )


def node_matrix(node):
    if "matrix" in node:
        return np.array(node["matrix"], dtype=np.float64).reshape(4, 4).T
    t = np.eye(4)
    if "translation" in node:
        t[:3, 3] = node["translation"]
    r = np.eye(4)
    if "rotation" in node:
        r[:3, :3] = quat_to_mat(node["rotation"])
    s = np.eye(4)
    if "scale" in node:
        s[0, 0], s[1, 1], s[2, 2] = node["scale"]
    return t @ r @ s


def scene_parents(gltf):
    parent = {i: None for i in range(len(gltf["nodes"]))}
    for i, node in enumerate(gltf["nodes"]):
        for child in node.get("children", []):
            parent[child] = i
    return parent


def world_matrices(gltf):
    parent = scene_parents(gltf)
    cache = {}

    def world(i):
        if i in cache:
            return cache[i]
        m = node_matrix(gltf["nodes"][i])
        p = parent[i]
        cache[i] = m if p is None else world(p) @ m
        return cache[i]

    return [world(i) for i in range(len(gltf["nodes"]))], parent


def transform_points(mat, pts):
    homo = np.hstack([pts.astype(np.float64), np.ones((len(pts), 1))])
    return (mat @ homo.T).T[:, :3]


def transform_normals(mat, nrm):
    nmat = np.linalg.inv(mat[:3, :3]).T
    out = (nmat @ nrm.T.astype(np.float64)).T
    lens = np.linalg.norm(out, axis=1, keepdims=True)
    lens[lens < 1e-8] = 1.0
    return (out / lens).astype(np.float32)


def extract_images(gltf, blob):
    images = []
    for im in gltf.get("images", []):
        bv = gltf["bufferViews"][im["bufferView"]]
        start = bv.get("byteOffset", 0)
        images.append(
            {
                "name": im.get("name"),
                "mimeType": im.get("mimeType", "image/png"),
                "data": blob[start : start + bv["byteLength"]],
            }
        )
    return images


class GlbBuilder:
    def __init__(self):
        self.bin = bytearray()
        self.buffer_views = []
        self.accessors = []
        self.meshes = []
        self.nodes = []
        self.images = []
        self.textures = []
        self.materials = []
        self.samplers = []

    def _align(self, n=4):
        while len(self.bin) % n:
            self.bin.append(0)

    def add_bytes(self, data: bytes, target=None) -> int:
        self._align(4)
        view = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)}
        if target is not None:
            view["target"] = target
        self.buffer_views.append(view)
        self.bin.extend(data)
        return len(self.buffer_views) - 1

    def add_accessor(self, arr: np.ndarray, type_name: str, component_type: int, target=None) -> int:
        arr = np.ascontiguousarray(arr)
        view = self.add_bytes(arr.tobytes(), target=target)
        acc = {
            "bufferView": view,
            "componentType": component_type,
            "count": int(arr.shape[0] if arr.ndim > 1 else arr.shape[0]),
            "type": type_name,
        }
        if type_name != "SCALAR":
            acc["count"] = int(arr.shape[0])
            acc["min"] = arr.min(axis=0).astype(float).tolist()
            acc["max"] = arr.max(axis=0).astype(float).tolist()
        else:
            acc["min"] = [int(arr.min())]
            acc["max"] = [int(arr.max())]
        self.accessors.append(acc)
        return len(self.accessors) - 1

    def add_mesh(self, name, primitives) -> int:
        self.meshes.append({"name": name, "primitives": primitives})
        return len(self.meshes) - 1

    def add_primitive(self, pos, nrm, uv, idx, material) -> dict:
        pos = np.ascontiguousarray(pos, dtype=np.float32)
        nrm = np.ascontiguousarray(nrm, dtype=np.float32)
        uv = np.ascontiguousarray(uv, dtype=np.float32)
        idx = np.ascontiguousarray(idx.reshape(-1), dtype=np.uint32)
        if idx.max() > 65535:
            idx_comp = 5125
            idx_arr = idx
        else:
            idx_comp = 5123
            idx_arr = idx.astype(np.uint16)
        return {
            "attributes": {
                "POSITION": self.add_accessor(pos, "VEC3", 5126, 34962),
                "NORMAL": self.add_accessor(nrm, "VEC3", 5126, 34962),
                "TEXCOORD_0": self.add_accessor(uv, "VEC2", 5126, 34962),
            },
            "indices": self.add_accessor(idx_arr, "SCALAR", idx_comp, 34963),
            "material": material,
        }

    def add_node(self, name, mesh=None, children=None, translation=None) -> int:
        node = {"name": name}
        if mesh is not None:
            node["mesh"] = mesh
        if children:
            node["children"] = children
        if translation is not None:
            node["translation"] = [float(translation[0]), float(translation[1]), float(translation[2])]
        self.nodes.append(node)
        return len(self.nodes) - 1

    def write(self, path: Path, root_nodes, extras=None):
        self._align(4)
        gltf = {
            "asset": {"version": "2.0", "generator": "DesertValley prepare_imported_models"},
            "scene": 0,
            "scenes": [{"nodes": root_nodes}],
            "nodes": self.nodes,
            "meshes": self.meshes,
            "accessors": self.accessors,
            "bufferViews": self.buffer_views,
            "buffers": [{"byteLength": len(self.bin)}],
        }
        if self.materials:
            gltf["materials"] = self.materials
        if self.textures:
            gltf["textures"] = self.textures
        if self.images:
            image_defs = []
            for im in self.images:
                view = self.add_bytes(im["data"])
                image_defs.append(
                    {
                        "name": im.get("name"),
                        "mimeType": im["mimeType"],
                        "bufferView": view,
                    }
                )
            gltf["images"] = image_defs
            gltf["buffers"][0]["byteLength"] = len(self.bin)
        if self.samplers:
            gltf["samplers"] = self.samplers
        if extras:
            gltf.update(extras)
        json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
        while len(json_bytes) % 4:
            json_bytes += b" "
        self._align(4)
        bin_bytes = bytes(self.bin)
        total = 12 + 8 + len(json_bytes) + 8 + len(bin_bytes)
        out = bytearray()
        out += struct.pack("<4sII", b"glTF", 2, total)
        out += struct.pack("<I4s", len(json_bytes), b"JSON")
        out += json_bytes
        out += struct.pack("<I4s", len(bin_bytes), b"BIN\x00")
        out += bin_bytes
        path.write_bytes(out)


def copy_material_tables(builder: GlbBuilder, gltf, blob):
    builder.samplers = gltf.get("samplers", [])
    builder.images = extract_images(gltf, blob)
    builder.textures = gltf.get("textures", [])
    builder.materials = gltf.get("materials", [])


def gather_prims(gltf, blob):
    worlds, parent = world_matrices(gltf)
    prims = []
    for i, node in enumerate(gltf["nodes"]):
        if "mesh" not in node:
            continue
        mesh = gltf["meshes"][node["mesh"]]
        w = worlds[i]
        for pi, prim in enumerate(mesh["primitives"]):
            pos = accessor_np(gltf, blob, prim["attributes"]["POSITION"]).astype(np.float64)
            nrm = accessor_np(gltf, blob, prim["attributes"]["NORMAL"]).astype(np.float64)
            if "TEXCOORD_0" in prim["attributes"]:
                uv = accessor_np(gltf, blob, prim["attributes"]["TEXCOORD_0"]).astype(np.float32)
            else:
                uv = np.zeros((len(pos), 2), dtype=np.float32)
            if "indices" in prim:
                idx = accessor_np(gltf, blob, prim["indices"]).astype(np.int64).reshape(-1, 3)
            else:
                idx = np.arange(len(pos), dtype=np.int64).reshape(-1, 3)
            prims.append(
                {
                    "node": i,
                    "name": node.get("name", f"node_{i}"),
                    "material": prim.get("material", 0),
                    "pos": transform_points(w, pos),
                    "nrm": transform_normals(w, nrm),
                    "uv": uv,
                    "idx": idx,
                }
            )
    return prims, worlds, parent


def reindex_subset(pos, nrm, uv, idx, tri_mask):
    used = idx[tri_mask]
    if len(used) == 0:
        return None
    unique, inverse = np.unique(used.reshape(-1), return_inverse=True)
    return {
        "pos": pos[unique].astype(np.float32),
        "nrm": nrm[unique].astype(np.float32),
        "uv": uv[unique].astype(np.float32),
        "idx": inverse.reshape(-1, 3).astype(np.int64),
    }


def concat_parts(parts):
    if not parts:
        return None
    pos = []
    nrm = []
    uv = []
    idx = []
    base = 0
    for p in parts:
        pos.append(p["pos"])
        nrm.append(p["nrm"])
        uv.append(p["uv"])
        idx.append(p["idx"] + base)
        base += len(p["pos"])
    return {
        "pos": np.vstack(pos),
        "nrm": np.vstack(nrm),
        "uv": np.vstack(uv),
        "idx": np.vstack(idx),
    }


def classify_abrams(prims):
    # Source barrel points along -X. Rotate +90 deg around Y so the gun faces +Z.
    rot = np.array([[0.0, 0.0, 1.0], [0.0, 1.0, 0.0], [-1.0, 0.0, 0.0]], dtype=np.float64)
    for p in prims:
        p["pos"] = (rot @ p["pos"].T).T
        p["nrm"] = (rot @ p["nrm"].T).T.astype(np.float32)

    all_pos = np.vstack([p["pos"] for p in prims])
    cents = []
    owners = []
    for pi, p in enumerate(prims):
        c = p["pos"][p["idx"]].mean(axis=1)
        cents.append(c)
        owners.append(np.full(len(c), pi, dtype=np.int32))
    C = np.vstack(cents)

    # Turret body sits above the hull deck; ignore the thin barrel while finding the ring.
    turret_seed = C[(C[:, 1] > -0.01) & (C[:, 2] < 0.22)]
    turret_center = turret_seed.mean(axis=0)
    radial = np.sqrt((C[:, 0] - turret_center[0]) ** 2 + (C[:, 2] - turret_center[2]) ** 2)
    turret_radius = float(np.percentile(radial[C[:, 1] > -0.01], 99.2)) + 0.012

    barrel_seed = C[(C[:, 2] > 0.28) & (np.abs(C[:, 0] - turret_center[0]) < 0.04)]
    barrel_x = float(np.median(barrel_seed[:, 0])) if len(barrel_seed) else float(turret_center[0])
    barrel_y = float(np.median(barrel_seed[:, 1])) if len(barrel_seed) else -0.04
    barrel_r = 0.028

    deck_y = -0.048
    gun_front = float(turret_center[2] + turret_radius * 0.42)

    labels = np.full(len(C), "hull", dtype=object)
    barrel_dist = np.sqrt((C[:, 0] - barrel_x) ** 2 + (C[:, 1] - barrel_y) ** 2)
    gun_mask = (C[:, 2] > gun_front) & (barrel_dist < barrel_r) & (C[:, 1] > -0.09)
    # Mantlet / gun shield stays with the barrel so elevation looks attached.
    mantlet = (
        (C[:, 2] > turret_center[2] + 0.04)
        & (C[:, 2] <= gun_front + 0.02)
        & (barrel_dist < 0.055)
        & (C[:, 1] > -0.08)
        & (C[:, 1] < 0.02)
    )
    turret_mask = (
        (C[:, 1] > deck_y)
        & (radial < turret_radius)
        & (C[:, 2] < turret_center[2] + turret_radius + 0.02)
    )
    labels[turret_mask] = "turret"
    labels[gun_mask | mantlet] = "gun"

    print(
        "ABRAMS split",
        "center",
        turret_center,
        "radius",
        turret_radius,
        "barrel",
        (barrel_x, barrel_y),
        "gun_front",
        gun_front,
        "counts",
        {k: int((labels == k).sum()) for k in ("hull", "turret", "gun")},
    )
    return labels, owners, turret_center, barrel_x, barrel_y, all_pos


def prepare_abrams():
    gltf, blob = load_glb(SRC_ABRAMS)
    prims, _, _ = gather_prims(gltf, blob)
    labels, owners, turret_center, barrel_x, barrel_y, _ = classify_abrams(prims)

    grouped = {"hull": {}, "turret": {}, "gun": {}}
    cursor = 0
    for pi, p in enumerate(prims):
        ntri = len(p["idx"])
        lab = labels[cursor : cursor + ntri]
        cursor += ntri
        for part in ("hull", "turret", "gun"):
            mask = lab == part
            subset = reindex_subset(p["pos"], p["nrm"], p["uv"], p["idx"], mask)
            if subset is None:
                continue
            grouped[part].setdefault(p["material"], []).append(subset)

    # Ground and center using the full assembled model, then shift turret/gun locally.
    assembled = []
    for part in grouped.values():
        for chunks in part.values():
            assembled.extend(chunks)
    all_pos = np.vstack([c["pos"] for c in assembled])
    mn = all_pos.min(axis=0)
    mx = all_pos.max(axis=0)
    center = (mn + mx) * 0.5
    shift = np.array([-center[0], -mn[1], -center[2]], dtype=np.float64)
    turret_origin = np.array(
        [turret_center[0] + shift[0], max(deck_y_world(turret_center, shift), 0.0), turret_center[2] + shift[2]],
        dtype=np.float64,
    )
    gun_origin = np.array(
        [barrel_x + shift[0], barrel_y + shift[1], turret_center[2] + shift[2] + 0.08],
        dtype=np.float64,
    )

    def apply_shift(chunks, origin):
        out = []
        for c in chunks:
            d = dict(c)
            d["pos"] = (c["pos"] + shift - origin).astype(np.float32)
            out.append(d)
        return out

    builder = GlbBuilder()
    copy_material_tables(builder, gltf, blob)

    def add_part_meshes(part_name, origin):
        mesh_nodes = []
        for mat, chunks in grouped[part_name].items():
            merged = concat_parts(apply_shift(chunks, origin))
            prim = builder.add_primitive(merged["pos"], merged["nrm"], merged["uv"], merged["idx"], mat)
            mesh_id = builder.add_mesh(f"{part_name}_{mat}", [prim])
            mesh_nodes.append(builder.add_node(f"{part_name}_mesh_{mat}", mesh=mesh_id))
        return mesh_nodes

    hull_children = add_part_meshes("hull", np.zeros(3))
    turret_mesh_nodes = add_part_meshes("turret", turret_origin)
    gun_mesh_nodes = add_part_meshes("gun", gun_origin)

    gun_node = builder.add_node(
        "gun",
        children=gun_mesh_nodes,
        translation=(gun_origin - turret_origin),
    )
    turret_node = builder.add_node(
        "turret",
        children=turret_mesh_nodes + [gun_node],
        translation=turret_origin,
    )
    hull_node = builder.add_node("hull", children=hull_children)
    root = builder.add_node("abrams", children=[hull_node, turret_node])
    builder.write(OUT_TANK, [root])
    print("Wrote", OUT_TANK, "bytes", OUT_TANK.stat().st_size)
    print("turret_origin", turret_origin, "gun_origin", gun_origin)


def deck_y_world(turret_center, shift):
    return float(turret_center[1] + shift[1] - 0.02)


def is_descendant(parent, node, ancestor_names, nodes):
    cur = node
    while cur is not None:
        if nodes[cur].get("name") in ancestor_names:
            return True
        cur = parent[cur]
    return False


def prepare_apache():
    gltf, blob = load_glb(SRC_APACHE)
    prims, worlds, parent = gather_prims(gltf, blob)
    nodes = gltf["nodes"]
    name_to_idx = {n.get("name"): i for i, n in enumerate(nodes)}
    main_i = name_to_idx["MainRotor_Pivot"]
    tail_i = name_to_idx["TailRotor_Pivot"]

    body = {}
    main = {}
    tail = {}
    for p in prims:
        if is_descendant(parent, p["node"], {"MainRotor_Pivot"}, nodes):
            main.setdefault(p["material"], []).append(p)
        elif is_descendant(parent, p["node"], {"TailRotor_Pivot"}, nodes):
            tail.setdefault(p["material"], []).append(p)
        else:
            body.setdefault(p["material"], []).append(p)

    def bake_group(group, origin_inv=None):
        baked = {}
        for mat, items in group.items():
            parts = []
            for it in items:
                pos = it["pos"]
                nrm = it["nrm"]
                if origin_inv is not None:
                    pos = transform_points(origin_inv, pos)
                    nrm = transform_normals(origin_inv, nrm)
                parts.append({"pos": pos.astype(np.float32), "nrm": nrm, "uv": it["uv"], "idx": it["idx"]})
            baked[mat] = concat_parts(parts)
        return baked

    body_baked = bake_group(body)
    main_inv = np.linalg.inv(worlds[main_i])
    tail_inv = np.linalg.inv(worlds[tail_i])
    main_baked = bake_group(main, main_inv)
    tail_baked = bake_group(tail, tail_inv)

    builder = GlbBuilder()
    copy_material_tables(builder, gltf, blob)
    extras = {}
    if gltf.get("extensionsUsed"):
        extras["extensionsUsed"] = gltf["extensionsUsed"]

    def add_group(prefix, baked):
        children = []
        for mat, mesh in baked.items():
            prim = builder.add_primitive(mesh["pos"], mesh["nrm"], mesh["uv"], mesh["idx"], mat)
            mesh_id = builder.add_mesh(f"{prefix}_{mat}", [prim])
            children.append(builder.add_node(f"{prefix}_mesh_{mat}", mesh=mesh_id))
        return children

    body_children = add_group("body", body_baked)
    main_children = add_group("main_rotor", main_baked)
    tail_children = add_group("tail_rotor", tail_baked)

    main_t = worlds[main_i][:3, 3]
    tail_t = worlds[tail_i][:3, 3]
    main_node = builder.add_node("main_rotor", children=main_children, translation=main_t)
    tail_node = builder.add_node("tail_rotor", children=tail_children, translation=tail_t)
    body_node = builder.add_node("body", children=body_children)
    root = builder.add_node("apache", children=[body_node, main_node, tail_node])
    builder.write(OUT_APACHE, [root], extras=extras)
    print("Wrote", OUT_APACHE, "bytes", OUT_APACHE.stat().st_size)
    print("main_rotor", main_t, "tail_rotor", tail_t)
    print("apache mesh counts body/main/tail", len(body_baked), len(main_baked), len(tail_baked))


def main():
    if not SRC_ABRAMS.exists() or not SRC_APACHE.exists():
        raise SystemExit("Source GLBs missing under /tmp/import-models")
    prepare_abrams()
    prepare_apache()


if __name__ == "__main__":
    main()
