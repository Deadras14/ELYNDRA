#!/usr/bin/env python3
"""
create_locomotion_actions.py
Authors 6 core in-place locomotion actions (Idle, Walk, Run, Sprint, Jump, Fall)
using verified RIGHT-HAND ARMATURE-SPACE rotations converted to local pose
quaternions.

Verified coordinate system (HERO_MALE & HERO_FEMALE in Blender):
  Character faces -Y, +X is character's LEFT, +Z is UP.
  Right-hand rotation around +X (world_rx):
    - For UP-pointing bones (+Z: Spine, Chest, Head):
        world_rx > 0 tilts FORWARD (-Y)!
        world_rx < 0 tilts BACKWARD (+Y)!
    - For DOWN-pointing bones (-Z: Legs, dropped Arms):
        world_rx < 0 swings FORWARD (-Y)!
        world_rx > 0 swings BACKWARD (+Y)!
  Right-hand rotation around +Y (world_ry):
    - LEFT arm (+X):  world_ry > 0 drops arm DOWN toward -Z (hip).
    - RIGHT arm (-X): world_ry < 0 drops arm DOWN toward -Z (hip).

Saves NEW files only (never modifies source HERO_MALE/FEMALE .blend or .glb):
  - blender/characters/male/HERO_MALE_ANIMATIONS.blend
  - assets/characters/male/HERO_MALE_ANIMATED.glb
  - blender/characters/female/HERO_FEMALE_ANIMATIONS.blend
  - assets/characters/female/HERO_FEMALE_ANIMATED.glb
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
        "src_blend": os.path.join(PROJECT_ROOT, "blender/characters/male/HERO_MALE.blend"),
        "out_blend": os.path.join(PROJECT_ROOT, "blender/characters/male/HERO_MALE_ANIMATIONS.blend"),
        "out_glb": os.path.join(PROJECT_ROOT, "assets/characters/male/HERO_MALE_ANIMATED.glb"),
    },
    {
        "name": "HERO_FEMALE",
        "src_blend": os.path.join(PROJECT_ROOT, "blender/characters/female/HERO_FEMALE.blend"),
        "out_blend": os.path.join(PROJECT_ROOT, "blender/characters/female/HERO_FEMALE_ANIMATIONS.blend"),
        "out_glb": os.path.join(PROJECT_ROOT, "assets/characters/female/HERO_FEMALE_ANIMATED.glb"),
    },
]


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


def start_action(arm, action_name):
    old = bpy.data.actions.get(action_name)
    if old is not None:
        bpy.data.actions.remove(old, do_unlink=True)
    act = bpy.data.actions.new(name=action_name)
    act.use_fake_user = True
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = act
    reset_pose(arm)
    return act


def push_to_nla(arm, act, start_frame=1):
    track = arm.animation_data.nla_tracks.new()
    track.name = act.name
    strip = track.strips.new(act.name, start_frame, act)
    strip.action_frame_start = act.frame_range[0]
    strip.action_frame_end = act.frame_range[1]
    arm.animation_data.action = None


def build_idle(arm):
    act = start_action(arm, "Idle")
    frames = [1, 31, 61]
    for f, dz, breath_deg, arm_drop_deg in zip(
        frames,
        [0.0, -0.008, 0.0],
        [0.0, 2.0, 0.0],
        [73.0, 71.5, 73.0],
    ):
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(breath_deg))
        key_armature_rot(arm, "J_Bip_C_Chest", f, world_rx=-deg(breath_deg * 0.6))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=-deg(breath_deg * 0.3))

        # Arms hanging naturally 73 deg down from T-pose, elbows bent ~15 deg forward
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=-deg(4.0), world_ry=deg(arm_drop_deg))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=-deg(4.0), world_ry=-deg(arm_drop_deg))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(15.0))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(15.0))

        key_armature_rot(arm, "J_Bip_L_UpperLeg", f)
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f)
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f)
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f)
    push_to_nla(arm, act)


def build_locomotion(
    arm,
    name,
    end_frame,
    leg_fwd_deg,
    leg_back_deg,
    knee_front_deg,
    knee_back_deg,
    arm_drop_deg,
    arm_swing_deg,
    elbow_deg,
    bob_m,
    lean_fwd_deg,
    twist_deg,
):
    act = start_action(arm, name)
    mid = 1 + (end_frame - 1) // 2
    q1 = 1 + (end_frame - 1) // 4
    q3 = 1 + 3 * (end_frame - 1) // 4

    # DOWN-pointing bones (-Z): NEGATIVE world_rx swings FORWARD (-Y),
    # POSITIVE world_rx swings BACKWARD (+Y).
    # UP-pointing Spine/Chest (+Z): POSITIVE world_rx leans FORWARD (-Y).
    # Knees ALWAYS bend BACKWARD (+world_rx)!
    poses = [
        # (frame, dz, L_hip, L_knee, R_hip, R_knee, L_arm, R_arm, twist)
        (1, 0.0, -leg_fwd_deg, knee_front_deg, leg_back_deg, knee_back_deg * 0.55, arm_swing_deg, -arm_swing_deg, -twist_deg),
        (q1, bob_m, -4.0, knee_front_deg * 0.45, -10.0, knee_back_deg, 0.0, 0.0, 0.0),
        (mid, 0.0, leg_back_deg, knee_back_deg * 0.55, -leg_fwd_deg, knee_front_deg, -arm_swing_deg, arm_swing_deg, twist_deg),
        (q3, bob_m, -10.0, knee_back_deg, -4.0, knee_front_deg * 0.45, 0.0, 0.0, 0.0),
        (end_frame, 0.0, -leg_fwd_deg, knee_front_deg, leg_back_deg, knee_back_deg * 0.55, arm_swing_deg, -arm_swing_deg, -twist_deg),
    ]

    for f, dz, lh, lk, rh, rk, la, ra, tw in poses:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(lean_fwd_deg), world_rz=deg(tw))
        key_armature_rot(arm, "J_Bip_C_Chest", f, world_rx=deg(lean_fwd_deg * 0.28), world_rz=-deg(tw * 0.4))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=-deg(lean_fwd_deg * 0.85))

        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=deg(lh))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(lk))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=deg(rh))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(rk))

        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=deg(la), world_ry=deg(arm_drop_deg))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=deg(ra), world_ry=-deg(arm_drop_deg))
        # Elbows bend FORWARD (-world_rx for hanging forearms)
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(elbow_deg))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(elbow_deg))
    push_to_nla(arm, act)


def build_jump(arm):
    act = start_action(arm, "Jump")
    for f, dz, lh, lk, rh, rk, arm_drop, arm_x, elbow in [
        (1, -0.05, -18.0, 35.0, -18.0, 35.0, 68.0, 15.0, 35.0),
        (7, 0.06, -34.0, 65.0, 15.0, 30.0, 50.0, -30.0, 50.0),
        (16, 0.03, -26.0, 52.0, 10.0, 25.0, 56.0, -20.0, 40.0),
    ]:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(8.0))
        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=deg(lh))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(lk))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=deg(rh))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(rk))
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=deg(arm_x), world_ry=deg(arm_drop))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=deg(arm_x), world_ry=-deg(arm_drop))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(elbow))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(elbow))
    push_to_nla(arm, act)


def build_fall(arm):
    act = start_action(arm, "Fall")
    for f, sway in [(1, -3.0), (13, 3.0), (25, -3.0)]:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, 0.0)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(6.0))
        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=-deg(20.0 + sway))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(38.0))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=deg(10.0 - sway))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(22.0))
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=-deg(8.0), world_ry=deg(52.0 - sway))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=-deg(8.0), world_ry=-deg(52.0 - sway))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(25.0))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(25.0))
    push_to_nla(arm, act)


def verify_pose_readout(arm, action_name, frame):
    act = bpy.data.actions.get(action_name)
    if act is None:
        return
    arm.animation_data.action = act
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()
    hd = arm.pose.bones["J_Bip_C_Head"].head
    hp = arm.pose.bones["J_Bip_C_Hips"].head
    lh = arm.pose.bones["J_Bip_L_Hand"].head
    lf = arm.pose.bones["J_Bip_L_Foot"].head
    rf = arm.pose.bones["J_Bip_R_Foot"].head
    # Note: character faces -Y, so head.y < hips.y means FORWARD lean!
    print(f"  [{action_name} f{frame}] Head.y-Hips.y={hd.y - hp.y:+.3f} (neg=FWD) | L_Hand=({lh.x:.2f},{lh.y:.2f},{lh.z:.2f}) | L_Foot=({lf.x:.2f},{lf.y:.2f},{lf.z:.2f}) R_Foot=({rf.x:.2f},{rf.y:.2f},{rf.z:.2f})")
    arm.animation_data.action = None


def process_character(cfg):
    print(f"\n=== Processing {cfg['name']} ===")
    bpy.ops.wm.open_mainfile(filepath=cfg["src_blend"])
    bpy.context.scene.render.fps = FPS

    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if arm is None:
        raise RuntimeError(f"No armature found in {cfg['src_blend']}")

    if arm.animation_data is None:
        arm.animation_data_create()
    while len(arm.animation_data.nla_tracks) > 0:
        arm.animation_data.nla_tracks.remove(arm.animation_data.nla_tracks[0])

    build_idle(arm)
    build_locomotion(
        arm, "Walk", end_frame=29,
        leg_fwd_deg=22.0, leg_back_deg=18.0,
        knee_front_deg=12.0, knee_back_deg=40.0,
        arm_drop_deg=73.0, arm_swing_deg=18.0, elbow_deg=15.0,
        bob_m=0.03, lean_fwd_deg=3.0, twist_deg=5.0,
    )
    build_locomotion(
        arm, "Run", end_frame=21,
        leg_fwd_deg=36.0, leg_back_deg=28.0,
        knee_front_deg=28.0, knee_back_deg=68.0,
        arm_drop_deg=72.0, arm_swing_deg=36.0, elbow_deg=80.0,
        bob_m=0.045, lean_fwd_deg=12.0, twist_deg=7.0,
    )
    build_locomotion(
        arm, "Sprint", end_frame=17,
        leg_fwd_deg=44.0, leg_back_deg=34.0,
        knee_front_deg=34.0, knee_back_deg=80.0,
        arm_drop_deg=72.0, arm_swing_deg=48.0, elbow_deg=88.0,
        bob_m=0.055, lean_fwd_deg=17.0, twist_deg=9.0,
    )
    build_jump(arm)
    build_fall(arm)

    verify_pose_readout(arm, "Idle", 1)
    verify_pose_readout(arm, "Run", 1)
    verify_pose_readout(arm, "Sprint", 1)

    reset_pose(arm)

    os.makedirs(os.path.dirname(cfg["out_blend"]), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=cfg["out_blend"])
    print(f"Saved animated blend: {cfg['out_blend']}")

    os.makedirs(os.path.dirname(cfg["out_glb"]), exist_ok=True)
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
    print(f"Exported animated GLB: {cfg['out_glb']} ({size_mb:.2f} MB)")


def main():
    for cfg in CHARACTERS:
        process_character(cfg)


if __name__ == "__main__":
    main()
