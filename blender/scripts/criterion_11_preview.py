"""ELYNDRA Blender Criterion 11 - PNG Preview Render

Renders a preview PNG using CYCLES engine of the stone marker asset.
This verifies Criterion 11: Blender preview render exists and is non-empty.
"""

import bpy
import os

# ── Configuration ──────────────────────────────────────────────────────
BLENDER_DIR = "/Users/emerson/development/ELYNDRA/blender"
RENDERS_DIR = "/Users/emerson/development/ELYNDRA/blender/renders"
EXPORTS_DIR = "/Users/emerson/development/ELYNDRA/exports"
ASSET_NAME = "stone_marker_ancient_01"

# Ensure output directory exists
os.makedirs(RENDERS_DIR, exist_ok=True)

# ── Clean Scene ────────────────────────────────────────────────────────
bpy.ops.object.select_all(action='DESELECT')
for obj in bpy.data.objects:
    if obj.type in ('MESH', 'EMPTY', 'CAMERA', 'LIGHT'):
        obj.select_set(True)
if bpy.context.selected_objects:
    bpy.ops.object.delete()

bpy.context.scene.unit_settings.system = 'METRIC'
bpy.context.scene.unit_settings.scale_length = 1.0

# ── Enable CYCLES Engine ──────────────────────────────────────────────
if bpy.context.scene.render.engine != 'CYCLES':
    bpy.context.scene.render.engine = 'CYCLES'
    print(f"Render engine set to: {bpy.context.scene.render.engine}")

# ── Import the Stone Marker GLB ───────────────────────────────────────
glb_path = os.path.join(EXPORTS_DIR, f"{ASSET_NAME}.glb")
print(f"Importing GLB: {glb_path}")

# Import GLB (no export_format arg needed for import)
bpy.ops.import_scene.gltf(filepath=glb_path)
imported_objects = bpy.context.selected_objects
print(f"Imported {len(imported_objects)} objects from GLB")

# ── Set Up Camera ─────────────────────────────────────────────────────
bpy.ops.object.camera_add(location=(0, 1.5, 4))
camera = bpy.context.active_object
camera.name = "Preview_Camera"
camera.data.lens = 35  # realistic lens length
bpy.context.scene.camera = camera

# Point camera to look at the origin (where the stone marker is)
camera.rotation_euler = (1.108, 0, 0)  # angle to look at center

# ── Set Up Light ──────────────────────────────────────────────────────
# Add Sun light as primary illumination
bpy.ops.object.light_add(type='SUN', location=(5, 5, 10))
sun = bpy.context.active_object
sun.data.energy = 5.0
sun.data.color = (1.0, 0.95, 0.85)

# Add Fill light
bpy.ops.object.light_add(type='AREA', location=(-5, -5, 5))
area_light = bpy.context.active_object
area_light.data.energy = 2.0
area_light.data.color = (0.8, 0.9, 1.0)

# ── Set Render Settings ───────────────────────────────────────────────
scene = bpy.context.scene
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.resolution_percentage = 100

# ── Render 1 Frame ────────────────────────────────────────────────────
render_path = os.path.join(RENDERS_DIR, "stone_marker_preview.png")
scene.render.filepath = render_path

print(f"Rendering to: {render_path}")
bpy.ops.render.render(write_still=True)

# ── Verify PNG Output ─────────────────────────────────────────────────
if os.path.exists(render_path):
    file_size = os.path.getsize(render_path)
    print(f"✓ PNG preview rendered: {render_path}")
    print(f"  File size: {file_size} bytes")
    if file_size > 0:
        print("✓ PNG is non-empty: PASS (Criterion 11 verified)")
    else:
        print("✗ PNG is EMPTY: FAIL (Criterion 11)")
else:
    print("✗ PNG not found: FAIL (Criterion 11)")

# ── Summary ───────────────────────────────────────────────────────────
print("\n" + "=" * 50)
print("Criterion 11: Blender PNG Preview Render")
print("=" * 50)
print(f"Asset: {ASSET_NAME}.glb")
print(f"Render: {render_path}")
print(f"Status: {'PASS ✅' if os.path.exists(render_path) and os.path.getsize(render_path) > 0 else 'FAIL ❌'}")
print("=" * 50)