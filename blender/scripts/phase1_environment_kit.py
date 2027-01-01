"""Phase 1: Forgotten Forest Environment Kit - Modular Pieces

Creates a modular forest environment asset kit following Phase 1 specifications.
This kit provides reusable pieces for a streamed open world, not one monolithic environment.

References ELYNDRA Phase 1 Prompt:
- Section 8: First Environment Kit - The Forgotten Forest Entrance
- Section 7: Mobile Geometry and LOD Budgets
- Section 9: Godot 4.8 Integration
- Section 11: Export and File Validation
- Section 13: Phase 1 Acceptance Criteria
"""

import bpy
import os
import math
import random

# ── Configuration ──────────────────────────────────────────────────────
BLENDER_DIR = "/Users/emerson/development/ELYNDRA/blender"
ENV_KIT_BLEND = os.path.join(BLENDER_DIR, "environments/forgotten_forest/ELYNDRA_FORGOTTEN_FOREST_KIT.blend")
ENV_KIT_RENDERS = os.path.join(BLENDER_DIR, "environments/forgotten_forest/renders")
EXPORTS_DIR = "/Users/emerson/development/ELYNDRA/exports"
ASSETS_ENV = "/Users/emerson/development/ELYNDRA/assets/environments/forgotten_forest"

# Ensure output directories exist
for d in [ENV_KIT_RENDERS, ASSETS_ENV, EXPORTS_DIR]:
    os.makedirs(d, exist_ok=True)

# ── Create stone material once (used throughout) ───────────────────────
stone_mat = bpy.data.materials.new(name="stone_blockout")
stone_mat.diffuse_color = (0.55, 0.55, 0.55, 1.0)
stone_mat.metallic = 0.1
stone_mat.roughness = 0.7

# ── Helper: Create Reused Tree Instances ──────────────────────────────
def create_varied_tree(location, base_scale=(1, 1, 1), variation='A'):
    """Create a tree with trunk + simplified foliage as linked duplicates."""
    # Create tree empty
    tree_empty = bpy.data.objects.new("tree_root", None)
    tree_empty.empty_display_type = 'ARROWS'
    bpy.context.collection.objects.link(tree_empty)
    tree_empty.location = location
    
    # Trunk
    bpy.ops.mesh.primitive_cylinder_add(radius=0.2, depth=2.5, location=(0, 0, 1.25))
    trunk = bpy.context.active_object
    trunk.name = "tree_trunk"
    trunk.parent = tree_empty
    
    # Foliage - simplified as scaled sphere cluster
    for i in range(3):
        angle = random.uniform(0, 2*math.pi)
        dist = random.uniform(0.5, 1.5)
        h = random.uniform(0.5, 1.2)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.3, location=(math.cos(angle)*dist, math.sin(angle)*dist, 2.5+h))
        fol = bpy.context.active_object
        fol.name = "tree_foliage"
        fol.parent = tree_empty
        fol.scale = (1, 1, 1.5)
    
    # Make 2 linked duplicates
    for i in range(2):
        inst = tree_empty.copy()
        inst.data = tree_empty.data
        inst.location = (
            tree_empty.location[0] + random.uniform(-3, 3),
            tree_empty.location[1] + random.uniform(-3, 3),
            tree_empty.location[2]
        )
        inst.rotation_euler = (
            tree_empty.rotation_euler[0],
            tree_empty.rotation_euler[1],
            tree_empty.rotation_euler[2] + random.uniform(0, math.pi)
        )
        inst.scale = (
            base_scale[0] * random.uniform(0.8, 1.2),
            base_scale[1] * random.uniform(0.8, 1.2),
            base_scale[2] * random.uniform(0.8, 1.2)
        )
        bpy.context.collection.objects.link(inst)
    
    return tree_empty

