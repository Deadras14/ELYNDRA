"""
ELYNDRA — Phase 7 Original Gliding Device: Aetherwing Mantle
Authored in Blender 5.3.1 (headless).
Outputs:
  - blender/equipment/aetherwing_mantle/AETHERWING_MANTLE.blend
  - assets/equipment/aetherwing_mantle/AETHERWING_MANTLE.glb
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
BLEND_OUT = os.path.join(PROJECT_ROOT, "blender/equipment/aetherwing_mantle/AETHERWING_MANTLE.blend")
GLB_OUT = os.path.join(PROJECT_ROOT, "assets/equipment/aetherwing_mantle/AETHERWING_MANTLE.glb")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name, base_color, metallic=0.0, roughness=0.5, emission=None, emission_strength=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND" if hasattr(mat, "blend_method") else "OPAQUE"
    return mat


def create_mesh_object(name, bm, material, parent=None, location=(0.0, 0.0, 0.0)):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    if material is not None:
        obj.data.materials.append(material)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    if parent is not None:
        obj.parent = parent
    return obj


def build_harness_core(root, mat_bronze, mat_crystal):
    # Central ornate spine crest (diamond-arched bronze housing)
    bm = bmesh.new()
    # Spine plate
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(0.24, 0.09, 0.36), verts=bm.verts)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.022, segments=2, affect="EDGES")
    # Upper collar arch
    ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.11)
    for v in ret["verts"]:
        v.co.x *= 1.35
        v.co.y *= 0.55
        v.co.z = v.co.z * 0.85 + 0.19
    harness_obj = create_mesh_object("HarnessCore", bm, mat_bronze, parent=root, location=(0.0, 0.0, 0.0))

    # Luminous Aether crystal set into the back of the harness
    bm_c = bmesh.new()
    bmesh.ops.create_cone(bm_c, cap_ends=True, cap_tris=True, segments=6, radius1=0.062, radius2=0.0, depth=0.11)
    for v in bm_c.verts:
        v.co.z += 0.055
    ret2 = bmesh.ops.create_cone(bm_c, cap_ends=True, cap_tris=True, segments=6, radius1=0.062, radius2=0.0, depth=0.09)
    for v in ret2["verts"]:
        v.co.z = -v.co.z - 0.045
    bmesh.ops.scale(bm_c, vec=(0.9, 0.65, 1.15), verts=bm_c.verts)
    create_mesh_object("AetherCrystalCore", bm_c, mat_crystal, parent=harness_obj, location=(0.0, -0.055, 0.02))
    return harness_obj


def build_wing(name, side, parent, mat_bronze, mat_vane, mat_crystal):
    """
    side: -1.0 for left (-X), +1.0 for right (+X)
    In Blender space (Z up, -Y is hero back), wing extends outward along side*X,
    slightly swept back (-Y), and gently arched (+Z).
    """
    pivot = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(pivot)
    pivot.parent = parent
    pivot.location = (side * 0.11, -0.03, 0.06)

    # 1. Primary sculpted bronze leading spar (tapered multi-segment arch)
    bm_spar = bmesh.new()
    spar_pts = [
        Vector((0.0, 0.0, 0.0)),
        Vector((side * 0.34, -0.06, 0.16)),
        Vector((side * 0.78, -0.14, 0.24)),
        Vector((side * 1.18, -0.24, 0.18)),
        Vector((side * 1.48, -0.34, 0.06)),
    ]
    radii = [0.032, 0.028, 0.022, 0.016, 0.008]
    rings = []
    segs = 6
    for i, pt in enumerate(spar_pts):
        r = radii[i]
        ring = []
        for s in range(segs):
            ang = (s / segs) * math.tau
            v = bm_spar.verts.new(pt + Vector((0.0, math.cos(ang) * r, math.sin(ang) * r)))
            ring.append(v)
        rings.append(ring)
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm_spar.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    bm_spar.faces.new(rings[0][::-1])
    bm_spar.faces.new(rings[-1])

    # Secondary lower strut rib
    rib_pts = [
        Vector((side * 0.05, -0.02, -0.06)),
        Vector((side * 0.48, -0.14, -0.04)),
        Vector((side * 0.96, -0.28, -0.06)),
    ]
    rib_radii = [0.018, 0.014, 0.008]
    rib_rings = []
    for i, pt in enumerate(rib_pts):
        r = rib_radii[i]
        ring = []
        for s in range(5):
            ang = (s / 5) * math.tau
            v = bm_spar.verts.new(pt + Vector((0.0, math.cos(ang) * r, math.sin(ang) * r)))
            ring.append(v)
        rib_rings.append(ring)
    for i in range(len(rib_rings) - 1):
        r0, r1 = rib_rings[i], rib_rings[i + 1]
        for s in range(5):
            sn = (s + 1) % 5
            bm_spar.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    create_mesh_object(name + "_Frame", bm_spar, mat_bronze, parent=pivot)

    # 2. Translucent stylized rune-fabric wing canopy (double-faced thin shell for crisp silhouette)
    bm_vane = bmesh.new()
    top_edge = [
        Vector((side * 0.02, -0.01, 0.01)),
        Vector((side * 0.34, -0.06, 0.15)),
        Vector((side * 0.78, -0.14, 0.23)),
        Vector((side * 1.18, -0.24, 0.17)),
        Vector((side * 1.46, -0.33, 0.05)),
    ]
    mid_edge = [
        Vector((side * 0.04, -0.05, -0.12)),
        Vector((side * 0.38, -0.13, -0.06)),
        Vector((side * 0.80, -0.22, -0.02)),
        Vector((side * 1.16, -0.31, -0.05)),
        Vector((side * 1.40, -0.38, -0.10)),
    ]
    bot_edge = [
        Vector((side * 0.08, -0.08, -0.24)),
        Vector((side * 0.36, -0.17, -0.30)),
        Vector((side * 0.72, -0.26, -0.26)),
        Vector((side * 1.06, -0.34, -0.22)),
        Vector((side * 1.28, -0.40, -0.18)),
    ]
    rows = [top_edge, mid_edge, bot_edge]
    v_rows = [[bm_vane.verts.new(p) for p in row] for row in rows]
    for r in range(len(v_rows) - 1):
        for c in range(len(v_rows[r]) - 1):
            f = bm_vane.faces.new((v_rows[r][c], v_rows[r][c + 1], v_rows[r + 1][c + 1], v_rows[r + 1][c]))
            if side < 0:
                f.normal_flip()
    # Slight thickness solidify via extrude
    geom = bmesh.ops.extrude_face_region(bm_vane, geom=list(bm_vane.faces))
    extruded_verts = [e for e in geom["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm_vane, verts=extruded_verts, vec=(0.0, -0.012, 0.0))
    create_mesh_object(name + "_Canopy", bm_vane, mat_vane, parent=pivot)

    # 3. Luminous wingtip rune accent
    bm_tip = bmesh.new()
    bmesh.ops.create_cone(bm_tip, cap_ends=True, cap_tris=True, segments=5, radius1=0.028, radius2=0.0, depth=0.14)
    rot_m = Matrix.Rotation(math.radians(-side * 78.0), 4, "Y")
    bmesh.ops.transform(bm_tip, matrix=rot_m, verts=bm_tip.verts)
    create_mesh_object(name + "_RuneTip", bm_tip, mat_crystal, parent=pivot, location=(side * 1.44, -0.33, 0.05))
    return pivot


def main():
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    os.makedirs(os.path.dirname(GLB_OUT), exist_ok=True)
    clear_scene()

    root = bpy.data.objects.new("AetherwingMantleRoot", None)
    bpy.context.collection.objects.link(root)

    mat_bronze = make_material(
        "Mat_GildedBronze",
        base_color=(0.68, 0.52, 0.28),
        metallic=0.82,
        roughness=0.34,
    )
    mat_crystal = make_material(
        "Mat_AetherCrystal",
        base_color=(0.28, 0.92, 0.86),
        metallic=0.10,
        roughness=0.18,
        emission=(0.26, 0.94, 0.88),
        emission_strength=1.8,
    )
    mat_vane = make_material(
        "Mat_AetherCanopy",
        base_color=(0.14, 0.48, 0.46),
        metallic=0.08,
        roughness=0.42,
        emission=(0.14, 0.56, 0.52),
        emission_strength=0.45,
        alpha=0.88,
    )

    build_harness_core(root, mat_bronze, mat_crystal)
    build_wing("WingLeft", -1.0, root, mat_bronze, mat_vane, mat_crystal)
    build_wing("WingRight", 1.0, root, mat_bronze, mat_vane, mat_crystal)

    total_tris = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            total_tris += len(obj.data.loop_triangles)
    print(f"Aetherwing Mantle authored successfully. Total triangles: {total_tris}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
        export_apply=True,
    )
    print(f"Saved blend: {BLEND_OUT}")
    print(f"Exported GLB: {GLB_OUT}")


if __name__ == "__main__":
    main()
