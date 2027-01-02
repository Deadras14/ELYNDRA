#!/usr/bin/env python3
"""
create_traversal_actions.py
Appends 8 in-place 30 FPS traversal & landing Actions to the EXISTING
HERO_MALE_ANIMATIONS.blend and HERO_FEMALE_ANIMATIONS.blend (preserving the
6 core clips: Idle, Walk, Run, Sprint, Jump, Fall -> 14 clips total):
  1. ANIM_LAND_SOFT      (non-looping knee absorption -> upright recovery)
  2. ANIM_DODGE_FORWARD  (non-looping quick tuck/evade burst)
  3. ANIM_DODGE_LEFT     (non-looping lateral quick-step left)
  4. ANIM_DODGE_RIGHT    (non-looping lateral quick-step right)
  5. ANIM_CLIMB_IDLE     (looping wall-hang hold)
  6. ANIM_CLIMB_UP       (looping alternating hand/foot climb cycle)
  7. ANIM_SWIM_IDLE      (looping treading water)
  8. ANIM_SWIM_FORWARD   (looping breaststroke/freestyle swim cycle)

Pushes all new Actions to NLA tracks and re-exports:
  - assets/characters/male/HERO_MALE_ANIMATED.glb
  - assets/characters/female/HERO_FEMALE_ANIMATED.glb

NEVER modifies source HERO_MALE.blend, HERO_FEMALE.blend, HERO_MALE.glb, or HERO_FEMALE.glb.
"""

import math
import os
import bpy
from mathutils import Quaternion, Vector

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
FPS = 30

CHARACTERS = [
    {
        "name": "HERO_MALE",
        "blend": os.path.join(PROJECT_ROOT, "blender/characters/male/HERO_MALE_ANIMATIONS.blend"),
        "out_glb": os.path.join(PROJECT_ROOT, "assets/characters/male/HERO_MALE_ANIMATED.glb"),
    },
    {
        "name": "HERO_FEMALE",
        "blend": os.path.join(PROJECT_ROOT, "blender/characters/female/HERO_FEMALE_ANIMATIONS.blend"),
        "out_glb": os.path.join(PROJECT_ROOT, "assets/characters/female/HERO_FEMALE_ANIMATED.glb"),
    },
]

FINGER_NAMES = ["Index", "Middle", "Ring", "Little"]


def deg(v):
    return math.radians(v)


def reset_pose(arm):
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)


def key_armature_rot(arm, bone_name, frame, world_rx=0.0, world_ry=0.0, world_rz=0.0):
    pb = arm.pose.bones.get(bone_name)
    bone = arm.data.bones.get(bone_name)
    if pb is None or bone is None:
        return
    q_x = Quaternion(Vector((1.0, 0.0, 0.0)), world_rx)
    q_y = Quaternion(Vector((0.0, 1.0, 0.0)), world_ry)
    q_z = Quaternion(Vector((0.0, 0.0, 1.0)), world_rz)
    q_arm = (q_z @ q_x @ q_y).normalized()

    rest_3x3 = bone.matrix_local.to_3x3().normalized()
    local_mat = rest_3x3.inverted() @ q_arm.to_matrix() @ rest_3x3
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = local_mat.to_quaternion().normalized()
    pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)


def key_bone_loc_armature(arm, bone_name, frame, dx=0.0, dy=0.0, dz=0.0):
    pb = arm.pose.bones.get(bone_name)
    bone = arm.data.bones.get(bone_name)
    if pb is None or bone is None:
        return
    rest_3x3 = bone.matrix_local.to_3x3().normalized()
    pb.location = rest_3x3.inverted() @ Vector((dx, dy, dz))
    pb.keyframe_insert(data_path="location", frame=frame)


def key_fingers(arm, frame, curl_deg, thumb_curl_deg):
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        for fname in FINGER_NAMES:
            for seg in (1, 2, 3):
                seg_scale = 0.85 if seg == 1 else (1.05 if seg == 2 else 0.90)
                key_armature_rot(arm, f"J_Bip_{side}_{fname}{seg}", frame, world_ry=sgn * deg(curl_deg * seg_scale))
        key_armature_rot(arm, f"J_Bip_{side}_Thumb1", frame, world_rx=-deg(thumb_curl_deg * 0.45), world_ry=sgn * deg(thumb_curl_deg * 0.55))
        key_armature_rot(arm, f"J_Bip_{side}_Thumb2", frame, world_ry=sgn * deg(thumb_curl_deg * 0.85))
        key_armature_rot(arm, f"J_Bip_{side}_Thumb3", frame, world_ry=sgn * deg(thumb_curl_deg * 0.70))


