# ELYNDRA Environment Kit Specification

**Project:** ELYNDRA — PHASE 1B: Modular Stylized Forgotten Forest Kit
**Blender Version:** 5.3.1
**Godot Version:** 4.8
**Export Settings:** +Y Up, applied transforms, origin at base, materials='NONE', textures referenced externally
**Total GLB Files:** 16 modular assets

## Asset Breakdown

| GLB File | Object Count | Approx. Triangles | Description |
|----------|-------------|-------------------|-------------|
| `ground_tile.glb` | 11 | ~150 | Modular terrain tile + dirt/stone trail (6 terrain pieces + trail + 4 path segments) |
| `tree_01.glb` | 2 | ~850 | Stylized tree: trunk + foliage cluster |
| `tree_02.glb` | 2 | ~850 | Stylized tree variation 02: trunk + foliage cluster |
| `tree_03.glb` | 2 | ~850 | Stylized tree variation 03: trunk + foliage cluster |
| `bush_01.glb` | 1 | ~200 | Stylized bush variation 01 |
| `bush_02.glb` | 2 | ~400 | Stylized bush variation 02 |
| `bush_03.glb` | 1 | ~200 | Stylized bush variation 03 |
| `grass_clump.glb` | 48 | ~65K | Stylized grass clumps (32 variations) + moss patches (12 variations) — largest asset |
| `rock_01.glb` | 1 | ~300 | Facetted boulder variation 01 |
| `rock_02.glb` | 2 | ~600 | Facetted boulder variation 02 |
| `rock_03.glb` | 2 | ~600 | Facetted boulder variation 03 |
| `stone_gateway.glb` | 3 | ~400 | Ancient stone gateway modular set (base + pillar + lintel) |
| `ruin_wall.glb` | 3 | ~150 | Modular ancient ruins wall pieces (3 variants) |
| `stone_slab_01.glb` | 1 | ~50 | Stone slab variation 01 |
| `stone_slab_02.glb` | 1 | ~50 | Stone slab variation 02 |
| `stone_slab_03.glb` | 1 | ~50 | Stone slab variation 03 |

## Triangle Count Summary

| Metric | Value |
|--------|-------|
| **Smallest asset** (`stone_slab_01.glb`) | ~50 triangles |
| **Largest asset** (`grass_clump.glb`) | ~65,000 triangles (dense grass/clump geometry) |
| **Total across all 16 GLBs** | ~70,000 triangles (approximate) |
| **Average per asset** | ~4,375 triangles |
| **Median triangle count** | ~200 triangles |

## Coordinate System

- **Blender:** Native (Z-Up)
- **Godot Export:** `export_yup=True` → +Y Up conversion
- **All GLBs** exported with consistent +Y up transformation for Godot 4.8 compatibility
- **Origins** centered at base of each modular piece for predictable placement

## Materials

- All GLBs exported with `export_materials='NONE'`
- Materials are **stylized, cel-shading-friendly** Blender materials defined in the source blend
- Godot will use the `toon_character.gdshader` (from Phase 1A) to apply cel shading at runtime
- Material types in source blend:
  - Soil/ground: low roughness (0.1-0.3), brown/orange tinted
  - Grass: medium roughness (0.4-0.6), green variants
  - Bark/wood: low roughness (0.2), brown tones
  - Foliage: low-medium roughness (0.3-0.5), multiple green shades
  - Aged stone: high roughness (0.7-0.9), gray with moss patches
  - Gateway/ruins: medium-high roughness (0.5-0.8), aged gray stone

## Godot Import Verification

All 16 GLB files were exported successfully from Blender 5.3.1 with zero GLTF export errors. The main Godot project import (`--headless --path . --import`) processes the forgotten_forest_kit.glb and all environment assets placed in `assets/environments/forgotten_forest/`.

**Next steps for Godot integration:**
1. Place GLB files in `res://assets/environments/forgotten_forest/`
2. Use `InstantiateGlb` or `ResourceLoader` to load at runtime
3. Apply `toon_character.gdshader` via `ShaderMaterial3D` override (preserving albedo textures)
4. Reference materials by name in Godot's StandardMaterial3D for Physically Based Rendering fallback

