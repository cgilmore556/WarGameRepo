#!/usr/bin/env python3
"""Generate detailed multi-part PBR GLB models for Desert Valley RTS."""
from __future__ import annotations

import math
from pathlib import Path

import numpy as np
import trimesh
from PIL import Image
from trimesh.visual.material import PBRMaterial
from trimesh.visual.texture import TextureVisuals

ROOT = Path("/workspace")
TEX = ROOT / "assets" / "textures"
OUT = ROOT / "assets" / "models"
OUT.mkdir(parents=True, exist_ok=True)


def load_img(path: Path, size: int = 512) -> Image.Image:
    img = Image.open(path).convert("RGB")
    if img.size[0] != size:
        img = img.resize((size, size), Image.Resampling.LANCZOS)
    return img


SAND = load_img(TEX / "aerial_sand" / "aerial_sand_diff_1k.jpg")
SAND_N = load_img(TEX / "aerial_sand" / "aerial_sand_nor_gl_1k.jpg")
METAL = load_img(TEX / "metal_plate_02" / "metal_plate_02_diff_1k.jpg")
METAL_N = load_img(TEX / "metal_plate_02" / "metal_plate_02_nor_gl_1k.jpg")
RUST = load_img(TEX / "rusty_metal_02" / "rusty_metal_02_diff_1k.jpg")
CONCRETE = load_img(TEX / "concrete_floor_worn_001" / "concrete_floor_worn_001_diff_1k.jpg")
CONCRETE_N = load_img(TEX / "concrete_floor_worn_001" / "concrete_floor_worn_001_nor_gl_1k.jpg")
MUD = load_img(TEX / "brown_mud_rocks_01" / "brown_mud_rocks_01_diff_1k.jpg")
ROCK = load_img(TEX / "rock_boulder_dry" / "rock_boulder_dry_diff_1k.jpg")
ASPHALT = load_img(TEX / "asphalt_02" / "asphalt_02_diff_1k.jpg")


def tint(img: Image.Image, rgb: tuple[float, float, float], mix: float = 0.55) -> Image.Image:
    arr = np.asarray(img).astype(np.float32) / 255.0
    color = np.array(rgb, dtype=np.float32)
    out = arr * (1.0 - mix) + color * mix
    out = np.clip(out * 0.92 + arr * 0.08, 0, 1)
    return Image.fromarray((out * 255).astype(np.uint8), "RGB")


OLIVE = tint(METAL, (0.28, 0.34, 0.18), 0.62)
TAN = tint(METAL, (0.62, 0.52, 0.32), 0.58)
DARK = tint(METAL, (0.12, 0.13, 0.12), 0.7)
GLASS = tint(METAL, (0.18, 0.28, 0.32), 0.45)
SANDBAG = tint(SAND, (0.55, 0.46, 0.28), 0.4)
ORANGE = tint(METAL, (0.85, 0.42, 0.08), 0.7)
YELLOW = tint(METAL, (0.82, 0.72, 0.12), 0.65)


def pbr(img: Image.Image, metallic: float, roughness: float, nrm: Image.Image | None = None, emissive=None) -> PBRMaterial:
    kwargs = dict(
        baseColorTexture=img,
        metallicFactor=metallic,
        roughnessFactor=roughness,
    )
    if nrm is not None:
        kwargs["normalTexture"] = nrm
    if emissive is not None:
        kwargs["emissiveFactor"] = emissive
    return PBRMaterial(**kwargs)


MAT_OLIVE = pbr(OLIVE, 0.55, 0.42, METAL_N)
MAT_TAN = pbr(TAN, 0.48, 0.46, METAL_N)
MAT_DARK = pbr(DARK, 0.72, 0.35, METAL_N)
MAT_METAL = pbr(METAL, 0.85, 0.28, METAL_N)
MAT_RUST = pbr(RUST, 0.65, 0.55)
MAT_GLASS = pbr(GLASS, 0.05, 0.08)
MAT_CONCRETE = pbr(CONCRETE, 0.05, 0.82, CONCRETE_N)
MAT_SAND = pbr(SAND, 0.0, 0.9, SAND_N)
MAT_SANDBAG = pbr(SANDBAG, 0.0, 0.88, SAND_N)
MAT_MUD = pbr(MUD, 0.0, 0.92)
MAT_ROCK = pbr(ROCK, 0.02, 0.86)
MAT_ASPHALT = pbr(ASPHALT, 0.04, 0.78)
MAT_ORANGE = pbr(ORANGE, 0.2, 0.4)
MAT_YELLOW = pbr(YELLOW, 0.15, 0.38)
MAT_GLOW = pbr(YELLOW, 0.1, 0.3, emissive=(1.0, 0.75, 0.15))