def start_action(arm, action_name):
    # Remove any old NLA track with the same name so re-runs are idempotent
    for tr in list(arm.animation_data.nla_tracks):
        if tr.name == action_name:
            arm.animation_data.nla_tracks.remove(tr)
    old = bpy.data.actions.get(action_name)
    if old is not None:
        bpy.data.actions.remove(old, do_unlink=True)
    act = bpy.data.actions.new(name=action_name)
    act.use_fake_user = True
    arm.animation_data.action = act
    reset_pose(arm)
    return act


def push_to_nla(arm, act):
    track = arm.animation_data.nla_tracks.new()
    track.name = act.name
    strip = track.strips.new(act.name, 1, act)
    strip.action_frame_start = act.frame_range[0]
    strip.action_frame_end = act.frame_range[1]
    arm.animation_data.action = None


def build_land_soft(arm):
    act = start_action(arm, "ANIM_LAND_SOFT")
    for f, dz, spine_x, hip_x, knee_x, arm_drop, elbow in [
        (1,  0.00,  8.0, -14.0, 22.0, 74.0, 22.0),
        (5, -0.09, 20.0, -30.0, 58.0, 64.0, 42.0),
        (13, 0.00,  3.0,  -4.0,  8.0, 77.0, 15.0),
    ]:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(spine_x))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=-deg(spine_x * 0.5))
        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=deg(hip_x))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=deg(hip_x))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(knee_x))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(knee_x))
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=-deg(10.0), world_ry=deg(arm_drop))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=-deg(10.0), world_ry=-deg(arm_drop))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(elbow))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(elbow))
        key_fingers(arm, f, 32.0, 18.0)
    push_to_nla(arm, act)


def build_dodge_forward(arm):
    """Sleek AAA MMORPG forward evade dash: tight arms, dynamic back-view trail leg, grounded."""
    act = start_action(arm, "ANIM_DODGE_FORWARD")
    # (frame, dz, hip_rz, sp_x, sp_z, ch_x, hd_x, lh, lk, lf, rh, rk, rf, arm_drop, la_x, ra_x, le, re, fcurl)
    poses = [
        # f1: Explosive launch drive
        (1,  -0.05,  -8.0, 20.0,  -8.0,  8.0, -16.0, -26.0, 36.0,  -6.0,  28.0, 18.0, 24.0, 76.0,  24.0, -38.0, 68.0, 74.0, 66.0),
        # f5: Peak MMORPG dash — arms tight, strong trailing leg sweep
        (5,  -0.14, -12.0, 38.0, -14.0, 12.0, -28.0, -44.0, 64.0,   8.0,  38.0, 52.0, 30.0, 78.0,  34.0, -44.0, 76.0, 92.0, 70.0),
        # f10: Mid-dash sustain glide
        (10, -0.11,  -6.0, 32.0,  -8.0, 10.0, -22.0, -36.0, 48.0,   2.0,  18.0, 40.0, 22.0, 76.0,  18.0, -28.0, 66.0, 76.0, 64.0),
        # f15: Crisp combat brake settle
        (15, -0.05,  -2.0, 14.0,  -2.0,  4.0, -10.0, -18.0, 26.0,  -4.0,  10.0, 18.0,  6.0, 76.0,  -6.0,   6.0, 36.0, 36.0, 48.0),
        # f19: Clean upright ready stance
        (19,  0.00,   0.0,  4.0,   0.0,  0.0,  -2.0,  -4.0,  8.0,   0.0,   4.0,  8.0,  0.0, 78.0,   0.0,   0.0, 18.0, 18.0, 42.0),
    ]
    for f, dz, hip_rz, sp_x, sp_z, ch_x, hd_x, lh, lk, lf, rh, rk, rf, arm_drop, la_x, ra_x, le, re, fcurl in poses:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Hips", f, world_rx=deg(sp_x * 0.18), world_rz=deg(hip_rz))
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(sp_x), world_rz=deg(sp_z))
        key_armature_rot(arm, "J_Bip_C_Chest", f, world_rx=deg(ch_x), world_rz=-deg(sp_z * 0.35))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=deg(hd_x))
        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=deg(lh))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(lk))
        key_armature_rot(arm, "J_Bip_L_Foot", f, world_rx=deg(lf))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=deg(rh))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(rk))
        key_armature_rot(arm, "J_Bip_R_Foot", f, world_rx=deg(rf))
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=deg(la_x), world_ry=deg(arm_drop))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=deg(ra_x), world_ry=-deg(arm_drop))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(le), world_ry=deg(30.0))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(re), world_ry=-deg(30.0))
        key_fingers(arm, f, fcurl, fcurl * 0.55)
    push_to_nla(arm, act)


