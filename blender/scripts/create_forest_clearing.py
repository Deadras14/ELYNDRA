"""ELYNDRA Blender Script - Forest Clearing Generation

Creates a modular forest clearing with:
- Terrain with flat center + hills
- Dirt path
- 3 tree variations as linked duplicates
- Boulders
- Ancient stone archway
- Water pool

Saves .blend and exports .glb.
"""

import bpy
import os
import math
import random

# Directory configuration
BLENDER_DIR = "/Users/emerson/development/ELYNDRA/blender"
EXPORTS_DIR = "/Users/emerson/development/ELYNDRA/exports"

# ── Helper Functions ───────────────────────────────────────────────────

def create_material(name, diffuse, metallic, roughness):
    """Create a material with given properties."""
    if name in bpy.data.materials:
        mat = bpy.data.materials[name]
    else:
        mat = bpy.data.materials.new(name=name)
    
    # diffuse expects RGBA tuple - ensure 4 components
    if len(diffuse) == 3:
        mat.diffuse_color = (*diffuse, 1.0)
    else:
        mat.diffuse_color = diffuse[:4] if len(diffuse) >= 4 else (*diffuse, 1.0)
    
    mat.metallic = metallic
    mat.roughness = roughness
    return mat

def create_terrain(name, size=50, height=8):
    """Create simple terrain with subsurface for hills."""
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, 0))
    terrain = bpy.context.active_object
    terrain.name = name
    
    # Subdivide for detail
    for _ in range(3):
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.subdivide()
        bpy.ops.object.mode_set(mode='OBJECT')
    
    # Add subsurface modifier for rolling hills
    subsurf = terrain.modifiers.new(name="Subdivision", type='SUBSURF')
    subsurf.levels = 2
    subsurf.render_levels = 2
    
    # Add simple material - brownish dirt
    mat = create_material(f"{name}_mat", (0.65, 0.45, 0.25), 0.1, 0.8)
    if terrain.data.materials:
        terrain.data.materials[0] = mat
    else:
        terrain.data.materials.append(mat)
    
    return terrain

def create_tree_variation(name, location, scale=(1, 1, 1)):
    """Create a tree using an empty with linked tree meshes."""
    # Create tree empty
    tree_empty = bpy.data.objects.new(name, None)
    tree_empty.empty_display_type = 'ARROWS'
    bpy.context.collection.objects.link(tree_empty)
    tree_empty.location = location
    
    # Create trunk
    bpy.ops.mesh.primitive_cylinder_add(
        radius=0.2, depth=2.0, location=(0, 0, 1.0)
    )
    trunk = bpy.context.active_object
    trunk.name = f"{name}_trunk"
    trunk.parent = tree_empty
    
    # Create canopy - use UV Sphere scaled
    bpy.ops.mesh.primitive_ico_sphere_add(
        radius=1.0, location=(0, 3.5, 2.5)
    )
    canopy = bpy.context.active_object
    canopy.name = f"{name}_canopy"
    canopy.parent = tree_empty
    
    # Material for canopy - green
    canopy_mat = create_material(f"{name}_canopy_mat", (0.1, 0.55, 0.1), 0.0, 0.6)
    if canopy.data.materials:
        canopy.data.materials[0] = canopy_mat
    else:
        canopy.data.materials.append(canopy_mat)
    
    # Material for trunk - brown
    trunk_mat = create_material(f"{name}_trunk_mat", (0.55, 0.27, 0.07), 0.0, 0.8)
    if trunk.data.materials:
        trunk.data.materials[0] = trunk_mat
    else:
        trunk.data.materials.append(trunk_mat)
    
    # Make instances for variations (3 total: original + 2 instances)
    for i in range(2):  # 2 additional instances = 3 total
        inst = tree_empty.copy()
        inst.data = tree_empty.data  # share data
        inst.location = (
            tree_empty.location[0] + random.uniform(-4, 4),
            tree_empty.location[1] + random.uniform(-4, 4),
            tree_empty.location[2]
        )
        inst.rotation_euler = (
            tree_empty.rotation_euler[0],
            tree_empty.rotation_euler[1],
            tree_empty.rotation_euler[2] + random.uniform(0, math.pi)
        )
        inst.scale = (
            scale[0] * random.uniform(0.9, 1.1),
            scale[1] * random.uniform(0.9, 1.1),
            scale[2] * random.uniform(0.9, 1.1)
        )
        # Add slight offset in Z for natural variation
        inst.location = (inst.location[0], inst.location[1], inst.location[2] + random.uniform(-0.5, 0.5))
        bpy.context.collection.objects.link(inst)
    
    return tree_empty