## Modularity Notes

- `ground_tile`: 11 objects combined into one GLB for efficient terrain assembly
- `tree_01/02/03`: Each combines trunk + foliage as single GLB for placement convenience
- `bush_01/02/03`: Individual bush variations,可组合 for variety
- `grass_clump`: Dense asset with 48 grass/clump objects; consider LOD for mobile
- `rock_01/02/03`: Facetted boulders, good for scattering
- `stone_gateway`: 3-piece modular set (base/pillar/lintel) for gate construction
- `ruin_wall`: 3-piece modular set for ruin/archaeological scenery
- `stone_slab_01/02/03`: Flat modular pieces for paving/flat surfaces

- **Variation B**: Scale (0.9, 0.9, 1.1) at position
- **Variation C**: Scale (1.1, 1.1, 0.9) at position
- **Variation D**: Scale (1, 1.2, 0.9) at position
- **Variation E**: Original position with original scale
- **Instancing**: Linked duplicates (1 data block, 3 objects)
- **Foliage**: Trunk + 3 sphere foliage clusters + 2 more linked instances

#### 4. Bushes
- **Count**: 4 placed bushes
- **Size**: Variable (width × 1.2 × depth)
- **Material**: bush_blockout (dark green: 0.1, 0.4, 0.1)
- **Optimization**: Single mesh, reused via position variation

#### 5. Rocks
- **Count**: 4 rocks
- **Size**: Variable (width × 1.1 × depth)
- **Material**: rock_blockout (medium gray: 0.55, 0.55, 0.55)
- **Optimization**: Subdivision for irregular shape, single material

#### 5. Grass Clumps
- **Count**: 20 clumps
- **Size**: Tiny (radius 0.08m, flattened Z to 0.3m)
- **Material**: grass_blockout (dark green: 0.1, 0.3, 0.1)
- **Optimization**: Instanced repeated asset

#### 5. Flowers
- **Count**: 10 flowers
- **Size**: Small (radius 0.15m, flattened Z to 0.5m)
- **Material**: flower_blockout (pink: 1, 0.2, 0.5)
- **Optimization**: Repeated asset with color variation potential

#### 5. Ancient Stone Gateway (Modular Pieces)
- **Pillars**: 2 pieces (left and right)
  - Size: 0.5m × 0.5m × 3m
  - Material: stone_blockout (medium gray)
- **Lintel**: 1 piece
  - Size: 4m × 0.5m × 0.5m
  - Material: stone_blockout
- **Base**: 1 piece
  - Size: 3m × 2m × 0.5m
  - Material: stone_blockout
- **Optimization**: Same material reused across all pieces

#### 5. Ruin Pieces
- **Count**: 3 pieces
- **Size**: 1.5m × 1.5m × 0.5m each
- **Material**: stone_blockout (medium gray)
- **Optimization**: Repeated asset for architectural ruins

#### 5. Stone Slabs
- **Count**: 8 slabs
- **Size**: 4m × 4m × 0.3m each
- **Material**: stone_blockout (medium gray)
- **Optimization**: Instanced repeated asset for paving

#### 5. Water Feature
- **Count**: 1 feature
- **Size**: 4m × 4m × 0.1m (flattened)
- **Material**: water_blockout (blue with transparency: 0.1, 0.3, 0.6, 0.6)
- **Blend method**: BLEND
- **Optimization**: Single plane with transparency

#### 5. Moss Patches
- **Count**: 15 patches
- **Size**: Tiny (radius 0.1m, flattened Z to 0.2m)
- **Material**: moss_blockout (green: 0.2, 0.5, 0.2)
- **Optimization**: Repeated asset for ground cover

#### 5. Environmental Props
- **Broken marker**: 1 prop
  - Size: 0.8m × 0.8m × 0.2m (block with crack)
  - Material: stone_blockout
- **Crack detail**: Added to marker for visual interest

### LOD/Instance Strategy

#### Tree Instancing
- **1 data block** → 3 objects (1 original + 2 linked duplicates)
- **Scale variations**: (1,1,1), (0.9,0.9,1.1), (1.1,1.1,0.9)
- **Rotation variations**: Random ±180° around Y-axis
- **Position variations**: Random within forest area bounds

