import bpy
import os
import math
from mathutils import Vector, Euler

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
INPUT_DIR = os.path.join(PROJECT_ROOT, "assets/npcs/models")
OUTPUT_DIR = os.path.join(PROJECT_ROOT, "assets/npcs/rigged")
os.makedirs(OUTPUT_DIR, exist_ok=True)

TARGET_HEIGHTS = {
    "dark-elf-warrior.glb": 1.82,
    "elf-mage-character.glb": 1.76,
    "fantasy-queen-character.glb": 1.75,
    "female-elf-warrior.glb": 1.74,
    "jungle-explorer.glb": 1.78,
    "medieval-merchant-character.glb": 1.78,
    "medieval-peasant-farmer.glb": 1.79,
    "medieval-peasant-woman.glb": 1.70,
    "medieval-town-guard.glb": 1.83,
    "old-wizard-with-staff.glb": 1.80,
}


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_mesh_bounds(mesh_objs):
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))
    for obj in mesh_objs:
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            min_v.x = min(min_v.x, wc.x)
            min_v.y = min(min_v.y, wc.y)
            min_v.z = min(min_v.z, wc.z)
            max_v.x = max(max_v.x, wc.x)
            max_v.y = max(max_v.y, wc.y)
            max_v.z = max(max_v.z, wc.z)
    return min_v, max_v


def optimize_textures(max_size=1024):
    for img in bpy.data.images:
        if img.size[0] > max_size or img.size[1] > max_size:
            w, h = img.size[0], img.size[1]
            scale = max_size / float(max(w, h))
            nw = max(64, int(round(w * scale)))
            nh = max(64, int(round(h * scale)))
            img.scale(nw, nh)
            img.pack()


