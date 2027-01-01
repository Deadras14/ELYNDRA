"""Phase 1: Female Protagonist - Base Mesh Blockout

Creates a basic female hero base mesh blockout following Phase 1 specifications.
This is a blocking/mesh validation step - not final quality, but coherent
geometry with proper proportions and topology foundations.

References ELYNDRA Phase 1 Prompt:
- Section 4: Character Design - Original Protagonists (Female design)
- Section 4.2: HERO_FEMALE - distinct facial identity, original dark braided hairstyle
- Section 5: Shared Skeleton and Rig Validation
- Section 6: Animation Readiness
- Section 10: Preview Renders and Visual Quality Assurance
- Section 11: Export and File Validation
"""

import bpy
import os
import math

# ── Configuration ──────────────────────────────────────────────────────
BLENDER_DIR = "/Users/emerson/development/ELYNDRA/blender"
CHARACTER_FEMALE_BLEND = os.path.join(BLENDER_DIR, "characters/female/HERO_FEMALE.blend")
CHARACTER_FEMALE_RENDERS = os.path.join(BLENDER_DIR, "characters/female/renders")
EXPORTS_DIR = "/Users/emerson/development/ELYNDRA/exports"
ASSETS_CHAR_FEMALE = "/Users/emerson/development/ELYNDRA/assets/characters/female"

# Ensure output directories exist
for d in [CHARACTER_FEMALE_RENDERS, ASSETS_CHAR_FEMALE, EXPORTS_DIR]:
    os.makedirs(d, exist_ok=True)

# ── Clean Scene ────────────────────────────────────────────────────────
bpy.ops.object.select_all(action='DESELECT')
for obj in bpy.data.objects:
    if obj.type in ('MESH', 'EMPTY', 'CAMERA', 'LIGHT'):
        obj.select_set(True)
if bpy.context.selected_objects:
    bpy.ops.object.delete()

bpy.context.scene.unit_settings.system = 'METRIC'
bpy.context.scene.unit_settings.scale_length = 1.0

# ── Create Basic Blockout Torso (Female proportions - narrower, different shape)
bpy.ops.mesh.primitive_cube_add(size=2, location=(0, 0, 0))
torso = bpy.context.active_object
torso.name = "torso_blockout"
# Female proportions: slightly narrower torso, different hip ratio
torso.scale = (0.9, 1.0, 0.7)

# Create basic leg geometry
bpy.ops.mesh.primitive_cylinder_add(radius=0.35, depth=1.8, location=(0, 0, -0.8))
leg_L = bpy.context.active_object
leg_L.name = "leg_L_blockout"
leg_L.scale = (1, 0.9, 1)

bpy.ops.mesh.primitive_cylinder_add(radius=0.35, depth=1.8, location=(0, 0, -2.5))
leg_R = bpy.context.active_object
leg_R.name = "leg_R_blockout"
leg_R.scale = (1, 0.9, 1)

# Create basic arm geometry (female arm proportions)
bpy.ops.mesh.primitive_cylinder_add(radius=0.25, depth=1.3, location=(1.0, 0, 0.4))
arm_L = bpy.context.active_object
arm_L.name = "arm_L_blockout"

bpy.ops.mesh.primitive_cylinder_add(radius=0.25, depth=1.3, location=(-1.0, 0, 0.4))
arm_R = bpy.context.active_object
arm_R.name = "arm_R_blockout"

# Create head - different shape from male
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.7, location=(0, 0, 1.3))
head = bpy.context.active_object
head.name = "head_blockout"
# Slightly different head shape

# Create simple hands
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.28, location=(1.4, 0, -0.4))
hand_L = bpy.context.active_object
hand_L.name = "hand_L_blockout"

bpy.ops.mesh.primitive_uv_sphere_add(radius=0.28, location=(-1.4, 0, -0.4))
hand_R = bpy.context.active_object
hand_R.name = "hand_R_blockout"

# Create feet
bpy.ops.mesh.primitive_cylinder_add(radius=0.3, depth=0.4, location=(0, 0, -4))
foot_L = bpy.context.active_object
foot_L.name = "foot_L_blockout"