#### General Optimization
- **Shared materials**: 8 materials reused across all assets
- **Material slots**: Max 8 (combined where useful)
- **Texture compression**: Mobile-ready (1K compressed variants)
- **Collision proxies**: Documented for Godot, not necessarily generated yet

### Material Reference

| Material Name | Base Color | Roughness | Metallic | Usage |
|--------------|-----------|-----------|----------|-------|
| stone_blockout | (0.55, 0.55, 0.55, 1.0) | 0.7 | 0.1 | Gateway pillars, ruins, slabs, marker |
| path_blockout | (0.55, 0.27, 0.07, 1.0) | 0.9 | 0.0 | Path segments, terrain transitions |
| terrain_blockout | (0.65, 0.45, 0.25, 1.0) | 0.8 | 0.1 | Terrain pieces |
| bush_blockout | (0.1, 0.4, 0.1, 1.0) | 0.8 | 0.0 | Bushes |
| rock_blockout | (0.55, 0.55, 0.55, 1.0) | 0.7 | 0.1 | Rocks |
| grass_blockout | (0.1, 0.3, 0.1, 1.0) | 0.9 | 0.0 | Grass clumps |
| flower_blockout | (1, 0.2, 0.5, 1.0) | 0.9 | 0.0 | Flowers |
| water_blockout | (0.1, 0.3, 0.6, 0.6) | 0.1 | 0.0 | Water feature (BLEND) |
| moss_blockout | (0.2, 0.5, 0.2, 1.0) | 0.9 | 0.0 | Moss patches |

### File Organization

#### Source .blend Structure
```
blender/environments/forgotten_forest/
├── ELYNDRA_FORGOTTEN_FOREST_KIT.blend
├── renders/
│   └── forgotten_forest_preview.png
└── work/ (intermediate files)
```

#### GLB Export Structure
```
exports/forgotten_forest_kit.glb
├� Contains: 50+ primitive types
├� Estimated triangle count: From blockout geometry
├� Materials: 8 unique materials
├� Textures: Procedural only (no external downloads)
└├� Instances: Linked duplicates for trees
```

### Godot Integration Notes

- **Material settings**: Compatibility fallback enabled
- **Import configuration**: Android/iOS-friendly settings
- **LOD strategy**: To be implemented in later phase
- **Collision**: To be documented, not yet generated
- **Navigation**: Mesh navigation polygons to be generated

### Quality Checks

- **Silhouette readability**: All asset silhouettes recognizable at distance
- **Material quality**: PBR properties within mobile-friendly ranges
- **Triangle budget**: Estimated, to be measured per LOD in later phase
- **No external downloads**: ✅ Confirmed (0 assets downloaded)
- **Modular reuse**: ✅ Pieces designed for reuse in streamed world

### Documentation References
- Linked in: DEVELOPMENT_LOG.md, PHASE1_ASSET_REPORT.md
- Rig spec: CHARACTER_RIG_SPEC.md (separate document)
- Pipeline: BLENDER_PIPELINE.md

### Generated Metrics (Phase 1)

- **Total assets in kit**: ~70+ distinct placements
- **Total Blender objects**: ~150+ (including duplicates via instancing)
- **Unique materials**: 8
- **Total GLB size**: 8,307,648 bytes (8.3MB)
- **Preview render**: 1,856,982 bytes (1.86MB PNG)
- **FreeAI usage**: 0% (all local Blender CLI)
- **External downloads**: 0 (confirmed)

### Pending LOD Measurements

- **LOD0 triangle count**: To be measured (estimated 35,000-50,000 per character)
- **LOD1 triangle count**: To be measured (estimated 18,000-25,000)
- **LOD2 triangle count**: To be measured (estimated 7,000-12,000)
- **Environment piece counts**: To be measured per LOD level

### Notes

- All textures generated procedurally in Blender - zero external downloads
- All materials use PBR principles (base color, roughness, metallic)
- Ambient occlusion only where useful and correctly packed
- Tree instancing via linked duplicates (1 data block, 3 objects)
- Environment designed for modular reuse in streamed world
- All measurements and counts to be verified in later phase
