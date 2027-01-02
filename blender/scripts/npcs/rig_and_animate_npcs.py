import bpy
import os
import math
from mathutils import Vector, Matrix, Quaternion

PROJECT_ROOT = "/Users/emerson/development/ELYNDRA"
RIGGED_DIR = os.path.join(PROJECT_ROOT, "assets/npcs/rigged")

TARGET_HEIGHTS = {
    "anime-healer-girl.glb": 1.68,
    "dark-elf-warrior.glb": 1.82,
    "elf-mage-character.glb": 1.76,
    "fantasy-queen-character.glb": 1.75,
    "female-elf-warrior.glb": 1.74,
    "jungle-explorer.glb": 1.78,
    "king-in-royal-robes.glb": 1.84,
    "medieval-blacksmith-character.glb": 1.82,
    "medieval-merchant-character.glb": 1.78,
    "medieval-peasant-farmer.glb": 1.79,
    "medieval-peasant-woman.glb": 1.70,
    "medieval-town-guard.glb": 1.83,
    "old-wizard-with-staff.glb": 1.80,
}

# Models with wide gowns, staves, or merchant packs get gentler arm swing amplitude so hands never clip clothing
GENTLE_ARM_MODELS = {
    "fantasy-queen-character.glb",
    "king-in-royal-robes.glb",
    "old-wizard-with-staff.glb",
    "medieval-merchant-character.glb",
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
    arm_end_x = min(max(width_x * 0.40, 0.34), 0.52)

    def add_bone(name, head, tail, parent=None):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.roll = 0.0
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
    mesh = mesh_obj.data
    arm_data = arm_obj.data
    bones_info = []
    for b in arm_data.bones:
        bones_info.append((b.name, b.head_local, b.tail_local))
        if b.name not in mesh_obj.vertex_groups:
            mesh_obj.vertex_groups.new(name=b.name)

    vgroups = {vg.name: vg for vg in mesh_obj.vertex_groups}
    for v in mesh.vertices:
        if sum(g.weight for g in v.groups) > 0.01:
            continue
        co = v.co
        dists = []
        for bname, p0, p1 in bones_info:
            seg = p1 - p0
            l2 = seg.length_squared
            if l2 < 1e-6:
                d = (co - p0).length
            else:
                t = max(0.0, min(1.0, (co - p0).dot(seg) / l2))
                d = (co - (p0 + seg * t)).length
            dists.append((d, bname))
        dists.sort(key=lambda x: x[0])
        d0, b0 = dists[0]
        d1, b1 = dists[1]
        w0 = 1.0 / (d0 + 0.05)
        w1 = 1.0 / (d1 + 0.05)
        s = w0 + w1
        vgroups[b0].add([v.index], w0 / s, "REPLACE")
        vgroups[b1].add([v.index], w1 / s, "REPLACE")


def world_euler_to_bone_quat(pose_bone, pitch_deg, roll_deg, yaw_deg):
    """
    Convert intuitive world-space sagittal/coronal/axial rotations (degrees):
      pitch_deg > 0 : swing limb/torso FORWARD (toward -Y in Blender, +Z in Godot)
      roll_deg  > 0 : tilt right
      yaw_deg   > 0 : turn left (around world +Z)
    into the bone's exact local quaternion so arms and legs NEVER twist awkwardly.
    """
    rest_rot = pose_bone.bone.matrix_local.to_3x3()
    inv_rot = rest_rot.inverted()

    # World axes in Blender: +X = character Left, -Y = character Forward, +Z = Up
    # Positive pitch around world +X swings a downward-hanging limb FORWARD (-Y)!
    # Wait: by right-hand rule around +X, (0, 0, -1) rotated +theta around +X -> (0, +sin, -cos) = backward!
    # So rotating -theta around +X swings a downward-hanging limb FORWARD (-Y)!
    q_pitch = Quaternion(Vector((1.0, 0.0, 0.0)), math.radians(-pitch_deg))
    q_roll = Quaternion(Vector((0.0, 1.0, 0.0)), math.radians(roll_deg))
    q_yaw = Quaternion(Vector((0.0, 0.0, 1.0)), math.radians(yaw_deg))
    q_world = (q_yaw @ q_roll @ q_pitch).normalized()

    # Similarity transform into bone-local space: R_local = R_rest^-1 * R_world * R_rest
    m_local = inv_rot @ q_world.to_matrix() @ rest_rot
    return m_local.to_quaternion().normalized()


def key_pose_world(arm_obj, frame, world_rot_map, loc_map=None, arm_drop_deg=34.0):
    pb = arm_obj.pose.bones
    # Base arm adduction lowers sculpted A-pose/T-pose arms naturally beside the torso
    # Around world +Y (-Y forward): +roll rotates +X (Left arm) DOWN toward -Z; -roll rotates -X (Right arm) DOWN toward -Z
    base_drop = {
        "UpperArm_L": (0.0, arm_drop_deg, 0.0),
        "UpperArm_R": (0.0, -arm_drop_deg, 0.0),
        "LowerArm_L": (8.0, 4.0, 0.0),
        "LowerArm_R": (8.0, -4.0, 0.0),
    }
    for b in pb:
        b.rotation_mode = "QUATERNION"
        pry = world_rot_map.get(b.name, (0.0, 0.0, 0.0))
        bd = base_drop.get(b.name, (0.0, 0.0, 0.0))
        b.rotation_quaternion = world_euler_to_bone_quat(b, pry[0] + bd[0], pry[1] + bd[1], pry[2] + bd[2])
        b.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        if loc_map and b.name in loc_map:
            b.location = Vector(loc_map[b.name])
            b.keyframe_insert(data_path="location", frame=frame)
        elif b.name == "Hips":
            b.location = Vector((0.0, 0.0, 0.0))
            b.keyframe_insert(data_path="location", frame=frame)


def build_npc_actions(arm_obj, gentle_arms=False):
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()

    # Opposite arm-to-leg swing amplitude (restrained for robes/staves, natural for villagers/guards)
    asw = 10.0 if gentle_arms else 16.0
    elb = 10.0 if gentle_arms else 16.0
    run_asw = 16.0 if gentle_arms else 26.0

    # Format: (pitch_forward_deg, roll_deg, yaw_deg)
    clip_specs = {
        "Idle": (48, [
            (1, {"Chest": (0, 0, 0), "Head": (0, 0, 0)}, None),
            (24, {"Chest": (-1.8, 0, 0), "Head": (1.2, 0, 3.5), "UpperArm_L": (1.5, 0, 0), "UpperArm_R": (1.5, 0, 0)}, {"Hips": (0, 0, 0.008)}),
            (48, {"Chest": (0, 0, 0), "Head": (0, 0, 0)}, None),
        ]),
        "Walking": (32, [
            # Frame 1: Left leg FORWARD (+18), Right leg BACK (-15); Right arm FORWARD (+asw), Left arm BACK (-asw*0.8)
            (1, {
                "Spine": (2.5, 0, 2.5), "Chest": (1.5, 0, 2.0),
                "UpperLeg_L": (18, 0, 0), "LowerLeg_L": (-6, 0, 0),
                "UpperLeg_R": (-15, 0, 0), "LowerLeg_R": (-12, 0, 0),
                "UpperArm_R": (asw, 0, 0), "LowerArm_R": (elb, 0, 0),
                "UpperArm_L": (-asw * 0.8, 0, 0), "LowerArm_L": (elb * 0.45, 0, 0),
            }, {"Hips": (0, 0, 0.008)}),
            # Frame 9: Passing stride
            (9, {
                "Spine": (2.5, 0, 0), "Chest": (1.5, 0, 0),
                "UpperLeg_L": (2, 0, 0), "LowerLeg_L": (-4, 0, 0),
                "UpperLeg_R": (4, 0, 0), "LowerLeg_R": (-20, 0, 0),
                "UpperArm_R": (2, 0, 0), "LowerArm_R": (elb * 0.7, 0, 0),
                "UpperArm_L": (2, 0, 0), "LowerArm_L": (elb * 0.7, 0, 0),
            }, {"Hips": (0, 0, 0.024)}),
            # Frame 17: Right leg FORWARD (+18), Left leg BACK (-15); Left arm FORWARD (+asw), Right arm BACK (-asw*0.8)
            (17, {
                "Spine": (2.5, 0, -2.5), "Chest": (1.5, 0, -2.0),
                "UpperLeg_L": (-15, 0, 0), "LowerLeg_L": (-12, 0, 0),
                "UpperLeg_R": (18, 0, 0), "LowerLeg_R": (-6, 0, 0),
                "UpperArm_L": (asw, 0, 0), "LowerArm_L": (elb, 0, 0),
                "UpperArm_R": (-asw * 0.8, 0, 0), "LowerArm_R": (elb * 0.45, 0, 0),
            }, {"Hips": (0, 0, 0.008)}),
            # Frame 25: Passing stride
            (25, {
                "Spine": (2.5, 0, 0), "Chest": (1.5, 0, 0),
                "UpperLeg_L": (4, 0, 0), "LowerLeg_L": (-20, 0, 0),
                "UpperLeg_R": (2, 0, 0), "LowerLeg_R": (-4, 0, 0),
                "UpperArm_L": (2, 0, 0), "LowerArm_L": (elb * 0.7, 0, 0),
                "UpperArm_R": (2, 0, 0), "LowerArm_R": (elb * 0.7, 0, 0),
            }, {"Hips": (0, 0, 0.024)}),
            (32, {
                "Spine": (2.5, 0, 2.5), "Chest": (1.5, 0, 2.0),
                "UpperLeg_L": (18, 0, 0), "LowerLeg_L": (-6, 0, 0),
                "UpperLeg_R": (-15, 0, 0), "LowerLeg_R": (-12, 0, 0),
                "UpperArm_R": (asw, 0, 0), "LowerArm_R": (elb, 0, 0),
                "UpperArm_L": (-asw * 0.8, 0, 0), "LowerArm_L": (elb * 0.45, 0, 0),
            }, {"Hips": (0, 0, 0.008)}),
        ]),
        "Running": (22, [
            (1, {
                "Spine": (7, 0, 4), "Chest": (4, 0, 3),
                "UpperLeg_L": (28, 0, 0), "LowerLeg_L": (-14, 0, 0),
                "UpperLeg_R": (-22, 0, 0), "LowerLeg_R": (-26, 0, 0),
                "UpperArm_R": (run_asw, 0, 0), "LowerArm_R": (32, 0, 0),
                "UpperArm_L": (-run_asw * 0.85, 0, 0), "LowerArm_L": (24, 0, 0),
            }, {"Hips": (0, 0, 0.018)}),
            (12, {
                "Spine": (7, 0, -4), "Chest": (4, 0, -3),
                "UpperLeg_L": (-22, 0, 0), "LowerLeg_L": (-26, 0, 0),
                "UpperLeg_R": (28, 0, 0), "LowerLeg_R": (-14, 0, 0),
                "UpperArm_L": (run_asw, 0, 0), "LowerArm_L": (32, 0, 0),
                "UpperArm_R": (-run_asw * 0.85, 0, 0), "LowerArm_R": (24, 0, 0),
            }, {"Hips": (0, 0, 0.018)}),
            (22, {
                "Spine": (7, 0, 4), "Chest": (4, 0, 3),
                "UpperLeg_L": (28, 0, 0), "LowerLeg_L": (-14, 0, 0),
                "UpperLeg_R": (-22, 0, 0), "LowerLeg_R": (-26, 0, 0),
                "UpperArm_R": (run_asw, 0, 0), "LowerArm_R": (32, 0, 0),
                "UpperArm_L": (-run_asw * 0.85, 0, 0), "LowerArm_L": (24, 0, 0),
            }, {"Hips": (0, 0, 0.018)}),
        ]),
        "Talking": (40, [
            (1, {"Chest": (1, 0, 0), "Head": (1, 0, -4), "UpperArm_R": (12, 0, 0), "LowerArm_R": (20, 0, 0), "UpperArm_L": (6, 0, 0)}, None),
            (14, {"Chest": (3, 0, 3), "Head": (-2, 2, 5), "UpperArm_R": (20, 0, 0), "LowerArm_R": (28, 0, 0), "UpperArm_L": (14, 0, 0), "LowerArm_L": (16, 0, 0)}, None),
            (28, {"Chest": (1, 0, -3), "Head": (3, -2, -5), "UpperArm_R": (10, 0, 0), "LowerArm_R": (16, 0, 0), "UpperArm_L": (18, 0, 0), "LowerArm_L": (24, 0, 0)}, None),
            (40, {"Chest": (1, 0, 0), "Head": (1, 0, -4), "UpperArm_R": (12, 0, 0), "LowerArm_R": (20, 0, 0), "UpperArm_L": (6, 0, 0)}, None),
        ]),
        "Greeting": (36, [
            (1, {}, None),
            (14, {"Spine": (6, 0, 0), "Chest": (6, 0, 0), "Head": (5, 0, 0), "UpperArm_R": (18, 0, 0), "LowerArm_R": (22, 0, 0)}, None),
            (26, {"Spine": (3, 0, 0), "Chest": (3, 0, 0), "Head": (-2, 0, 0), "UpperArm_R": (10, 0, 0)}, None),
            (36, {}, None),
        ]),
        "Waving": (36, [
            (1, {"UpperArm_R": (8, 0, 0), "LowerArm_R": (12, 0, 0)}, None),
            (10, {"Chest": (0, 0, -3), "Head": (-2, 0, -4), "UpperArm_R": (28, -14, 0), "LowerArm_R": (36, -8, 0)}, None),
            (18, {"Chest": (0, 0, -2), "Head": (-2, 0, -4), "UpperArm_R": (28, -14, 0), "LowerArm_R": (36, 10, 0)}, None),
            (26, {"Chest": (0, 0, -3), "Head": (-2, 0, -4), "UpperArm_R": (28, -14, 0), "LowerArm_R": (36, -8, 0)}, None),
            (36, {"UpperArm_R": (8, 0, 0), "LowerArm_R": (12, 0, 0)}, None),
        ]),
        "Pointing": (36, [
            (1, {}, None),
            (12, {"Chest": (2, 0, -5), "Head": (0, 0, -6), "UpperArm_R": (42, 0, 0), "LowerArm_R": (8, 0, 0)}, None),
            (26, {"Chest": (2, 0, -5), "Head": (0, 0, -6), "UpperArm_R": (42, 0, 0), "LowerArm_R": (8, 0, 0)}, None),
            (36, {}, None),
        ]),
        "Sitting": (40, [
            (1, {"Spine": (4, 0, 0), "UpperLeg_L": (40, 0, 0), "LowerLeg_L": (-42, 0, 0), "UpperLeg_R": (40, 0, 0), "LowerLeg_R": (-42, 0, 0), "UpperArm_L": (10, 0, 0), "UpperArm_R": (10, 0, 0)}, {"Hips": (0, 0, -0.22)}),
            (20, {"Spine": (5, 0, 0), "Head": (-2, 0, 4), "UpperLeg_L": (40, 0, 0), "LowerLeg_L": (-42, 0, 0), "UpperLeg_R": (40, 0, 0), "LowerLeg_R": (-42, 0, 0), "UpperArm_L": (12, 0, 0), "UpperArm_R": (12, 0, 0)}, {"Hips": (0, 0, -0.22)}),
            (40, {"Spine": (4, 0, 0), "UpperLeg_L": (40, 0, 0), "LowerLeg_L": (-42, 0, 0), "UpperLeg_R": (40, 0, 0), "LowerLeg_R": (-42, 0, 0), "UpperArm_L": (10, 0, 0), "UpperArm_R": (10, 0, 0)}, {"Hips": (0, 0, -0.22)}),
        ]),
        "Standing": (24, [
            (1, {"Spine": (5, 0, 0), "UpperLeg_L": (22, 0, 0), "LowerLeg_L": (-22, 0, 0), "UpperLeg_R": (22, 0, 0), "LowerLeg_R": (-22, 0, 0)}, {"Hips": (0, 0, -0.12)}),
            (14, {"Spine": (2, 0, 0)}, {"Hips": (0, 0, -0.02)}),
            (24, {}, None),
        ]),
        "Working": (32, [
            (1, {"Spine": (6, 0, 0), "Chest": (4, 0, -3), "UpperArm_R": (24, 0, 0), "LowerArm_R": (22, 0, 0), "UpperArm_L": (14, 0, 0), "LowerArm_L": (18, 0, 0)}, {"Hips": (0, 0, -0.015)}),
            (16, {"Spine": (10, 0, 0), "Chest": (8, 0, 3), "UpperArm_R": (12, 0, 0), "LowerArm_R": (10, 0, 0), "UpperArm_L": (20, 0, 0), "LowerArm_L": (22, 0, 0)}, {"Hips": (0, 0, -0.035)}),
            (32, {"Spine": (6, 0, 0), "Chest": (4, 0, -3), "UpperArm_R": (24, 0, 0), "LowerArm_R": (22, 0, 0), "UpperArm_L": (14, 0, 0), "LowerArm_L": (18, 0, 0)}, {"Hips": (0, 0, -0.015)}),
        ]),
        "Interacting": (32, [
            (1, {}, None),
            (12, {"Spine": (5, 0, 0), "Chest": (4, 0, 0), "UpperArm_R": (24, 0, 0), "LowerArm_R": (18, 0, 0), "UpperArm_L": (18, 0, 0), "LowerArm_L": (14, 0, 0)}, None),
            (22, {"Spine": (5, 0, 0), "Chest": (4, 0, 0), "UpperArm_R": (20, 0, 0), "LowerArm_R": (22, 0, 0), "UpperArm_L": (16, 0, 0), "LowerArm_L": (18, 0, 0)}, None),
            (32, {}, None),
        ]),
    }

    drop_deg = 22.0 if gentle_arms else 34.0
    for clip_name, (end_frame, keyframes) in clip_specs.items():
        act = bpy.data.actions.new(name=clip_name)
        arm_obj.animation_data.action = act
        bpy.context.scene.frame_start = 1
        bpy.context.scene.frame_end = end_frame
        for frame, rot_map, loc_map in keyframes:
            key_pose_world(arm_obj, frame, rot_map, loc_map, drop_deg)
        track = arm_obj.animation_data.nla_tracks.new()
        track.name = clip_name
        strip = track.strips.new(clip_name, 1, act)
        strip.action_frame_start = 1
        strip.action_frame_end = end_frame

    arm_obj.animation_data.action = None


def reanimate_glb(filename):
    clear_scene()
    path = os.path.join(RIGGED_DIR, filename)
    if not os.path.exists(path):
        print(f"MISSING: {path}")
        return

    bpy.ops.import_scene.gltf(filepath=path)
    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not mesh_objs:
        print(f"NO MESH: {filename}")
        return

    mesh_obj = mesh_objs[0]
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    for mod in list(mesh_obj.modifiers):
        mesh_obj.modifiers.remove(mod)
    mesh_obj.vertex_groups.clear()

    # Remove old armature & actions cleanly
    for o in list(bpy.context.scene.objects):
        if o != mesh_obj:
            bpy.data.objects.remove(o, do_unlink=True)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act, do_unlink=True)

    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    min_v, max_v = get_mesh_bounds([mesh_obj])
    height = max_v.z - min_v.z
    width_x = max_v.x - min_v.x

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

    build_npc_actions(arm_obj, gentle_arms=(filename in GENTLE_ARM_MODELS))

    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_yup=True,
    )
    print(f"REANIMATED: {filename:34s} | bones={len(arm_obj.data.bones)} | anims={len(bpy.data.actions)} | gentle={filename in GENTLE_ARM_MODELS}")


for fname in sorted(TARGET_HEIGHTS.keys()):
    reanimate_glb(fname)
print("NPC_WALK_FIX_COMPLETE")