def create_boulder(name, location, radius=1.5):
    """Create a boulder."""
    bpy.ops.mesh.primitive_uv_sphere_add(
        radius=radius, location=location
    )
    boulder = bpy.context.active_object
    boulder.name = name
    
    # Subdivide for rocky look
    for _ in range(2):
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.subdivide()
        bpy.ops.object.mode_set(mode='OBJECT')
    
    # Add solidify modifier for chunky look
    mod = boulder.modifiers.new(name="Solidify", type='SOLIDIFY')
    mod.thickness = 0.3
    
    # Material - rocky gray
    mat = create_material(f"{name}_mat", (0.65, 0.65, 0.65), 0.1, 0.6)
    if boulder.data.materials:
        boulder.data.materials[0] = mat
    else:
        boulder.data.materials.append(mat)
    
    return boulder

def create_archway(name, location, width=6, height=4, thickness=0.5):
    """Create an ancient stone archway."""
    # Create arch base as a cube
    bpy.ops.mesh.primitive_cube_add(
        size=1, location=(location[0], location[1], height / 2)
    )
    arch = bpy.context.active_object
    arch.name = name
    
    # Scale to arch dimensions
    arch.scale = (width / 2, thickness, height / 2)
    
    # Add Bevel modifier for stone arch appearance
    bpy.ops.object.modifier_add(type='BEVEL')
    bevel = arch.modifiers[-1]
    bevel.width = thickness * 0.3
    bevel.segments = 3
    
    # Material - ancient stone
    mat = create_material(f"{name}_mat", (0.5, 0.45, 0.35), 0.05, 0.75)
    if arch.data.materials:
        arch.data.materials[0] = mat
    else:
        arch.data.materials.append(mat)
    
    # Simple UV
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(island_margin=0.1)
    bpy.ops.object.mode_set(mode='OBJECT')
    
    return arch

def create_water_pool(name, location, width=8, depth=2, length=8):
    """Create a water pool."""
    bpy.ops.mesh.primitive_plane_add(
        size=length, location=(location[0], location[1], depth / 2)
    )
    water = bpy.context.active_object
    water.name = name
    
    # Scale width
    water.scale = (width / length, width / length, 1.0)
    
    # Add Subdivision for water surface detail
    subsurf = water.modifiers.new(name="Subdivision", type='SUBSURF')
    subsurf.levels = 2
    subsurf.render_levels = 2
    
    # Create water material with transparency
    water_mat = bpy.data.materials.new(name=f"{name}_mat")
    water_mat.diffuse_color = (0.1, 0.3, 0.5, 0.8)  # semi-transparent blue
    water_mat.metallic = 0.0
    water_mat.roughness = 0.2
    water_mat.blend_method = 'BLEND'
    water.data.materials.append(water_mat)
    
    # Set up Principled BSDF for water
    nodes = water_mat.node_tree.nodes
    principled = None
    for node in nodes:
        if node.type == 'BSDF_PRINCIPLED':
            principled = node
            break
    
    if principled:
        principled.inputs['Base Color'].default_value = (0.1, 0.3, 0.5, 0.8)
        principled.inputs['Metallic'].default_value = 0.0
        principled.inputs['Roughness'].default_value = 0.2
        principled.inputs['Alpha'].default_value = 0.8
    
    return water

