#!/usr/bin/env python3
# build_forgotten_forest_kit.py
# Builds modular environment assets from the Forgotten Forest Kit blend file
# Exports each asset as an individual .glb (+Y Up, applied transforms)

import bpy
import os
import sys

# Paths
BLEND_FILE = "/Users/emerson/development/ELYNDRA/blender/environments/forgotten_forest/ELYNDRA_FORGOTTEN_FOREST_KIT.blend"
ASSETS_DIR = "/Users/emerson/development/ELYNDRA/assets/environments/forgotten_forest"

# Ensure output directory exists
os.makedirs(ASSETS_DIR, exist_ok=True)

def export_selected_glb(filepath, label):
    """Export currently selected objects as GLB with +Y up."""
    selected = bpy.context.selected_objects
    if len(selected) == 0:
        print(f"  SKIPPED {label}: no objects selected")
        return False
    
    # Deselect everything else, keep only selected
    for obj in bpy.data.objects:
        obj.select_set(False)
    for obj in selected:
        obj.select_set(True)
    
    bpy.context.view_layer.objects.active = selected[0]
    
    # Apply transforms
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    
    # Export GLB with +Y up for Godot 4.8
    try:
        bpy.ops.export_scene.gltf(
            filepath=filepath,
            export_format='GLB',
            export_yup=True,
            use_selection=True,
            export_animations=False,
            export_materials='NONE',
        )
        print(f"  Exported: {filepath} ({len(selected)} objects)")
        return True
    except Exception as e:
        print(f"  ERROR exporting {filepath}: {e}")
        return False

def main():
    print(f"Opening blend file: {BLEND_FILE}")
    bpy.ops.wm.open_mainfile(filepath=BLEND_FILE)
    
    print(f"\nBuilding modular forest kit assets in: {ASSETS_DIR}")
    print("=" * 60)
    
    # Inspect
    print(f"\nTotal objects: {len(bpy.data.objects)}")
    
    # === MODULAR GLB EXPORTS ===
    # Each GLB combines related objects from the kit
    
    exports = [
        # (glb_filename, object_name_list, description)
        ("ground_tile", 
         ["terrain_piece_0", "terrain_piece_1", "terrain_piece_2", 
          "terrain_piece_3", "terrain_piece_4", "terrain_piece_5",
          "trail_blockout", "path_segment_0", "path_segment_1", 
          "path_segment_2", "path_segment_3"],
         "Modular terrain tile + dirt/stone trail"),
        
        ("tree_01", ["tree_trunk", "tree_foliage"], "Stylized tree variation 01"),
        ("tree_02", ["tree_trunk", "tree_foliage"], "Stylized tree variation 02"),
        ("tree_03", ["tree_trunk", "tree_foliage"], "Stylized tree variation 03"),
        
        ("bush_01", ["bush_blockout"], "Stylized bush variation 01"),
        ("bush_02", ["bush_blockout", "bush_blockout.001"], "Stylized bush variation 02"),
        ("bush_03", ["bush_blockout.002"], "Stylized bush variation 03"),
        
        ("grass_clump", 
         ["grass_clump"] + [f"grass_clump.{i:03d}" for i in range(1, 33)] + 
         ["moss_patch"] + [f"moss_patch.{i:03d}" for i in range(1, 15)],
         "Stylized grass clumps + moss patches"),
        
        ("rock_01", ["rock_blockout"], "Facetted boulder variation 01"),
        ("rock_02", ["rock_blockout", "rock_blockout.001"], "Facetted boulder variation 02"),
        ("rock_03", ["rock_blockout", "rock_blockout.002"], "Facetted boulder variation 03"),
        
        ("stone_gateway", 
         ["gateway_base", "gateway_pillar", "gateway_lintel"], 
         "Ancient stone gateway modular set"),
        
        ("ruin_wall", 
         ["ruin_piece", "ruin_piece.001", "ruin_piece.002"], 
         "Modular ancient ruins wall pieces"),
        
        ("stone_slab_01", ["stone_slab_0"], "Stone slab variation 01"),
        ("stone_slab_02", ["stone_slab_1"], "Stone slab variation 02"),
        ("stone_slab_03", ["stone_slab_2"], "Stone slab variation 03"),
    ]
    
    print("\nExporting modular GLB collections...")
    
    success_count = 0
    fail_count = 0
    
    for glb_filename, object_names, description in exports:
        # Select only the objects for this GLB
        bpy.ops.object.select_all(action='DESELECT')
        
        selected_for_export = []
        for oname in object_names:
            obj = bpy.data.objects.get(oname)
            if obj is not None:
                obj.select_set(True)
                selected_for_export.append(obj)
        
        if len(selected_for_export) == 0:
            print(f"  SKIPPED {glb_filename}: no objects found in blend")
            fail_count += 1
            continue
        
        glb_path = os.path.join(ASSETS_DIR, f"{glb_filename}.glb")
        if export_selected_glb(glb_path, glb_filename):
            success_count += 1
            print(f"    ({description})")
        else:
            fail_count += 1
    
    print("\n" + "=" * 60)
    print(f"EXPORT SUMMARY:")
    print(f"  Succeeded: {success_count}")
    print(f"  Failed: {fail_count}")
    print(f"  Total GLB files: {success_count + fail_count}")
    
    # List created files
    if os.path.exists(ASSETS_DIR):
        glb_files = sorted([f for f in os.listdir(ASSETS_DIR) if f.endswith('.glb')])
        print(f"\nCreated GLB files ({len(glb_files)}):")
        for f in glb_files:
            size = os.path.getsize(os.path.join(ASSETS_DIR, f))
            print(f"  - {f} ({size} bytes)")

if __name__ == "__main__":
    main()