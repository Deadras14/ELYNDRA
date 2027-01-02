"""
ELYNDRA — Phase 6 Blender 5.3.1 Environment Asset Authoring Script
Builds 4 original stylized fantasy exploration assets for The Verdant Reach:
  1. VERDANT_LORE_TABLET (.blend / .glb)
  2. VERDANT_SHRINE_SEAL (.blend / .glb)
  3. VERDANT_RELIC_PEDESTAL (.blend / .glb)
  4. VERDANT_ANCIENT_GATE (.blend / .glb)

Usage:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python \
    /Users/emerson/development/ELYNDRA/blender/scripts/environments/build_verdant_reach_assets.py
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
BLEND_DIR = os.path.join(PROJECT_ROOT, "blender/environments/verdant_reach")
GLB_DIR = os.path.join(PROJECT_ROOT, "assets/environments/verdant_reach")

os.makedirs(BLEND_DIR, exist_ok=True)
os.makedirs(GLB_DIR, exist_ok=True)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name: str, base_color, roughness: float = 0.78, metallic: float = 0.0,
                  emission_color=None, emission_strength: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission_color is not None and emission_strength > 0.0:
            if "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = (*emission_color, 1.0)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_common_materials():
    return {
        "stone": make_material("VerdantStone", (0.39, 0.42, 0.40), roughness=0.84),
        "stone_dark": make_material("VerdantStoneDark", (0.24, 0.27, 0.28), roughness=0.88),
        "moss": make_material("VerdantMoss", (0.23, 0.44, 0.24), roughness=0.90),
        "bronze": make_material("VerdantBronze", (0.58, 0.46, 0.26), roughness=0.42, metallic=0.68),
        "gold": make_material("VerdantGold", (0.86, 0.68, 0.26), roughness=0.30, metallic=0.82,
                              emission_color=(0.95, 0.74, 0.28), emission_strength=0.45),
        "rune_dormant": make_material("VerdantRuneDormant", (0.14, 0.42, 0.46), roughness=0.35,
                                      emission_color=(0.24, 0.76, 0.78), emission_strength=0.95),
        "crystal_dormant": make_material("VerdantCrystal", (0.20, 0.66, 0.74), roughness=0.18,
                                         emission_color=(0.30, 0.85, 0.90), emission_strength=1.4),
    }


def apply_bevel_and_uv(obj, width: float = 0.03, segments: int = 2) -> None:
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if width > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = width
        mod.segments = segments
        mod.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    for poly in obj.data.polygons:
        poly.use_smooth = False
    obj.select_set(False)


def add_box(name: str, loc, size, mat, bevel: float = 0.03):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[1], size[2])
    obj.data.materials.append(mat)
    apply_bevel_and_uv(obj, width=bevel, segments=2)
    return obj


def add_cylinder(name: str, loc, radius: float, depth: float, verts: int, mat, bevel: float = 0.02):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    apply_bevel_and_uv(obj, width=bevel, segments=1)
    return obj


def join_objects(objs, final_name: str, pivot=(0.0, 0.0, 0.0)):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = final_name
    bpy.context.scene.cursor.location = pivot
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.select_all(action="DESELECT")
    return joined


def save_and_export(stem: str) -> None:
    blend_path = os.path.join(BLEND_DIR, f"{stem}.blend")
    glb_path = os.path.join(GLB_DIR, f"{stem}.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    tri_count = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"EXPORTED {stem}: {glb_path} ({os.path.getsize(glb_path)/1024.0:.1f} KB, polys={tri_count})")


def build_lore_tablet() -> None:
    reset_scene()
    m = make_common_materials()
    parts = [
        add_box("BaseLower", (0.0, 0.0, 0.14), (1.35, 0.72, 0.28), m["stone_dark"], 0.04),
        add_box("BaseUpper", (0.0, 0.0, 0.34), (1.10, 0.56, 0.16), m["stone"], 0.03),
        add_box("SteleBody", (0.0, 0.0, 1.24), (0.92, 0.32, 1.72), m["stone"], 0.04),
        add_box("SteleCrown", (0.0, 0.0, 2.16), (0.70, 0.36, 0.22), m["stone_dark"], 0.03),
        add_box("MossCap", (0.14, 0.02, 2.28), (0.52, 0.30, 0.08), m["moss"], 0.02),
        add_box("RuneInsetFront", (0.0, 0.165, 1.28), (0.64, 0.04, 1.18), m["stone_dark"], 0.01),
        add_box("RuneBarTop", (0.0, 0.188, 1.62), (0.48, 0.02, 0.08), m["rune_dormant"], 0.005),
        add_box("RuneBarMid", (0.0, 0.188, 1.32), (0.38, 0.02, 0.06), m["rune_dormant"], 0.005),
        add_box("RuneBarBot", (0.0, 0.188, 1.02), (0.44, 0.02, 0.06), m["rune_dormant"], 0.005),
        add_box("RuneCenterGlyph", (0.0, 0.188, 1.32), (0.08, 0.02, 0.72), m["rune_dormant"], 0.005),
    ]
    join_objects(parts, "VerdantLoreTablet", pivot=(0.0, 0.0, 0.0))
    save_and_export("VERDANT_LORE_TABLET")


def build_shrine_seal() -> None:
    reset_scene()
    m = make_common_materials()
    base_parts = [
        add_cylinder("AltarBase1", (0.0, 0.0, 0.15), 1.45, 0.30, 8, m["stone_dark"], 0.03),
        add_cylinder("AltarBase2", (0.0, 0.0, 0.42), 1.12, 0.26, 8, m["stone"], 0.03),
        add_cylinder("AltarColumn", (0.0, 0.0, 0.92), 0.56, 0.78, 8, m["stone"], 0.02),
        add_cylinder("AltarRing", (0.0, 0.0, 1.32), 0.78, 0.12, 12, m["bronze"], 0.02),
        add_box("MossPatchL", (-0.82, 0.35, 0.31), (0.44, 0.36, 0.08), m["moss"], 0.02),
    ]
    for i in range(4):
        ang = math.radians(45.0 + i * 90.0)
        px = math.cos(ang) * 0.62
        py = math.sin(ang) * 0.62
        prong = add_box(f"BronzeProng_{i}", (px, py, 1.62), (0.14, 0.14, 0.58), m["bronze"], 0.02)
        prong.rotation_euler = (0.0, 0.0, ang)
        base_parts.append(prong)
    join_objects(base_parts, "ShrineSealPedestal", pivot=(0.0, 0.0, 0.0))

    # Separate named crystal mesh so GDScript can spin/lift/brighten it on activation
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.34, location=(0.0, 0.0, 1.92))
    crystal = bpy.context.active_object
    crystal.name = "SealCrystal"
    crystal.scale = (0.78, 0.78, 1.38)
    crystal.data.materials.append(m["crystal_dormant"])
    apply_bevel_and_uv(crystal, width=0.0, segments=1)

    save_and_export("VERDANT_SHRINE_SEAL")


def build_relic_pedestal() -> None:
    reset_scene()
    m = make_common_materials()
    ped_parts = [
        add_cylinder("PedBase", (0.0, 0.0, 0.14), 0.84, 0.28, 8, m["stone_dark"], 0.03),
        add_cylinder("PedShaft", (0.0, 0.0, 0.68), 0.42, 0.82, 8, m["stone"], 0.02),
        add_cylinder("PedCap", (0.0, 0.0, 1.15), 0.62, 0.14, 8, m["stone_dark"], 0.02),
        add_cylinder("PedTrim", (0.0, 0.0, 1.24), 0.48, 0.06, 12, m["bronze"], 0.01),
        add_box("PedMoss", (0.34, -0.22, 0.29), (0.36, 0.28, 0.07), m["moss"], 0.02),
    ]
    join_objects(ped_parts, "RelicPedestal", pivot=(0.0, 0.0, 0.0))

    # Separate named floating Sunleaf Sigil relic so GDScript can animate and hide it on pickup
    relic_parts = []
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.16, location=(0.0, 0.0, 1.66))
    core = bpy.context.active_object
    core.name = "RelicCore"
    core.data.materials.append(m["crystal_dormant"])
    apply_bevel_and_uv(core, width=0.0, segments=1)
    relic_parts.append(core)

    for i in range(6):
        ang = math.radians(i * 60.0)
        rx = math.cos(ang) * 0.24
        rz = 1.66 + math.sin(ang) * 0.24
        petal = add_box(f"SunPetal_{i}", (rx, 0.0, rz), (0.18, 0.06, 0.09), m["gold"], 0.01)
        petal.rotation_euler = (0.0, -ang, 0.0)
        relic_parts.append(petal)

    join_objects(relic_parts, "RelicOrb", pivot=(0.0, 0.0, 1.66))
    save_and_export("VERDANT_RELIC_PEDESTAL")


def build_ancient_gate() -> None:
    reset_scene()
    m = make_common_materials()
    # Archway frame: clear opening width ~3.6m (x = -1.8 to +1.8), height ~4.0m
    frame_parts = [
        add_box("PillarBaseL", (-2.25, 0.0, 0.30), (1.15, 1.25, 0.60), m["stone_dark"], 0.04),
        add_box("PillarBaseR", (2.25, 0.0, 0.30), (1.15, 1.25, 0.60), m["stone_dark"], 0.04),
        add_box("PillarL", (-2.25, 0.0, 2.35), (0.92, 0.96, 3.60), m["stone"], 0.04),
        add_box("PillarR", (2.25, 0.0, 2.35), (0.92, 0.96, 3.60), m["stone"], 0.04),
        add_box("LintelMain", (0.0, 0.0, 4.45), (5.80, 1.18, 0.72), m["stone_dark"], 0.05),
        add_box("LintelCrown", (0.0, 0.0, 4.98), (4.60, 0.94, 0.42), m["stone"], 0.04),
        add_box("KeystoneRune", (0.0, 0.56, 4.45), (0.54, 0.08, 0.44), m["rune_dormant"], 0.01),
        add_box("ArchMossL", (-1.80, 0.15, 5.22), (1.40, 0.65, 0.12), m["moss"], 0.03),
        add_box("ArchMossR", (1.60, -0.10, 5.22), (1.20, 0.55, 0.10), m["moss"], 0.03),
    ]
    join_objects(frame_parts, "GateArchFrame", pivot=(0.0, 0.0, 0.0))

    # Separate sliding stone doors (GateDoorLeft & GateDoorRight)
    left_parts = [
        add_box("DoorSlabL", (-0.90, 0.0, 2.02), (1.76, 0.36, 4.00), m["stone_dark"], 0.03),
        add_box("DoorBandL", (-0.90, 0.19, 2.20), (1.24, 0.04, 0.24), m["bronze"], 0.01),
        add_box("DoorRuneL", (-0.36, 0.20, 2.65), (0.14, 0.04, 1.40), m["rune_dormant"], 0.008),
    ]
    join_objects(left_parts, "GateDoorLeft", pivot=(-0.90, 0.0, 0.0))

    right_parts = [
        add_box("DoorSlabR", (0.90, 0.0, 2.02), (1.76, 0.36, 4.00), m["stone_dark"], 0.03),
        add_box("DoorBandR", (0.90, 0.19, 2.20), (1.24, 0.04, 0.24), m["bronze"], 0.01),
        add_box("DoorRuneR", (0.36, 0.20, 2.65), (0.14, 0.04, 1.40), m["rune_dormant"], 0.008),
    ]
    join_objects(right_parts, "GateDoorRight", pivot=(0.90, 0.0, 0.0))

    save_and_export("VERDANT_ANCIENT_GATE")


if __name__ == "__main__":
    build_lore_tablet()
    build_shrine_seal()
    build_relic_pedestal()
    build_ancient_gate()
    print("VERDANT_REACH_ASSETS_DONE")