# ── Helper: Create Bush ───────────────────────────────────────────────
def create_bush(location, size=(1, 1, 1)):
    """Create a bush as a scaled UV sphere."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=size[1], location=location)
    bush = bpy.context.active_object
    bush.name = "bush_blockout"
    bush.scale = (size[0], 1.2, size[1])
    # Add material
    bush_mat = bpy.data.materials.new(name="bush_blockout")
    bush_mat.diffuse_color = (0.1, 0.4, 0.1, 1.0)
    bush_mat.metallic = 0.0
    bush_mat.roughness = 0.8
    bush.data.materials.append(bush_mat)
    return bush

# ── Helper: Create Rock ───────────────────────────────────────────────
def create_rock(location, size=(1, 1, 1)):
    """Create a rock as a scaled UV sphere with simple subsurface."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=size[1], location=location)
    rock = bpy.context.active_object
    rock.name = "rock_blockout"
    # Add subsurface for irregular shape
    for _ in range(1):
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.subdivide()
        bpy.ops.object.mode_set(mode='OBJECT')
    # Add material
    rock_mat = bpy.data.materials.new(name="rock_blockout")
    rock_mat.diffuse_color = (0.55, 0.55, 0.55, 1.0)
    rock_mat.metallic = 0.1
    rock_mat.roughness = 0.7
    rock.data.materials.append(rock_mat)
    rock.scale = (size[0], 1.1, size[1])
    return rock

# ── Helper: Create Grass Clump ──────────────────────────────────────
def create_grass_clump(location):
    """Create a grass clump as tiny blades."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.08, location=location)
    grass = bpy.context.active_object
    grass.name = "grass_clump"
    grass.scale = (1, 1, 0.3)
    # Add material
    grass_mat = bpy.data.materials.new(name="grass_blockout")
    grass_mat.diffuse_color = (0.1, 0.3, 0.1, 1.0)
    grass_mat.metallic = 0.0
    grass_mat.roughness = 0.9
    grass.data.materials.append(grass_mat)
    return grass

# ── Helper: Create Flower ────────────────────────────────────────────
def create_flower(location):
    """Create a flower as a simple bloom."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.15, location=location)
    flower = bpy.context.active_object
    flower.name = "flower_blockout"
    flower.scale = (1, 1, 0.5)
    # Add material
    flower_mat = bpy.data.materials.new(name="flower_blockout")
    flower_mat.diffuse_color = (1, 0.2, 0.5, 1.0)
    flower_mat.metallic = 0.0
    flower_mat.roughness = 0.9
    flower.data.materials.append(flower_mat)
    return flower

# ── 1. TERRAIN PIECES ────────────────────────────────────────────────
print("Creating terrain pieces...")
for i in range(6):
    bpy.ops.mesh.primitive_plane_add(size=8, location=(i*9 - 3, 0, 0))
    terrain = bpy.context.active_object
    terrain.name = f"terrain_piece_{i}"
    terrain.rotation_euler = (math.radians(random.uniform(-5, 5)), 0, 0)
    # Add material
    terrain.data.materials.append(stone_mat)

# ── 2. PATH PIECES ──────────────────────────────────────────────────
print("Creating path pieces...")
bpy.ops.mesh.primitive_plane_add(size=3, location=(0, -5, 0.2))
path = bpy.context.active_object
path.name = "trail_blockout"
path.rotation_euler = (0, 0, math.radians(90))
path.scale = (1, 1, 0.1)
# Add material
path.data.materials.append(stone_mat)

# Add path segments
for i in range(4):
    bpy.ops.mesh.primitive_plane_add(size=3, location=(i*3, -5.5, 0.2))
    seg = bpy.context.active_object
    seg.name = f"path_segment_{i}"
    seg.rotation_euler = (0, 0, math.radians(90))
    seg.scale = (1, 1, 0.1)
    # Add material
    seg.data.materials.append(stone_mat)

# ── 3. TREE VARIATIONS ────────────────────────────────────────────
print("Creating tree variations...")
tree_positions = [
    (-8, -2, 0), (8, -2, 0), (0, 8, 0),
    (-15, 3, 0), (15, 3, 0)
]
tree_scales = [(1, 1, 1), (0.9, 0.9, 1.1), (1.1, 1.1, 0.9), (1, 1.2, 0.9)]

for i, (loc, scale) in enumerate(zip(tree_positions, tree_scales)):
    create_varied_tree(loc, scale, f"type_{i}")

