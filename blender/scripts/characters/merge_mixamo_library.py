#!/usr/bin/env python3
"""
merge_mixamo_library.py
Merges all Mixamo .fbx files in assets/animations/mixamo/ onto a single armature
with clean snake_case Action names, strips horizontal root translation on
mixamorig:Hips (keeping clips strictly in-place while preserving vertical bob),
pushes all Actions to NLA tracks, and exports:
  assets/animations/mixamo/ELYNDRA_MIXAMO_LIB.glb (+Y Up, animations enabled).
"""

import os
import re
import bpy
from mathutils import Vector

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
MIXAMO_DIR = os.path.join(PROJECT_ROOT, "assets/animations/mixamo")
OUT_GLB = os.path.join(MIXAMO_DIR, "ELYNDRA_MIXAMO_LIB.glb")


def to_snake_case(filename: str) -> str:
    stem = os.path.splitext(filename)[0]
    s = re.sub(r"[^a-zA-Z0-9]+", "_", stem).strip("_").lower()
    return s


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30


def find_armature(objs):
    for obj in objs:
        if obj.type == "ARMATURE":
            return obj
    return None


def strip_hips_horizontal_motion(action: bpy.types.Action, arm: bpy.types.Object) -> None:
    """Locks horizontal (world X/Y) translation on mixamorig:Hips while keeping vertical Z bob."""
    hips_bone = None
    for candidate in ("mixamorig:Hips", "Hips"):
        hips_bone = arm.data.bones.get(candidate)
        if hips_bone is not None:
            break
    if hips_bone is None:
        return
    hips_name = hips_bone.name

    # Collect location fcurves from Blender 5.x layered actions or legacy action.fcurves
    fcurves = []
    if hasattr(action, "fcurves") and action.fcurves:
        fcurves = list(action.fcurves)
    elif hasattr(action, "layers"):
        for layer in action.layers:
            for strip in layer.strips:
                for cb in strip.channelbags:
                    fcurves.extend(cb.fcurves)

    loc_path = f'pose.bones["{hips_name}"].location'
    loc_curves = [fc for fc in fcurves if fc.data_path == loc_path]
    if len(loc_curves) < 3:
        return

    # Map local bone axis index (0=X, 1=Y, 2=Z) to armature Z (up) component
    rest_3x3 = hips_bone.matrix_local.to_3x3().normalized()
    up_components = [abs(rest_3x3[2][i]) for i in range(3)]
    vertical_idx = up_components.index(max(up_components))

    for fc in loc_curves:
        idx = fc.array_index
        if idx == vertical_idx:
            continue
        if len(fc.keyframe_points) == 0:
            continue
        base_val = fc.keyframe_points[0].co.y
        for kp in fc.keyframe_points:
            kp.co.y = base_val
            kp.handle_left.y = base_val
            kp.handle_right.y = base_val
        fc.update()


def push_to_nla(arm: bpy.types.Object, action: bpy.types.Action) -> None:
    if arm.animation_data is None:
        arm.animation_data_create()
    track = arm.animation_data.nla_tracks.new()
    track.name = action.name
    start = int(round(action.frame_range[0]))
    strip = track.strips.new(action.name, max(1, start), action)
    strip.action_frame_start = action.frame_range[0]
    strip.action_frame_end = action.frame_range[1]
    arm.animation_data.action = None


SKIP_MOTION_FILES = {"x bot.fbx", "y bot.fbx", "t-pose.fbx", "t_pose.fbx"}


def find_fbx_files(root_dir: str) -> list:
    found = []
    for dirpath, _dirnames, filenames in os.walk(root_dir):
        for fn in filenames:
            if not fn.lower().endswith(".fbx"):
                continue
            if fn.lower() in SKIP_MOTION_FILES:
                print(f"  Skipping reference skeleton FBX: {fn}")
                continue
            full_path = os.path.join(dirpath, fn)
            rel_path = os.path.relpath(full_path, root_dir)
            found.append((rel_path, full_path, fn))
    found.sort(key=lambda item: item[0].lower())
    return found