def build_humanoid_armature(height, width_x):
    arm_data = bpy.data.armatures.new("NPC_Armature")
    arm_obj = bpy.data.objects.new("NPC_Armature", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    h = height
    sh_x = min(max(width_x * 0.17, 0.14), 0.22)
    hip_x = min(max(width_x * 0.09, 0.08), 0.13)
    arm_end_x = min(max(width_x * 0.40, 0.34), 0.54)

    def add_bone(name, head, tail, parent=None):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent is not None:
            b.parent = parent
        return b

    hips = add_bone("Hips", (0, 0, h * 0.52), (0, 0, h * 0.60))
    spine = add_bone("Spine", (0, 0, h * 0.60), (0, 0, h * 0.70), hips)
    chest = add_bone("Chest", (0, 0, h * 0.70), (0, 0, h * 0.82), spine)
    neck = add_bone("Neck", (0, 0, h * 0.82), (0, 0, h * 0.88), chest)
    add_bone("Head", (0, 0, h * 0.88), (0, 0, h * 0.99), neck)

    for side, sgn in (("L", 1.0), ("R", -1.0)):
        sh = add_bone(f"Shoulder_{side}", (sgn * 0.04, 0, h * 0.79), (sgn * sh_x, 0, h * 0.80), chest)
        ua = add_bone(f"UpperArm_{side}", (sgn * sh_x, 0, h * 0.80), (sgn * (sh_x + (arm_end_x - sh_x) * 0.52), 0, h * 0.67), sh)
        add_bone(f"LowerArm_{side}", (sgn * (sh_x + (arm_end_x - sh_x) * 0.52), 0, h * 0.67), (sgn * arm_end_x, 0, h * 0.52), ua)

        ul = add_bone(f"UpperLeg_{side}", (sgn * hip_x, 0, h * 0.52), (sgn * hip_x, 0, h * 0.28), hips)
        ll = add_bone(f"LowerLeg_{side}", (sgn * hip_x, 0, h * 0.28), (sgn * hip_x, 0, h * 0.06), ul)
        add_bone(f"Foot_{side}", (sgn * hip_x, 0, h * 0.06), (sgn * hip_x, -0.12, 0.01), ll)

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def assign_smooth_proximity_weights(mesh_obj, arm_obj):
    # Ensure every vertex has clean normalized weights to prevent detached islands/props
    mesh = mesh_obj.data
    arm_data = arm_obj.data
    bones_info = []
    for b in arm_data.bones:
        p0 = b.head_local
        p1 = b.tail_local
        bones_info.append((b.name, p0, p1))
        if b.name not in mesh_obj.vertex_groups:
            mesh_obj.vertex_groups.new(name=b.name)

    vgroups = {vg.name: vg for vg in mesh_obj.vertex_groups}
    for v in mesh.vertices:
        # Check if vertex already has weight > 0.01
        total_w = sum(g.weight for g in v.groups)
        if total_w > 0.01:
            continue
        # Bind unweighted island vertex to nearest 2 bones smoothly
        co = v.co
        dists = []
        for bname, p0, p1 in bones_info:
            seg = p1 - p0
            l2 = seg.length_squared
            if l2 < 1e-6:
                d = (co - p0).length
            else:
                t = max(0.0, min(1.0, (co - p0).dot(seg) / l2))
                proj = p0 + seg * t
                d = (co - proj).length
            dists.append((d, bname))
        dists.sort(key=lambda x: x[0])
        d0, b0 = dists[0]
        d1, b1 = dists[1]
        w0 = 1.0 / (d0 + 0.05)
        w1 = 1.0 / (d1 + 0.05)
        s = w0 + w1
        vgroups[b0].add([v.index], w0 / s, "REPLACE")
        vgroups[b1].add([v.index], w1 / s, "REPLACE")


def key_pose(arm_obj, frame, rot_map, loc_map=None):
    pb = arm_obj.pose.bones
    for b in pb:
        b.rotation_mode = "XYZ"
        deg = rot_map.get(b.name, (0.0, 0.0, 0.0))
        b.rotation_euler = Euler((math.radians(deg[0]), math.radians(deg[1]), math.radians(deg[2])), "XYZ")
        b.keyframe_insert(data_path="rotation_euler", frame=frame)
        if loc_map and b.name in loc_map:
            b.location = Vector(loc_map[b.name])
            b.keyframe_insert(data_path="location", frame=frame)
        elif b.name == "Hips":
            b.location = Vector((0.0, 0.0, 0.0))
            b.keyframe_insert(data_path="location", frame=frame)


def build_npc_actions(arm_obj):
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()

    clip_specs = {
        "Idle": (48, [
            (1, {"Chest": (0, 0, 0), "Head": (0, 0, 0), "UpperArm_L": (0, 0, 2), "UpperArm_R": (0, 0, -2)}, None),
            (24, {"Chest": (2.2, 0, 0), "Head": (-1.5, 4.0, 0), "UpperArm_L": (1.5, 0, 3), "UpperArm_R": (1.5, 0, -3)}, {"Hips": (0, 0, 0.012)}),
            (48, {"Chest": (0, 0, 0), "Head": (0, 0, 0), "UpperArm_L": (0, 0, 2), "UpperArm_R": (0, 0, -2)}, None),
        ]),
        "Walking": (32, [
            (1, {"Spine": (3, 0, 2), "UpperLeg_L": (16, 0, 0), "LowerLeg_L": (-6, 0, 0), "UpperLeg_R": (-14, 0, 0), "LowerLeg_R": (-10, 0, 0), "UpperArm_L": (-10, 0, 0), "UpperArm_R": (12, 0, 0)}, {"Hips": (0, 0, 0.01)}),
            (9, {"Spine": (3, 0, 0), "UpperLeg_L": (0, 0, 0), "LowerLeg_L": (-4, 0, 0), "UpperLeg_R": (2, 0, 0), "LowerLeg_R": (-18, 0, 0), "UpperArm_L": (0, 0, 0), "UpperArm_R": (0, 0, 0)}, {"Hips": (0, 0, 0.03)}),
            (17, {"Spine": (3, 0, -2), "UpperLeg_L": (-14, 0, 0), "LowerLeg_L": (-10, 0, 0), "UpperLeg_R": (16, 0, 0), "LowerLeg_R": (-6, 0, 0), "UpperArm_L": (12, 0, 0), "UpperArm_R": (-10, 0, 0)}, {"Hips": (0, 0, 0.01)}),
            (25, {"Spine": (3, 0, 0), "UpperLeg_L": (2, 0, 0), "LowerLeg_L": (-18, 0, 0), "UpperLeg_R": (0, 0, 0), "LowerLeg_R": (-4, 0, 0), "UpperArm_L": (0, 0, 0), "UpperArm_R": (0, 0, 0)}, {"Hips": (0, 0, 0.03)}),
            (32, {"Spine": (3, 0, 2), "UpperLeg_L": (16, 0, 0), "LowerLeg_L": (-6, 0, 0), "UpperLeg_R": (-14, 0, 0), "LowerLeg_R": (-10, 0, 0), "UpperArm_L": (-10, 0, 0), "UpperArm_R": (12, 0, 0)}, {"Hips": (0, 0, 0.01)}),
        ]),
        "Running": (22, [
            (1, {"Spine": (8, 0, 4), "UpperLeg_L": (26, 0, 0), "LowerLeg_L": (-14, 0, 0), "UpperLeg_R": (-22, 0, 0), "LowerLeg_R": (-24, 0, 0), "UpperArm_L": (-20, 0, 0), "LowerArm_L": (22, 0, 0), "UpperArm_R": (22, 0, 0), "LowerArm_R": (22, 0, 0)}, {"Hips": (0, 0, 0.02)}),
            (12, {"Spine": (8, 0, -4), "UpperLeg_L": (-22, 0, 0), "LowerLeg_L": (-24, 0, 0), "UpperLeg_R": (26, 0, 0), "LowerLeg_R": (-14, 0, 0), "UpperArm_L": (22, 0, 0), "LowerArm_L": (22, 0, 0), "UpperArm_R": (-20, 0, 0), "LowerArm_R": (22, 0, 0)}, {"Hips": (0, 0, 0.02)}),
            (22, {"Spine": (8, 0, 4), "UpperLeg_L": (26, 0, 0), "LowerLeg_L": (-14, 0, 0), "UpperLeg_R": (-22, 0, 0), "LowerLeg_R": (-24, 0, 0), "UpperArm_L": (-20, 0, 0), "LowerArm_L": (22, 0, 0), "UpperArm_R": (22, 0, 0), "LowerArm_R": (22, 0, 0)}, {"Hips": (0, 0, 0.02)}),
        ]),
        "Talking": (40, [
            (1, {"Chest": (2, 0, 0), "Head": (2, -4, 0), "UpperArm_R": (16, 0, -10), "LowerArm_R": (24, 0, 0), "UpperArm_L": (8, 0, 8)}, None),
            (14, {"Chest": (4, 0, 3), "Head": (-3, 6, 2), "UpperArm_R": (24, 0, -6), "LowerArm_R": (32, 0, 0), "UpperArm_L": (16, 0, 12), "LowerArm_L": (18, 0, 0)}, None),
            (28, {"Chest": (1, 0, -3), "Head": (4, -5, -2), "UpperArm_R": (12, 0, -12), "LowerArm_R": (18, 0, 0), "UpperArm_L": (22, 0, 8), "LowerArm_L": (28, 0, 0)}, None),
            (40, {"Chest": (2, 0, 0), "Head": (2, -4, 0), "UpperArm_R": (16, 0, -10), "LowerArm_R": (24, 0, 0), "UpperArm_L": (8, 0, 8)}, None),
        ]),
        "Greeting": (36, [
            (1, {}, None),
            (14, {"Spine": (8, 0, 0), "Chest": (8, 0, 0), "Head": (6, 0, 0), "UpperArm_R": (22, 0, -12), "LowerArm_R": (28, 0, 0)}, None),
            (26, {"Spine": (4, 0, 0), "Chest": (4, 0, 0), "Head": (-2, 0, 0), "UpperArm_R": (14, 0, -8)}, None),
            (36, {}, None),
        ]),
        "Waving": (36, [
            (1, {"UpperArm_R": (10, 0, -15), "LowerArm_R": (15, 0, 0)}, None),
            (10, {"Chest": (0, 0, -3), "Head": (-2, -4, 0), "UpperArm_R": (35, 0, -38), "LowerArm_R": (42, 0, -12)}, None),
            (18, {"Chest": (0, 0, -2), "Head": (-2, -4, 0), "UpperArm_R": (35, 0, -32), "LowerArm_R": (42, 0, 14)}, None),
            (26, {"Chest": (0, 0, -3), "Head": (-2, -4, 0), "UpperArm_R": (35, 0, -38), "LowerArm_R": (42, 0, -12)}, None),
            (36, {"UpperArm_R": (10, 0, -15), "LowerArm_R": (15, 0, 0)}, None),
        ]),
        "Pointing": (36, [
            (1, {}, None),
            (12, {"Chest": (2, 0, -6), "Head": (0, -6, 0), "UpperArm_R": (48, 0, -14), "LowerArm_R": (12, 0, 0)}, None),
            (26, {"Chest": (2, 0, -6), "Head": (0, -6, 0), "UpperArm_R": (48, 0, -14), "LowerArm_R": (12, 0, 0)}, None),
            (36, {}, None),
        ]),
        "Sitting": (40, [
            (1, {"Spine": (4, 0, 0), "UpperLeg_L": (42, 0, 4), "LowerLeg_L": (-44, 0, 0), "UpperLeg_R": (42, 0, -4), "LowerLeg_R": (-44, 0, 0), "UpperArm_L": (12, 0, 6), "UpperArm_R": (12, 0, -6)}, {"Hips": (0, 0, -0.24)}),
            (20, {"Spine": (6, 0, 0), "Head": (-2, 4, 0), "UpperLeg_L": (42, 0, 4), "LowerLeg_L": (-44, 0, 0), "UpperLeg_R": (42, 0, -4), "LowerLeg_R": (-44, 0, 0), "UpperArm_L": (14, 0, 6), "UpperArm_R": (14, 0, -6)}, {"Hips": (0, 0, -0.24)}),
            (40, {"Spine": (4, 0, 0), "UpperLeg_L": (42, 0, 4), "LowerLeg_L": (-44, 0, 0), "UpperLeg_R": (42, 0, -4), "LowerLeg_R": (-44, 0, 0), "UpperArm_L": (12, 0, 6), "UpperArm_R": (12, 0, -6)}, {"Hips": (0, 0, -0.24)}),
        ]),
        "Standing": (24, [
            (1, {"Spine": (6, 0, 0), "UpperLeg_L": (24, 0, 0), "LowerLeg_L": (-24, 0, 0), "UpperLeg_R": (24, 0, 0), "LowerLeg_R": (-24, 0, 0)}, {"Hips": (0, 0, -0.14)}),
            (14, {"Spine": (2, 0, 0)}, {"Hips": (0, 0, -0.02)}),
            (24, {}, None),
        ]),
        "Working": (32, [
            (1, {"Spine": (8, 0, 0), "Chest": (6, 0, -4), "UpperArm_R": (32, 0, -10), "LowerArm_R": (28, 0, 0), "UpperArm_L": (18, 0, 10), "LowerArm_L": (22, 0, 0)}, {"Hips": (0, 0, -0.02)}),
            (16, {"Spine": (12, 0, 0), "Chest": (10, 0, 4), "UpperArm_R": (14, 0, -6), "LowerArm_R": (12, 0, 0), "UpperArm_L": (24, 0, 12), "LowerArm_L": (26, 0, 0)}, {"Hips": (0, 0, -0.05)}),
            (32, {"Spine": (8, 0, 0), "Chest": (6, 0, -4), "UpperArm_R": (32, 0, -10), "LowerArm_R": (28, 0, 0), "UpperArm_L": (18, 0, 10), "LowerArm_L": (22, 0, 0)}, {"Hips": (0, 0, -0.02)}),
        ]),
        "Interacting": (32, [
            (1, {}, None),
            (12, {"Spine": (6, 0, 0), "Chest": (5, 0, 0), "UpperArm_R": (30, 0, -8), "LowerArm_R": (20, 0, 0), "UpperArm_L": (22, 0, 8), "LowerArm_L": (16, 0, 0)}, None),
            (22, {"Spine": (6, 0, 0), "Chest": (5, 0, 0), "UpperArm_R": (26, 0, -10), "LowerArm_R": (26, 0, 0), "UpperArm_L": (20, 0, 10), "LowerArm_L": (20, 0, 0)}, None),
            (32, {}, None),
        ]),
    }

    for clip_name, (end_frame, keyframes) in clip_specs.items():
        act = bpy.data.actions.new(name=clip_name)
        arm_obj.animation_data.action = act
        bpy.context.scene.frame_start = 1
        bpy.context.scene.frame_end = end_frame
        for frame, rot_map, loc_map in keyframes:
            key_pose(arm_obj, frame, rot_map, loc_map)
        track = arm_obj.animation_data.nla_tracks.new()
        track.name = clip_name
        strip = track.strips.new(clip_name, 1, act)
        strip.action_frame_start = 1
        strip.action_frame_end = end_frame

    arm_obj.animation_data.action = None


def process_glb(filename):
    clear_scene()
    in_path = os.path.join(INPUT_DIR, filename)
    out_path = os.path.join(OUTPUT_DIR, filename)

    bpy.ops.import_scene.gltf(filepath=in_path)
    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not mesh_objs:
        print(f"SKIP (no mesh): {filename}")
        return

    # Join multiple meshes if any into one clean character mesh
    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    mesh_obj = bpy.context.view_layer.objects.active
    mesh_obj.name = "CharacterMesh"

    # Clear parent if any while keeping transform
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Decimate overly dense meshes (e.g. jungle-explorer.glb 337k verts -> ~16k verts for mobile)
    vcount_before = len(mesh_obj.data.vertices)
    if vcount_before > 26000:
        ratio = 16000.0 / float(vcount_before)
        mod = mesh_obj.modifiers.new(name="MobileDecimate", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = max(0.03, min(ratio, 0.95))
        bpy.ops.object.modifier_apply(modifier=mod.name)

    # Normalize scale & align feet strictly to Z=0.0
    min_v, max_v = get_mesh_bounds([mesh_obj])
    cur_h = max(max_v.z - min_v.z, 0.01)
    target_h = TARGET_HEIGHTS.get(filename, 1.78)
    s = target_h / cur_h
    mesh_obj.scale = (s, s, s)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    min_v, max_v = get_mesh_bounds([mesh_obj])
    cx = (min_v.x + max_v.x) * 0.5
    cy = (min_v.y + max_v.y) * 0.5
    mesh_obj.location = Vector((-cx, -cy, -min_v.z))
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

    min_v, max_v = get_mesh_bounds([mesh_obj])
    height = max_v.z - min_v.z
    width_x = max_v.x - min_v.x

    # Mobile texture size optimization (<= 1024px)
    optimize_textures(1024)

    # Remove empty helper objects
    for o in list(bpy.context.scene.objects):
        if o != mesh_obj:
            bpy.data.objects.remove(o, do_unlink=True)

    # Build humanoid armature & skin
    arm_obj = build_humanoid_armature(height, width_x)
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    try:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    except Exception:
        bpy.ops.object.parent_set(type="ARMATURE_NAME")
    assign_smooth_proximity_weights(mesh_obj, arm_obj)

    # Author all 11 NPC animations
    build_npc_actions(arm_obj)

    # Export clean rigged & animated GLB
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_yup=True,
    )
    out_mb = os.path.getsize(out_path) / (1024.0 * 1024.0)
    print(f"OK: {filename:34s} | verts {vcount_before:6d} -> {len(mesh_obj.data.vertices):5d} | bones={len(arm_obj.data.bones)} | anims={len(bpy.data.actions)} | H={height:.2f}m | {out_mb:.2f}MB")


for fname in sorted(TARGET_HEIGHTS.keys()):
    if os.path.exists(os.path.join(INPUT_DIR, fname)):
        process_glb(fname)
print("NPC_RIG_PIPELINE_COMPLETE")