def box_uv(extents, transform=None) -> trimesh.Trimesh:
    mesh = trimesh.creation.box(extents=extents)
    if transform is not None:
        mesh.apply_transform(transform)
    v = mesh.vertices
    # planar UV from dominant axis
    uv = np.zeros((len(v), 2), dtype=np.float64)
    n = mesh.vertex_normals
    ax = np.argmax(np.abs(n), axis=1)
    for i, a in enumerate(ax):
        if a == 0:
            uv[i] = (v[i, 2], v[i, 1])
        elif a == 1:
            uv[i] = (v[i, 0], v[i, 2])
        else:
            uv[i] = (v[i, 0], v[i, 1])
    uv = (uv - uv.min(axis=0)) / (np.ptp(uv, axis=0) + 1e-6)
    mesh.visual = TextureVisuals(uv=uv, material=MAT_OLIVE)
    return mesh


def cyl_uv(radius, height, sections=24) -> trimesh.Trimesh:
    mesh = trimesh.creation.cylinder(radius=radius, height=height, sections=sections)
    v = mesh.vertices
    uv = np.zeros((len(v), 2))
    ang = np.arctan2(v[:, 0], v[:, 2])
    uv[:, 0] = (ang + math.pi) / (2 * math.pi)
    uv[:, 1] = (v[:, 1] - v[:, 1].min()) / (np.ptp(v[:, 1]) + 1e-6)
    mesh.visual = TextureVisuals(uv=uv, material=MAT_OLIVE)
    return mesh


def apply_mat(mesh: trimesh.Trimesh, mat: PBRMaterial) -> trimesh.Trimesh:
    uv = None
    if hasattr(mesh.visual, "uv") and mesh.visual.uv is not None:
        uv = mesh.visual.uv
    else:
        v = mesh.vertices
        uv = np.stack([v[:, 0], v[:, 2]], axis=1)
        uv = (uv - uv.min(0)) / (np.ptp(uv, 0) + 1e-6)
    mesh.visual = TextureVisuals(uv=uv, material=mat)
    return mesh


def translate(mesh, xyz):
    mesh = mesh.copy()
    mesh.apply_translation(xyz)
    return mesh


def rotate(mesh, axis, angle, point=None):
    mesh = mesh.copy()
    T = trimesh.transformations.rotation_matrix(angle, axis, point)
    mesh.apply_transform(T)
    return mesh


class Builder:
    def __init__(self):
        self.scene = trimesh.Scene()
        self._i = 0

    def add(self, mesh: trimesh.Trimesh, name: str, mat: PBRMaterial | None = None, parent: str | None = None, transform=None):
        if mat is not None:
            mesh = apply_mat(mesh, mat)
        node = name
        geom = f"{name}_geom_{self._i}"
        self._i += 1
        kwargs = {"geom_name": geom, "node_name": node}
        if transform is not None:
            kwargs["transform"] = transform
        if parent:
            kwargs["parent_node_name"] = parent
        self.scene.add_geometry(mesh, **kwargs)
        return node

    def empty(self, name: str, parent: str | None = None, transform=None):
        self.scene.graph.update(frame_to=name, frame_from=parent or self.scene.graph.base_frame, matrix=transform if transform is not None else np.eye(4))

    def export(self, path: Path):
        path.parent.mkdir(parents=True, exist_ok=True)
        self.scene.export(path)
        print(f"wrote {path} ({path.stat().st_size} bytes)")