def main() -> None:
    clear_scene()
    fbx_entries = find_fbx_files(MIXAMO_DIR)
    if not fbx_entries:
        raise RuntimeError(f"No .fbx files found in {MIXAMO_DIR}")

    print(f"Found {len(fbx_entries)} Mixamo motion FBX file(s) recursively under {MIXAMO_DIR}")

    # Prefer Breathing Idle.fbx as the base armature (keeps mesh/skin for Godot Skeleton3D)
    base_entry = next((e for e in fbx_entries if e[2].lower() == "breathing idle.fbx"), fbx_entries[0])
    base_rel, base_path, base_fbx = base_entry
    print(f"Importing base armature from: {base_rel}")
    bpy.ops.import_scene.fbx(filepath=base_path, automatic_bone_orientation=True)

    main_arm = find_armature(bpy.data.objects)
    if main_arm is None:
        raise RuntimeError(f"No armature found in base FBX {base_rel}")

    print(f"Base armature: {main_arm.name} ({len(main_arm.data.bones)} bones)")
    sample_bones = [b.name for b in main_arm.data.bones[:10]]
    print(f"Sample bones: {sample_bones}")

    # Keep base mesh/skin so glTF/Godot always imports a proper Skeleton3D for humanoid retargeting
    for obj in list(bpy.data.objects):
        if obj != main_arm and obj.type == "MESH":
            obj.hide_viewport = False

    if main_arm.animation_data is None:
        main_arm.animation_data_create()
    while len(main_arm.animation_data.nla_tracks) > 0:
        main_arm.animation_data.nla_tracks.remove(main_arm.animation_data.nla_tracks[0])

    # Extract base action
    collected_actions = []
    seen_names = set()
    if main_arm.animation_data.action is not None:
        base_act = main_arm.animation_data.action
        base_name = to_snake_case(base_fbx)
        base_act.name = base_name
        base_act.use_fake_user = True
        strip_hips_horizontal_motion(base_act, main_arm)
        push_to_nla(main_arm, base_act)
        collected_actions.append(base_act)
        seen_names.add(base_name)
        print(f"  Added base action: {base_act.name} ({base_act.frame_range[0]:.0f}..{base_act.frame_range[1]:.0f})")

    # Import every remaining FBX, grab its action, then delete imported objects
    for rel_path, fpath, fname in fbx_entries:
        if fpath == base_path:
            continue
        clean_name = to_snake_case(fname)
        if clean_name in seen_names:
            print(f"  Skipping duplicate clip name '{clean_name}' from {rel_path}")
            continue
        before_objs = set(bpy.data.objects)
        before_actions = set(bpy.data.actions)
        bpy.ops.import_scene.fbx(filepath=fpath, automatic_bone_orientation=True)
        new_objs = [o for o in bpy.data.objects if o not in before_objs]
        new_actions = [a for a in bpy.data.actions if a not in before_actions]
        temp_arm = find_armature(new_objs)

        act = None
        if temp_arm is not None and temp_arm.animation_data is not None and temp_arm.animation_data.action is not None:
            act = temp_arm.animation_data.action
        elif new_actions:
            act = new_actions[0]

        if act is not None:
            act.name = clean_name
            act.use_fake_user = True
            strip_hips_horizontal_motion(act, main_arm)
            push_to_nla(main_arm, act)
            collected_actions.append(act)
            seen_names.add(clean_name)
            print(f"  Added action: {act.name} ({act.frame_range[0]:.0f}..{act.frame_range[1]:.0f})")
        else:
            print(f"  WARNING: No action found in {rel_path}")

        for o in new_objs:
            bpy.data.objects.remove(o, do_unlink=True)

    # Clear leftover unused actions not in collected_actions
    keep_set = set(collected_actions)
    for a in list(bpy.data.actions):
        if a not in keep_set:
            bpy.data.actions.remove(a, do_unlink=True)

    # Select main armature + its child meshes for clean Skeleton3D glTF export
    bpy.ops.object.select_all(action="DESELECT")
    main_arm.select_set(True)
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.parent == main_arm:
            obj.select_set(True)
    bpy.context.view_layer.objects.active = main_arm

    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_skins=True,
        export_materials="NONE",
    )
    size_kb = os.path.getsize(OUT_GLB) / 1024.0
    print(f"\nExported: {OUT_GLB} ({size_kb:.1f} KB, {len(collected_actions)} actions)")
    print(f"NLA tracks: {[t.name for t in main_arm.animation_data.nla_tracks]}")


if __name__ == "__main__":
    main()
