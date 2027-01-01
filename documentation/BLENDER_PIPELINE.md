# ELYNDRA BLENDER PIPELINE

## Detected Blender Version and Executable

- **Version**: 5.3.1
- **Build date**: 2026-12-08
- **Executable path**: /Applications/Blender.app/Contents/MacOS/Blender
- **Build platform**: Darwin (macOS)
- **Build type**: Release

## Naming Conventions

### General Rules
- All lowercase, underscores for separation
- No spaces or special characters
- Prefixes for clarity:
  - `obj_` - base mesh objects
  - `mat_` - material slot identifiers
  - `rk_` - rig bones
  - `anim_` - animation action names
  - `col_` - collision geometry
  - `light_` - light objects
  - `cam_` - camera objects

### Asset Naming
- Characters: `protagonist_male`, `protagonist_female`
- Environments: `region_forest`, `temple_ancient`, etc.
- Props: `stone_marker_01`, `weapon_sword_01`, etc.
- Materials: `mat_stone_base`, `mat_skin_base`, etc.
- Animations: `walk`, `run`, `jump`, `attack_light`, etc.

## Units and Axis Conventions

### Units
- **Meters** — Blender units = meters for Godot import compatibility
- Scale: 1 Blender unit = 1 Godot world unit
- Real-world scale for characters: ~1.6m to 2.0m tall protagonist

### Axis Conventions
- **Blender**: Y-up, X-right, Z-forward (default)
- **Godot**: Y-up, X-right, Z-back (different forward direction)
- **Conversion**: When exporting GLB from Blender to Godot, the engine handles the coordinate system flip automatically for Gltf 2.0
- **Verification**: Always verify imported orientation in Godot after first GLB export

### Origin Pivot
- All character meshes centered at origin (0,0,0)
- Parent hierarchy origins should also align to world center
- Ground level at Z=0 or appropriate based on scene setup

## Modeling, Sculpting, Retopology and UV Standards

### Modeling
- Quadranguloid topology preferred where possible
- Avoid n-gons on deforming geometry
- Keep topology flow logical for deformation paths
- Mirror modeling: model one half, mirror at end, merge by distance

### Sculpting
- High-poly sculpt for detail generation
- Resolution: start low (1M verts), subdivide as needed
- Dynamic topology for organic shapes
- Preserve silhouette and major forms through detail addition

### Retopology
- Low-poly mesh with clean edge flow for animation
- Quad-based topology around joints and face areas
- Target: ~10k-30k vertices for main character, less for props
- UV map alignment with low-poly mesh

### UV Standards
- All meshes must have UV maps
- 0 to 1 space unwrapping
- Minimize atlas stretching
- Seams placed on non-visible edges or natural breaks
- UV islands packed efficiently, no overlap
- Mark seam groups consistently for normal map generation

## Material and Texture Creation

### PBR Material Pipeline
1. **Base color map**: Albedo color with natural variation
2. **Metallic map**: Grayscale, 1.0 = fully metallic, 0.0 = dielectric
3. **Roughness map**: Grayscale, 0.0 = smooth, 1.0 = rough
4. **Normal map**: OpenGL convention (green channel flipped from DirectX)
5. **AO map**: Ambient occlusion, natural shadowing
6. **Height/Displacement**: Optional, for selected key materials

### Material Workflow in Blender
- Use Shader Editor with Principled BSDF
- Connect maps to appropriate inputs
- Set proper color space (sRGB for color maps, Non-Color for height/metal/rough)
- Use OpenEXR format for multi-channel maps when possible
- Name material slots consistently: `mat_name_color`, `mat_name_rough`, etc.

### Texture Resolution
- Characters: 2K (2048x2048) max
- Environment props: 1K-2K depending on importance
- Tilings: 1K (1024x1024) for repeating surfaces
- All textures power-of-2 for mobile GPU compatibility

## Rigging and Animation Conventions

### Humanoid Skeleton
- Shared compatible humanoid skeleton where appropriate for male/female protagonists
- Root bone at origin
- Standard bone hierarchy: hip, spine, chest, neck, head, upper/lower limbs
- Finger bones for hand animations
- Bone names follow metarig conventions for Godot import

### Rigging Standards
- Armature created at origin
- Bone names compatible with Godot GLB import expectations
- Weight painting for smooth deformation
- Automatic weights as starting point, manual painting for refinement
- No deform bones without weight influence

### Animation Conventions
- Root motion: either baked into animation channels or separate root motion clip
- Animation actions named consistently: `idle`, `walk`, `run`, `jump`, `attack_light`, `attack_heavy`, `dodge`, `death`
- Frame ranges start at 1 (Blender default), export settings may shift
- Turn animations rotate on Y axis
- Loop animations have matching start/end poses within tolerance
- Idle animations have subtle breathing/weight shift to avoid popping

### Animation Export
- Export as part of GLB with proper root motion preservation
- Test each animation in Godot import preview
- Verify animation player nodes configure correctly

## GLB Export Settings

### Export Configuration
- **Format**: glTF 2.0 (.glb binary)
- **Selection only**: Export selected objects only for pipeline tests
- **Mesh**: Enable "Include UVs", "Include Normals"
- **Materials**: "Export selected only", preserve PBR settings
- **Animations**: Export relevant animation actions with proper names
- **Texture limits**: Resize textures larger than 2K during export
- **Coordinate system**: Blender default (Y-up), Godot handles conversion

### Verified Export Checklist
- [ ] GLB file non-empty (has meshes, materials)
- [ ] Textures embedded or paths correct
- [ ] Material PBR values transfer to Godot StandardMaterial3D
- [ ] Animation names match expected GDScript names
- [ ] Origin at (0,0,0) or properly offset
- [ ] No broken texture references

## Validation Steps

### Pre-Export Validation
1. Check all meshes have UV maps
2. Verify no n-gons on deforming geometry
3. Confirm material slots have proper PBR connections
4. Check triangle count within budget
5. Verify bone hierarchy for intended animations
6. Test GLB import in Godot preview box

### Post-Export Validation
1. Open GLB in Godot, verify mesh appears correct
2. Check material colors and maps apply as expected
3. Test animation playback if included
4. Verify collision meshes if generated
5. Confirm texture resolution matches expectations
6. Check origin/position matches Blender scene

### Missing Material/Texture Check Script
Simple Blender Python check:
```python
import bpy
import os

def check_missing_textures():
    """Check for materials with missing texture slots."""
    issues = []
    for material in bpy.data.materials:
        if material.use_nodes:
            for node in material.node_tree.nodes:
                if node.type == 'TEX_IMAGE' and node.image is None:
                    issues.append(f"Material {material.name}: Missing image in node {node.name}")
    return issues

if __name__ == "__main__":
    problems = check_missing_textures()
    if problems:
        for p in problems:
            print(f"WARNING: {p}")
    else:
        print("All material texture slots have images assigned.")
```