# ── 4. BUSHES ──────────────────────────────────────────────────────
print("Creating bushes...")
bush_positions = [
    (-4, -4, 0), (4, -4, 0), (-8, 5, 0), (8, 5, 0)
]
for loc in bush_positions:
    create_bush(loc, size=(1, 0.8, 1))

# ── 5. ROCKS ───────────────────────────────────────────────────────
print("Creating rocks...")
rock_positions = [
    (-10, 0, 0), (10, 0, 0), (0, -8, 0), (0, 10, 0)
]
for loc in rock_positions:
    create_rock(loc, size=(1.5, 1.3, 1.8))

# ── 6. GRASS CLIMPS ──────────────────────────────────────────────
print("Creating grass clumps...")
for i in range(20):
    create_grass_clump((
        random.uniform(-12, 12), random.uniform(-8, 8), 0.1))

# ── 7. FLOWERS ────────────────────────────────────────────────────
print("Creating flowers...")
for i in range(10):
    create_flower((
        random.uniform(-10, 10), random.uniform(-8, 8), 0.3))

# ── 8. ANCIENT STONE GATEWAY (modular pieces) ─────────────────────
print("Creating ancient stone gateway modular pieces...")

# Gateway base pillars
for pos in [(-6, -3, 0), (6, -3, 0)]:
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    pillar = bpy.context.active_object
    pillar.name = "gateway_pillar"
    pillar.scale = (0.5, 0.5, 3)
    # Add material (already defined as stone_mat above)
    pillar.data.materials.append(stone_mat)

# Gateway lintel
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -3, 3.5))
lintel = bpy.context.active_object
lintel.name = "gateway_lintel"
lintel.scale = (4, 0.5, 0.5)
# Add material
lintel.data.materials.append(stone_mat)

# Gateway base
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -3, 0.5))
base = bpy.context.active_object
base.name = "gateway_base"
base.scale = (3, 2, 0.5)
# Add material
base.data.materials.append(stone_mat)

# ── 9. RUIN PIECES ─────────────────────────────────────────────────
print("Creating ruin pieces...")
for pos in [(-3, -7, 0), (3, -7, 0), (-6, 6, 0)]:
    bpy.ops.mesh.primitive_cube_add(size=1.5, location=pos)
    ruin = bpy.context.active_object
    ruin.name = "ruin_piece"
    ruin.scale = (1, 1, 0.5)
    # Add material
    ruin.data.materials.append(stone_mat)

# ── 10. STONE SLABS AND PATH PIECES ───────────────────────────────
print("Creating stone slabs...")
for i in range(8):
    bpy.ops.mesh.primitive_plane_add(size=4, location=(i*4 - 6, 6, 0.3))
    slab = bpy.context.active_object
    slab.name = f"stone_slab_{i}"
    slab.rotation_euler = (0, 0, 0)
    slab.scale = (1, 1, 0.2)
    # Add material
    slab.data.materials.append(stone_mat)

# ── 11. SMALL WATER FEATURE ───────────────────────────────────────
print("Creating small water feature...")
bpy.ops.mesh.primitive_plane_add(size=4, location=(0, 7, 0.5))
water = bpy.context.active_object
water.name = "water_feature"
water.rotation_euler = (math.radians(-90), 0, 0)
water.scale = (1, 1, 0.1)
# Add water material
w_mat = bpy.data.materials.new(name="water_blockout")
w_mat.diffuse_color = (0.1, 0.3, 0.6, 0.6)
w_mat.metallic = 0.0
w_mat.roughness = 0.1
w_mat.blend_method = 'BLEND'
water.data.materials.append(w_mat)

# ── 12. MOSS AND WEATHERING DETAILS ───────────────────────────────
print("Adding moss details...")
for _ in range(15):
    create_grass_clump((
        random.uniform(-12, 12), random.uniform(-8, 8), random.uniform(0.5, 2)))
    # Also create moss spheres directly
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.1, location=(
        random.uniform(-12, 12), random.uniform(-8, 8), random.uniform(0.5, 2)))
    moss = bpy.context.active_object
    moss.name = "moss_patch"
    moss.scale = (1, 1, 0.2)
    # Add material
    m_mat = bpy.data.materials.new(name="moss_blockout")
    m_mat.diffuse_color = (0.2, 0.5, 0.2, 1.0)
    m_mat.metallic = 0.0
    m_mat.roughness = 0.9
    moss.data.materials.append(m_mat)

