# ELYNDRA — Phase 6 Asset Register

## 1. Newly Authored Original Blender 5.3.1 Assets

Generator script: `blender/scripts/environments/build_verdant_reach_assets.py`  
Export settings: glTF 2.0 `.glb`, `+Y Up`, transforms applied, Smart UV Project, procedural PBR materials.

| Asset Name | Editable `.blend` Source | Godot `.glb` Export | Polygons | File Size | Named Interactive Nodes |
| --- | --- | --- | --- | --- | --- |
| **Verdant Lore Tablet** | `blender/environments/verdant_reach/VERDANT_LORE_TABLET.blend` | `assets/environments/verdant_reach/VERDANT_LORE_TABLET.glb` | `540` | `77.9 KB` | `VerdantLoreTablet` |
| **Verdant Shrine Seal** | `blender/environments/verdant_reach/VERDANT_SHRINE_SEAL.blend` | `assets/environments/verdant_reach/VERDANT_SHRINE_SEAL.glb` | `478` | `69.5 KB` | `ShrineSealPedestal`, `SealCrystal` |
| **Verdant Relic Pedestal** | `blender/environments/verdant_reach/VERDANT_RELIC_PEDESTAL.blend` | `assets/environments/verdant_reach/VERDANT_RELIC_PEDESTAL.glb` | `586` | `85.3 KB` | `RelicPedestal`, `RelicOrb` |
| **Verdant Ancient Gate** | `blender/environments/verdant_reach/VERDANT_ANCIENT_GATE.blend` | `assets/environments/verdant_reach/VERDANT_ANCIENT_GATE.glb` | `810` | `115.2 KB` | `GateArchFrame`, `GateDoorLeft`, `GateDoorRight` |

---

## 2. Reused Project Assets

- **Ruins (Mossback Ruins CC0):** `MR_Column_Whole`, `MR_Column_Broken_Low/Mid/Tall`, `MR_Column_Drum`, `MR_Column_Fallen`, `MR_Wall_Long`, `MR_Wall_Short`, `MR_Wall_Stub`, `MR_Gateway_Small`, `MR_Alcove`, `MR_Temple_Dais`.
- **Nature & Foliage:** `CommonTree_1/2/3`, `Pine_1/3`, `TwistedTree_1`, `rock_01/02`, `stone_slab_01/02/03`, `rune_stone.glb`, `assets/models/vegetation/stylized_grass/grass.glb`.
- **Shaders:** `forest_ground.gdshader`, `forest_riverbed.gdshader`, `stylized_water.gdshader` (with `toon_realist_water.gdshader` fallback), `elyndra_grass.gdshader`.
- **Characters & Enemy:** `HERO_MALE_ANIMATED.glb`, `HERO_FEMALE_ANIMATED.glb`, `FOREST_SCOUT.glb` (`scenes/enemies/forest_scout.tscn`).
