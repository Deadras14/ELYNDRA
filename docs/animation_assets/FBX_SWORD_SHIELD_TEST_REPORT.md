# ELYNDRA — Sword & Shield Casting / Power-Up Test Report

**Test Script**: `tests/player/test_sword_shield_cast_clips.gd`  
**Command**: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/emerson/development/ELYNDRA --script res://tests/player/test_sword_shield_cast_clips.gd`  
**Result**: **`SWORD_SHIELD_CAST_TEST: PASS (0 failure(s))`** (exit code `0`)

## Measured Full-Body Retarget Playback
| Protagonist | Clip | Duration | `Hips` XZ Drift | `RightHand` Y Lift | `LeftHand` Z Travel | Foot ΔY vs Idle |
| --- | --- | --- | --- | --- | --- | --- |
| `HERO_MALE` | `mixamo/sword_and_shield_casting` | `2.97 s` | `0.0000 m` | `1.162 m` | `0.648 m` | `-0.045 m` |
| `HERO_MALE` | `mixamo/sword_and_shield_casting_2` | `1.03 s` | `0.0000 m` | `0.079 m` | `0.264 m` | `-0.054 m` |
| `HERO_MALE` | `mixamo/sword_and_shield_power_up` | `2.38 s` | `0.0000 m` | `0.533 m` | `0.103 m` | `-0.076 m` |
| `HERO_FEMALE` | `mixamo/sword_and_shield_casting` | `2.97 s` | `0.0000 m` | `0.976 m` | `0.536 m` | `-0.040 m` |
| `HERO_FEMALE` | `mixamo/sword_and_shield_casting_2` | `1.03 s` | `0.0000 m` | `0.063 m` | `0.227 m` | `-0.048 m` |
| `HERO_FEMALE` | `mixamo/sword_and_shield_power_up` | `2.38 s` | `0.0000 m` | `0.456 m` | `0.087 m` | `-0.070 m` |

## Known Limitations / Follow-Up
- **Filename note**: `Sword And Shield Casting (1).fbx` was not found by that exact filename; `sword and shield casting (2).fbx` (distinct quick forward cast) from the pack was inspected and verified instead. If `(1)` is a separate file only on your desktop/ChatGPT attachment, copy it to `ELYNDRA/assets/source/animations/incoming/` for separate inspection.
- **Foot planting**: Slight negative foot ΔY (`-0.040` to `-0.076 m`) occurs during crouched bends; apply `PlayerAnimationController._plant_clip_feet()` when wiring them into Phase 5 abilities.
- **Visual/device checks**: Interactive Godot viewport visual QA and Android/iOS physical device testing were **not** performed in this CLI run.
