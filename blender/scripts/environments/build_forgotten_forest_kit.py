#!/usr/bin/env python3
"""
build_forgotten_forest_kit.py
Builds organic, stylized fantasy modular assets (Breath of the Wild inspired)
in Blender 5.3.1 and exports individual GLBs (+Y up, origin at base) to
assets/environments/forgotten_forest/.

Does NOT touch HERO_MALE* or HERO_FEMALE*.
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Matrix, Vector

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
OUT_BLEND = os.path.join(PROJECT_ROOT, "blender/environments/forgotten_forest/ELYNDRA_FORGOTTEN_FOREST_KIT.blend")
OUT_DIR = os.path.join(PROJECT_ROOT, "assets/environments/forgotten_forest")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hex_to_rgba(h, a=1.0):
    h = h.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    # sRGB to linear approximation
    return (r ** 2.2, g ** 2.2, b ** 2.2, a)


def make_mat(name, hex_color, roughness=0.85, emission_hex=None, emission_strength=0.0):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_color)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = 0.0
        if emission_hex and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emission_hex)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def finalize_and_export(objects, filename, shade_smooth=False):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]

    for obj in objects:
        if obj.type == "MESH":
            for p in obj.data.polygons:
                p.use_smooth = shade_smooth

    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        use_selection=True,
        export_materials="EXPORT",
        export_animations=False,
    )
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"Exported {filename} ({size_kb:.1f} KB)")


def create_tapered_branch(name, points, radii, mat, segments=7):
    bm = bmesh.new()
    rings = []
    for i, (pt, rad) in enumerate(zip(points, radii)):
        if i < len(points) - 1:
            tangent = (points[i + 1] - pt).normalized()
        else:
            tangent = (pt - points[i - 1]).normalized()
        ref = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.85 else Vector((0.0, 1.0, 0.0))
        binorm = tangent.cross(ref).normalized()
        norm = binorm.cross(tangent).normalized()
        ring = []
        for s in range(segments):
            ang = 2.0 * math.pi * s / segments
            offset = (binorm * math.cos(ang) + norm * math.sin(ang)) * rad
            ring.append(bm.verts.new(pt + offset))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segments):
            ns = (s + 1) % segments
            bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def create_foliage_clump(name, center, radius, scale_vec, seed, mat):
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=radius)
    for v in bm.verts:
        n = (
            math.sin(v.co.x * 3.1 + seed) * 0.14
            + math.cos(v.co.y * 2.7 - seed * 0.5) * 0.12
            + math.sin(v.co.z * 3.4 + seed * 1.3) * 0.10
            + rng.uniform(-0.06, 0.06)
        )
        v.co *= (1.0 + n)
        if v.co.z < -radius * 0.25:
            v.co.z *= 0.65  # slightly flat bottom silhouette
        v.co.x *= scale_vec[0]
        v.co.y *= scale_vec[1]
        v.co.z *= scale_vec[2]
        v.co += center

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def build_tree(filename, seed, height, lean_x, lean_y, mat_bark, mat_leaf_a, mat_leaf_b):
    rng = random.Random(seed)
    objs = []

    # Curved tapered trunk with flared base
    pts = [
        Vector((0.0, 0.0, 0.0)),
        Vector((lean_x * 0.15, lean_y * 0.15, height * 0.25)),
        Vector((lean_x * 0.55, lean_y * 0.55, height * 0.55)),
        Vector((lean_x * 0.90, lean_y * 0.85, height * 0.82)),
        Vector((lean_x, lean_y, height)),
    ]
    rads = [0.46, 0.28, 0.21, 0.14, 0.08]
    objs.append(create_tapered_branch(f"{filename}_trunk", pts, rads, mat_bark, segments=8))

    # 3 flared roots at base
    for r_idx in range(3):
        ang = r_idx * (2.0 * math.pi / 3.0) + rng.uniform(-0.25, 0.25)
        dx, dy = math.cos(ang), math.sin(ang)
        r_pts = [
            Vector((dx * 0.12, dy * 0.12, 0.55)),
            Vector((dx * 0.45, dy * 0.45, 0.18)),
            Vector((dx * 0.78, dy * 0.78, 0.0)),
        ]
        objs.append(create_tapered_branch(f"{filename}_root_{r_idx}", r_pts, [0.16, 0.11, 0.05], mat_bark, segments=6))

    # 3 branching limbs + layered lush foliage clumps
    clump_positions = [(Vector((lean_x, lean_y, height + 0.55)), 1.55, (1.15, 1.05, 0.82), mat_leaf_b)]
    for b_idx in range(3):
        ang = b_idx * (2.0 * math.pi / 3.0) + rng.uniform(-0.3, 0.3) + seed * 0.4
        dx, dy = math.cos(ang), math.sin(ang)
        start = pts[2].lerp(pts[3], rng.uniform(0.15, 0.85))
        reach = rng.uniform(1.1, 1.55)
        end = start + Vector((dx * reach, dy * reach, rng.uniform(0.85, 1.35)))
        mid = start.lerp(end, 0.5) + Vector((0.0, 0.0, 0.2))
        objs.append(create_tapered_branch(f"{filename}_branch_{b_idx}", [start, mid, end], [0.13, 0.09, 0.05], mat_bark, segments=6))
        mat_l = mat_leaf_a if b_idx % 2 == 0 else mat_leaf_b
        clump_positions.append((end + Vector((0.0, 0.0, 0.25)), rng.uniform(1.05, 1.35), (1.18, 1.05, 0.78), mat_l))

    # Extra lower accent clump for layered silhouette
    clump_positions.append((Vector((lean_x * 0.6 + 0.35, lean_y * 0.6 - 0.3, height * 0.72)), 1.15, (1.2, 1.1, 0.72), mat_leaf_a))

    for i, (cpos, rad, scl, mat_l) in enumerate(clump_positions):
        objs.append(create_foliage_clump(f"{filename}_leaf_{i}", cpos, rad, scl, seed * 10 + i, mat_l))

    finalize_and_export(objs, filename, shade_smooth=False)


def build_rock(filename, seed, scale_vec, mat_stone, mat_moss):
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        n = (
            math.sin(v.co.x * 2.8 + seed) * 0.18
            + math.cos(v.co.y * 2.4 - seed) * 0.16
            + math.sin(v.co.z * 3.1 + seed * 0.7) * 0.14
            + rng.uniform(-0.05, 0.05)
        )
        v.co *= (1.0 + n)
        v.co.x *= scale_vec[0]
        v.co.y *= scale_vec[1]
        v.co.z *= scale_vec[2]
        if v.co.z < -0.15:
            v.co.z = -0.15

    # Lift so base sits at z = 0
    min_z = min(v.co.z for v in bm.verts)
    for v in bm.verts:
        v.co.z -= min_z

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(filename)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(filename, mesh)
    obj.data.materials.append(mat_stone)
    obj.data.materials.append(mat_moss)
    # Assign mossy top faces
    for poly in obj.data.polygons:
        poly.material_index = 1 if poly.normal.z > 0.58 else 0
    bpy.context.collection.objects.link(obj)
    finalize_and_export([obj], filename, shade_smooth=False)


def create_beveled_block(name, size_xyz, center_xyz, mat, chip_seed=0):
    rng = random.Random(chip_seed)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size_xyz[0]
        v.co.y *= size_xyz[1]
        v.co.z *= size_xyz[2]
        if chip_seed:
            v.co.x += rng.uniform(-0.03, 0.03)
            v.co.y += rng.uniform(-0.03, 0.03)
            v.co.z += rng.uniform(-0.02, 0.02)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.055, segments=1, affect="EDGES", clamp_overlap=True)
    for v in bm.verts:
        v.co += Vector(center_xyz)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def build_stone_gateway(mat_stone, mat_moss, mat_rune):
    objs = []
    # Two stacked pillars (each 4 beveled blocks)
    for side_idx, sx in enumerate([-2.1, 2.1]):
        objs.append(create_beveled_block(f"gw_base_{side_idx}", (1.35, 1.35, 0.45), (sx, 0.0, 0.225), mat_stone, 10 + side_idx))
        for tier, (w, d, h, zc) in enumerate([
            (0.95, 0.95, 0.85, 0.88),
            (0.88, 0.88, 0.88, 1.74),
            (0.84, 0.84, 0.86, 2.61),
            (0.98, 0.98, 0.36, 3.22),
        ]):
            objs.append(create_beveled_block(f"gw_p_{side_idx}_{tier}", (w, d, h), (sx, 0.0, zc), mat_stone, 20 + side_idx * 10 + tier))
        # Subtle glowing rune inlay strip facing forward (-Y)
        objs.append(create_beveled_block(f"gw_rune_{side_idx}", (0.14, 0.08, 1.35), (sx, -0.45, 1.85), mat_rune, 0))

    # Multi-block arched lintel
    objs.append(create_beveled_block("gw_lintel_l", (2.15, 1.05, 0.62), (-1.45, 0.0, 3.70), mat_stone, 51))
    objs.append(create_beveled_block("gw_lintel_c", (1.65, 1.18, 0.82), (0.0, 0.0, 3.84), mat_stone, 52))
    objs.append(create_beveled_block("gw_lintel_r", (2.15, 1.05, 0.62), (1.45, 0.0, 3.70), mat_stone, 53))

    # Moss caps on top
    objs.append(create_beveled_block("gw_moss_l", (1.3, 0.85, 0.16), (-1.65, 0.08, 4.04), mat_moss, 61))
    objs.append(create_beveled_block("gw_moss_r", (1.2, 0.80, 0.16), (1.65, -0.06, 4.04), mat_moss, 62))
    objs.append(create_beveled_block("gw_moss_c", (1.1, 0.90, 0.18), (0.0, 0.04, 4.28), mat_moss, 63))

    finalize_and_export(objs, "stone_gateway.glb", shade_smooth=False)


def build_ruin_wall(mat_stone, mat_moss):
    objs = []
    blocks = [
        # Bottom row
        ((1.25, 0.68, 0.62), (-1.25, 0.0, 0.31), 71),
        ((1.15, 0.66, 0.64), (0.0, 0.02, 0.32), 72),
        ((1.20, 0.68, 0.60), (1.22, -0.02, 0.30), 73),
        # Middle row (stepped broken ruin)
        ((1.05, 0.62, 0.58), (-1.35, 0.0, 0.91), 74),
        ((1.10, 0.60, 0.56), (-0.15, 0.0, 0.90), 75),
        ((0.88, 0.58, 0.50), (0.95, 0.03, 0.85), 76),
        # Top partial row
        ((0.92, 0.56, 0.52), (-1.32, 0.02, 1.46), 77),
        ((0.72, 0.52, 0.38), (-0.28, -0.02, 1.37), 78),
    ]
    for i, (sz, ctr, seed) in enumerate(blocks):
        objs.append(create_beveled_block(f"ruin_blk_{i}", sz, ctr, mat_stone, seed))
    objs.append(create_beveled_block("ruin_moss_0", (0.85, 0.50, 0.14), (-1.32, 0.02, 1.76), mat_moss, 81))
    objs.append(create_beveled_block("ruin_moss_1", (0.65, 0.45, 0.12), (0.95, 0.03, 1.14), mat_moss, 82))
    finalize_and_export(objs, "ruin_wall.glb", shade_smooth=False)


def build_rune_stone(mat_stone, mat_moss, mat_rune):
    objs = []
    # Tapered faceted standing monolith
    bm = bmesh.new()
    rings = [
        (0.0, 0.58, 0.42),
        (0.65, 0.52, 0.38),
        (1.45, 0.44, 0.32),
        (2.05, 0.30, 0.22),
    ]
    ring_verts = []
    for z, rx, ry in rings:
        rv = []
        for s in range(6):
            ang = 2.0 * math.pi * s / 6.0 + 0.26
            rv.append(bm.verts.new(Vector((math.cos(ang) * rx, math.sin(ang) * ry, z))))
        ring_verts.append(rv)
    for i in range(len(ring_verts) - 1):
        r0, r1 = ring_verts[i], ring_verts[i + 1]
        for s in range(6):
            ns = (s + 1) % 6
            bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))
    tip = bm.verts.new(Vector((0.0, 0.0, 2.38)))
    for s in range(6):
        ns = (s + 1) % 6
        bm.faces.new((ring_verts[-1][s], ring_verts[-1][ns], tip))
    bm.faces.new(list(reversed(ring_verts[0])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("rune_monolith")
    bm.to_mesh(mesh)
    bm.free()
    monolith = bpy.data.objects.new("rune_monolith", mesh)
    monolith.data.materials.append(mat_stone)
    bpy.context.collection.objects.link(monolith)
    objs.append(monolith)

    # Pedestal & glowing cyan rune inlays
    objs.append(create_beveled_block("rune_base", (1.35, 1.05, 0.26), (0.0, 0.0, 0.13), mat_stone, 91))
    objs.append(create_beveled_block("rune_glow_main", (0.12, 0.08, 0.92), (0.0, -0.34, 1.18), mat_rune, 0))
    objs.append(create_beveled_block("rune_glow_cross", (0.38, 0.08, 0.10), (0.0, -0.34, 1.38), mat_rune, 0))
    objs.append(create_beveled_block("rune_moss", (0.55, 0.42, 0.12), (0.28, 0.18, 0.28), mat_moss, 92))
    finalize_and_export(objs, "rune_stone.glb", shade_smooth=False)


def build_bush(mat_leaf_a, mat_leaf_b):
    objs = [
        create_foliage_clump("bush_c0", Vector((0.0, 0.0, 0.45)), 0.58, (1.2, 1.1, 0.8), 301, mat_leaf_a),
        create_foliage_clump("bush_c1", Vector((0.42, 0.18, 0.34)), 0.42, (1.1, 1.0, 0.78), 302, mat_leaf_b),
        create_foliage_clump("bush_c2", Vector((-0.38, -0.15, 0.36)), 0.44, (1.15, 1.05, 0.75), 303, mat_leaf_b),
    ]
    finalize_and_export(objs, "bush_01.glb", shade_smooth=False)


def build_grass_clump(mat_grass):
    bm = bmesh.new()
    blade_count = 6
    for i in range(blade_count):
        ang = i * (2.0 * math.pi / blade_count) + (i % 2) * 0.22
        dir_x, dir_y = math.cos(ang), math.sin(ang)
        perp_x, perp_y = -dir_y, dir_x
        h = 0.42 + (i % 3) * 0.11
        lean = 0.14 + (i % 2) * 0.08
        w0, w1, w2 = 0.045, 0.032, 0.012
        base = Vector((dir_x * 0.05, dir_y * 0.05, 0.0))
        mid = Vector((dir_x * (0.05 + lean * 0.45), dir_y * (0.05 + lean * 0.45), h * 0.52))
        tip = Vector((dir_x * (0.05 + lean), dir_y * (0.05 + lean), h))
        p_vec = Vector((perp_x, perp_y, 0.0))

        v0l = bm.verts.new(base - p_vec * w0)
        v0r = bm.verts.new(base + p_vec * w0)
        v1l = bm.verts.new(mid - p_vec * w1)
        v1r = bm.verts.new(mid + p_vec * w1)
        v2 = bm.verts.new(tip)
        bm.faces.new((v0l, v0r, v1r, v1l))
        bm.faces.new((v1l, v1r, v2))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("grass_clump")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("grass_clump", mesh)
    obj.data.materials.append(mat_grass)
    bpy.context.collection.objects.link(obj)
    finalize_and_export([obj], "grass_clump.glb", shade_smooth=False)


def build_ground_tile(mat_grass, mat_dirt):
    bm = bmesh.new()
    size = 36.0
    divs = 24
    half = size * 0.5
    grid = []
    for iy in range(divs + 1):
        row = []
        y = -half + (iy / divs) * size
        for ix in range(divs + 1):
            x = -half + (ix / divs) * size
            # Keep central dirt trail flat and playable (|x| < 3.2m)
            path_factor = max(0.0, min(1.0, (abs(x) - 3.2) / 6.0))
            hill = (
                math.sin(x * 0.22) * math.cos(y * 0.19) * 0.95
                + math.sin(x * 0.45 + y * 0.31) * 0.35
            ) * path_factor
            row.append(bm.verts.new(Vector((x, y, hill))))
        grid.append(row)

    for iy in range(divs):
        for ix in range(divs):
            f = bm.faces.new((grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix]))
            cx = sum(v.co.x for v in f.verts) * 0.25
            cy = sum(v.co.y for v in f.verts) * 0.25
            wobble = math.sin(cy * 0.25) * 0.45
            f.material_index = 1 if abs(cx + wobble) < 2.2 else 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("ground_tile")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("ground_tile", mesh)
    obj.data.materials.append(mat_grass)
    obj.data.materials.append(mat_dirt)
    bpy.context.collection.objects.link(obj)
    finalize_and_export([obj], "ground_tile.glb", shade_smooth=True)


def main():
    clear_scene()
    mat_bark = make_mat("MAT_Bark", "#5a3d2b", 0.92)
    mat_leaf_a = make_mat("MAT_LeafDark", "#3d7a37", 0.85)
    mat_leaf_b = make_mat("MAT_LeafBright", "#5ea346", 0.82)
    mat_stone = make_mat("MAT_Stone", "#6e736b", 0.88)
    mat_moss = make_mat("MAT_Moss", "#4f7344", 0.90)
    mat_grass = make_mat("MAT_Grass", "#4a853c", 0.86)
    mat_dirt = make_mat("MAT_Dirt", "#8b6d4b", 0.94)
    mat_rune = make_mat("MAT_RuneGlow", "#4ce0d2", 0.35, emission_hex="#4ce0d2", emission_strength=3.2)

    build_tree("tree_01.glb", seed=11, height=4.4, lean_x=0.25, lean_y=-0.15, mat_bark=mat_bark, mat_leaf_a=mat_leaf_a, mat_leaf_b=mat_leaf_b)
    build_tree("tree_02.glb", seed=23, height=5.1, lean_x=-0.30, lean_y=0.22, mat_bark=mat_bark, mat_leaf_a=mat_leaf_a, mat_leaf_b=mat_leaf_b)
    build_tree("tree_03.glb", seed=37, height=3.8, lean_x=0.18, lean_y=0.28, mat_bark=mat_bark, mat_leaf_a=mat_leaf_a, mat_leaf_b=mat_leaf_b)

    build_rock("rock_01.glb", seed=101, scale_vec=(1.15, 0.95, 0.78), mat_stone=mat_stone, mat_moss=mat_moss)
    build_rock("rock_02.glb", seed=202, scale_vec=(1.45, 1.15, 0.95), mat_stone=mat_stone, mat_moss=mat_moss)

    build_stone_gateway(mat_stone, mat_moss, mat_rune)
    build_ruin_wall(mat_stone, mat_moss)
    build_rune_stone(mat_stone, mat_moss, mat_rune)
    build_bush(mat_leaf_a, mat_leaf_b)
    build_grass_clump(mat_grass)
    build_ground_tile(mat_grass, mat_dirt)

    os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print(f"Saved upgraded kit blend: {OUT_BLEND}")


if __name__ == "__main__":
    main()