def wheel(radius=0.48, width=0.32) -> trimesh.Trimesh:
    tire = cyl_uv(radius, width, 28)
    tire.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [0, 0, 1]))
    hub = cyl_uv(radius * 0.45, width * 1.05, 16)
    hub.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [0, 0, 1]))
    apply_mat(tire, MAT_DARK)
    apply_mat(hub, MAT_METAL)
    return trimesh.util.concatenate([tire, hub])


def sandbag_row(length=4.0, bags=7) -> trimesh.Trimesh:
    parts = []
    for i in range(bags):
        b = trimesh.creation.capsule(radius=0.18, height=0.42, count=[8, 8])
        b.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [0, 0, 1]))
        x = -length / 2 + (i + 0.5) * (length / bags)
        b.apply_translation([x, 0.18, 0])
        apply_mat(b, MAT_SANDBAG)
        parts.append(b)
        if i < bags - 1:
            b2 = b.copy()
            b2.apply_translation([length / bags * 0.5, 0.32, 0.02])
            parts.append(b2)
    return trimesh.util.concatenate(parts)


def build_apache():
    b = Builder()
    # fuselage
    fuse = box_uv([1.15, 1.05, 6.4])
    fuse.apply_translation([0, 1.35, 0.2])
    b.add(fuse, "fuselage", MAT_OLIVE)
    nose = box_uv([0.85, 0.72, 1.6])
    nose.apply_translation([0, 1.15, 3.7])
    b.add(nose, "nose", MAT_OLIVE)
    cockpit = box_uv([0.78, 0.55, 1.7])
    cockpit.apply_translation([0, 1.85, 2.55])
    b.add(cockpit, "cockpit_glass", MAT_GLASS)
    rear_glass = box_uv([0.7, 0.42, 1.1])
    rear_glass.apply_translation([0, 1.95, 1.15])
    b.add(rear_glass, "gunner_glass", MAT_GLASS)
    # engines
    for sx, name in ((-0.72, "engine_l"), (0.72, "engine_r")):
        eng = cyl_uv(0.28, 1.8, 20)
        eng.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [1, 0, 0]))
        eng.apply_translation([sx, 1.85, -0.4])
        b.add(eng, name, MAT_DARK)
        intake = cyl_uv(0.22, 0.18, 16)
        intake.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [1, 0, 0]))
        intake.apply_translation([sx, 1.85, 0.55])
        b.add(intake, name + "_intake", MAT_METAL)
    # stub wings + rocket pods
    for sx, side in ((-1, "l"), (1, "r")):
        wing = box_uv([1.7, 0.1, 0.7])
        wing.apply_translation([sx * 1.35, 1.25, 0.3])
        b.add(wing, f"wing_{side}", MAT_OLIVE)
        pod = cyl_uv(0.18, 1.15, 16)
        pod.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [1, 0, 0]))
        pod.apply_translation([sx * 1.85, 1.12, 0.35])
        b.add(pod, f"rocket_pod_{side}", MAT_DARK)
        for i in range(4):
            tube = cyl_uv(0.045, 1.05, 10)
            tube.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [1, 0, 0]))
            ox = sx * 1.85 + ((i % 2) - 0.5) * 0.12
            oy = 1.12 + ((i // 2) - 0.5) * 0.12
            tube.apply_translation([ox, oy, 0.35])
            b.add(tube, f"rocket_{side}_{i}", MAT_METAL)
        missile = cyl_uv(0.07, 1.35, 12)
        missile.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [1, 0, 0]))
        missile.apply_translation([sx * 1.15, 1.12, 0.4])
        b.add(missile, f"hellfire_{side}", MAT_TAN)
    # chin gun
    chin = cyl_uv(0.08, 0.9, 12)
    chin.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [1, 0, 0]))
    chin.apply_translation([0, 0.85, 3.3])
    b.add(chin, "chin_gun", MAT_DARK)
    turret = cyl_uv(0.16, 0.22, 14)
    turret.apply_translation([0, 0.95, 2.9])
    b.add(turret, "chin_turret", MAT_METAL)
    # tail boom
    boom = box_uv([0.38, 0.38, 4.2])
    boom.apply_translation([0, 1.45, -4.6])
    b.add(boom, "tail_boom", MAT_OLIVE)
    fin = box_uv([0.08, 1.15, 0.7])
    fin.apply_translation([0, 2.05, -6.5])
    b.add(fin, "tail_fin", MAT_OLIVE)
    stab = box_uv([1.6, 0.08, 0.45])
    stab.apply_translation([0, 1.55, -6.2])
    b.add(stab, "stabilizer", MAT_OLIVE)
    # landing gear
    for sx in (-0.55, 0.55):
        strut = cyl_uv(0.05, 0.7, 10)
        strut.apply_translation([sx, 0.55, 1.4])
        b.add(strut, f"gear_strut_{sx}", MAT_METAL)
        w = wheel(0.22, 0.12)
        w.apply_translation([sx, 0.22, 1.4])
        b.add(w, f"gear_wheel_{sx}", MAT_DARK)
    tail_wheel = wheel(0.14, 0.08)
    tail_wheel.apply_translation([0, 0.14, -5.6])
    b.add(tail_wheel, "tail_wheel", MAT_DARK)
    # mast
    mast = cyl_uv(0.12, 0.55, 14)
    mast.apply_translation([0, 2.15, 0.1])
    b.add(mast, "rotor_mast", MAT_METAL)
    # main rotor node
    b.empty("main_rotor", transform=trimesh.transformations.translation_matrix([0, 2.45, 0.1]))
    hub = cyl_uv(0.22, 0.16, 16)
    b.add(hub, "main_hub", MAT_METAL, parent="main_rotor")
    for i in range(4):
        blade = box_uv([0.28, 0.045, 5.6])
        blade.apply_translation([0, 0, 2.7])
        ang = i * math.pi / 2
        T = trimesh.transformations.rotation_matrix(ang, [0, 1, 0])
        blade.apply_transform(T)
        b.add(blade, f"main_blade_{i}", MAT_DARK, parent="main_rotor")
        tip = box_uv([0.28, 0.05, 0.35])
        tip.apply_translation([0, 0, 5.35])
        tip.apply_transform(T)
        b.add(tip, f"main_tip_{i}", MAT_YELLOW, parent="main_rotor")
    # tail rotor
    b.empty("tail_rotor", transform=trimesh.transformations.translation_matrix([0.28, 2.05, -6.55]))
    thub = cyl_uv(0.08, 0.1, 12)
    thub.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [0, 0, 1]))
    b.add(thub, "tail_hub", MAT_METAL, parent="tail_rotor")
    for i in range(4):
        tb = box_uv([0.08, 0.03, 0.85])
        tb.apply_translation([0, 0, 0.4])
        tb.apply_transform(trimesh.transformations.rotation_matrix(i * math.pi / 2, [1, 0, 0]))
        b.add(tb, f"tail_blade_{i}", MAT_DARK, parent="tail_rotor")
    b.export(OUT / "apache.glb")