def build_dodge_lateral(arm, name, side_sign):
    """Crisp grounded Action-RPG lateral quick-step evade. side_sign: +1 for LEFT (+X), -1 for RIGHT (-X)."""
    act = start_action(arm, name)
    poses = [
        # (frame, dz, sp_x, lean_y, sp_z, lead_hip_y, trail_hip_y, lead_knee, trail_knee, arm_drop, elbow, fcurl)
        (1,  -0.04, 10.0, side_sign *  6.0, -side_sign *  6.0, side_sign * 10.0, -side_sign *  8.0, 22.0, 18.0, 74.0, 48.0, 52.0),
        (4,  -0.12, 16.0, side_sign * 22.0, -side_sign * 14.0, side_sign * 26.0, -side_sign * 14.0, 44.0, 22.0, 70.0, 72.0, 64.0),
        (8,  -0.09, 14.0, side_sign * 16.0, -side_sign * 10.0, side_sign * 20.0, -side_sign * 10.0, 36.0, 26.0, 72.0, 62.0, 56.0),
        (12, -0.04,  8.0, side_sign *  6.0, -side_sign *  4.0, side_sign *  8.0, -side_sign *  6.0, 18.0, 14.0, 75.0, 34.0, 40.0),
        (15,  0.00,  3.0, 0.0, 0.0, 0.0, 0.0, 8.0, 8.0, 78.0, 18.0, 26.0),
    ]
    for f, dz, sp_x, lean_y, sp_z, lead_hy, trail_hy, lead_k, trail_k, arm_drop, elbow, fcurl in poses:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(sp_x), world_ry=deg(lean_y), world_rz=deg(sp_z))
        key_armature_rot(arm, "J_Bip_C_Chest", f, world_rx=deg(sp_x * 0.25), world_rz=-deg(sp_z * 0.3))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=-deg(sp_x * 0.55))
        if side_sign > 0.0:
            key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=-deg(22.0), world_ry=deg(lead_hy))
            key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=-deg(10.0), world_ry=deg(trail_hy))
            key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(lead_k))
            key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(trail_k))
        else:
            key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=-deg(22.0), world_ry=deg(lead_hy))
            key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=-deg(10.0), world_ry=deg(trail_hy))
            key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(lead_k))
            key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(trail_k))
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=-deg(24.0), world_ry=deg(arm_drop))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=-deg(24.0), world_ry=-deg(arm_drop))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(elbow), world_ry=deg(26.0))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(elbow), world_ry=-deg(26.0))
        key_fingers(arm, f, fcurl, fcurl * 0.55)
    push_to_nla(arm, act)


def build_climb_idle(arm):
    act = start_action(arm, "ANIM_CLIMB_IDLE")
    for f, dz, breath in [(1, 0.0, 0.0), (16, 0.012, 2.0), (31, 0.0, 0.0)]:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(6.0 + breath))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=-deg(22.0))
        # Arms raised overhead gripping ledge/wall
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=-deg(118.0), world_ry=deg(52.0))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=-deg(118.0), world_ry=-deg(52.0))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(38.0))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(38.0))
        # Legs bent braced against wall
        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=-deg(24.0))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(42.0))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=-deg(14.0))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(28.0))
        key_fingers(arm, f, 65.0, 38.0)
    push_to_nla(arm, act)