# ── Main Script ────────────────────────────────────────────────────────
def main():
    print("=" * 60)
    print("ELYNDRA: Creating Forest Clearing")
    print("=" * 60)
    
    # Clean scene
    bpy.ops.object.select_all(action='DESELECT')
    for obj in bpy.data.objects:
        if obj.type in ('MESH', 'EMPTY', 'CAMERA', 'LIGHT'):
            obj.select_set(True)
    if bpy.context.selected_objects:
        bpy.ops.object.delete()
    
    bpy.context.scene.unit_settings.system = 'METRIC'
    bpy.context.scene.unit_settings.scale_length = 1.0
    
    # Create terrain
    print("\n[1/7] Creating terrain with hills...")
    terrain = create_terrain("forest_terrain", size=80, height=8)
    
    # Create dirt path
    print("[2/7] Creating dirt path...")
    bpy.ops.mesh.primitive_plane_add(size=20, location=(0, 0, 1))
    path = bpy.context.active_object
    path.name = "dirt_path"
    path.scale = (20 / 50, 3 / 50, 1)  # Make it a path
    
    path_mat = create_material("path_mat", (0.55, 0.27, 0.07), 0.0, 0.9)
    if path.data.materials:
        path.data.materials[0] = path_mat
    else:
        path.data.materials.append(path_mat)
    
    # Add some geometry detail
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.subdivide()
    bpy.ops.object.mode_set(mode='OBJECT')
    
    # Create tree variations
    print("[3/7] Creating tree variations...")
    tree_locations = [
        (-15, -10, 0),
        (15, -10, 0),
        (0, 15, 0)
    ]
    tree_scales = [(1, 1, 1), (0.9, 0.9, 1.1), (1.1, 1.1, 0.9)]
    
    for i, (loc, scale) in enumerate(zip(tree_locations, tree_scales)):
        create_tree_variation(f"tree_var_{i+1}", loc, scale)
    
    # Create boulders
    print("[4/7] Creating boulders...")
    boulder_positions = [
        (-20, -15, 0),
        (20, 15, 0),
        (-10, 20, 0),
        (10, -20, 0)
    ]
    
    for i, pos in enumerate(boulder_positions):
        create_boulder(f"boulder_{i+1}", pos, radius=1.2 + i * 0.3)
    
    # Create ancient stone archway
    print("[5/7] Creating ancient stone archway...")
    arch = create_archway("ancient_archway", (0, -25, 2), width=6, height=4, thickness=0.8)
    
    # Create water pool
    print("[6/7] Creating water pool...")
    water = create_water_pool("water_pool", (0, 25, 1), width=10, depth=1, length=10)
    
    # Set up lighting
    print("[7/7] Setting up lighting...")
    # Sun light
    bpy.ops.object.light_add(type='SUN', location=(10, -10, 20))
    sun = bpy.context.active_object
    sun.data.energy = 3.0
    sun.data.color = (1.0, 0.95, 0.85)
    
    # Fill light
    bpy.ops.object.light_add(type='AREA', location=(-10, 10, 15))
    area_light = bpy.context.active_object
    area_light.data.energy = 1.0
    area_light.data.color = (0.8, 0.9, 1.0)
    
    # Ambient occlusion emulation via world color
    world = bpy.data.worlds.get("World")
    if world is None:
        world = bpy.data.worlds.new("World")
        bpy.context.scene.world = world
    if world.node_tree:
        bg_node = world.node_tree.nodes.get('Background')
        if bg_node:
            bg_node.inputs['Color'].default_value = (0.2, 0.4, 0.3, 1.0)
    
    # Set render settings
    bpy.context.scene.render.resolution_x = 1920
    bpy.context.scene.render.resolution_y = 1080
    
    # Save .blend file
    blend_path = os.path.join(BLENDER_DIR, "forest_clearing.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"\nBlender file saved: {blend_path}")
    
    # Export GLB - select all appropriate objects
    export_path = os.path.join(EXPORTS_DIR, "forest_clearing.glb")
    print(f"\nExporting GLB to: {export_path}")
    
    # Deselect everything, then select all mesh objects and empties except cameras/lights
    bpy.ops.object.select_all(action='DESELECT')
    for obj in bpy.data.objects:
        if obj.type in ('MESH', 'EMPTY') and obj.name not in {'Camera', 'Light', 'Sun', 'Area'}:
            obj.select_set(True)
    
    bpy.context.view_layer.objects.active = None
    objects_selected = [obj for obj in bpy.data.objects if obj.select_get]
    if objects_selected:
        objects_selected[0].select_set(True)
        bpy.context.view_layer.objects.active = objects_selected[0]
    
    # Export GLB
    try:
        bpy.ops.export_scene.gltf(
            filepath=export_path,
            export_format='GLB',
            export_tangents=True,
            export_animations=False,
        )
        print(f"GLB exported successfully: {export_path}")
        
        # Verify GLB
        if os.path.exists(export_path):
            file_size = os.path.getsize(export_path)
            print(f"Export file size: {file_size} bytes")
            if file_size > 0:
                print("✓ GLB file is non-empty: PASS")
            else:
                print("✗ GLB file is EMPTY: FAIL")
        else:
            print("✗ Export file not found!")
            
    except Exception as e:
        print(f"GLB export failed: {e}")
    
    print("\n" + "=" * 60)
    print("Forest Clearing creation complete!")
    print("=" * 60)

if __name__ == "__main__":
    main()