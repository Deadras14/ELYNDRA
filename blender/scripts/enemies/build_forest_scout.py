#!/usr/bin/env python3
"""
build_forest_scout.py
Authors the stylized, mobile-ready **Forest Scout** enemy in Blender 5.3.1:
  - Original woodland guardian silhouette: peaked layered hood, trailing cloak,
    carved birch-wood spirit mask with glowing amber eye slits, braided moss
    shoulder mantle & back leaf crest, tapered bark torso with root belt charm,
    wrapped arms/hands, flat-soled boots grounded at Z=0, and gnarled oak spear
    with knapped-stone leaf blade.
  - 4 mobile-friendly materials with 3 procedural 512x512 sRGB PNG textures
    packed into the .blend and embedded inside the .glb (zero external downloads).
  - Rigged to the existing 13-bone hierarchy:
    Root, Hips, Spine, Head, UpperArm.L/R, LowerArm.L/R,
    UpperLeg.L/R, LowerLeg.R/L, Weapon.
  - 8 in-place 30 FPS Actions pushed to NLA tracks:
    ANIM_IDLE, ANIM_PATROL, ANIM_CHASE, ANIM_ALERT,
    ANIM_TELEGRAPH, ANIM_ATTACK, ANIM_HURT, ANIM_DEFEATED.
  - Saves blender/enemies/forest_scout/FOREST_SCOUT.blend
  - Exports assets/enemies/forest_scout/FOREST_SCOUT.glb (+Y Up, animations enabled)
"""

import math
import os
import random
import bmesh
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
OUT_BLEND = os.path.join(PROJECT_ROOT, "blender/enemies/forest_scout/FOREST_SCOUT.blend")
OUT_GLB = os.path.join(PROJECT_ROOT, "assets/enemies/forest_scout/FOREST_SCOUT.glb")
TEX_DIR = os.path.join(PROJECT_ROOT, "assets/enemies/forest_scout/textures")
PREVIEW_DIR = os.path.join(PROJECT_ROOT, "assets/enemies/forest_scout/previews")
FPS = 30
TEX_SIZE = 512


def deg(v: float) -> float:
    return math.radians(v)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0


def _clamp01(x: float) -> float:
    return 0.0 if x < 0.0 else (1.0 if x > 1.0 else x)


