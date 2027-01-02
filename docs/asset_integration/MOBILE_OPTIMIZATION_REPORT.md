# ELYNDRA — Mobile Optimization Report

## 1. Quality Profiles (`scripts/systems/quality_settings.gd`)
| Setting | `MOBILE_BALANCED` (Android/iOS default) | `HIGH_QUALITY` (Desktop default) |
| --- | --- | --- |
| MultiMesh Grass Density | `45%` (`GrassShortMM`, `GrassTallMM`, `StylizedWindGrassMM`) | `100%` (380 wind clumps + 540 meadow clumps) |
| Grass Shadow Casting | `SHADOW_CASTING_SETTING_OFF` | `SHADOW_CASTING_SETTING_OFF` |
| Grass Visibility Range | `36–42 m` | `36–42 m` |
| Directional Shadow Distance | `45.0 m` | `85.0 m` |
| Glow Intensity | `0.16` | `0.25` |
| Stream Water Shader | Renka `toon_realist_water.gdshader` (no depth read) | CC0 `stylized_water.gdshader` (depth + foam) |

## 2. Asset Filtering for Mobile
- Excluded 2.5+ GB of 4K photorealistic scanned `.blend` trees (`fir_tree_01_4k`, `pine_tree_01_4k`, `island_tree_03_4k`, `root_cluster_02_4k`, `tree_stump_01_4k`) and 26 MB `cliffside_4k.exr` to prevent VRAM exhaustion and art-style clashing.
- Used `MultiMeshInstance3D` for all grass layers and `free_on_finish = true` / bounded `MAX_ACTIVE_PUFFS = 6` for combat VFX.

## 3. Measurement Note
- Hardware tested: macOS headless CPU (Godot 4.8.stable). Real Android/iOS GPU FPS & memory profiling: **NOT TESTED** in this CLI environment.