def build_rocket_artillery():
    b = Builder()
    hull = box_uv([2.15, 0.85, 4.6])
    hull.apply_translation([0, 0.95, 0])
    b.add(hull, "hull", MAT_TAN)
    cab = box_uv([2.05, 0.95, 1.5])
    cab.apply_translation([0, 1.7, 1.35])
    b.add(cab, "cab", MAT_TAN)
    glass = box_uv([1.85, 0.45, 0.08])
    glass.apply_translation([0, 1.85, 2.12])
    b.add(glass, "windshield", MAT_GLASS)
    hood = box_uv([1.9, 0.28, 0.9])
    hood.apply_translation([0, 1.35, 2.15])
    b.add(hood, "hood", MAT_TAN)
    bed = box_uv([2.05, 0.18, 2.3])
    bed.apply_translation([0, 1.42, -1.05])
    b.add(bed, "bed", MAT_DARK)
    bumper = box_uv([2.2, 0.22, 0.18])
    bumper.apply_translation([0, 0.7, 2.4])
    b.add(bumper, "bumper", MAT_DARK)
    for i, z in enumerate((1.45, -1.35)):
        for sx, side in ((-1.05, "l"), (1.05, "r")):
            w = wheel(0.48, 0.34)
            w.apply_translation([sx, 0.48, z])
            b.add(w, f"wheel_{side}{i}", MAT_DARK)
            fender = box_uv([0.28, 0.18, 1.05])
            fender.apply_translation([sx * 0.95, 1.05, z])
            b.add(fender, f"fender_{side}{i}", MAT_TAN)
    # launcher pivot
    b.empty("launcher", transform=trimesh.transformations.translation_matrix([0, 1.55, -1.05]))
    rack = box_uv([1.7, 0.18, 1.9])
    rack.apply_translation([0, 0.2, 0])
    b.add(rack, "rack_base", MAT_OLIVE, parent="launcher")
    for row in range(3):
        for col in range(4):
            tube = cyl_uv(0.11, 1.85, 14)
            tube.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [1, 0, 0]))
            x = (col - 1.5) * 0.32
            y = 0.42 + row * 0.28
            tube.apply_translation([x, y, 0.05])
            b.add(tube, f"tube_{row}_{col}", MAT_DARK, parent="launcher")
            tip = cyl_uv(0.09, 0.12, 10)
            tip.apply_transform(trimesh.transformations.rotation_matrix(math.pi / 2, [1, 0, 0]))
            tip.apply_translation([x, y, 0.95])
            b.add(tip, f"warhead_{row}_{col}", MAT_ORANGE, parent="launcher")
    b.export(OUT / "rocket_artillery.glb")