def _hash_noise(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _fbm_tileable(u: float, v: float, base_freq: int, octaves: int, seed: int) -> float:
    val = 0.0
    amp = 0.5
    freq = base_freq
    norm = 0.0
    for o in range(octaves):
        gx = u * freq
        gy = v * freq
        x0 = int(math.floor(gx)) % freq
        y0 = int(math.floor(gy)) % freq
        x1 = (x0 + 1) % freq
        y1 = (y0 + 1) % freq
        fx = gx - math.floor(gx)
        fy = gy - math.floor(gy)
        sx = fx * fx * (3.0 - 2.0 * fx)
        sy = fy * fy * (3.0 - 2.0 * fy)
        n00 = _hash_noise(x0, y0, seed + o * 31)
        n10 = _hash_noise(x1, y0, seed + o * 31)
        n01 = _hash_noise(x0, y1, seed + o * 31)
        n11 = _hash_noise(x1, y1, seed + o * 31)
        nx0 = n00 + (n10 - n00) * sx
        nx1 = n01 + (n11 - n01) * sx
        val += (nx0 + (nx1 - nx0) * sy) * amp
        norm += amp
        amp *= 0.5
        freq *= 2
    return val / max(norm, 1e-6)


def generate_textures() -> dict:
    """Generates three seamless 512x512 sRGB PNG textures locally (no downloads)."""
    os.makedirs(TEX_DIR, exist_ok=True)
    paths = {
        "bark": os.path.join(TEX_DIR, "tex_scout_bark_512.png"),
        "moss": os.path.join(TEX_DIR, "tex_scout_moss_512.png"),
        "mask": os.path.join(TEX_DIR, "tex_scout_mask_512.png"),
    }

    def save_image(name: str, filepath: str, pixel_fn) -> bpy.types.Image:
        img = bpy.data.images.new(name=name, width=TEX_SIZE, height=TEX_SIZE, alpha=False)
        img.colorspace_settings.name = "sRGB"
        pixels = [0.0] * (TEX_SIZE * TEX_SIZE * 4)
        idx = 0
        for y in range(TEX_SIZE):
            v = y / float(TEX_SIZE)
            for x in range(TEX_SIZE):
                u = x / float(TEX_SIZE)
                r, g, b = pixel_fn(u, v)
                pixels[idx] = _clamp01(r)
                pixels[idx + 1] = _clamp01(g)
                pixels[idx + 2] = _clamp01(b)
                pixels[idx + 3] = 1.0
                idx += 4
        img.pixels.foreach_set(pixels)
        img.filepath_raw = filepath
        img.file_format = "PNG"
        img.save()
        img.pack()
        return img

    def bark_px(u: float, v: float):
        # Vertical wood ridges + subtle moss flecks
        ridge = math.sin((u * 14.0 + _fbm_tileable(u, v, 4, 3, 11) * 1.4) * math.tau) * 0.5 + 0.5
        grain = _fbm_tileable(u, v, 8, 3, 23)
        moss_mask = _clamp01((_fbm_tileable(u, v, 4, 3, 37) - 0.62) * 3.4)
        dark = 0.72 + ridge * 0.24 + (grain - 0.5) * 0.20
        r = 0.26 * dark
        g = 0.17 * dark
        b = 0.10 * dark
        r = r * (1.0 - moss_mask) + 0.16 * moss_mask
        g = g * (1.0 - moss_mask) + 0.34 * moss_mask
        b = b * (1.0 - moss_mask) + 0.14 * moss_mask
        return (r, g, b)

    def moss_px(u: float, v: float):
        # Soft woven forest cloth + rich moss patches + vertical edge darkening
        weave_u = math.sin(u * 24.0 * math.tau) * 0.015
        weave_v = math.sin(v * 24.0 * math.tau) * 0.015
        macro = _fbm_tileable(u, v, 4, 3, 53)
        micro = _fbm_tileable(u, v, 12, 2, 71)
        shade = 0.78 + macro * 0.34 + (micro - 0.5) * 0.16 + weave_u + weave_v
        edge_ao = 0.78 + 0.22 * math.sin(v * math.pi)
        r = 0.14 * shade * edge_ao
        g = 0.31 * shade * edge_ao
        b = 0.15 * shade * edge_ao
        # Lighter lichen/fern tips
        tip = _clamp01((macro - 0.64) * 3.0)
        r += tip * 0.09
        g += tip * 0.13
        b += tip * 0.04
        return (r, g, b)

    def mask_px(u: float, v: float):
        # Pale carved birch-wood / weathered stone with subtle rune grain
        streak = _fbm_tileable(u, v, 6, 3, 89)
        fine = _fbm_tileable(u, v, 16, 2, 101)
        band = math.sin(v * 6.0 * math.tau + streak * 1.2) * 0.04
        base = 0.78 + (streak - 0.5) * 0.22 + (fine - 0.5) * 0.10 + band
        r = 0.72 * base
        g = 0.68 * base
        b = 0.58 * base
        # Faint aged moss tint near edges
        moss = _clamp01((_fbm_tileable(u, v, 4, 2, 117) - 0.68) * 2.5)
        r = r * (1.0 - moss) + 0.26 * moss
        g = g * (1.0 - moss) + 0.36 * moss
        b = b * (1.0 - moss) + 0.24 * moss
        return (r, g, b)

    return {
        "bark": save_image("tex_scout_bark_512", paths["bark"], bark_px),
        "moss": save_image("tex_scout_moss_512", paths["moss"], moss_px),
        "mask": save_image("tex_scout_mask_512", paths["mask"], mask_px),
    }


def make_textured_material(name: str, image: bpy.types.Image, roughness: float = 0.85, metallic: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    tex.location = (-360, 220)
    if bsdf is not None:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def make_emissive_material(name: str, color, strength: float = 3.6):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.22
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def finalize_mesh(obj: bpy.types.Object, mat, arm_obj, collection, weights: dict) -> bpy.types.Object:
    """Applies transforms, ensures UVs, smooth shading, vertex group weights, and armature link."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    mesh = obj.data
    if len(mesh.uv_layers) == 0:
        uv_layer = mesh.uv_layers.new(name="UVMap")
        # Fast deterministic box/cylindrical UV projection
        for poly in mesh.polygons:
            n = poly.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for li in poly.loop_indices:
                v = mesh.vertices[mesh.loops[li].vertex_index].co
                if az >= ax and az >= ay:
                    uv_layer.data[li].uv = (v.x * 1.1 + 0.5, v.y * 1.1 + 0.5)
                elif ax >= ay:
                    uv_layer.data[li].uv = (v.y * 1.1 + 0.5, v.z * 0.85)
                else:
                    uv_layer.data[li].uv = (v.x * 1.1 + 0.5, v.z * 0.85)

    for poly in mesh.polygons:
        poly.use_smooth = True

    mesh.materials.clear()
    mesh.materials.append(mat)

    for col in list(obj.users_collection):
        col.objects.unlink(obj)
    collection.objects.link(obj)

    for bone_name, weight_fn in weights.items():
        vg = obj.vertex_groups.new(name=bone_name)
        for v in mesh.vertices:
            w = float(weight_fn(v.co))
            if w > 0.001:
                vg.add([v.index], w, "REPLACE")

    obj.parent = arm_obj
    mod = obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj
    return obj


def create_loft_mesh(name: str, rings: list, cap_start: bool = True, cap_end: bool = True) -> bpy.types.Object:
    """Builds a clean quad mesh from a list of vertex rings (same segment count each)."""
    bm = bmesh.new()
    bm_rings = []
    uv_layer = bm.loops.layers.uv.new("UVMap")
    seg_count = len(rings[0])
    ring_count = len(rings)

    for r in rings:
        bm_rings.append([bm.verts.new(Vector(p)) for p in r])

    for ri in range(ring_count - 1):
        r0 = bm_rings[ri]
        r1 = bm_rings[ri + 1]
        v0 = ri / float(max(ring_count - 1, 1))
        v1 = (ri + 1) / float(max(ring_count - 1, 1))
        for si in range(seg_count):
            sn = (si + 1) % seg_count
            u0 = si / float(seg_count)
            u1 = (si + 1) / float(seg_count)
            face = bm.faces.new((r0[si], r0[sn], r1[sn], r1[si]))
            face.loops[0][uv_layer].uv = (u0, v0)
            face.loops[1][uv_layer].uv = (u1, v0)
            face.loops[2][uv_layer].uv = (u1, v1)
            face.loops[3][uv_layer].uv = (u0, v1)

    if cap_start:
        c0 = bm.verts.new(sum((v.co for v in bm_rings[0]), Vector()) / seg_count)
        for si in range(seg_count):
            sn = (si + 1) % seg_count
            f = bm.faces.new((bm_rings[0][sn], bm_rings[0][si], c0))
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.05)

    if cap_end:
        c1 = bm.verts.new(sum((v.co for v in bm_rings[-1]), Vector()) / seg_count)
        for si in range(seg_count):
            sn = (si + 1) % seg_count
            f = bm.faces.new((bm_rings[-1][si], bm_rings[-1][sn], c1))
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.95)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def ellipse_ring(cx, cy, cz, rx, ry, segs: int, tilt_x: float = 0.0, wobble_amp: float = 0.0, wobble_phase: float = 0.0):
    pts = []
    ct = math.cos(tilt_x)
    st = math.sin(tilt_x)
    for i in range(segs):
        a = (i / float(segs)) * math.tau
        w = 1.0 + wobble_amp * math.sin(a * 3.0 + wobble_phase)
        lx = math.cos(a) * rx * w
        ly = math.sin(a) * ry * w
        # Tilt around X axis
        wy = ly * ct
        wz = ly * st
        pts.append((cx + lx, cy + wy, cz + wz))
    return pts


def limb_rings(start, end, radii: list, segs: int = 10, rx_scale: float = 1.0, ry_scale: float = 1.0):
    s = Vector(start)
    e = Vector(end)
    axis = (e - s).normalized()
    ref = Vector((0.0, 1.0, 0.0)) if abs(axis.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    tangent = axis.cross(ref).normalized()
    bitangent = axis.cross(tangent).normalized()
    rings = []
    n = len(radii)
    for idx, rad in enumerate(radii):
        t = idx / float(max(n - 1, 1))
        center = s.lerp(e, t)
        ring = []
        for i in range(segs):
            a = (i / float(segs)) * math.tau
            p = center + tangent * (math.cos(a) * rad * rx_scale) + bitangent * (math.sin(a) * rad * ry_scale)
            ring.append((p.x, p.y, p.z))
        rings.append(ring)
    return rings


def create_armature(collection) -> bpy.types.Object:
    arm_data = bpy.data.armatures.new("ForestScoutArmature")
    arm_obj = bpy.data.objects.new("ForestScoutRig", arm_data)
    collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")

    eb = arm_data.edit_bones

    def add_bone(name: str, head, tail, parent_name=None, connect=False):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent_name is not None:
            b.parent = eb[parent_name]
            b.use_connect = connect
        return b

    # Character faces -Y, +X is character LEFT, +Z is UP
    add_bone("Root", (0.0, 0.0, 0.0), (0.0, -0.25, 0.0))
    add_bone("Hips", (0.0, 0.0, 0.90), (0.0, 0.0, 1.07), "Root")
    add_bone("Spine", (0.0, 0.0, 1.07), (0.0, -0.01, 1.50), "Hips", connect=True)
    add_bone("Head", (0.0, -0.01, 1.50), (0.0, -0.02, 1.88), "Spine", connect=True)

    add_bone("UpperArm.L", (0.24, 0.0, 1.44), (0.47, 0.01, 1.21), "Spine")
    add_bone("LowerArm.L", (0.47, 0.01, 1.21), (0.62, -0.06, 0.95), "UpperArm.L", connect=True)

    add_bone("UpperArm.R", (-0.24, 0.0, 1.44), (-0.47, 0.01, 1.21), "Spine")
    add_bone("LowerArm.R", (-0.47, 0.01, 1.21), (-0.62, -0.06, 0.95), "UpperArm.R", connect=True)

    add_bone("UpperLeg.L", (0.14, 0.0, 0.90), (0.15, -0.01, 0.46), "Hips")
    add_bone("LowerLeg.L", (0.15, -0.01, 0.46), (0.16, -0.02, 0.04), "UpperLeg.L", connect=True)

    add_bone("UpperLeg.R", (-0.14, 0.0, 0.90), (-0.15, -0.01, 0.46), "Hips")
    add_bone("LowerLeg.R", (-0.15, -0.01, 0.46), (-0.16, -0.02, 0.04), "UpperLeg.R", connect=True)

    add_bone("Weapon", (-0.62, -0.06, 0.95), (-0.62, -0.46, 1.19), "LowerArm.R")

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def _smooth_blend_z(z: float, z0: float, z1: float) -> float:
    return _clamp01((z - z0) / max(z1 - z0, 1e-5))


def build_geometry(arm_obj, collection, textures: dict) -> None:
    mat_bark = make_textured_material("Mat_Scout_Bark", textures["bark"], roughness=0.86)
    mat_moss = make_textured_material("Mat_Scout_MossCloak", textures["moss"], roughness=0.90)
    mat_mask = make_textured_material("Mat_Scout_MaskStone", textures["mask"], roughness=0.62)
    mat_eye = make_emissive_material("Mat_Scout_AmberEmissive", (1.0, 0.61, 0.10), strength=3.6)

    # 1. Sculpted bark torso (blended smoothly between Hips and Spine)
    torso_rings = [
        ellipse_ring(0.0, 0.00, 0.86, 0.18, 0.14, 14),
        ellipse_ring(0.0, 0.00, 0.98, 0.19, 0.14, 14, wobble_amp=0.04, wobble_phase=0.4),
        ellipse_ring(0.0, -0.01, 1.12, 0.18, 0.13, 14),
        ellipse_ring(0.0, -0.01, 1.26, 0.23, 0.16, 14, wobble_amp=0.05, wobble_phase=1.2),
        ellipse_ring(0.0, 0.00, 1.40, 0.27, 0.18, 14, wobble_amp=0.04, wobble_phase=2.0),
        ellipse_ring(0.0, 0.00, 1.50, 0.19, 0.14, 14),
    ]
    torso = create_loft_mesh("Scout_Torso", torso_rings)
    finalize_mesh(torso, mat_bark, arm_obj, collection, {
        "Hips": lambda co: 1.0 - _smooth_blend_z(co.z, 0.92, 1.12),
        "Spine": lambda co: _smooth_blend_z(co.z, 0.92, 1.12),
    })

    # 2. Root harness belt + glowing amber charm
    belt_rings = [
        ellipse_ring(0.0, -0.01, 0.97, 0.225, 0.168, 14),
        ellipse_ring(0.0, -0.01, 1.02, 0.232, 0.174, 14, wobble_amp=0.04),
        ellipse_ring(0.0, -0.01, 1.06, 0.222, 0.166, 14),
    ]
    belt = create_loft_mesh("Scout_Belt", belt_rings)
    finalize_mesh(belt, mat_bark, arm_obj, collection, {"Hips": lambda _co: 1.0})

    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.036, location=(0.0, -0.185, 1.01))
    charm = bpy.context.active_object
    charm.name = "Scout_BeltCharm"
    charm.scale = (0.85, 0.55, 1.35)
    finalize_mesh(charm, mat_eye, arm_obj, collection, {"Hips": lambda _co: 1.0})

    # 3. Layered tattered cloak skirt (longer in back for nimble scout silhouette)
    skirt_rings = []
    for rz, rx, ry, back_shift, wob in [
        (0.99, 0.22, 0.17, 0.01, 0.02),
        (0.84, 0.28, 0.22, 0.04, 0.06),
        (0.66, 0.34, 0.27, 0.08, 0.10),
        (0.50, 0.37, 0.30, 0.12, 0.14),
    ]:
        ring = []
        for i in range(16):
            a = (i / 16.0) * math.tau
            # Dip hem lower at the back (+Y) and sides
            back_fac = max(0.0, math.sin(a))
            notch = 0.05 * math.sin(a * 4.0) if rz < 0.60 else 0.0
            px = math.cos(a) * rx * (1.0 + wob * math.cos(a * 3.0))
            py = math.sin(a) * ry + back_shift * back_fac
            pz = rz - back_fac * (0.14 if rz < 0.60 else 0.04) + notch
            ring.append((px, py, pz))
        skirt_rings.append(ring)
    skirt = create_loft_mesh("Scout_CloakSkirt", skirt_rings, cap_start=True, cap_end=False)
    finalize_mesh(skirt, mat_moss, arm_obj, collection, {"Hips": lambda _co: 1.0})

    # 4. Broad moss shoulder mantle + layered pauldrons
    mantle_rings = [
        ellipse_ring(0.0, 0.01, 1.32, 0.35, 0.24, 16, wobble_amp=0.07, wobble_phase=0.5),
        ellipse_ring(0.0, 0.01, 1.44, 0.37, 0.25, 16, wobble_amp=0.08, wobble_phase=1.3),
        ellipse_ring(0.0, 0.00, 1.54, 0.24, 0.19, 16, wobble_amp=0.05, wobble_phase=2.1),
    ]
    mantle = create_loft_mesh("Scout_MossMantle", mantle_rings)
    finalize_mesh(mantle, mat_moss, arm_obj, collection, {"Spine": lambda _co: 1.0})

    for side, sgn in (("L", 1.0), ("R", -1.0)):
        p_rings = limb_rings(
            (0.18 * sgn, 0.0, 1.49),
            (0.42 * sgn, 0.02, 1.31),
            [0.10, 0.135, 0.115, 0.045],
            segs=10,
            rx_scale=1.1,
            ry_scale=0.82,
        )
        pauldron = create_loft_mesh(f"Scout_Pauldron_{side}", p_rings)
        finalize_mesh(pauldron, mat_moss, arm_obj, collection, {
            "Spine": lambda _co: 0.72,
            f"UpperArm.{side}": lambda _co: 0.28,
        })

    # 5. Back leaf crest / mantle fronds anchored directly into the moss mantle
    for idx, (ox, oy, oz, sway_x, pitch_y, scale_l) in enumerate([
        (0.0, 0.14, 1.38, 0.0, 0.16, 0.34),
        (0.13, 0.12, 1.35, 0.12, 0.18, 0.28),
        (-0.13, 0.12, 1.35, -0.12, 0.18, 0.28),
    ]):
        leaf_rings = [
            [(ox - 0.032, oy, oz), (ox, oy + 0.025, oz), (ox + 0.032, oy, oz), (ox, oy - 0.02, oz)],
            [(ox + sway_x * 0.35 - 0.085, oy + pitch_y * 0.35, oz + scale_l * 0.34), (ox + sway_x * 0.35, oy + pitch_y * 0.35 + 0.035, oz + scale_l * 0.36), (ox + sway_x * 0.35 + 0.085, oy + pitch_y * 0.35, oz + scale_l * 0.34), (ox + sway_x * 0.35, oy + pitch_y * 0.35 - 0.02, oz + scale_l * 0.33)],
            [(ox + sway_x * 0.72 - 0.055, oy + pitch_y * 0.72, oz + scale_l * 0.72), (ox + sway_x * 0.72, oy + pitch_y * 0.72 + 0.025, oz + scale_l * 0.74), (ox + sway_x * 0.72 + 0.055, oy + pitch_y * 0.72, oz + scale_l * 0.72), (ox + sway_x * 0.72, oy + pitch_y * 0.72 - 0.015, oz + scale_l * 0.71)],
            [(ox + sway_x - 0.012, oy + pitch_y, oz + scale_l), (ox + sway_x, oy + pitch_y + 0.01, oz + scale_l), (ox + sway_x + 0.012, oy + pitch_y, oz + scale_l), (ox + sway_x, oy + pitch_y - 0.01, oz + scale_l)],
        ]
        leaf = create_loft_mesh(f"Scout_BackLeaf_{idx}", leaf_rings)
        finalize_mesh(leaf, mat_moss, arm_obj, collection, {"Spine": lambda _co: 1.0})

    # 6. Flowing trailing back cape tail
    cape_rings = [
        [(-0.20, 0.16, 1.46), (-0.07, 0.20, 1.47), (0.07, 0.20, 1.47), (0.20, 0.16, 1.46), (0.14, 0.14, 1.46), (-0.14, 0.14, 1.46)],
        [(-0.26, 0.24, 1.18), (-0.09, 0.29, 1.18), (0.09, 0.29, 1.18), (0.26, 0.24, 1.18), (0.18, 0.21, 1.18), (-0.18, 0.21, 1.18)],
        [(-0.30, 0.30, 0.86), (-0.10, 0.36, 0.84), (0.10, 0.36, 0.84), (0.30, 0.30, 0.86), (0.20, 0.27, 0.86), (-0.20, 0.27, 0.86)],
        [(-0.24, 0.34, 0.56), (-0.08, 0.41, 0.50), (0.08, 0.41, 0.50), (0.24, 0.34, 0.56), (0.16, 0.31, 0.55), (-0.16, 0.31, 0.55)],
    ]
    cape = create_loft_mesh("Scout_CapeTail", cape_rings)
    finalize_mesh(cape, mat_moss, arm_obj, collection, {
        "Spine": lambda co: _smooth_blend_z(co.z, 0.90, 1.35),
        "Hips": lambda co: 1.0 - _smooth_blend_z(co.z, 0.90, 1.35),
    })

    # 7. Head: open-front peaked woodland hood, dark inner head core, carved birch spirit mask & amber eyes
    hood_rings = [
        ellipse_ring(0.0, 0.07, 1.50, 0.205, 0.175, 14, tilt_x=deg(-8.0)),
        ellipse_ring(0.0, 0.09, 1.66, 0.225, 0.185, 14, tilt_x=deg(-12.0)),
        ellipse_ring(0.0, 0.11, 1.80, 0.195, 0.175, 14, tilt_x=deg(-18.0)),
        ellipse_ring(0.0, 0.18, 1.90, 0.115, 0.115, 14, tilt_x=deg(-24.0)),
        ellipse_ring(0.0, 0.29, 1.95, 0.032, 0.035, 14, tilt_x=deg(-28.0)),
    ]
    hood = create_loft_mesh("Scout_Hood", hood_rings)
    finalize_mesh(hood, mat_moss, arm_obj, collection, {"Head": lambda _co: 1.0})

    # Recessed dark inner head shadow behind mask
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.145, location=(0.0, -0.02, 1.67))
    inner_head = bpy.context.active_object
    inner_head.name = "Scout_InnerHead"
    inner_head.scale = (0.95, 0.85, 1.08)
    finalize_mesh(inner_head, mat_bark, arm_obj, collection, {"Head": lambda _co: 1.0})

    # Carved spirit mask (clearly visible in front of the open hood)
    mask_rings = [
        [(0.0, -0.185, 1.54), (0.072, -0.160, 1.56), (0.112, -0.105, 1.60), (0.0, -0.085, 1.59), (-0.112, -0.105, 1.60), (-0.072, -0.160, 1.56)],
        [(0.0, -0.208, 1.65), (0.095, -0.178, 1.65), (0.132, -0.112, 1.66), (0.0, -0.085, 1.66), (-0.132, -0.112, 1.66), (-0.095, -0.178, 1.65)],
        [(0.0, -0.198, 1.75), (0.088, -0.170, 1.75), (0.122, -0.108, 1.74), (0.0, -0.085, 1.74), (-0.122, -0.108, 1.74), (-0.088, -0.170, 1.75)],
        [(0.0, -0.165, 1.82), (0.062, -0.145, 1.81), (0.088, -0.102, 1.80), (0.0, -0.085, 1.80), (-0.088, -0.102, 1.80), (-0.062, -0.145, 1.81)],
    ]
    mask = create_loft_mesh("Scout_SpiritMask", mask_rings)
    finalize_mesh(mask, mat_mask, arm_obj, collection, {"Head": lambda _co: 1.0})

    # Glowing amber eye slits clearly protruding on front of carved mask
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.028, location=(0.056 * sgn, -0.198, 1.695))
        eye = bpy.context.active_object
        eye.name = f"Scout_Eye_{side}"
        eye.scale = (1.45, 0.45, 0.65)
        eye.rotation_euler = Euler((0.0, deg(16.0 * sgn), 0.0), "XYZ")
        finalize_mesh(eye, mat_eye, arm_obj, collection, {"Head": lambda _co: 1.0})

    # Small twig antlers / crest sprouting from the mask brow (distinct original silhouette)
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        h_rings = limb_rings(
            (0.08 * sgn, -0.09, 1.78),
            (0.20 * sgn, -0.02, 1.97),
            [0.022, 0.017, 0.011, 0.005],
            segs=7,
        )
        horn = create_loft_mesh(f"Scout_Antler_{side}", h_rings)
        finalize_mesh(horn, mat_bark, arm_obj, collection, {"Head": lambda _co: 1.0})

    # 8. Articulated Arms, Mossy Bracer Wraps & Sculpted Hands
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        sh = (0.24 * sgn, 0.0, 1.44)
        el = (0.47 * sgn, 0.01, 1.21)
        wr = (0.62 * sgn, -0.06, 0.95)
        ua = create_loft_mesh(f"Scout_UpperArm_{side}", limb_rings(sh, el, [0.072, 0.066, 0.058], segs=10))
        finalize_mesh(ua, mat_bark, arm_obj, collection, {f"UpperArm.{side}": lambda _co: 1.0})

        la = create_loft_mesh(f"Scout_LowerArm_{side}", limb_rings(el, wr, [0.062, 0.068, 0.055, 0.048], segs=10))
        finalize_mesh(la, mat_moss, arm_obj, collection, {f"LowerArm.{side}": lambda _co: 1.0})

        # Sculpted mitten-hand
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.055, location=(0.64 * sgn, -0.08, 0.91))
        hand = bpy.context.active_object
        hand.name = f"Scout_Hand_{side}"
        hand.scale = (0.85, 1.05, 1.22)
        finalize_mesh(hand, mat_bark, arm_obj, collection, {f"LowerArm.{side}": lambda _co: 1.0})

    # 9. Sculpted Legs & Flat-Soled Grounded Boots (resting exactly at Z = 0.0)
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        hip = (0.14 * sgn, 0.0, 0.90)
        knee = (0.15 * sgn, -0.01, 0.46)
        ankle = (0.16 * sgn, -0.02, 0.09)
        ul = create_loft_mesh(f"Scout_UpperLeg_{side}", limb_rings(hip, knee, [0.095, 0.084, 0.070], segs=10))
        finalize_mesh(ul, mat_bark, arm_obj, collection, {f"UpperLeg.{side}": lambda _co: 1.0})

        ll = create_loft_mesh(f"Scout_LowerLeg_{side}", limb_rings(knee, ankle, [0.074, 0.078, 0.060, 0.054], segs=10))
        finalize_mesh(ll, mat_bark, arm_obj, collection, {f"LowerLeg.{side}": lambda _co: 1.0})

        # Boot cuff moss wrap
        cuff = create_loft_mesh(f"Scout_BootCuff_{side}", limb_rings((0.156 * sgn, -0.015, 0.24), (0.160 * sgn, -0.02, 0.12), [0.068, 0.072, 0.064], segs=10))
        finalize_mesh(cuff, mat_moss, arm_obj, collection, {f"LowerLeg.{side}": lambda _co: 1.0})

        # Flat-soled boot reaching cleanly to Z = 0.0
        boot_rings = [
            ellipse_ring(0.16 * sgn, -0.065, 0.00, 0.068, 0.125, 10),
            ellipse_ring(0.16 * sgn, -0.060, 0.045, 0.066, 0.120, 10),
            ellipse_ring(0.16 * sgn, -0.035, 0.095, 0.058, 0.082, 10),
        ]
        boot = create_loft_mesh(f"Scout_Boot_{side}", boot_rings)
        finalize_mesh(boot, mat_bark, arm_obj, collection, {f"LowerLeg.{side}": lambda _co: 1.0})

    # 10. Gnarled Oak & Knapped-Stone Leaf Spear (attached to Weapon bone)
    shaft_rings = limb_rings((-0.62, 0.56, 0.58), (-0.62, -0.96, 1.48), [0.026, 0.030, 0.028, 0.032, 0.029], segs=8)
    shaft = create_loft_mesh("Scout_SpearShaft", shaft_rings)
    finalize_mesh(shaft, mat_bark, arm_obj, collection, {"Weapon": lambda _co: 1.0})

    # Vine lashing collar at spearhead base
    lash_rings = limb_rings((-0.62, -0.84, 1.41), (-0.62, -0.98, 1.49), [0.042, 0.048, 0.042], segs=8)
    lash = create_loft_mesh("Scout_SpearLashing", lash_rings)
    finalize_mesh(lash, mat_moss, arm_obj, collection, {"Weapon": lambda _co: 1.0})

    # Faceted stone leaf blade
    blade_rings = [
        [(-0.62, -0.96, 1.48), (-0.56, -0.96, 1.48), (-0.62, -0.96, 1.505), (-0.68, -0.96, 1.48), (-0.62, -0.96, 1.455)],
        [(-0.62, -1.08, 1.55), (-0.54, -1.08, 1.55), (-0.62, -1.08, 1.578), (-0.70, -1.08, 1.55), (-0.62, -1.08, 1.522)],
        [(-0.62, -1.24, 1.645), (-0.58, -1.24, 1.645), (-0.62, -1.24, 1.665), (-0.66, -1.24, 1.645), (-0.62, -1.24, 1.625)],
        [(-0.62, -1.36, 1.715), (-0.614, -1.36, 1.715), (-0.62, -1.36, 1.722), (-0.626, -1.36, 1.715), (-0.62, -1.36, 1.708)],
    ]
    blade = create_loft_mesh("Scout_SpearBlade", blade_rings)
    finalize_mesh(blade, mat_mask, arm_obj, collection, {"Weapon": lambda _co: 1.0})


def reset_pose(arm) -> None:
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)


def key_arm_rot(arm, bone_name: str, frame: int, rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> None:
    pb = arm.pose.bones.get(bone_name)
    bone = arm.data.bones.get(bone_name)
    if pb is None or bone is None:
        return
    q_arm = (
        Quaternion(Vector((0.0, 0.0, 1.0)), deg(rz))
        @ Quaternion(Vector((1.0, 0.0, 0.0)), deg(rx))
        @ Quaternion(Vector((0.0, 1.0, 0.0)), deg(ry))
    ).normalized()
    rest_3x3 = bone.matrix_local.to_3x3().normalized()
    local_mat = rest_3x3.inverted() @ q_arm.to_matrix() @ rest_3x3
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = local_mat.to_quaternion().normalized()
    pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)


def key_arm_loc(arm, bone_name: str, frame: int, dx: float = 0.0, dy: float = 0.0, dz: float = 0.0) -> None:
    pb = arm.pose.bones.get(bone_name)
    bone = arm.data.bones.get(bone_name)
    if pb is None or bone is None:
        return
    rest_3x3 = bone.matrix_local.to_3x3().normalized()
    pb.location = rest_3x3.inverted() @ Vector((dx, dy, dz))
    pb.keyframe_insert(data_path="location", frame=frame)


def start_action(arm, name: str):
    if arm.animation_data is None:
        arm.animation_data_create()
    for tr in list(arm.animation_data.nla_tracks):
        if tr.name == name:
            arm.animation_data.nla_tracks.remove(tr)
    old = bpy.data.actions.get(name)
    if old is not None:
        bpy.data.actions.remove(old, do_unlink=True)
    act = bpy.data.actions.new(name=name)
    act.use_fake_user = True
    arm.animation_data.action = act
    reset_pose(arm)
    return act


def push_to_nla(arm, act) -> None:
    track = arm.animation_data.nla_tracks.new()
    track.name = act.name
    strip = track.strips.new(act.name, 1, act)
    strip.action_frame_start = act.frame_range[0]
    strip.action_frame_end = act.frame_range[1]
    arm.animation_data.action = None


def build_animations(arm) -> None:
    # 1. ANIM_IDLE (FS_Idle, 1-49, 1.60s, looping)
    act = start_action(arm, "ANIM_IDLE")
    for f, dz, sp_x, hd_x, arm_r in [
        (1, 0.0, 4.0, -3.0, -8.0),
        (25, -0.025, 8.0, -6.0, -14.0),
        (49, 0.0, 4.0, -3.0, -8.0),
    ]:
        key_arm_loc(arm, "Hips", f, 0.0, 0.0, dz)
        key_arm_rot(arm, "Spine", f, rx=sp_x)
        key_arm_rot(arm, "Head", f, rx=hd_x)
        key_arm_rot(arm, "UpperArm.L", f, rx=-6.0, ry=10.0)
        key_arm_rot(arm, "UpperArm.R", f, rx=arm_r, ry=-10.0)
        key_arm_rot(arm, "LowerArm.L", f, rx=-18.0)
        key_arm_rot(arm, "LowerArm.R", f, rx=-26.0)
        key_arm_rot(arm, "Weapon", f, rx=-10.0)
    push_to_nla(arm, act)

    # 2. ANIM_PATROL (FS_Walk, 1-33, 1.07s, looping)
    act = start_action(arm, "ANIM_PATROL")
    for f, dz, lh, lk, rh, rk, la, ra, tw in [
        (1, 0.0, -22.0, 14.0, 18.0, 26.0, 18.0, -14.0, -5.0),
        (9, 0.028, -4.0, 8.0, -10.0, 38.0, 0.0, 0.0, 0.0),
        (17, 0.0, 18.0, 26.0, -22.0, 14.0, -18.0, 12.0, 5.0),
        (25, 0.028, -10.0, 38.0, -4.0, 8.0, 0.0, 0.0, 0.0),
        (33, 0.0, -22.0, 14.0, 18.0, 26.0, 18.0, -14.0, -5.0),
    ]:
        key_arm_loc(arm, "Hips", f, 0.0, 0.0, dz)
        key_arm_rot(arm, "Spine", f, rx=8.0, rz=tw)
        key_arm_rot(arm, "Head", f, rx=-5.0, rz=-tw * 0.5)
        key_arm_rot(arm, "UpperLeg.L", f, rx=lh)
        key_arm_rot(arm, "LowerLeg.L", f, rx=lk)
        key_arm_rot(arm, "UpperLeg.R", f, rx=rh)
        key_arm_rot(arm, "LowerLeg.R", f, rx=rk)
        key_arm_rot(arm, "UpperArm.L", f, rx=la, ry=10.0)
        key_arm_rot(arm, "UpperArm.R", f, rx=ra, ry=-10.0)
        key_arm_rot(arm, "LowerArm.L", f, rx=-22.0)
        key_arm_rot(arm, "LowerArm.R", f, rx=-32.0)
        key_arm_rot(arm, "Weapon", f, rx=-12.0)
    push_to_nla(arm, act)

    # 3. ANIM_CHASE (FS_Run, 1-21, 0.67s, looping)
    act = start_action(arm, "ANIM_CHASE")
    for f, dz, lh, lk, rh, rk, la, ra, tw in [
        (1, 0.0, -38.0, 24.0, 30.0, 56.0, 34.0, -26.0, -8.0),
        (6, 0.045, -8.0, 14.0, -14.0, 68.0, 0.0, 0.0, 0.0),
        (11, 0.0, 30.0, 56.0, -38.0, 24.0, -34.0, 20.0, 8.0),
        (16, 0.045, -14.0, 68.0, -8.0, 14.0, 0.0, 0.0, 0.0),
        (21, 0.0, -38.0, 24.0, 30.0, 56.0, 34.0, -26.0, -8.0),
    ]:
        key_arm_loc(arm, "Hips", f, 0.0, 0.0, dz)
        key_arm_rot(arm, "Spine", f, rx=20.0, rz=tw)
        key_arm_rot(arm, "Head", f, rx=-14.0)
        key_arm_rot(arm, "UpperLeg.L", f, rx=lh)
        key_arm_rot(arm, "LowerLeg.L", f, rx=lk)
        key_arm_rot(arm, "UpperLeg.R", f, rx=rh)
        key_arm_rot(arm, "LowerLeg.R", f, rx=rk)
        key_arm_rot(arm, "UpperArm.L", f, rx=la, ry=12.0)
        key_arm_rot(arm, "UpperArm.R", f, rx=ra - 14.0, ry=-12.0)
        key_arm_rot(arm, "LowerArm.L", f, rx=-52.0)
        key_arm_rot(arm, "LowerArm.R", f, rx=-48.0)
        key_arm_rot(arm, "Weapon", f, rx=-18.0)
    push_to_nla(arm, act)

    # 4. ANIM_ALERT (FS_Alert, 1-22, 0.70s, one-shot — sharp notice & ready stance)
    act = start_action(arm, "ANIM_ALERT")
    for f, dz, sp_x, sp_z, hd_x, hd_z, arm_l, arm_r, weap_x in [
        (1, 0.0, 4.0, 0.0, -3.0, 0.0, -6.0, -8.0, -10.0),
        (6, 0.02, -10.0, -10.0, -12.0, 18.0, -28.0, -48.0, -28.0),
        (12, -0.05, 14.0, 8.0, -8.0, -12.0, -36.0, -62.0, -16.0),
        (17, -0.04, 12.0, 4.0, -6.0, 0.0, -24.0, -42.0, -12.0),
        (22, 0.0, 6.0, 0.0, -4.0, 0.0, -10.0, -14.0, -10.0),
    ]:
        key_arm_loc(arm, "Hips", f, 0.0, 0.0, dz)
        key_arm_rot(arm, "Spine", f, rx=sp_x, rz=sp_z)
        key_arm_rot(arm, "Head", f, rx=hd_x, rz=hd_z)
        key_arm_rot(arm, "UpperArm.L", f, rx=arm_l, ry=14.0)
        key_arm_rot(arm, "UpperArm.R", f, rx=arm_r, ry=-12.0)
        key_arm_rot(arm, "LowerArm.L", f, rx=-34.0)
        key_arm_rot(arm, "LowerArm.R", f, rx=-44.0)
        key_arm_rot(arm, "Weapon", f, rx=weap_x)
        key_arm_rot(arm, "UpperLeg.L", f, rx=-8.0)
        key_arm_rot(arm, "LowerLeg.L", f, rx=14.0)
        key_arm_rot(arm, "UpperLeg.R", f, rx=8.0)
        key_arm_rot(arm, "LowerLeg.R", f, rx=10.0)
    push_to_nla(arm, act)

    # 5. ANIM_TELEGRAPH (FS_Attack_Telegraph, 1-19, 0.60s, one-shot)
    act = start_action(arm, "ANIM_TELEGRAPH")
    for f, dz, sp_x, sp_z, arm_r, elbow_r, weap_x in [
        (1, 0.0, 8.0, 0.0, -14.0, -28.0, -10.0),
        (10, -0.06, -12.0, -24.0, -118.0, -42.0, -35.0),
        (19, -0.08, -16.0, -30.0, -138.0, -34.0, -42.0),
    ]:
        key_arm_loc(arm, "Hips", f, 0.0, 0.0, dz)
        key_arm_rot(arm, "Spine", f, rx=sp_x, rz=sp_z)
        key_arm_rot(arm, "Head", f, rx=6.0, rz=-sp_z * 0.4)
        key_arm_rot(arm, "UpperArm.R", f, rx=arm_r, ry=-16.0)
        key_arm_rot(arm, "LowerArm.R", f, rx=elbow_r)
        key_arm_rot(arm, "Weapon", f, rx=weap_x)
        key_arm_rot(arm, "UpperArm.L", f, rx=-26.0, ry=14.0)
        key_arm_rot(arm, "LowerArm.L", f, rx=-48.0)
        key_arm_rot(arm, "UpperLeg.L", f, rx=-16.0)
        key_arm_rot(arm, "LowerLeg.L", f, rx=24.0)
        key_arm_rot(arm, "UpperLeg.R", f, rx=14.0)
        key_arm_rot(arm, "LowerLeg.R", f, rx=20.0)
    push_to_nla(arm, act)

    # 6. ANIM_ATTACK (FS_Attack, 1-16, 0.50s, one-shot)
    act = start_action(arm, "ANIM_ATTACK")
    for f, dz, sp_x, sp_z, arm_r, elbow_r, weap_x in [
        (1, -0.08, -14.0, -28.0, -132.0, -36.0, -40.0),
        (6, -0.14, 34.0, 26.0, -28.0, -18.0, 42.0),
        (11, -0.10, 26.0, 18.0, -14.0, -22.0, 28.0),
        (16, 0.0, 8.0, 0.0, -10.0, -28.0, -8.0),
    ]:
        key_arm_loc(arm, "Hips", f, 0.0, 0.0, dz)
        key_arm_rot(arm, "Spine", f, rx=sp_x, rz=sp_z)
        key_arm_rot(arm, "Head", f, rx=-sp_x * 0.45)
        key_arm_rot(arm, "UpperArm.R", f, rx=arm_r, ry=-12.0)
        key_arm_rot(arm, "LowerArm.R", f, rx=elbow_r)
        key_arm_rot(arm, "Weapon", f, rx=weap_x)
        key_arm_rot(arm, "UpperArm.L", f, rx=22.0, ry=14.0)
        key_arm_rot(arm, "UpperLeg.L", f, rx=-26.0)
        key_arm_rot(arm, "LowerLeg.L", f, rx=38.0)
        key_arm_rot(arm, "UpperLeg.R", f, rx=20.0)
        key_arm_rot(arm, "LowerLeg.R", f, rx=24.0)
    push_to_nla(arm, act)

    # 7. ANIM_HURT (FS_Hurt, 1-12, 0.37s, one-shot)
    act = start_action(arm, "ANIM_HURT")
    for f, dy, dz, sp_x, hd_x in [
        (1, 0.0, 0.0, 4.0, 0.0),
        (4, 0.14, -0.05, -26.0, -20.0),
        (12, 0.0, 0.0, 6.0, -3.0),
    ]:
        key_arm_loc(arm, "Hips", f, 0.0, dy, dz)
        key_arm_rot(arm, "Spine", f, rx=sp_x)
        key_arm_rot(arm, "Head", f, rx=hd_x)
        key_arm_rot(arm, "UpperArm.L", f, rx=18.0, ry=18.0)
        key_arm_rot(arm, "UpperArm.R", f, rx=24.0, ry=-18.0)
        key_arm_rot(arm, "LowerArm.L", f, rx=-35.0)
        key_arm_rot(arm, "LowerArm.R", f, rx=-35.0)
    push_to_nla(arm, act)

    # 8. ANIM_DEFEATED (FS_Defeated, 1-28, 0.90s, one-shot, non-looping)
    act = start_action(arm, "ANIM_DEFEATED")
    for f, dz, hip_rx, sp_x, leg_x, knee_x, arm_drop in [
        (1, 0.0, 0.0, 0.0, 0.0, 0.0, 10.0),
        (10, -0.28, -22.0, -18.0, -24.0, 56.0, 26.0),
        (19, -0.62, -62.0, -20.0, -18.0, 34.0, 48.0),
        (28, -0.78, -86.0, -10.0, -6.0, 14.0, 62.0),
    ]:
        key_arm_loc(arm, "Hips", f, 0.0, 0.0, dz)
        key_arm_rot(arm, "Hips", f, rx=hip_rx)
        key_arm_rot(arm, "Spine", f, rx=sp_x)
        key_arm_rot(arm, "UpperLeg.L", f, rx=leg_x)
        key_arm_rot(arm, "LowerLeg.L", f, rx=knee_x)
        key_arm_rot(arm, "UpperLeg.R", f, rx=leg_x * 0.8)
        key_arm_rot(arm, "LowerLeg.R", f, rx=knee_x * 0.8)
        key_arm_rot(arm, "UpperArm.L", f, rx=16.0, ry=arm_drop)
        key_arm_rot(arm, "UpperArm.R", f, rx=22.0, ry=-arm_drop)
    push_to_nla(arm, act)


def render_previews(arm_obj) -> None:
    """Renders neutral studio QA screenshots (front, side, back, closeup) using Blender CPU."""
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs["Color"].default_value = (0.14, 0.17, 0.21, 1.0)
        bg.inputs["Strength"].default_value = 0.9
    scene.world = world

    # Floor plane
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=2.2, depth=0.06, location=(0.0, 0.0, -0.03))
    floor = bpy.context.active_object
    floor.name = "_PreviewFloor"
    floor_mat = bpy.data.materials.new("_PreviewFloorMat")
    floor_mat.use_nodes = True
    bsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (0.20, 0.23, 0.27, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.88
    floor.data.materials.append(floor_mat)

    def add_sun(name, rot_deg, energy, color):
        ld = bpy.data.lights.new(name=name, type="SUN")
        ld.energy = energy
        ld.color = color
        lo = bpy.data.objects.new(name=name, object_data=ld)
        lo.rotation_euler = Euler([deg(a) for a in rot_deg], "XYZ")
        scene.collection.objects.link(lo)
        return lo

    key = add_sun("_PreviewKey", (52.0, 0.0, -35.0), 2.8, (1.0, 0.95, 0.86))
    fill = add_sun("_PreviewFill", (65.0, 0.0, 145.0), 1.0, (0.68, 0.82, 1.0))

    cam_data = bpy.data.cameras.new("_PreviewCam")
    cam_data.lens = 45.0
    cam_obj = bpy.data.objects.new("_PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    def look_at(pos, target):
        cam_obj.location = Vector(pos)
        direction = Vector(target) - cam_obj.location
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    views = [
        ("forest_scout_front.png", (0.25, -3.55, 1.25), (0.0, 0.0, 0.98)),
        ("forest_scout_side.png", (3.55, -0.35, 1.20), (0.0, 0.0, 0.98)),
        ("forest_scout_back.png", (0.25, 3.55, 1.25), (0.0, 0.0, 0.98)),
        ("forest_scout_face_closeup.png", (0.22, -1.35, 1.72), (0.0, -0.05, 1.66)),
    ]
    for fname, pos, tgt in views:
        look_at(pos, tgt)
        scene.render.filepath = os.path.join(PREVIEW_DIR, fname)
        bpy.ops.render.render(write_still=True)

    # Clean up temporary preview objects before saving/exporting
    for obj in [floor, key, fill, cam_obj]:
        bpy.data.objects.remove(obj, do_unlink=True)


def print_metrics(arm_obj) -> None:
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    verts = sum(len(o.data.vertices) for o in meshes)
    tris = sum(sum(max(len(p.vertices) - 2, 1) for p in o.data.polygons) for o in meshes)
    uv_count = sum(1 for o in meshes if len(o.data.uv_layers) > 0)
    print(f"METRICS mesh_count={len(meshes)} verts={verts} tris={tris} uv_meshes={uv_count}/{len(meshes)}")
    print(f"METRICS materials={len(bpy.data.materials)} {[m.name for m in bpy.data.materials]}")
    print(f"METRICS images={len(bpy.data.images)} {[(i.name, i.size[0], i.size[1]) for i in bpy.data.images]}")
    print(f"METRICS bones={len(arm_obj.data.bones)}")
    print(f"METRICS nla_tracks={len(arm_obj.animation_data.nla_tracks)}")
    for t in arm_obj.animation_data.nla_tracks:
        for s in t.strips:
            act = s.action
            dur = (act.frame_range[1] - act.frame_range[0]) / float(FPS)
            print(f"  ACTION {t.name}: frames {act.frame_range[0]:.0f}-{act.frame_range[1]:.0f} ({dur:.2f}s)")


def main() -> None:
    clear_scene()
    col = bpy.data.collections.new("ForestScout")
    bpy.context.scene.collection.children.link(col)

    textures = generate_textures()
    arm_obj = create_armature(col)
    build_geometry(arm_obj, col, textures)
    build_animations(arm_obj)
    reset_pose(arm_obj)

    print_metrics(arm_obj)

    os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print(f"Saved: {OUT_BLEND}")

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_skins=True,
        export_materials="EXPORT",
    )
    size_kb = os.path.getsize(OUT_GLB) / 1024.0
    print(f"Exported: {OUT_GLB} ({size_kb:.1f} KB)")

    if os.environ.get("SKIP_RENDER", "0") != "1":
        render_previews(arm_obj)


if __name__ == "__main__":
    main()