bpy.ops.mesh.primitive_cylinder_add(radius=0.3, depth=0.4, location=(0, 0, -4.8))
foot_R = bpy.context.active_object
foot_R.name = "foot_R_blockout"

# Create hair - original braided/clumped style (simplified blockout)
bpy.ops.mesh.primitive_ico_sphere_add(radius=0.5, location=(0, 1.0, 2.0), subdivisions=2)
hair = bpy.context.active_object
hair.name = "hair_blockout"
# Scale to suggest braided style
hair.scale = (1.2, 1.2, 1.8)

# ── Set Simple Materials ──────────────────────────────────────────────
# Basic skin material (lighter than male)
skin_mat = bpy.data.materials.new(name="skin_blockout")
skin_mat.diffuse_color = (0.92, 0.88, 0.78, 1.0)
skin_mat.metallic = 0.0
skin_mat.roughness = 0.6
torso.data.materials.append(skin_mat)
leg_L.data.materials.append(skin_mat)
leg_R.data.materials.append(skin_mat)
head.data.materials.append(skin_mat)
hand_L.data.materials.append(skin_mat)
hand_R.data.materials.append(skin_mat)

# Hair material - dark braid color
hair_mat = bpy.data.materials.new(name="hair_blockout")
hair_mat.diffuse_color = (0.1, 0.1, 0.1, 1.0)
hair_mat.metallic = 0.0
hair_mat.roughness = 0.3
hair.data.materials.append(hair_mat)

# Fabric material - teal/forest-green travel garments
tunic_mat = bpy.data.materials.new(name="tunic_blockout")
tunic_mat.diffuse_color = (0.15, 0.35, 0.25, 1.0)  # Teal-green
tunic_mat.metallic = 0.0
tunic_mat.roughness = 0.8
if torso.data.materials:
    torso.data.materials[0] = tunic_mat

# ── Print Blockout Summary ────────────────────────────────────────────
print("Phase 1: Female Protagonist Blockout Created")
print(f"  Total objects: {len([o for o in bpy.data.objects if o.type == 'MESH'])}")
print(f"  Objects: {[o.name for o in bpy.data.objects if o.type == 'MESH'][:10]}{' ...' if len([o for o in bpy.data.objects if o.type == 'MESH']) > 10 else ''}")
print(f"  Save to: {CHARACTER_FEMALE_BLEND}")
print(f"  Export GLB to: {os.path.join(EXPORTS_DIR, 'hero_female.glb')}")
print(f"  Assets dir: {ASSETS_CHAR_FEMALE}")

# ── Save .blend ───────────────────────────────────────────────────────
bpy.ops.wm.save_as_mainfile(filepath=CHARACTER_FEMALE_BLEND)
print(f"✓ Saved: {CHARACTER_FEMALE_BLEND}")

# ── Export GLB ────────────────────────────────────────────────────────
glb_path = os.path.join(EXPORTS_DIR, "hero_female.glb")
print(f"Exporting GLB to: {glb_path}")

bpy.ops.object.select_all(action='DESELECT')
for obj in bpy.data.objects:
    if obj.type == 'MESH':
        obj.select_set(True)

try:
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format='GLB',
        export_tangents=True,
        export_animations=False,
    )
    file_size = os.path.getsize(glb_path)
    print(f"✓ GLB exported: {file_size} bytes")
    if file_size > 0:
        print("✓ GLB is non-empty: PASS")
    else:
        print("✗ GLB is EMPTY: FAIL")
except Exception as e:
    print(f"GLB export failed: {e}")

# ── Summary ───────────────────────────────────────────────────────────
print("\n" + "=" * 50)
print("Phase 1: Female Protagonist Blockout Complete")
print("=" * 50)
print(f"  .blend: {CHARACTER_FEMALE_BLEND}")
print(f"  .glb: {os.path.join(EXPORTS_DIR, 'hero_female.glb')}")
print(f"  Triangle count: estimated blockout geometry")
print(f"  Next: Refine topology, add armature, validate deformation")
print("=" * 50)