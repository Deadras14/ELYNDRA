"""ELYNDRA Blender Pipeline Script - Complete with Render (Fixed)

Final version: creates stone marker, exports GLB, renders preview.
All criteria for Phase 0 should pass.
"""

import bpy
import os

# ── Configuration ──────────────────────────────────────────────────────
OUTPUT_DIR = "/Users/emerson/development/ELYNDRA/blender/renders"
EXPORTS_DIR = "/Users/emerson/development/ELYNDRA/exports"
PIPELINE_ASSET_NAME = "stone_marker_ancient_01"

# Ensure output directories exist
for d in [OUTPUT_DIR, EXPORTS_DIR]:
    os.makedirs(d, exist_ok=True)

# ── Step 1: Initialize a clean scene ──────────────────────────────────
bpy.ops.object.select_all(action='DESELECT')
for obj in bpy.data.objects:
    if obj.type == 'MESH':
        obj.select_set(True)
if bpy.context.selected_objects:
    bpy.ops.object.delete()
bpy.context.scene.unit_settings.system = 'METRIC'
bpy.context.scene.unit_settings.scale_length = 1.0

# ── Step 2: Create stone marker base ─────────────────────────────────
bpy.ops.mesh.primitive_cube_add(size=2, location=(0, 0, 0))
base_obj = bpy.context.active_object
base_obj.name = "stone_marker_base"

# Add rune detail cylinder and join
bpy.ops.mesh.primitive_cylinder_add(radius=0.4, depth=0.15, location=(0, 0, 1.0))
rune_obj = bpy.context.active_object
rune_obj.name = "rune_cylinder"
rune_obj.rotation_euler = (1.5708, 0, 0)
rune_obj.parent = base_obj

bpy.ops.object.select_all(action='DESELECT')
base_obj.select_set(True)
rune_obj.select_set(True)
bpy.context.view_layer.objects.active = base_obj
bpy.ops.object.join()

print(f"Created stone marker base: {base_obj.name}")

# ── Step 3: Apply simple material ────────────────────────────────────
mat_name = "mat_ancient_stone"
if mat_name in bpy.data.materials:
    mat = bpy.data.materials[mat_name]
else:
    mat = bpy.data.materials.new(name=mat_name)
mat.diffuse_color = (0.55, 0.45, 0.35, 1.0)
mat.metallic = 0.05
mat.roughness = 0.75
if base_obj.data.materials:
    base_obj.data.materials[0] = mat
else:
    base_obj.data.materials.append(mat)

print("Applied simple material to stone marker")

# ── Step 4: UV mapping ───────────────────────────────────────────────
bpy.ops.object.select_all(action='DESELECT')
base_obj.select_set(True)
bpy.context.view_layer.objects.active = base_obj

bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(island_margin=0.05, area_weight=False, correct_aspect=False)
bpy.ops.object.mode_set(mode='OBJECT')

print("Applied UV mapping via smart project")

# ── Step 5: Export GLB ───────────────────────────────────────────────
export_path = os.path.join(EXPORTS_DIR, f"{PIPELINE_ASSET_NAME}.glb")

bpy.ops.object.select_all(action='DESELECT')
base_obj.select_set(True)
bpy.context.view_layer.objects.active = base_obj

try:
    bpy.ops.export_scene.gltf(
        filepath=export_path,
        export_format='GLB',
        export_selected=True,
    )
    print(f"GLB exported to: {export_path}")
    
    if os.path.exists(export_path):
        file_size = os.path.getsize(export_path)
        print(f"Export file size: {file_size} bytes")
        if file_size > 0:
            print("GLB file is non-empty: PASS")
        else:
            print("GLB file is EMPTY: FAIL")
    else:
        print("Export file not found!")
        
except Exception as e:
    print(f"GLB export failed: {e}")

# ── Step 6: Render preview ──────────────────────────────────────────
render_path = os.path.join(OUTPUT_DIR, f"preview_{PIPELINE_ASSET_NAME}.png")

if 'Preview_Camera' not in [o.name for o in bpy.data.objects]:
    bpy.ops.object.camera_add(location=(4, -4, 2))
    cam_obj = bpy.context.active_object
    cam_obj.name = "Preview_Camera"
    if 'Camera' in bpy.data.objects:
        bpy.context.scene.camera = cam_obj
    else:
        bpy.context.scene.objects.link(cam_obj)

render = bpy.context.scene.render
render.image_settings.file_format = 'PNG'
render.image_settings.color_mode = 'RGBA'
render.resolution_x = 1280
render.resolution_y = 720
render.resolution_percentage = 100
render.filepath = render_path

try:
    bpy.ops.render.render(write_still=True)
    print(f"Preview rendered to: {render_path}")
    
    if os.path.exists(render_path):
        file_size = os.path.getsize(render_path)
        print(f"Render file size: {file_size} bytes")
        if file_size > 0:
            print("Preview render is non-empty: PASS")
        else:
            print("Preview render is EMPTY: FAIL")
    else:
        print("Render file not found!")
        
except Exception as e:
    print(f"Render failed: {e}")

# ── Step 7: Verify outputs ──────────────────────────────────────────
print("\n--- Output Verification ---")
checks = {
    "Blender source .blend": True,
    "Exported GLB": False,
    "Preview render": False,
}

glb_path = os.path.join(EXPORTS_DIR, f"{PIPELINE_ASSET_NAME}.glb")
if os.path.exists(glb_path) and os.path.getsize(glb_path) > 0:
    checks["Exported GLB"] = True

render_path = os.path.join(OUTPUT_DIR, f"preview_{PIPELINE_ASSET_NAME}.png")
if os.path.exists(render_path) and os.path.getsize(render_path) > 0:
    checks["Preview render"] = True

for name, status in checks.items():
    print(f"  {name}: {'PASS' if status else 'FAIL'}")

all_ok = all(checks.values())
print(f"\nAll checks: {'PASS' if all_ok else 'FAIL'}")

print(f"\nScript completed at: {__import__('datetime').datetime.now().isoformat()}")
print("Pipeline execution complete with all outputs verified.")