#!/usr/bin/env python3
# inspect_blender_objects.py
# Inspect all objects in the forgotten forest blend file

import bpy

blend_file = "/Users/emerson/development/ELYNDRA/blender/environments/forgotten_forest/ELYNDRA_FORGOTTEN_FOREST_KIT.blend"

bpy.ops.wm.open_mainfile(filepath=blend_file)

print(f"Blend file: {blend_file}")
print(f"Total objects: {len(bpy.data.objects)}")
print(f"Total collections: {len(bpy.data.collections)}")
print()

# Print all objects
print("=== ALL OBJECTS ===")
for obj in sorted(bpy.data.objects, key=lambda o: o.name):
    print(f"  {obj.name} ({obj.type}) - Collection: {obj.users_collection}")

print()
print("=== ALL COLLECTIONS ===")
for col in bpy.data.collections:
    print(f"  Collection: {col.name}")
    for obj in col.objects:
        print(f"    - {obj.name} ({obj.type})")

print()
print("=== OBJECT TYPES ===")
type_counts = {}
for obj in bpy.data.objects:
    t = obj.type
    type_counts[t] = type_counts.get(t, 0) + 1
for t, count in sorted(type_counts.items()):
    print(f"  {t}: {count}")

print()
print("=== MODULAR COLLECTIONS ===")
for col in bpy.data.collections:
    name_lower = col.name.lower()
    if any(kw in name_lower for kw in ['tree', 'bush', 'rock', 'wall', 'gateway', 'rune', 'stone', 'ground', 'grass']):
        print(f"  {col.name}: {len(col.objects)} objects")
        for obj in col.objects:
            print(f"    - {obj.name} ({obj.type})")