def build_harvester():
    b = Builder()
    chassis = box_uv([2.4, 0.55, 6.2])
    chassis.apply_translation([0, 0.85, 0])
    b.add(chassis, "chassis", MAT_TAN)
    cab = box_uv([2.2, 1.35, 1.7])
    cab.apply_translation([0, 1.75, 2.05])
    b.add(cab, "cab", MAT_TAN)
    glass = box_uv([2.0, 0.55, 0.08])
    glass.apply_translation([0, 2.05, 2.92])
    b.add(glass, "windshield", MAT_GLASS)
    hopper = box_uv([2.15, 1.45, 3.1])
    hopper.apply_translation([0, 1.85, -1.15])
    b.add(hopper, "hopper", MAT_OLIVE)
    rim = box_uv([2.25, 0.12, 3.2])
    rim.apply_translation([0, 2.6, -1.15])
    b.add(rim, "hopper_rim", MAT_METAL)
    scoop = box_uv([1.8, 0.18, 1.1])
    scoop.apply_translation([0, 0.55, 3.35])
    scoop.apply_transform(trimesh.transformations.rotation_matrix(-0.35, [1, 0, 0], point=[0, 0.55, 3.35]))
    b.add(scoop, "scoop", MAT_METAL)
    conveyor = box_uv([0.7, 0.18, 2.4])
    conveyor.apply_translation([0, 1.35, 1.0])
    conveyor.apply_transform(trimesh.transformations.rotation_matrix(0.4, [1, 0, 0], point=[0, 1.35, 1.0]))
    b.add(conveyor, "conveyor", MAT_DARK)
    exhaust = cyl_uv(0.08, 1.1, 10)
    exhaust.apply_translation([0.85, 2.3, 1.4])
    b.add(exhaust, "exhaust", MAT_RUST)
    for i, z in enumerate((2.1, 0.2, -2.0)):
        for sx, side in ((-1.15, "l"), (1.15, "r")):
            w = wheel(0.52, 0.38)
            w.apply_translation([sx, 0.52, z])
            b.add(w, f"wheel_{side}{i}", MAT_DARK)
    beacon = cyl_uv(0.08, 0.16, 10)
    beacon.apply_translation([0, 2.55, 2.05])
    b.add(beacon, "beacon", MAT_ORANGE)
    b.export(OUT / "harvester.glb")


def add_sandbags_around(b: Builder, w: float, d: float, y: float = 0.0):
    bags_f = sandbag_row(w * 0.9, 8)
    bags_f.apply_translation([0, y, d / 2 + 0.35])
    b.add(bags_f, "sandbags_front", MAT_SANDBAG)
    bags_b = sandbag_row(w * 0.9, 8)
    bags_b.apply_translation([0, y, -d / 2 - 0.35])
    b.add(bags_b, "sandbags_back", MAT_SANDBAG)


