"""
ELYNDRA — Phase 8 Original Dungeon Hero Assets: The Hollowlight Sanctum
Authored in Blender 5.3.1 (headless).
Outputs editable .blend sources under blender/dungeons/hollowlight_sanctum/
and validated GLB exports under assets/dungeons/hollowlight_sanctum/:
  1. HOLLOWLIGHT_RESONANCE_PYLON.blend / .glb  (Puzzle One: Resonance Array)
  2. HOLLOWLIGHT_SEAL_DIAL.blend / .glb        (Puzzle Two: Seal Alignment)
  3. HOLLOWLIGHT_HEART_CORE.blend / .glb       (Heart Chamber Centerpiece)
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
BLEND_DIR = os.path.join(PROJECT_ROOT, "blender/dungeons/hollowlight_sanctum")
GLB_DIR = os.path.join(PROJECT_ROOT, "assets/dungeons/hollowlight_sanctum")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.0, roughness=0.75, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_mesh(name, bm, mat, parent=None, loc=(0.0, 0.0, 0.0)):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    if mat is not None:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    if parent is not None:
        obj.parent = parent
    return obj


def export_asset(stem):
    os.makedirs(BLEND_DIR, exist_ok=True)
    os.makedirs(GLB_DIR, exist_ok=True)
    blend_path = os.path.join(BLEND_DIR, stem + ".blend")
    glb_path = os.path.join(GLB_DIR, stem + ".glb")
    tris = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            tris += len(obj.data.loop_triangles)
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
        export_apply=True,
    )
    print(f"Exported {stem}: {tris} tris -> {glb_path}")


def build_resonance_pylon():
    clear_scene()
    root = bpy.data.objects.new("ResonancePylonRoot", None)
    bpy.context.collection.objects.link(root)

    mat_stone = make_mat("Mat_SanctumStone", (0.38, 0.42, 0.44), 0.05, 0.85)
    mat_bronze = make_mat("Mat_GildedTrim", (0.72, 0.56, 0.30), 0.82, 0.34)
    mat_core = make_mat("Mat_ResonanceCore", (0.24, 0.86, 0.84), 0.10, 0.20, (0.22, 0.88, 0.84), 1.4)

    # Tiered octagonal plinth
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=8, radius1=0.62, radius2=0.52, depth=0.35)
    for v in bm.verts:
        v.co.z += 0.175
    add_mesh("PylonBase", bm, mat_stone, root)

    # Tapered carved shaft
    bm2 = bmesh.new()
    bmesh.ops.create_cone(bm2, cap_ends=True, cap_tris=True, segments=8, radius1=0.36, radius2=0.22, depth=1.55)
    for v in bm2.verts:
        v.co.z += 1.12
    add_mesh("PylonShaft", bm2, mat_stone, root)

    # Gilded bronze collar ring
    bm3 = bmesh.new()
    bmesh.ops.create_cone(bm3, cap_ends=True, cap_tris=True, segments=8, radius1=0.40, radius2=0.40, depth=0.10)
    for v in bm3.verts:
        v.co.z += 1.45
    add_mesh("PylonCollar", bm3, mat_bronze, root)

    # Floating Resonance Crystal Core
    bm4 = bmesh.new()
    bmesh.ops.create_cone(bm4, cap_ends=True, cap_tris=True, segments=6, radius1=0.19, radius2=0.0, depth=0.38)
    for v in bm4.verts:
        v.co.z += 0.19
    r2 = bmesh.ops.create_cone(bm4, cap_ends=True, cap_tris=True, segments=6, radius1=0.19, radius2=0.0, depth=0.28)
    for v in r2["verts"]:
        v.co.z = -v.co.z - 0.14
    add_mesh("ResonanceCrystal", bm4, mat_core, root, loc=(0.0, 0.0, 2.28))

    export_asset("HOLLOWLIGHT_RESONANCE_PYLON")


def build_seal_dial():
    clear_scene()
    root = bpy.data.objects.new("SealDialRoot", None)
    bpy.context.collection.objects.link(root)

    mat_stone = make_mat("Mat_SanctumStone", (0.36, 0.40, 0.43), 0.05, 0.86)
    mat_bronze = make_mat("Mat_GildedTrim", (0.74, 0.58, 0.30), 0.85, 0.32)
    mat_emit = make_mat("Mat_ConduitEmit", (0.28, 0.90, 0.86), 0.10, 0.18, (0.26, 0.92, 0.86), 1.6)

    # Fixed stone pedestal
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=10, radius1=0.68, radius2=0.56, depth=0.90)
    for v in bm.verts:
        v.co.z += 0.45
    add_mesh("DialPedestal", bm, mat_stone, root)

    # Rotating turret drum (child named DialTurret for clean rotation)
    turret = bpy.data.objects.new("DialTurret", None)
    bpy.context.collection.objects.link(turret)
    turret.parent = root
    turret.location = (0.0, 0.0, 0.96)

    bm2 = bmesh.new()
    bmesh.ops.create_cone(bm2, cap_ends=True, cap_tris=True, segments=8, radius1=0.46, radius2=0.42, depth=0.38)
    for v in bm2.verts:
        v.co.z += 0.19
    add_mesh("TurretBody", bm2, mat_bronze, turret)

    # Directional pointer nozzle pointing along -Y in Blender (= +Z in Godot!)
    bm3 = bmesh.new()
    bmesh.ops.create_cone(bm3, cap_ends=True, cap_tris=True, segments=6, radius1=0.14, radius2=0.06, depth=0.62)
    rot_m = Matrix.Rotation(math.radians(-90.0), 4, "X")
    bmesh.ops.transform(bm3, matrix=rot_m, verts=bm3.verts)
    for v in bm3.verts:
        v.co.y -= 0.48
        v.co.z += 0.22
    add_mesh("ConduitNozzle", bm3, mat_emit, turret)

    export_asset("HOLLOWLIGHT_SEAL_DIAL")


def build_heart_core():
    clear_scene()
    root = bpy.data.objects.new("HeartCoreRoot", None)
    bpy.context.collection.objects.link(root)

    mat_stone = make_mat("Mat_SanctumStone", (0.34, 0.38, 0.42), 0.06, 0.84)
    mat_gold = make_mat("Mat_AncientGold", (0.84, 0.68, 0.34), 0.88, 0.26)
    mat_heart = make_mat("Mat_HeartAether", (0.32, 0.96, 0.90), 0.10, 0.15, (0.30, 0.98, 0.90), 2.4)

    # Stepped ceremonial altar dais
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=12, radius1=1.35, radius2=1.15, depth=0.42)
    for v in bm.verts:
        v.co.z += 0.21
    add_mesh("HeartAltarBase", bm, mat_stone, root)

    # Outer & inner astrolabe bronze rings
    for r_name, rad, tilt in [("AstrolabeRingOuter", 1.15, 22.0), ("AstrolabeRingInner", 0.82, -35.0)]:
        bm_r = bmesh.new()
        segs = 20
        tube = 0.055
        rings = []
        for i in range(segs):
            a = (i / segs) * math.tau
            cx, cy = math.cos(a) * rad, math.sin(a) * rad
            ring = []
            for j in range(6):
                b = (j / 6) * math.tau
                rr = rad + math.cos(b) * tube
                v = bm_r.verts.new((math.cos(a) * rr, math.sin(a) * rr, math.sin(b) * tube))
                ring.append(v)
            rings.append(ring)
        for i in range(segs):
            r0, r1 = rings[i], rings[(i + 1) % segs]
            for j in range(6):
                jn = (j + 1) % 6
                bm_r.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
        bmesh.ops.transform(bm_r, matrix=Matrix.Rotation(math.radians(tilt), 4, "X"), verts=bm_r.verts)
        add_mesh(r_name, bm_r, mat_gold, root, loc=(0.0, 0.0, 2.05))

    # Central Heart of Hollowlight crystal
    bm_c = bmesh.new()
    bmesh.ops.create_cone(bm_c, cap_ends=True, cap_tris=True, segments=8, radius1=0.38, radius2=0.0, depth=0.82)
    for v in bm_c.verts:
        v.co.z += 0.41
    r2 = bmesh.ops.create_cone(bm_c, cap_ends=True, cap_tris=True, segments=8, radius1=0.38, radius2=0.0, depth=0.65)
    for v in r2["verts"]:
        v.co.z = -v.co.z - 0.325
    add_mesh("HeartCrystalCenter", bm_c, mat_heart, root, loc=(0.0, 0.0, 2.05))

    export_asset("HOLLOWLIGHT_HEART_CORE")


def main():
    build_resonance_pylon()
    build_seal_dial()
    build_heart_core()


if __name__ == "__main__":
    main()
