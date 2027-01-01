#!/usr/bin/env python3
"""
create_locomotion_actions.py
Authors 6 core in-place locomotion actions (Idle, Walk, Run, Sprint, Jump, Fall)
using the verified VRoid J_Bip_* bone names and local rotation axes from
documentation/CHARACTER_RIG_SPEC.md.

Saves NEW files only (never modifies source .blend or .glb files):
  - blender/characters/male/HERO_MALE_ANIMATIONS.blend
  - assets/characters/male/HERO_MALE_ANIMATED.glb
  - blender/characters/female/HERO_FEMALE_ANIMATIONS.blend
  - assets/characters/female/HERO_FEMALE_ANIMATED.glb
"""

import math
import os
import bpy
from mathutils import Euler, Vector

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

# Lowered arm base angle from T-pose (local Z on UpperArm)
ARM_DOWN = 1.18


def reset_pose(arm):
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def key_bone_rot(arm, bone_name, frame, rx=0.0, ry=0.0, rz=0.0):
    pb = arm.pose.bones.get(bone_name)
    if pb is None:
        return
    pb.rotation_mode = "XYZ"
    pb.rotation_euler = Euler((rx, ry, rz), "XYZ")
    pb.keyframe_insert(data_path="rotation_euler", frame=frame)


def key_bone_loc(arm, bone_name, frame, lx=0.0, ly=0.0, lz=0.0):
    pb = arm.pose.bones.get(bone_name)
    if pb is None:
        return
    pb.location = Vector((lx, ly, lz))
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
    for f, bob, spine_x, arm_off in zip(frames, [0.0, -0.012, 0.0], [0.0, -0.035, 0.0], [0.0, -0.05, 0.0]):
        key_bone_loc(arm, "J_Bip_C_Hips", f, 0.0, bob, 0.0)
        key_bone_rot(arm, "J_Bip_C_Spine", f, spine_x, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_C_Chest", f, -spine_x * 0.8, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_C_Head", f, spine_x * 0.4, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_UpperArm", f, 0.04, 0.0, -(ARM_DOWN + arm_off))
        key_bone_rot(arm, "J_Bip_R_UpperArm", f, -0.04, 0.0, (ARM_DOWN + arm_off))
        key_bone_rot(arm, "J_Bip_L_LowerArm", f, 0.14, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_LowerArm", f, -0.14, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_UpperLeg", f, 0.02, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_UpperLeg", f, 0.02, 0.0, 0.0)
    push_to_nla(arm, act)


def build_locomotion(arm, name, end_frame, leg_swing, knee_bend, arm_swing, bob, lean, elbow_bend):
    act = start_action(arm, name)
    mid = 1 + (end_frame - 1) // 2
    q1 = 1 + (end_frame - 1) // 4
    q3 = 1 + 3 * (end_frame - 1) // 4

    poses = [
        (1, 0.0, leg_swing, -0.08, -leg_swing * 0.9, -0.25, -arm_swing, arm_swing, 0.06),
        (q1, bob, 0.05, -0.15, 0.05, -knee_bend, 0.0, 0.0, 0.0),
        (mid, 0.0, -leg_swing * 0.9, -0.25, leg_swing, -0.08, arm_swing, -arm_swing, -0.06),
        (q3, bob, 0.05, -knee_bend, 0.05, -0.15, 0.0, 0.0, 0.0),
        (end_frame, 0.0, leg_swing, -0.08, -leg_swing * 0.9, -0.25, -arm_swing, arm_swing, 0.06),
    ]

    for f, hip_y, l_leg, l_knee, r_leg, r_knee, l_arm, r_arm, twist in poses:
        key_bone_loc(arm, "J_Bip_C_Hips", f, 0.0, hip_y, 0.0)
        key_bone_rot(arm, "J_Bip_C_Spine", f, -lean, twist, 0.0)
        key_bone_rot(arm, "J_Bip_C_Chest", f, -lean * 0.5, -twist * 0.5, 0.0)
        key_bone_rot(arm, "J_Bip_C_Head", f, lean * 0.8, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_UpperLeg", f, l_leg, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_LowerLeg", f, l_knee, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_UpperLeg", f, r_leg, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_LowerLeg", f, r_knee, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_UpperArm", f, l_arm, 0.0, -ARM_DOWN)
        key_bone_rot(arm, "J_Bip_R_UpperArm", f, r_arm, 0.0, ARM_DOWN)
        key_bone_rot(arm, "J_Bip_L_LowerArm", f, elbow_bend, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_LowerArm", f, -elbow_bend, 0.0, 0.0)
    push_to_nla(arm, act)


def build_jump(arm):
    act = start_action(arm, "Jump")
    for f, hip_y, l_leg, l_knee, r_leg, r_knee, arm_raise in [
        (1, -0.06, 0.25, -0.55, 0.25, -0.55, -0.15),
        (7, 0.08, 0.55, -0.75, -0.25, -0.45, 0.45),
        (16, 0.04, 0.40, -0.65, -0.15, -0.35, 0.30),
    ]:
        key_bone_loc(arm, "J_Bip_C_Hips", f, 0.0, hip_y, 0.0)
        key_bone_rot(arm, "J_Bip_C_Spine", f, -0.10, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_UpperLeg", f, l_leg, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_LowerLeg", f, l_knee, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_UpperLeg", f, r_leg, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_LowerLeg", f, r_knee, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_UpperArm", f, 0.25, 0.0, -(ARM_DOWN - arm_raise))
        key_bone_rot(arm, "J_Bip_R_UpperArm", f, -0.25, 0.0, (ARM_DOWN - arm_raise))
        key_bone_rot(arm, "J_Bip_L_LowerArm", f, 0.45, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_LowerArm", f, -0.45, 0.0, 0.0)
    push_to_nla(arm, act)


def build_fall(arm):
    act = start_action(arm, "Fall")
    for f, sway in [(1, -0.05), (13, 0.05), (25, -0.05)]:
        key_bone_loc(arm, "J_Bip_C_Hips", f, 0.0, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_C_Spine", f, -0.06, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_UpperLeg", f, 0.28 + sway, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_LowerLeg", f, -0.42, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_UpperLeg", f, -0.18 - sway, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_LowerLeg", f, -0.28, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_L_UpperArm", f, 0.0, 0.0, -(ARM_DOWN - 0.65 - sway))
        key_bone_rot(arm, "J_Bip_R_UpperArm", f, 0.0, 0.0, (ARM_DOWN - 0.65 - sway))
        key_bone_rot(arm, "J_Bip_L_LowerArm", f, 0.25, 0.0, 0.0)
        key_bone_rot(arm, "J_Bip_R_LowerArm", f, -0.25, 0.0, 0.0)
    push_to_nla(arm, act)


def process_character(cfg):
    print(f"\n=== Processing {cfg['name']} ===")
    bpy.ops.wm.open_mainfile(filepath=cfg["src_blend"])
    bpy.context.scene.render.fps = FPS

    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if arm is None:
        raise RuntimeError(f"No armature found in {cfg['src_blend']}")

    if arm.animation_data is None:
        arm.animation_data_create()
    # Clear existing NLA tracks from the copied in-memory scene only
    while len(arm.animation_data.nla_tracks) > 0:
        arm.animation_data.nla_tracks.remove(arm.animation_data.nla_tracks[0])

    # Build the 6 core in-place locomotion clips
    build_idle(arm)
    build_locomotion(arm, "Walk", end_frame=29, leg_swing=0.42, knee_bend=0.60, arm_swing=0.35, bob=0.025, lean=0.05, elbow_bend=0.25)
    build_locomotion(arm, "Run", end_frame=21, leg_swing=0.72, knee_bend=0.95, arm_swing=0.70, bob=0.055, lean=0.14, elbow_bend=0.80)
    build_locomotion(arm, "Sprint", end_frame=17, leg_swing=0.92, knee_bend=1.18, arm_swing=0.90, bob=0.075, lean=0.24, elbow_bend=1.00)
    build_jump(arm)
    build_fall(arm)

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
    print(f"NLA tracks: {[t.name for t in arm.animation_data.nla_tracks]}")


def main():
    for cfg in CHARACTERS:
        process_character(cfg)


if __name__ == "__main__":
    main()