def build_command_hq():
    b = Builder()
    pad = box_uv([14.0, 0.25, 12.0])
    pad.apply_translation([0, 0.12, 0])
    b.add(pad, "pad", MAT_CONCRETE)
    body = box_uv([9.5, 3.4, 7.2])
    body.apply_translation([0, 1.95, 0])
    b.add(body, "body", MAT_TAN)
    roof = box_uv([10.0, 0.28, 7.6])
    roof.apply_translation([0, 3.75, 0])
    b.add(roof, "roof", MAT_DARK)
    upper = box_uv([5.2, 2.1, 4.4])
    upper.apply_translation([-1.2, 4.85, -0.4])
    b.add(upper, "upper", MAT_TAN)
    for i, x in enumerate((-3.2, -1.1, 1.1, 3.2)):
        win = box_uv([1.1, 0.85, 0.08])
        win.apply_translation([x, 2.2, 3.64])
        b.add(win, f"window_{i}", MAT_GLASS)
    door = box_uv([1.4, 2.1, 0.1])
    door.apply_translation([0, 1.3, 3.65])
    b.add(door, "door", MAT_DARK)
    # radar
    b.empty("radar", transform=trimesh.transformations.translation_matrix([2.4, 3.95, -1.6]))
    mast = cyl_uv(0.12, 1.6, 12)
    mast.apply_translation([0, 0.8, 0])
    b.add(mast, "radar_mast", MAT_METAL, parent="radar")
    dish = trimesh.creation.uv_sphere(radius=1.15, count=[18, 18])
    dish.apply_scale([1.0, 0.28, 1.0])
    dish.apply_translation([0, 1.7, 0])
    dish.apply_transform(trimesh.transformations.rotation_matrix(0.7, [1, 0, 0], point=[0, 1.7, 0]))
    b.add(dish, "radar_dish", MAT_METAL, parent="radar")
    antenna = cyl_uv(0.04, 2.4, 8)
    antenna.apply_translation([-3.6, 5.0, -2.4])
    b.add(antenna, "antenna", MAT_METAL)
    flagpole = cyl_uv(0.05, 4.2, 8)
    flagpole.apply_translation([4.2, 2.2, 4.6])
    b.add(flagpole, "flagpole", MAT_METAL)
    flag = box_uv([1.3, 0.7, 0.04])
    flag.apply_translation([4.85, 3.9, 4.6])
    b.add(flag, "flag", MAT_OLIVE)
    add_sandbags_around(b, 9.5, 7.2)
    b.export(OUT / "command_hq.glb")


def build_supply_depot():
    b = Builder()
    pad = box_uv([13.0, 0.22, 11.0])
    pad.apply_translation([0, 0.11, 0])
    b.add(pad, "pad", MAT_CONCRETE)
    hall = box_uv([8.4, 3.6, 7.0])
    hall.apply_translation([-1.2, 2.0, 0])
    b.add(hall, "hall", MAT_OLIVE)
    roof = box_uv([8.8, 0.25, 7.4])
    roof.apply_translation([-1.2, 3.9, 0])
    b.add(roof, "roof", MAT_DARK)
    dock = box_uv([3.2, 1.1, 4.2])
    dock.apply_translation([4.4, 0.7, 0])
    b.add(dock, "dock", MAT_CONCRETE)
    door = box_uv([2.6, 2.4, 0.12])
    door.apply_translation([3.05, 1.5, 0])
    b.add(door, "bay_door", MAT_DARK)
    for i, z in enumerate((-2.2, 0.0, 2.2)):
        silo = cyl_uv(0.85, 3.4, 20)
        silo.apply_translation([4.6, 1.9, z])
        b.add(silo, f"silo_{i}", MAT_TAN)
        cap = cyl_uv(0.9, 0.18, 16)
        cap.apply_translation([4.6, 3.65, z])
        b.add(cap, f"silo_cap_{i}", MAT_METAL)
    crate = box_uv([1.1, 0.9, 1.1])
    crate.apply_translation([-3.4, 0.7, 3.8])
    b.add(crate, "crate_a", MAT_SANDBAG)
    crate2 = crate.copy()
    crate2.apply_translation([1.3, 0, 0.2])
    b.add(crate2, "crate_b", MAT_OLIVE)
    add_sandbags_around(b, 8.4, 7.0)
    b.export(OUT / "supply_depot.glb")


