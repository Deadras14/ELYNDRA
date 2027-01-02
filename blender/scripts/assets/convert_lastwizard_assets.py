import bpy
import os
import glob
from mathutils import Vector

STAGING = "/tmp/elyndra_extract_lw"
PROJECT = "/Users/emerson/development/ELYNDRA"
OUT_INTERIORS = os.path.join(PROJECT, "assets/environment/interiors")
OUT_PROPS = os.path.join(PROJECT, "assets/props")
OUT_KNIGHTS = os.path.join(PROJECT, "assets/characters/knights")
OUT_VFX = os.path.join(PROJECT, "assets/vfx/castle_fire")

for d in (OUT_INTERIORS, OUT_PROPS, OUT_KNIGHTS, OUT_VFX):
    os.makedirs(d, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_img_resized(path, colorspace="sRGB", max_sz=1024):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    if img.size[0] > max_sz or img.size[1] > max_sz:
        w, h = img.size[0], img.size[1]
        s = max_sz / float(max(w, h))
        img.scale(max(64, int(round(w * s))), max(64, int(round(h * s))))
    img.pack()
    return img


def bind_pbr_from_folder(obj, tex_dir):
    if not os.path.isdir(tex_dir):
        return
    pngs = sorted(glob.glob(os.path.join(tex_dir, "*.png")))
    if not pngs:
        return
    # Group textures by prefix before _BC/_N/_R/_M/_OP/_E
    groups = {}
    for p in pngs:
        bn = os.path.splitext(os.path.basename(p))[0]
        for suf in ("_BC", "_N", "_R", "_M", "_OP", "_E"):
            if bn.endswith(suf):
                pref = bn[:-len(suf)]
                groups.setdefault(pref, {})[suf] = p
                break

    if not groups:
        return

    # Match each material slot on obj to best texture group (or first group if single)
    group_keys = sorted(groups.keys())
    if len(obj.data.materials) == 0:
        mat = bpy.data.materials.new(name=obj.name + "_Mat")
        obj.data.materials.append(mat)

    for idx, mat in enumerate(obj.data.materials):
        if mat is None:
            mat = bpy.data.materials.new(name=f"{obj.name}_Mat_{idx}")
            obj.data.materials[idx] = mat
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        # Pick matching texture group by material name substring, fallback to index/0
        mlow = mat.name.lower()
        chosen_key = group_keys[min(idx, len(group_keys) - 1)]
        for gk in group_keys:
            parts = [w for w in gk.lower().replace("t_", "").split("_") if len(w) > 2]
            if any(w in mlow for w in parts):
                chosen_key = gk
                break
        g = groups[chosen_key]

        if "_BC" in g:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_img_resized(g["_BC"], "sRGB", 1024)
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if "_M" in g:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_img_resized(g["_M"], "Non-Color", 1024)
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Metallic"])
        if "_R" in g:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_img_resized(g["_R"], "Non-Color", 1024)
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])
        if "_N" in g:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_img_resized(g["_N"], "Non-Color", 1024)
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(tex.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
        if "_E" in g:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_img_resized(g["_E"], "sRGB", 1024)
            if "Emission Color" in bsdf.inputs:
                nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = 1.6
        if "_OP" in g:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_img_resized(g["_OP"], "Non-Color", 1024)
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Alpha"])


def convert_static_fbx(fbx_path, out_dir):
    clear_scene()
    bpy.ops.import_scene.fbx(filepath=fbx_path)
    tex_dir = os.path.join(os.path.dirname(fbx_path), "Textures")
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for m in meshes:
        bind_pbr_from_folder(m, tex_dir)
    out_name = os.path.splitext(os.path.basename(fbx_path))[0] + ".glb"
    out_path = os.path.join(out_dir, out_name)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_yup=True,
    )
    print(f"CONVERTED: {out_name:40s} | meshes={len(meshes)} | {os.path.getsize(out_path)/(1024*1024):.2f}MB")


def convert_knight():
    clear_scene()
    kdir = os.path.join(STAGING, "Characters/Knight")
    sk_path = os.path.join(kdir, "SK_Knight.fbx")
    tex_dir = os.path.join(kdir, "Textures")
    bpy.ops.import_scene.fbx(filepath=sk_path, automatic_bone_orientation=False)

    arm = next((o for o in bpy.context.scene.objects if o.type == "ARMATURE"), None)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if arm is None:
        print("ERROR: SK_Knight has no armature!")
        return

    for m in meshes:
        bind_pbr_from_folder(m, tex_dir)

    # Clear any default action on arm
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = None

    # Import all 4 Knight animation FBXs and verify skeleton compatibility
    anim_files = [
        ("Idle", "A_Knight_Idle.fbx"),
        ("Walking", "A_Knight_Walk.fbx"),
        ("Attack", "A_Knight_Attack.fbx"),
        ("Death", "A_Knight_Death.fbx"),
    ]
    base_bones = set(b.name for b in arm.data.bones)
    for clip_name, fname in anim_files:
        fpath = os.path.join(kdir, fname)
        if not os.path.exists(fpath):
            continue
        before_objs = set(bpy.context.scene.objects)
        before_acts = set(bpy.data.actions)
        bpy.ops.import_scene.fbx(filepath=fpath, automatic_bone_orientation=False)
        new_objs = [o for o in bpy.context.scene.objects if o not in before_objs]
        new_acts = [a for a in bpy.data.actions if a not in before_acts]
        new_arm = next((o for o in new_objs if o.type == "ARMATURE"), None)
        if new_arm is not None:
            anim_bones = set(b.name for b in new_arm.data.bones)
            overlap = len(base_bones.intersection(anim_bones))
            print(f"  Knight anim {clip_name:8s}: bones={len(anim_bones)} overlap_with_SK={overlap}/{len(base_bones)}")
        if new_acts:
            act = new_acts[0]
            act.name = clip_name
            tr = arm.animation_data.nla_tracks.new()
            tr.name = clip_name
            f_start, f_end = act.frame_range
            strip = tr.strips.new(clip_name, int(f_start), act)
            strip.action_frame_start = f_start
            strip.action_frame_end = f_end
        for o in new_objs:
            bpy.data.objects.remove(o, do_unlink=True)

    out_path = os.path.join(OUT_KNIGHTS, "SK_Knight_Animated.glb")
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
    print(f"CONVERTED KNIGHT: SK_Knight_Animated.glb | bones={len(arm.data.bones)} | nla={len(arm.animation_data.nla_tracks)} | {os.path.getsize(out_path)/(1024*1024):.2f}MB")


# 1. Convert Knight + 4 animations
convert_knight()

# 2. Convert Modular Interior pieces
for fbx in sorted(glob.glob(os.path.join(STAGING, "ModularInterior", "**", "*.fbx"), recursive=True)):
    convert_static_fbx(fbx, OUT_INTERIORS)

# 3. Convert Props
for fbx in sorted(glob.glob(os.path.join(STAGING, "Props", "**", "*.fbx"), recursive=True)):
    convert_static_fbx(fbx, OUT_PROPS)

# 4. Convert CandleFlame VFX mesh
for fbx in sorted(glob.glob(os.path.join(STAGING, "VFX", "**", "*.fbx"), recursive=True)):
    convert_static_fbx(fbx, OUT_VFX)

print("LASTWIZARD_CONVERSION_COMPLETE")
