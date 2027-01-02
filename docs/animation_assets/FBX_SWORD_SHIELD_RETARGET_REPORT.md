# ELYNDRA — Sword & Shield Casting / Power-Up Retarget Report

## 1. Pipeline Used
- **Blender Merge Script**: `blender/scripts/characters/merge_mixamo_library.py` (Blender `5.3.1`).
- **Exported Godot Library**: `assets/animations/mixamo/ELYNDRA_MIXAMO_LIB.glb` (`6,617.9 KB`, `66` total actions, `+Y Up`, NLA tracks exported, `mixamorig:Hips` horizontal XZ stripped).
- **Godot 4.8 Retargeting**: `assets/animations/mixamo/mixamo_humanoid_bonemap.tres` (`SkeletonProfileHumanoid`, `rename_bones = true`, `apply_node_transforms = true`, `normalize_position_tracks = true`).
- **Protagonist Integrity**: Neither `HERO_MALE` nor `HERO_FEMALE` meshes, materials, proportions, or rest poses were replaced or modified.

## 2. Clip Selection & Naming
| Suggested Role | Actual Library Clip Name | Godot Length | Loop | Recommended Future Phase 5 Use |
| --- | --- | --- | --- | --- |
| `SwordShield_Cast` | `mixamo/sword_and_shield_casting` | `2.97 s` | `LOOP_NONE` | Heavy channeled spell / sky-call cast |
| `SwordShield_Cast_Alt` | `mixamo/sword_and_shield_casting_2` | `1.03 s` | `LOOP_NONE` | Quick projectile / shield-pulse cast |
| `SwordShield_PowerUp` | `mixamo/sword_and_shield_power_up` | `2.38 s` | `LOOP_NONE` | Temporary ward / weapon buff activation |

## 3. Gameplay Integration Decision
Phase 5 spell/ability systems are **not implemented yet**. Per task instructions, no speculative ability framework or forced spell bindings were added. All three clips are pre-loaded into the `mixamo` `AnimationLibrary` on both protagonists at runtime by `PlayerAnimationController._attach_mixamo_library()` and are immediately addressable when Phase 5 abilities are built.