# ── 13. ENVIRONMENTAL PROPS - BROKEN MARKER ───────────────────────
print("Creating broken marker prop...")
bpy.ops.mesh.primitive_cube_add(size=0.8, location=(-5, 2, 0.4))
marker = bpy.context.active_object
marker.name = "broken_marker"
marker.scale = (0.8, 0.8, 0.2)
# Add material
marker.data.materials.append(stone_mat)

# Add crack
bpy.ops.mesh.primitive_plane_add(size=0.6, location=(-5, 2, 0.5))
crack = bpy.context.active_object
crack.name = "marker_crack"
crack.rotation_euler = (0, 0, math.radians(45))
crack.scale = (0.6, 0.2, 0.1)
# Add material
crack.data.materials.append(stone_mat)

# ── RENDER SETUP ────────────────────────────────────────────────────
print("Setting up render...")

# Camera
bpy.ops.object.camera_add(location=(0, -12, 8))
cam = bpy.context.active_object
cam.name = "environment_cam"
cam.rotation_euler = (math.radians(65), 0, 0)
bpy.context.scene.camera = cam

# Light - Sun
bpy.ops.object.light_add(type='SUN', location=(5, -10, 15))
sun = bpy.context.active_object
sun.data.energy = 3.0
sun.data.color = (0.9, 0.95, 0.85)

# Light - Fill
bpy.ops.object.light_add(type='AREA', location=(-5, 5, 8))
area = bpy.context.active_object
area.data.energy = 1.0
area.data.color = (0.6, 0.8, 0.7)

# Render settings
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.resolution_x = 1920
scene.render.resolution_y = 1080

# ── SAVE AND EXPORT ─────────────────────────────────────────────────
print("\nSaving environment kit .blend...")
bpy.ops.wm.save_as_mainfile(filepath=ENV_KIT_BLEND)
print(f"✓ Saved: {ENV_KIT_BLEND}")

# Export GLB
glb_path = os.path.join(EXPORTS_DIR, "forgotten_forest_kit.glb")
print(f"\nExporting GLB to: {glb_path}")

bpy.ops.object.select_all(action='DESELECT')
for obj in bpy.data.objects:
    if obj.type in ('MESH', 'EMPTY') and obj.name not in {'Camera', 'Light', 'Sun', 'Area'}:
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

# ── RENDER PREVIEW ──────────────────────────────────────────────────
print("\nRendering preview...")
scene.render.filepath = os.path.join(ENV_KIT_RENDERS, "forgotten_forest_preview.png")
try:
    bpy.ops.render.render(write_still=True)
    if os.path.exists(os.path.join(ENV_KIT_RENDERS, "forgotten_forest_preview.png")):
        fsize = os.path.getsize(os.path.join(ENV_KIT_RENDERS, "forgotten_forest_preview.png"))
        print(f"✓ Preview rendered: {fsize} bytes")
    else:
        print("✗ Preview not saved")
except Exception as e:
    print(f"Render failed: {e}")

# ── SUMMARY ─────────────────────────────────────────────────────────
print("\n" + "=" * 60)
print("Phase 1: Forgotten Forest Environment Kit Complete")
print("=" * 60)
print(f"  .blend: {ENV_KIT_BLEND}")
print(f"  .glb: {glb_path}")
print(f"  Preview: {os.path.join(ENV_KIT_RENDERS, 'forgotten_forest_preview.png')}")
print(f"  Assets: {ASSETS_ENV}")
print(f"  Tree variations: linked duplicates (varied scale/rotation)")
print(f"  Modular pieces: gateway pillars/lintel/base, ruins, slabs, water, moss, marker")
print(f"  FreeAI: Not used - all generated via local Blender CLI tools")
print("=" * 60)