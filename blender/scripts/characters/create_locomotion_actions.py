#!/usr/bin/env python3
"""
create_locomotion_actions.py
Authors 6 core in-place locomotion actions (Idle, Walk, Run, Sprint, Jump, Fall)
with:
  - Arms tucked close to the torso (78-79 deg drop from T-pose, no outward flare)
  - Clean sagittal pendulum swing opposite the legs
  - Natural elbow bend (14 deg idle, 15-25 deg walk, 84-92 deg run/sprint)
  - Subtle forearm inward rotation so thumbs point up/forward during run/sprint
  - Subtle wrist follow-through lag during walk/run/sprint
  - Natural finger curl (24 deg relaxed idle/walk, 58-68 deg loose fist run/sprint)

Verified coordinate system (HERO_MALE & HERO_FEMALE in Blender):
  Character faces -Y, +X is character's LEFT, +Z is UP.
  T-pose fingers point +X (Left) / -X (Right) with palms facing -Z (down).
    - Left finger curl toward palm (-Z):  world_ry > 0
    - Right finger curl toward palm (-Z): world_ry < 0

Saves NEW files only (never modifies source HERO_MALE/FEMALE .blend or .glb).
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
    """Curls all 5 fingers inward toward the palm on both hands."""
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        # Four fingers: curl around armature Y toward -Z (palm)
        for fname in FINGER_NAMES:
            for seg in (1, 2, 3):
                bname = f"J_Bip_{side}_{fname}{seg}"
                seg_scale = 0.85 if seg == 1 else (1.05 if seg == 2 else 0.90)
                key_armature_rot(arm, bname, frame, world_ry=sgn * deg(curl_deg * seg_scale))
        # Thumb tucks lightly inward/across palm
        key_armature_rot(
            arm,
            f"J_Bip_{side}_Thumb1",
            frame,
            world_rx=-deg(thumb_curl_deg * 0.45),
            world_ry=sgn * deg(thumb_curl_deg * 0.55),
            world_rz=sgn * deg(thumb_curl_deg * 0.45),
        )
        key_armature_rot(arm, f"J_Bip_{side}_Thumb2", frame, world_ry=sgn * deg(thumb_curl_deg * 0.85))
        key_armature_rot(arm, f"J_Bip_{side}_Thumb3", frame, world_ry=sgn * deg(thumb_curl_deg * 0.70))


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
    for f, dz, breath_deg, arm_drop_deg, elbow_deg in zip(
        frames,
        [0.0, -0.008, 0.0],
        [0.0, 2.0, 0.0],
        [78.0, 77.0, 78.0],
        [14.0, 12.5, 14.0],
    ):
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(breath_deg))
        key_armature_rot(arm, "J_Bip_C_Chest", f, world_rx=-deg(breath_deg * 0.6))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=-deg(breath_deg * 0.3))

        # Arms hanging naturally close to sides, palms inward toward thighs
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=-deg(3.0), world_ry=deg(arm_drop_deg))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=-deg(3.0), world_ry=-deg(arm_drop_deg))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(elbow_deg))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(elbow_deg))
        key_armature_rot(arm, "J_Bip_L_Hand", f, world_ry=deg(4.0))
        key_armature_rot(arm, "J_Bip_R_Hand", f, world_ry=-deg(4.0))
        key_fingers(arm, f, curl_deg=24.0, thumb_curl_deg=14.0)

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
    arm_fwd_deg,
    arm_back_deg,
    elbow_fwd_deg,
    elbow_back_deg,
    forearm_twist_deg,
    wrist_lag_deg,
    finger_curl_deg,
    thumb_curl_deg,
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
        # (frame, dz, L_hip, L_knee, R_hip, R_knee, L_arm_x, L_elbow, R_arm_x, R_elbow, L_wrist, R_wrist, twist)
        (1, 0.0, -leg_fwd_deg, knee_front_deg, leg_back_deg, knee_back_deg * 0.55,
         arm_back_deg, elbow_back_deg, -arm_fwd_deg, elbow_fwd_deg, wrist_lag_deg, -wrist_lag_deg, -twist_deg),
        (q1, bob_m, -4.0, knee_front_deg * 0.45, -10.0, knee_back_deg,
         0.0, (elbow_fwd_deg + elbow_back_deg) * 0.5, 0.0, (elbow_fwd_deg + elbow_back_deg) * 0.5, 0.0, 0.0, 0.0),
        (mid, 0.0, leg_back_deg, knee_back_deg * 0.55, -leg_fwd_deg, knee_front_deg,
         -arm_fwd_deg, elbow_fwd_deg, arm_back_deg, elbow_back_deg, -wrist_lag_deg, wrist_lag_deg, twist_deg),
        (q3, bob_m, -10.0, knee_back_deg, -4.0, knee_front_deg * 0.45,
         0.0, (elbow_fwd_deg + elbow_back_deg) * 0.5, 0.0, (elbow_fwd_deg + elbow_back_deg) * 0.5, 0.0, 0.0, 0.0),
        (end_frame, 0.0, -leg_fwd_deg, knee_front_deg, leg_back_deg, knee_back_deg * 0.55,
         arm_back_deg, elbow_back_deg, -arm_fwd_deg, elbow_fwd_deg, wrist_lag_deg, -wrist_lag_deg, -twist_deg),
    ]

    for f, dz, lh, lk, rh, rk, la, le, ra, re, lw, rw, tw in poses:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(lean_fwd_deg), world_rz=deg(tw))
        key_armature_rot(arm, "J_Bip_C_Chest", f, world_rx=deg(lean_fwd_deg * 0.28), world_rz=-deg(tw * 0.4))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=-deg(lean_fwd_deg * 0.85))

        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=deg(lh))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(lk))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=deg(rh))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(rk))

        # Arms tucked tightly against the torso, zero outward flare
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=deg(la), world_ry=deg(arm_drop_deg))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=deg(ra), world_ry=-deg(arm_drop_deg))
        # Elbows bend forward with slight inward roll so thumbs point up/forward
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(le), world_ry=deg(forearm_twist_deg))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(re), world_ry=-deg(forearm_twist_deg))
        # Subtle wrist follow-through lag
        key_armature_rot(arm, "J_Bip_L_Hand", f, world_rx=deg(lw), world_ry=deg(forearm_twist_deg * 0.2))
        key_armature_rot(arm, "J_Bip_R_Hand", f, world_rx=deg(rw), world_ry=-deg(forearm_twist_deg * 0.2))
        key_fingers(arm, f, curl_deg=finger_curl_deg, thumb_curl_deg=thumb_curl_deg)
    push_to_nla(arm, act)


def build_jump(arm):
    """AAA MMORPG jump: tucked arms (no wide flare), bent elbows, dynamic back-view silhouette."""
    act = start_action(arm, "Jump")
    # (frame, dz, spine_x, chest_x, head_x, lh, lk, lf, rh, rk, rf, arm_drop, la_x, ra_x, le, re, fcurl)
    poses = [
        # f1: Athletic crouch coil, arms tucked close behind hips
        (1,  -0.08, 16.0,  6.0, -14.0, -32.0, 56.0, -14.0, -28.0, 52.0, -12.0, 74.0,  26.0,  20.0, 62.0, 58.0, 62.0),
        # f4: Snappy takeoff — lead knee high, trail leg extending cleanly, both arms lifting high
        (4,   0.04,  6.0, -5.0,  -4.0, -52.0, 86.0,  24.0,  18.0, 22.0,  34.0, 62.0, -64.0, -54.0, 82.0, 78.0, 68.0),
        # f9: Clean MMORPG airborne apex (both arms clearly raised)
        (9,   0.07,  9.0, -3.0,  -6.0, -44.0, 82.0,  26.0,  14.0, 56.0,  28.0, 58.0, -50.0, -44.0, 70.0, 66.0, 58.0),
        # f13: Smooth descent ease
        (13,  0.03,  7.0, -1.0,  -5.0, -32.0, 64.0,  18.0,  12.0, 42.0,  20.0, 57.0, -48.0, -44.0, 60.0, 58.0, 48.0),
        # f16: Seamless match into Fall opening pose
        (16,  0.00,  6.0, -2.0,  -4.0, -26.0, 56.0,  14.0,  10.0, 34.0,  16.0, 48.0, -64.0, -62.0, 54.0, 54.0, 42.0),
    ]
    for f, dz, sp_x, ch_x, hd_x, lh, lk, lf, rh, rk, rf, arm_drop, la_x, ra_x, le, re, fcurl in poses:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, dz)
        key_armature_rot(arm, "J_Bip_C_Hips", f, world_rx=deg(sp_x * 0.22))
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(sp_x))
        key_armature_rot(arm, "J_Bip_C_Chest", f, world_rx=deg(ch_x))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=deg(hd_x))
        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=deg(lh))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(lk))
        key_armature_rot(arm, "J_Bip_L_Foot", f, world_rx=deg(lf))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=deg(rh))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(rk))
        key_armature_rot(arm, "J_Bip_R_Foot", f, world_rx=deg(rf))
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=deg(la_x), world_ry=deg(arm_drop))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=deg(ra_x), world_ry=-deg(arm_drop))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(le), world_ry=deg(34.0))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(re), world_ry=-deg(34.0))
        key_fingers(arm, f, curl_deg=fcurl, thumb_curl_deg=fcurl * 0.58)
    push_to_nla(arm, act)


def build_fall(arm):
    """Tucked AAA MMORPG mid-air fall pose: arms close to torso, bent elbows, curled hands."""
    act = start_action(arm, "Fall")
    for f, sway in [(1, -2.5), (13, 2.5), (25, -2.5)]:
        key_bone_loc_armature(arm, "J_Bip_C_Hips", f, 0.0, 0.0, 0.0)
        key_armature_rot(arm, "J_Bip_C_Spine", f, world_rx=deg(6.0))
        key_armature_rot(arm, "J_Bip_C_Chest", f, world_rx=deg(-2.0))
        key_armature_rot(arm, "J_Bip_C_Head", f, world_rx=deg(-4.0))
        key_armature_rot(arm, "J_Bip_L_UpperLeg", f, world_rx=-deg(26.0 + sway))
        key_armature_rot(arm, "J_Bip_L_LowerLeg", f, world_rx=deg(56.0))
        key_armature_rot(arm, "J_Bip_L_Foot", f, world_rx=deg(14.0))
        key_armature_rot(arm, "J_Bip_R_UpperLeg", f, world_rx=deg(10.0 - sway))
        key_armature_rot(arm, "J_Bip_R_LowerLeg", f, world_rx=deg(34.0))
        key_armature_rot(arm, "J_Bip_R_Foot", f, world_rx=deg(16.0))
        key_armature_rot(arm, "J_Bip_L_UpperArm", f, world_rx=-deg(64.0 + sway * 0.4), world_ry=deg(48.0 - sway * 0.6))
        key_armature_rot(arm, "J_Bip_R_UpperArm", f, world_rx=-deg(62.0 - sway * 0.4), world_ry=-deg(48.0 - sway * 0.6))
        key_armature_rot(arm, "J_Bip_L_LowerArm", f, world_rx=-deg(54.0), world_ry=deg(26.0))
        key_armature_rot(arm, "J_Bip_R_LowerArm", f, world_rx=-deg(54.0), world_ry=-deg(26.0))
        key_fingers(arm, f, curl_deg=42.0, thumb_curl_deg=24.0)
    push_to_nla(arm, act)


def verify_pose_readout(arm, action_name, frame):
    act = bpy.data.actions.get(action_name)
    if act is None:
        return
    arm.animation_data.action = act
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()
    lh = arm.pose.bones["J_Bip_L_Hand"].head
    l_idx = arm.pose.bones["J_Bip_L_Index3"].tail
    print(f"  [{action_name} f{frame}] L_Hand=({lh.x:.2f},{lh.y:.2f},{lh.z:.2f}) | L_IndexTip=({l_idx.x:.2f},{l_idx.y:.2f},{l_idx.z:.2f}) dist={(l_idx - lh).length:.3f}m")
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
        leg_fwd_deg=24.0, leg_back_deg=18.0,
        knee_front_deg=12.0, knee_back_deg=42.0,
        arm_drop_deg=78.0, arm_fwd_deg=26.0, arm_back_deg=20.0,
        elbow_fwd_deg=26.0, elbow_back_deg=16.0,
        forearm_twist_deg=24.0, wrist_lag_deg=4.0,
        finger_curl_deg=42.0, thumb_curl_deg=24.0,
        bob_m=0.03, lean_fwd_deg=3.0, twist_deg=5.0,
    )
    build_locomotion(
        arm, "Run", end_frame=21,
        leg_fwd_deg=38.0, leg_back_deg=30.0,
        knee_front_deg=28.0, knee_back_deg=70.0,
        arm_drop_deg=79.0, arm_fwd_deg=44.0, arm_back_deg=36.0,
        elbow_fwd_deg=90.0, elbow_back_deg=84.0,
        forearm_twist_deg=42.0, wrist_lag_deg=7.0,
        finger_curl_deg=60.0, thumb_curl_deg=34.0,
        bob_m=0.045, lean_fwd_deg=12.0, twist_deg=7.0,
    )
    build_locomotion(
        arm, "Sprint", end_frame=17,
        leg_fwd_deg=46.0, leg_back_deg=36.0,
        knee_front_deg=34.0, knee_back_deg=82.0,
        arm_drop_deg=79.0, arm_fwd_deg=54.0, arm_back_deg=44.0,
        elbow_fwd_deg=95.0, elbow_back_deg=88.0,
        forearm_twist_deg=48.0, wrist_lag_deg=8.0,
        finger_curl_deg=70.0, thumb_curl_deg=40.0,
        bob_m=0.055, lean_fwd_deg=17.0, twist_deg=9.0,
    )
    build_jump(arm)
    build_fall(arm)

    verify_pose_readout(arm, "Idle", 1)
    verify_pose_readout(arm, "Walk", 1)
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
