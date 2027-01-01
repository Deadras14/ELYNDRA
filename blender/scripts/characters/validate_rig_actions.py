#!/usr/bin/env python3
"""
validate_rig_actions.py
Read-only inspection of HERO_MALE.blend and HERO_FEMALE.blend.
Logs armature names, core bone lists, rest-pose local axes, hierarchy comparison,
and writes documentation/CHARACTER_RIG_SPEC.md.
"""

import os
import sys
import bpy

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
MALE_BLEND = os.path.join(PROJECT_ROOT, "blender/characters/male/HERO_MALE.blend")
FEMALE_BLEND = os.path.join(PROJECT_ROOT, "blender/characters/female/HERO_FEMALE.blend")
SPEC_OUT = os.path.join(PROJECT_ROOT, "documentation/CHARACTER_RIG_SPEC.md")

KEY_BONES = [
    "Root",
    "J_Bip_C_Hips",
    "J_Bip_C_Spine",
    "J_Bip_C_Chest",
    "J_Bip_C_UpperChest",
    "J_Bip_C_Neck",
    "J_Bip_C_Head",
    "J_Bip_L_Shoulder",
    "J_Bip_L_UpperArm",
    "J_Bip_L_LowerArm",
    "J_Bip_L_Hand",
    "J_Bip_R_Shoulder",
    "J_Bip_R_UpperArm",
    "J_Bip_R_LowerArm",
    "J_Bip_R_Hand",
    "J_Bip_L_UpperLeg",
    "J_Bip_L_LowerLeg",
    "J_Bip_L_Foot",
    "J_Bip_L_ToeBase",
    "J_Bip_R_UpperLeg",
    "J_Bip_R_LowerLeg",
    "J_Bip_R_Foot",
    "J_Bip_R_ToeBase",
]


def fmt_vec(v):
    return f"({v.x:.3f}, {v.y:.3f}, {v.z:.3f})"


def inspect_blend(blend_path):
    bpy.ops.wm.open_mainfile(filepath=blend_path)
    armatures = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    if not armatures:
        return {"error": f"No armature found in {blend_path}"}

    arm = armatures[0]
    bones = arm.data.bones
    bone_names = [b.name for b in bones]
    core_bones = [b.name for b in bones if b.name == "Root" or b.name.startswith("J_Bip_")]
    hierarchy = {b.name: (b.parent.name if b.parent else None) for b in bones if b.name in core_bones}

    axes_info = []
    for bn in KEY_BONES:
        b = bones.get(bn)
        if not b:
            continue
        mat = b.matrix_local.to_3x3().normalized()
        x_axis = mat.col[0]
        y_axis = mat.col[1]
        z_axis = mat.col[2]
        head = b.head_local
        tail = b.tail_local
        axes_info.append({
            "name": bn,
            "parent": b.parent.name if b.parent else "None",
            "x_axis": fmt_vec(x_axis),
            "y_axis": fmt_vec(y_axis),
            "z_axis": fmt_vec(z_axis),
            "head": fmt_vec(head),
            "tail": fmt_vec(tail),
        })

    return {
        "path": blend_path,
        "armature_name": arm.name,
        "bone_count": len(bone_names),
        "core_bones": core_bones,
        "all_bones": bone_names,
        "hierarchy": hierarchy,
        "axes_info": axes_info,
        "existing_actions": [a.name for a in bpy.data.actions],
    }


def main():
    male = inspect_blend(MALE_BLEND)
    female = inspect_blend(FEMALE_BLEND)

    male_core_set = set(male["core_bones"])
    female_core_set = set(female["core_bones"])
    core_names_identical = male_core_set == female_core_set
    core_hierarchy_identical = male["hierarchy"] == female["hierarchy"]

    male_only = sorted(set(male["all_bones"]) - set(female["all_bones"]))
    female_only = sorted(set(female["all_bones"]) - set(male["all_bones"]))

    lines = [
        "# ELYNDRA — CHARACTER RIG SPECIFICATION",
        "",
        "Generated read-only by `blender/scripts/characters/validate_rig_actions.py` (Blender 5.3.1).",
        "Source `.blend` files were **not** modified.",
        "",
        "## Summary Comparison",
        "",
        "| Metric | HERO_MALE | HERO_FEMALE |",
        "| --- | --- | --- |",
        f"| Source `.blend` | `blender/characters/male/HERO_MALE.blend` | `blender/characters/female/HERO_FEMALE.blend` |",
        f"| Armature Name | `{male['armature_name']}` | `{female['armature_name']}` |",
        f"| Total Bones | {male['bone_count']} | {female['bone_count']} |",
        f"| Core (`Root` + `J_Bip_*`) Bones | {len(male['core_bones'])} | {len(female['core_bones'])} |",
        f"| Existing Actions | {male['existing_actions']} | {female['existing_actions']} |",
        "",
        f"- **Core `J_Bip_*` bone names identical:** `{core_names_identical}`",
        f"- **Core `J_Bip_*` hierarchy identical:** `{core_hierarchy_identical}`",
        f"- **Extra non-core bones (Male only):** {len(male_only)} (hair/clothing secondary bones)",
        f"- **Extra non-core bones (Female only):** {len(female_only)} (hair/clothing secondary bones)",
        "",
        "## Core Bone Local Rotation Axes (`HERO_MALE` Rest Pose, Armature Space)",
        "",
        "In Blender bone space, `+Y` points along the bone (head → tail). Local `X`/`Z` are perpendicular:",
        "",
        "| Bone | Parent | Local X | Local Y (Bone Dir) | Local Z | Head (m) |",
        "| --- | --- | --- | --- | --- | --- |",
    ]
    for info in male["axes_info"]:
        lines.append(
            f"| `{info['name']}` | `{info['parent']}` | `{info['x_axis']}` | `{info['y_axis']}` | `{info['z_axis']}` | `{info['head']}` |"
        )

    lines.extend([
        "",
        "## Core Bone Local Rotation Axes (`HERO_FEMALE` Rest Pose, Armature Space)",
        "",
        "| Bone | Parent | Local X | Local Y (Bone Dir) | Local Z | Head (m) |",
        "| --- | --- | --- | --- | --- | --- |",
    ])
    for info in female["axes_info"]:
        lines.append(
            f"| `{info['name']}` | `{info['parent']}` | `{info['x_axis']}` | `{info['y_axis']}` | `{info['z_axis']}` | `{info['head']}` |"
        )

    lines.extend([
        "",
        "## Full Core Bone List (Shared)",
        "",
        "```text",
        "\n".join(male["core_bones"]),
        "```",
        "",
    ])

    os.makedirs(os.path.dirname(SPEC_OUT), exist_ok=True)
    with open(SPEC_OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(f"Wrote {SPEC_OUT}")
    print(f"Male armature={male['armature_name']} bones={male['bone_count']} core={len(male['core_bones'])}")
    print(f"Female armature={female['armature_name']} bones={female['bone_count']} core={len(female['core_bones'])}")
    print(f"Core names identical={core_names_identical}, hierarchy identical={core_hierarchy_identical}")


if __name__ == "__main__":
    main()
