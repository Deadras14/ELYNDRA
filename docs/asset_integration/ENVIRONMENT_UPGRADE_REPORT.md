# ELYNDRA — Environment & Combat Visual Upgrade Report

## 1. Main Playable Scene (`res://scenes/world/forest_movement_test.tscn` / `scripts/world/forest_movement_test_runtime.gd`)
- **Ruins Sanctuary**: Replaced placeholder `stone_gateway.glb` with a multi-piece **Mossback Ruins** composition (`MossbackGateway` `MR_Gateway_Double.gltf`, `MossbackDais` `MR_Temple_Dais.gltf`, `MossbackColL` `MR_Column_Whole.gltf`, `MossbackColR` `MR_Column_Broken_Tall.gltf`, `MossbackColFallen` `MR_Column_Fallen.gltf`, `MossbackWallL/R` `MR_Wall_Short.gltf`) with open archway collision preserved.
- **Wind-Animated Grass**: Added `StylizedWindGrassMM` (`MultiMeshInstance3D`, 380 clumps on High Quality / 171 on Mobile Balanced) using `assets/models/vegetation/stylized_grass/grass.glb` + `shaders/stylized/elyndra_grass.gdshader`, keeping clear of path, stream, rune stone, and player spawn.
- **Water & Riverbed**: Uses `assets/shaders/water/stylized_water_cc0/stylized_water.gdshader` (with `water_normal_a.png` & `water_normal_b.png`) on High Quality and Renka's `toon_realist_water.gdshader` on Mobile Balanced, paired with Renka's `forest_riverbed.gdshader`.

## 2. Combat Test Arena (`res://scenes/combat/combat_test_arena.tscn` / `scenes/combat/combat_test_arena.gd`)
- Replaced procedural cover pillars with `MR_Column_Broken_Tall.gltf` and `MR_Column_Whole.gltf` (`RuinPillar_0/1/MossbackColumnMesh`) while preserving exact `StaticBody3D` cylinder colliders on layer `1`.
- Added Mossback Ruins backdrop (`MR_Gateway_Small.gltf`, `MR_Column_Fallen.gltf`, `MR_Alcove.gltf`) behind the Forest Scout.

## 3. Gameplay VFX Integration
- **Melee Swings & Impacts (`combat/feedback/combat_feedback.gd`)**: Spawns `SlashLiteVfx.tscn` on player light/heavy swings and `ImpactLiteVfx.tscn` on melee hits (`free_on_finish = true`).
- **Ember Bolt (`combat/abilities/ember_bolt_projectile.gd`)**: Attaches `assets/vfx/elemental_spells/fireball/fireball.tscn` (`ElementalFireballFX`).
- **Frost Pulse (`combat/abilities/frost_pulse_effect.gd`)**: Spawns `assets/vfx/elemental_spells/ice_impact/ice_impact.tscn` (`ElementalIceImpactFX`).