def build_climb_up(arm):
    act = start_action(arm, "ANIM_CLIMB_UP")
    for f, dz, l_arm, r_arm, l_hip, l_knee, r_hip, r_knee in [
        (1, 0.0, -135.0, -82.0, -48.0, 74.0, -12.0, 24.0),
        (10, 0.04, -108.0, -112.0, -28.0, 48.0, -32.0, 52.0),
        (19, 0.0, -82.0, -135.0, -12.0, 24.0, -48.0, 74.0),
        (28, 0.04, -112.0, -108.0, -32.0, 52.0, -28.0, 48.0),
        (37, 0.0, -135.0, -82.0, -48.0, 74.0, -12.0, 24.0),
    ]:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(8.0))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=-deg(25.0))
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=deg(l_arm), world_ry=deg(48.0))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=deg(r_arm), world_ry=-deg(48.0))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(42.0))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(42.0))
        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=deg(l_hip))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(l_knee))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=deg(r_hip))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(r_knee))
        key_fingers(arm, f, 65.0, 38.0)
    push_to_nla(arm, act)


def build_swim_idle(arm):
    act = start_action(arm, "ANIM_SWIM_IDLE")
    for f, dz, sway, kick in [
        (1, 0.0, -12.0, -14.0),
        (16, 0.05, 12.0, 14.0),
        (31, 0.0, -12.0, -14.0),
    ]:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(6.0))
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=-deg(26.0 + sway * 0.5), world_ry=deg(42.0 - sway * 0.6))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=-deg(26.0 - sway * 0.5), world_ry=-deg(42.0 + sway * 0.6))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(35.0))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(35.0))
        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=deg(kick))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=-deg(kick))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(26.0))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(26.0))
        key_fingers(arm, f, 16.0, 10.0)
    push_to_nla(arm, act)


def build_swim_forward(arm):
    act = start_action(arm, "ANIM_SWIM_FORWARD")
    for f, arm_sweep, arm_drop, kick in [
        (1, -85.0, 48.0, -18.0),
        (9, -35.0, 18.0, 18.0),
        (18, 12.0, 62.0, -18.0),
        (27, -38.0, 42.0, 18.0),
        (35, -85.0, 48.0, -18.0),
    ]:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, -0.15)
        # Forward horizontal swimming body tilt
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(52.0))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=-deg(38.0))
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=deg(arm_sweep), world_ry=deg(arm_drop))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=deg(arm_sweep), world_ry=-deg(arm_drop))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(22.0))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(22.0))
        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=deg(38.0 + kick))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=deg(38.0 - kick))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(18.0))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(18.0))
        key_fingers(arm, f, 12.0, 8.0)
    push_to_nla(arm, act)


def process_character(cfg):
    print(f"\n=== Adding Traversal Actions to {cfg['name']} ===")
    bpy.ops.wm.open_mainfile(filepath=cfg["blend"])
    bpy.context.scene.render.fps = FPS

    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if arm is None:
        raise RuntimeError(f"No armature found in {cfg['blend']}")
    if arm.animation_data is None:
        arm.animation_data_create()

    build_land_soft(arm)
    build_dodge_forward(arm)
    build_dodge_lateral(arm, "ANIM_DODGE_LEFT", +1.0)
    build_dodge_lateral(arm, "ANIM_DODGE_RIGHT", -1.0)
    build_climb_idle(arm)
    build_climb_up(arm)
    build_swim_idle(arm)
    build_swim_forward(arm)

    reset_pose(arm)
    bpy.ops.wm.save_as_mainfile(filepath=cfg["blend"])
    print(f"Saved: {cfg['blend']}")
    print(f"Total NLA tracks ({len(arm.animation_data.nla_tracks)}): {[t.name for t in arm.animation_data.nla_tracks]}")

    bpy.ops.export_scene.gltf(
        filepath=cfg["out_glb"],
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_skins=True,
        export_materials="EXPORT",
    )
    size_mb = os.path.getsize(cfg["out_glb"]) / (1024 * 1024)
    print(f"Exported: {cfg['out_glb']} ({size_mb:.2f} MB)")


def main():
    for cfg in CHARACTERS:
        process_character(cfg)


if __name__ == "__main__":
    main()
