# ELYNDRA — Asset Usage Verification Matrix

| Asset Pack | Imported | Used in Gameplay Scene | Runtime Proof (Scene / Node / Script) | Optimization |
| --- | --- | --- | --- | --- |
| Mossback Ruins CC0 | Yes | **Yes** | `forest_movement_test.tscn` (`MossbackGateway`, `MossbackDais`, `MossbackColL/R`, `MossbackColFallen`, `MossbackWallL/R`); `combat_test_arena.tscn` (`RuinPillar_0/MossbackColumnMesh`, `MR_Gateway_Small`) | Simple box/cylinder colliders; non-collidable decorative pieces |
| Renka Forest Water | Yes (existing) | **Yes** | `forest_movement_test.tscn` (`ForestRiverbed` + `ForestStreamWater` mobile fallback) | Used as zero-depth-read Mobile Balanced water |
| Stylized Water CC0 | Yes | **Yes** | `forest_movement_test.tscn` (`ForestStreamWater` High Quality shader + `water_normal_a/b.png`) | Disabled on Mobile Balanced in favor of lighter water |
| Stylized Grass Meshes | Yes | **Yes** | `forest_movement_test.tscn` (`StylizedWindGrassMM` `MultiMeshInstance3D`, 380 instances) | MultiMesh, shadows off, `visibility_range_end = 42m`, 45% on Mobile |
| Stylized Grass Shader | Yes | Reference / paired | `assets/models/vegetation/stylized_grass/stylized_grass.gdshader` (runtime uses wind-capable `shaders/stylized/elyndra_grass.gdshader`) | Zero fragment branching |
| BoTW Toon Shader | Reference only | No (superseded) | `assets/source/shaders/botw_toon/` — Godot 3 `.shader` syntax (`hint_albedo`); runtime uses Godot 4.8 `shaders/stylized/elyndra_toon.gdshader` | Godot 4.8 native spatial shader |
| Elemental Spells VFX+SFX | Yes | **Yes** | `EmberBoltProjectile` (`ElementalFireballFX` `fireball.tscn`), `FrostPulseEffect` (`ElementalIceImpactFX` `ice_impact.tscn`) | Auto-free, headless audio muted |
| Anime Slash Impact VFX | Yes | **Yes** | `CombatFeedback` (`SlashLiteVfx.tscn` on melee swing, `ImpactLiteVfx.tscn` on melee hit) | `free_on_finish = true`, capped by `MAX_ACTIVE_PUFFS` |
| Sword & Shield Cast FBXs | Yes (prior) | **Yes** | `ELYNDRA_MIXAMO_LIB.glb` → `PlayerAnimationController` (`cast_fast`, `cast_heavy`, `power_up`) | Retargeted humanoid, `0.0000m` Hips XZ drift |
| Archive.zip | Not found | No | Not present in `~/Downloads` | N/A |
| 4K Poly Haven / ambientCG | Excluded | No | Missing bundled LICENSE text + 4K photoreal scan weight (2.5+ GB) | Excluded to protect mobile VRAM & style cohesion |
