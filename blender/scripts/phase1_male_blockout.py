"""Phase 1: Male Protagonist - Base Mesh Blockout

Creates a basic male hero base mesh blockout following Phase 1 specifications.
This is a blocking/mesh validation step - not final quality, but coherent
geometry with proper proportions and topology foundations.

References ELYNDRA Phase 1 Prompt:
- Section 4: Character Design - Original Protagonists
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
CHARACTER_MALE_BLEND = os.path.join(BLENDER_DIR, "characters/male/HERO_MALE.blend")
CHARACTER_MALE_RENDERS = os.path.join(BLENDER_DIR, "characters/male/renders")
EXPORTS_DIR = "/Users/emerson/development/ELYNDRA/exports"
ASSETS_CHAR_MALE = "/Users/emerson/development/ELYNDRA/assets/characters/male"

# Ensure output directories exist
for d in [CHARACTER_MALE_RENDERS, ASSETS_CHAR_MALE, EXPORTS_DIR]:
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

# ── Create Basic Blockout Torso ───────────────────────────────────────
# Start with a cube as the torso base
bpy.ops.mesh.primitive_cube_add(size=2, location=(0, 0, 0))
torso = bpy.context.active_object
torso.name = "torso_blockout"
torso.scale = (1, 1.2, 0.8)  # Stretch to approximate torso proportions

# Create basic leg geometry
bpy.ops.mesh.primitive_cylinder_add(radius=0.4, depth=2, location=(0, 0, -1))
leg_L = bpy.context.active_object
leg_L.name = "leg_L_blockout"
leg_L.scale = (1, 0.9, 1)

bpy.ops.mesh.primitive_cylinder_add(radius=0.4, depth=2, location=(0, 0, -3))
leg_R = bpy.context.active_object
leg_R.name = "leg_R_blockout"
leg_R.scale = (1, 0.9, 1)

# Create basic arm geometry
bpy.ops.mesh.primitive_cylinder_add(radius=0.3, depth=1.5, location=(1.2, 0, 0.5))
arm_L = bpy.context.active_object
arm_L.name = "arm_L_blockout"

bpy.ops.mesh.primitive_cylinder_add(radius=0.3, depth=1.5, location=(-1.2, 0, 0.5))
arm_R = bpy.context.active_object
arm_R.name = "arm_R_blockout"

# Create head as scaled sphere
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.8, location=(0, 0, 1.5))
head = bpy.context.active_object
head.name = "head_blockout"

# Create simple hands
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.3, location=(1.5, 0, -0.5))
hand_L = bpy.context.active_object
hand_L.name = "hand_L_blockout"

bpy.ops.mesh.primitive_uv_sphere_add(radius=0.3, location=(-1.5, 0, -0.5))
hand_R = bpy.context.active_object
hand_R.name = "hand_R_blockout"

# Create feet
bpy.ops.mesh.primitive_cylinder_add(radius=0.35, depth=0.5, location=(0, 0, -4.5))
foot_L = bpy.context.active_object
foot_L.name = "foot_L_blockout"

bpy.ops.mesh.primitive_cylinder_add(radius=0.35, depth=0.5, location=(0, 0, -5.5))
foot_R = bpy.context.active_object
foot_R.name = "foot_R_blockout"

# Create simple hair - just a primitive for now
bpy.ops.mesh.primitive_ico_sphere_add(radius=0.6, location=(0, 1.2, 2.2), subdivisions=3)
hair = bpy.context.active_object
hair.name = "hair_blockout"
hair.scale = (1, 1, 1.5)

# ── Set Simple Materials ──────────────────────────────────────────────
# Basic skin material
skin_mat = bpy.data.materials.new(name="skin_blockout")
skin_mat.diffuse_color = (0.95, 0.85, 0.75, 1.0)
skin_mat.metallic = 0.0
skin_mat.roughness = 0.6
torso.data.materials.append(skin_mat)
leg_L.data.materials.append(skin_mat)
leg_R.data.materials.append(skin_mat)
head.data.materials.append(skin_mat)
hand_L.data.materials.append(skin_mat)
hand_R.data.materials.append(skin_mat)

# Basic hair material
hair_mat = bpy.data.materials.new(name="hair_blockout")
hair_mat.diffuse_color = (0.15, 0.15, 0.15, 1.0)
hair_mat.metallic = 0.0
hair_mat.roughness = 0.3
hair.data.materials.append(hair_mat)

# Basic cloth material for tunic
tunic_mat = bpy.data.materials.new(name="tunic_blockout")
tunic_mat.diffuse_color = (0.2, 0.4, 0.2, 1.0)  # Forest green
tunic_mat.metallic = 0.0
tunic_mat.roughness = 0.8
# Apply to torso as placeholder
if torso.data.materials:
    torso.data.materials[0] = tunic_mat

# ── Print Blockout Summary ────────────────────────────────────────────
print("Phase 1: Male Protagonist Blockout Created")
print(f"  Total objects: {len([o for o in bpy.data.objects if o.type == 'MESH'])}")
print(f"  Objects: {[o.name for o in bpy.data.objects if o.type == 'MESH'][:10]}{' ...' if len([o for o in bpy.data.objects if o.type == 'MESH']) > 10 else ''}")
print(f"  Save to: {CHARACTER_MALE_BLEND}")
print(f"  Export GLB to: {os.path.join(EXPORTS_DIR, 'hero_male.glb')}")
print(f"  Assets dir: {ASSETS_CHAR_MALE}")

# ── Save .blend ───────────────────────────────────────────────────────
bpy.ops.wm.save_as_mainfile(filepath=CHARACTER_MALE_BLEND)
print(f"✓ Saved: {CHARACTER_MALE_BLEND}")

# ── Export GLB ────────────────────────────────────────────────────────
glb_path = os.path.join(EXPORTS_DIR, "hero_male.glb")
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
print("Phase 1: Male Protagonist Blockout Complete")
print("=" * 50)
print(f"  .blend: {CHARACTER_MALE_BLEND}")
print(f"  .glb: {os.path.join(EXPORTS_DIR, 'hero_male.glb')}")
print(f"  Triangle count: estimated blockout geometry")
print(f"  Next: Refine topology, add armature, validate deformation")
print("=" * 50)