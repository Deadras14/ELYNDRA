#!/usr/bin/env python3
"""
build_forest_scout.py
Authors the stylized **Forest Scout** enemy in Blender 5.3.1:
  - Mossy woodland spirit/sentinel with hooded silhouette, glowing amber eyes,
    shoulder moss pads, and gnarled wooden spear.
  - Rigged to a clean humanoid/creature armature:
    Root, Hips, Spine, Head, UpperArm.L/R, LowerArm.L/R,
    UpperLeg.L/R, LowerLeg.L/R, Weapon.
  - 7 in-place 30 FPS Actions pushed to NLA tracks:
    ANIM_IDLE, ANIM_PATROL, ANIM_CHASE, ANIM_TELEGRAPH,
    ANIM_ATTACK, ANIM_HURT, ANIM_DEFEATED.
  - Saves blender/enemies/forest_scout/FOREST_SCOUT.blend
  - Exports assets/enemies/forest_scout/FOREST_SCOUT.glb (+Y Up, animations enabled)
"""

import math
import os
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
OUT_BLEND = os.path.join(PROJECT_ROOT, "blender/enemies/forest_scout/FOREST_SCOUT.blend")
OUT_GLB = os.path.join(PROJECT_ROOT, "assets/enemies/forest_scout/FOREST_SCOUT.glb")
FPS = 30


def deg(v: float) -> float:
    return math.radians(v)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS


def make_material(name: str, base_color, roughness: float = 0.85, emission_color=None, emission_strength: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        if emission_color is not None and emission_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = (*emission_color, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_weighted_part(name: str, prim_fn, mat, bone_name: str, arm_obj, collection) -> bpy.types.Object:
    prim_fn()
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    # Smooth shading for stylized look
    for poly in obj.data.polygons:
        poly.use_smooth = True
    # Move into collection
    for col in list(obj.users_collection):
        col.objects.unlink(obj)
    collection.objects.link(obj)
    # Assign 100% weight to target bone
    vg = obj.vertex_groups.new(name=bone_name)
    all_verts = [v.index for v in obj.data.vertices]
    vg.add(all_verts, 1.0, "REPLACE")
    # Parent to armature with Armature modifier
    obj.parent = arm_obj
    mod = obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj
    return obj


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
    add_bone("Hips", (0.0, 0.0, 0.88), (0.0, 0.0, 1.05), "Root")
    add_bone("Spine", (0.0, 0.0, 1.05), (0.0, 0.0, 1.48), "Hips", connect=True)
    add_bone("Head", (0.0, 0.0, 1.48), (0.0, 0.0, 1.84), "Spine", connect=True)

    # Arms (slightly angled down from T-pose for natural idle silhouette)
    add_bone("UpperArm.L", (0.24, 0.0, 1.42), (0.48, 0.0, 1.20), "Spine")
    add_bone("LowerArm.L", (0.48, 0.0, 1.20), (0.64, -0.04, 0.94), "UpperArm.L", connect=True)

    add_bone("UpperArm.R", (-0.24, 0.0, 1.42), (-0.48, 0.0, 1.20), "Spine")
    add_bone("LowerArm.R", (-0.48, 0.0, 1.20), (-0.64, -0.04, 0.94), "UpperArm.R", connect=True)

    # Legs
    add_bone("UpperLeg.L", (0.14, 0.0, 0.88), (0.15, 0.0, 0.45), "Hips")
    add_bone("LowerLeg.L", (0.15, 0.0, 0.45), (0.16, -0.02, 0.04), "UpperLeg.L", connect=True)

    add_bone("UpperLeg.R", (-0.14, 0.0, 0.88), (-0.15, 0.0, 0.45), "Hips")
    add_bone("LowerLeg.R", (-0.15, 0.0, 0.45), (-0.16, -0.02, 0.04), "UpperLeg.R", connect=True)

    # Weapon bone attached to right lower arm (hand)
    add_bone("Weapon", (-0.64, -0.04, 0.94), (-0.64, -0.44, 1.18), "LowerArm.R")

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def build_geometry(arm_obj, collection) -> None:
    mat_bark = make_material("Mat_Bark", (0.24, 0.16, 0.10), roughness=0.88)
    mat_moss = make_material("Mat_Moss", (0.17, 0.38, 0.16), roughness=0.90)
    mat_hood = make_material("Mat_Hood", (0.12, 0.24, 0.13), roughness=0.92)
    mat_face = make_material("Mat_ShadowFace", (0.03, 0.03, 0.04), roughness=0.95)
    mat_eye = make_material("Mat_AmberEye", (1.0, 0.62, 0.08), roughness=0.25, emission_color=(1.0, 0.58, 0.05), emission_strength=4.5)
    mat_spear = make_material("Mat_WoodSpear", (0.34, 0.22, 0.12), roughness=0.82)
    mat_spear_tip = make_material("Mat_SpearTip", (0.48, 0.54, 0.50), roughness=0.45)

    # Torso / Bark Core
    add_weighted_part(
        "Scout_Torso",
        lambda: bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.22, radius2=0.28, depth=0.48, location=(0.0, 0.0, 1.24)),
        mat_bark, "Spine", arm_obj, collection,
    )
    # Cloak Skirt / Waist wrap
    add_weighted_part(
        "Scout_CloakSkirt",
        lambda: bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.33, radius2=0.21, depth=0.44, location=(0.0, 0.01, 0.80)),
        mat_hood, "Hips", arm_obj, collection,
    )
    # Shoulder Moss Mantle
    add_weighted_part(
        "Scout_MossMantle",
        lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.34, depth=0.16, location=(0.0, 0.02, 1.44)),
        mat_moss, "Spine", arm_obj, collection,
    )
    # Back Moss Crest
    add_weighted_part(
        "Scout_BackMoss",
        lambda: bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.22, location=(0.0, 0.18, 1.38)),
        mat_moss, "Spine", arm_obj, collection,
    )
    # Head shadow interior
    add_weighted_part(
        "Scout_FaceVoid",
        lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.14, location=(0.0, -0.02, 1.66)),
        mat_face, "Head", arm_obj, collection,
    )
    # Hooded Cowl
    add_weighted_part(
        "Scout_Hood",
        lambda: bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.22, radius2=0.05, depth=0.42, location=(0.0, 0.04, 1.76), rotation=(deg(-22.0), 0.0, 0.0)),
        mat_hood, "Head", arm_obj, collection,
    )
    # Glowing Amber Eyes
    add_weighted_part(
        "Scout_Eye_L",
        lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.030, location=(0.055, -0.14, 1.67)),
        mat_eye, "Head", arm_obj, collection,
    )
    add_weighted_part(
        "Scout_Eye_R",
        lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.030, location=(-0.055, -0.14, 1.67)),
        mat_eye, "Head", arm_obj, collection,
    )

    # Limbs helper
    def add_limb(name, start, end, radius1, radius2, mat, bone_name):
        s = Vector(start)
        e = Vector(end)
        mid = (s + e) * 0.5
        vec = e - s
        length = vec.length
        rot = Vector((0.0, 0.0, 1.0)).rotation_difference(vec.normalized()).to_euler()
        add_weighted_part(
            name,
            lambda: bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=radius1, radius2=radius2, depth=length, location=mid, rotation=rot),
            mat, bone_name, arm_obj, collection,
        )

    # Arms
    add_limb("Scout_UpperArm_L", (0.24, 0.0, 1.42), (0.48, 0.0, 1.20), 0.075, 0.06, mat_bark, "UpperArm.L")
    add_limb("Scout_LowerArm_L", (0.48, 0.0, 1.20), (0.64, -0.04, 0.94), 0.06, 0.05, mat_moss, "LowerArm.L")
    add_limb("Scout_UpperArm_R", (-0.24, 0.0, 1.42), (-0.48, 0.0, 1.20), 0.075, 0.06, mat_bark, "UpperArm.R")
    add_limb("Scout_LowerArm_R", (-0.48, 0.0, 1.20), (-0.64, -0.04, 0.94), 0.06, 0.05, mat_moss, "LowerArm.R")

    # Legs
    add_limb("Scout_UpperLeg_L", (0.14, 0.0, 0.88), (0.15, 0.0, 0.45), 0.09, 0.07, mat_bark, "UpperLeg.L")
    add_limb("Scout_LowerLeg_L", (0.15, 0.0, 0.45), (0.16, -0.02, 0.02), 0.07, 0.055, mat_bark, "LowerLeg.L")
    add_limb("Scout_UpperLeg_R", (-0.14, 0.0, 0.88), (-0.15, 0.0, 0.45), 0.09, 0.07, mat_bark, "UpperLeg.R")
    add_limb("Scout_LowerLeg_R", (-0.15, 0.0, 0.45), (-0.16, -0.02, 0.02), 0.07, 0.055, mat_bark, "LowerLeg.R")

    # Gnarled Wooden Spear attached to Weapon bone
    add_limb("Scout_SpearShaft", (-0.64, 0.48, 0.62), (-0.64, -0.92, 1.46), 0.032, 0.028, mat_spear, "Weapon")
    add_limb("Scout_SpearTip", (-0.64, -0.92, 1.46), (-0.64, -1.26, 1.66), 0.058, 0.008, mat_spear_tip, "Weapon")
    add_weighted_part(
        "Scout_SpearMoss",
        lambda: bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.065, location=(-0.64, -0.86, 1.42)),
        mat_moss, "Weapon", arm_obj, collection,
    )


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
    # 1. ANIM_IDLE (looping alert breathing)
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

    # 2. ANIM_PATROL (looping cautious walk)
    act = start_action(arm, "ANIM_PATROL")
    for f, dz, lh, lk, rh, rk, la, ra, tw in [
        (1, 0.0, -22.0, 14.0, 18.0, 26.0, 18.0, -14.0, -5.0),
        (9, 0.03, -4.0, 8.0, -10.0, 38.0, 0.0, 0.0, 0.0),
        (17, 0.0, 18.0, 26.0, -22.0, 14.0, -18.0, 12.0, 5.0),
        (25, 0.03, -10.0, 38.0, -4.0, 8.0, 0.0, 0.0, 0.0),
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

    # 3. ANIM_CHASE (looping aggressive forward run)
    act = start_action(arm, "ANIM_CHASE")
    for f, dz, lh, lk, rh, rk, la, ra, tw in [
        (1, 0.0, -38.0, 24.0, 30.0, 56.0, 34.0, -26.0, -8.0),
        (6, 0.05, -8.0, 14.0, -14.0, 68.0, 0.0, 0.0, 0.0),
        (11, 0.0, 30.0, 56.0, -38.0, 24.0, -34.0, 20.0, 8.0),
        (16, 0.05, -14.0, 68.0, -8.0, 14.0, 0.0, 0.0, 0.0),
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

    # 4. ANIM_TELEGRAPH (clear wind-up raising spear high)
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

    # 5. ANIM_ATTACK (forward overhead/diagonal strike)
    act = start_action(arm, "ANIM_ATTACK")
    for f, dz, sp_x, sp_z, arm_r, elbow_r, weap_x in [
        (1, -0.08, -14.0, -28.0, -132.0, -36.0, -40.0),
        (6, -0.14, 34.0, 26.0, -28.0, -18.0, 42.0),
        (11, -0.10, 26.0, 18.0, -14.0, -22.0, 28.0),
        (15, 0.0, 8.0, 0.0, -10.0, -28.0, -8.0),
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

    # 6. ANIM_HURT (brief recoil stagger)
    act = start_action(arm, "ANIM_HURT")
    for f, dy, dz, sp_x, hd_x in [
        (1, 0.0, 0.0, 4.0, 0.0),
        (4, 0.14, -0.05, -26.0, -20.0),
        (11, 0.0, 0.0, 6.0, -3.0),
    ]:
        key_arm_loc(arm, "Hips", f, 0.0, dy, dz)
        key_arm_rot(arm, "Spine", f, rx=sp_x)
        key_arm_rot(arm, "Head", f, rx=hd_x)
        key_arm_rot(arm, "UpperArm.L", f, rx=18.0, ry=18.0)
        key_arm_rot(arm, "UpperArm.R", f, rx=24.0, ry=-18.0)
        key_arm_rot(arm, "LowerArm.L", f, rx=-35.0)
        key_arm_rot(arm, "LowerArm.R", f, rx=-35.0)
    push_to_nla(arm, act)

    # 7. ANIM_DEFEATED (collapse to ground, non-looping)
    act = start_action(arm, "ANIM_DEFEATED")
    for f, dz, hip_rx, sp_x, leg_x, knee_x, arm_drop in [
        (1, 0.0, 0.0, 0.0, 0.0, 0.0, 10.0),
        (9, -0.28, -22.0, -18.0, -24.0, 56.0, 26.0),
        (18, -0.62, -62.0, -20.0, -18.0, 34.0, 48.0),
        (25, -0.78, -86.0, -10.0, -6.0, 14.0, 62.0),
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


def main() -> None:
    clear_scene()
    col = bpy.data.collections.new("ForestScout")
    bpy.context.scene.collection.children.link(col)

    arm_obj = create_armature(col)
    build_geometry(arm_obj, col)
    build_animations(arm_obj)
    reset_pose(arm_obj)

    os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print(f"Saved: {OUT_BLEND}")
    print(f"NLA tracks ({len(arm_obj.animation_data.nla_tracks)}): {[t.name for t in arm_obj.animation_data.nla_tracks]}")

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


if __name__ == "__main__":
    main()