def build_war_factory():
    b = Builder()
    pad = box_uv([16.0, 0.22, 13.0])
    pad.apply_translation([0, 0.11, 0])
    b.add(pad, "pad", MAT_CONCRETE)
    hall = box_uv([11.0, 4.4, 8.5])
    hall.apply_translation([-1.0, 2.4, 0])
    b.add(hall, "hall", MAT_OLIVE)
    roof = box_uv([11.6, 0.3, 9.0])
    roof.apply_translation([-1.0, 4.7, 0])
    b.add(roof, "roof", MAT_DARK)
    door = box_uv([4.2, 3.2, 0.14])
    door.apply_translation([-1.0, 1.8, 4.3])
    b.add(door, "factory_door", MAT_DARK)
    for i, x in enumerate((-4.2, 2.2)):
        stack = cyl_uv(0.38, 3.2, 16)
        stack.apply_translation([x, 6.1, -2.6])
        b.add(stack, f"stack_{i}", MAT_RUST)
    crane_beam = box_uv([8.0, 0.22, 0.28])
    crane_beam.apply_translation([-1.0, 4.95, 1.5])
    b.add(crane_beam, "crane", MAT_METAL)
    annex = box_uv([3.4, 2.6, 4.0])
    annex.apply_translation([6.0, 1.5, -1.5])
    b.add(annex, "annex", MAT_TAN)
    # helipad beside factory
    heli = cyl_uv(3.1, 0.12, 32)
    heli.apply_translation([6.2, 0.18, 3.6])
    b.add(heli, "helipad", MAT_ASPHALT)
    hmark = cyl_uv(1.3, 0.04, 24)
    hmark.apply_translation([6.2, 0.26, 3.6])
    b.add(hmark, "helipad_mark", MAT_YELLOW)
    add_sandbags_around(b, 11.0, 8.5)
    b.export(OUT / "war_factory.glb")


def build_supply_field_marker():
    b = Builder()
    for i, (x, z) in enumerate(((-1.2, -0.8), (0.9, -0.6), (-0.4, 1.0), (1.3, 0.9), (0.1, 0.1))):
        crate = box_uv([1.15, 0.95, 1.15])
        crate.apply_translation([x, 0.5, z])
        b.add(crate, f"crate_{i}", MAT_SANDBAG if i % 2 == 0 else MAT_OLIVE)
        band = box_uv([1.18, 0.08, 1.18])
        band.apply_translation([x, 0.55, z])
        b.add(band, f"band_{i}", MAT_GLOW)
    beacon = cyl_uv(0.08, 2.4, 10)
    beacon.apply_translation([0, 1.4, 0])
    b.add(beacon, "beacon_pole", MAT_METAL)
    lamp = trimesh.creation.uv_sphere(radius=0.22, count=[12, 12])
    lamp.apply_translation([0, 2.7, 0])
    b.add(lamp, "beacon_lamp", MAT_GLOW)
    b.export(OUT / "supply_field.glb")


def build_rally_flag():
    b = Builder()
    pole = cyl_uv(0.04, 2.4, 8)
    pole.apply_translation([0, 1.2, 0])
    b.add(pole, "pole", MAT_METAL)
    flag = box_uv([0.9, 0.5, 0.03])
    flag.apply_translation([0.48, 2.05, 0])
    b.add(flag, "flag", MAT_YELLOW)
    b.export(OUT / "rally_flag.glb")


def build_selection_ring():
    # torus-like ring
    ring = trimesh.creation.annulus(r_min=1.15, r_max=1.35, height=0.04, sections=48)
    b = Builder()
    b.add(ring, "ring", MAT_GLOW)
    b.export(OUT / "selection_ring.glb")


if __name__ == "__main__":
    build_apache()
    build_rocket_artillery()
    build_harvester()
    build_command_hq()
    build_supply_depot()
    build_war_factory()
    build_supply_field_marker()
    build_rally_flag()
    build_selection_ring()
    print("done")
