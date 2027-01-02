# ELYNDRA — Sword & Shield Casting / Power-Up FBX Audit

**Project Root**: `/Users/emerson/development/ELYNDRA`  
**Engine**: Godot `4.8.stable` | **3D Tool**: Blender `5.3.1`  
**Status**: `PARTIAL` (2 of 3 exact requested filenames found; `sword and shield casting (2).fbx` found in place of `Sword And Shield Casting (1).fbx`; all 3 clips retargeted and verified; Phase 5 abilities not yet implemented so gameplay casting hooks are deferred).

## 1. Source File Accessibility Check
| Requested Filename | Status | Actual Path in Project | Size (Bytes) |
| --- | --- | --- | --- |
| `Sword And Shield Casting.fbx` | FOUND | `assets/animations/mixamo/combat/sword and shield casting.fbx` | `635,025` |
| `Sword And Shield Casting (1).fbx` | NOT FOUND BY EXACT NAME | `assets/animations/mixamo/combat/sword and shield casting (2).fbx` *(from Pro Sword and Shield Pack)* | `456,785` |
| `Sword And Shield Power Up.fbx` | FOUND | `assets/animations/mixamo/combat/sword and shield power up.fbx` | `562,337` |

Original FBX files were preserved untouched inside `assets/animations/mixamo/combat/`.

## 2. Blender 5.3.1 Technical Inspection
All three FBXs are **animation-only** (`MESHES: 0`), authored at `60 FPS`, with a `65`-bone Mixamo humanoid skeleton (`Armature`, root `mixamorig:Hips`):

| File | Action Name | Frames | Duration | Motion Summary |
| --- | --- | --- | --- | --- |
| `sword and shield casting.fbx` | `Armature\|mixamo.com\|Layer0` | `1..178` | `2.95 s` | **Overhead right-hand cast:** `RightHand.z` lifts `0.940 → 1.739 m`, hips dip `0.881 → 0.812 m`, left hand braces forward (`-0.548 m`). |
| `sword and shield casting (2).fbx` | `Armature\|mixamo.com\|Layer0` | `1..62` | `1.02 s` | **Fast shield/left-hand forward cast:** Distinct from clip 1 — `LeftHand.y` thrusts `-0.407 → -0.780 m`, `z` rises `1.023 → 1.299 m`; `RightHand` pulls back. |
| `sword and shield power up.fbx` | `Armature\|mixamo.com\|Layer0` | `1..143` | `2.37 s` | **Stationary buff / stance power-up:** Lateral weight shift (`Hips.x -0.008 → -0.113 m`), `Hips.z` rises `0.881 → 0.942 m`, right hand draws low (`0.769 m`). |

## 3. Target Protagonist Rigs & Equipment Check
- **`HERO_MALE`**: `assets/characters/male/HERO_MALE_ANIMATED.glb` (`215` bones, retargeted via `vrm_humanoid_bonemap.tres` → standard Godot humanoid bone names).
- **`HERO_FEMALE`**: `assets/characters/female/HERO_FEMALE_ANIMATED.glb` (`311` bones, retargeted via `vrm_humanoid_bonemap.tres` → identical standard Godot humanoid bone names).
- **Equipment**: No sword or shield mesh is currently attached to either protagonist rig; no weapon meshes were added in this task.
