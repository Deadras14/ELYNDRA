# ELYNDRA — ANIMATION LIBRARY

All 14 clips are authored in Blender 5.3.1 at **30 FPS**, in-place (root motion owned by `CharacterBody3D`), sharing identical `J_Bip_*` bone tracks across both protagonists.

- **Male:** `blender/characters/male/HERO_MALE_ANIMATIONS.blend` → `assets/characters/male/HERO_MALE_ANIMATED.glb` (11.97 MB, 61 tracks/clip)
- **Female:** `blender/characters/female/HERO_FEMALE_ANIMATIONS.blend` → `assets/characters/female/HERO_FEMALE_ANIMATED.glb` (14.75 MB, 84 tracks/clip)

| # | Clip Name | Duration | Loop | Category | `AnimationTree` State | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `Idle` | 2.03s | Yes | Core | `Locomotion` (0.0 m/s) | Arms tucked 78°, elbows 14°, relaxed 24° finger curl |
| 2 | `Walk` | 0.97s | Yes | Core | `Locomotion` (2.4 m/s) | Subtle stride, 15°–25° elbow swing, 26° finger curl |
| 3 | `Run` | 0.70s | Yes | Core | `Locomotion` (5.2 m/s) | 12° forward lean, 68° rear knee bend, 58° running fist |
| 4 | `Sprint` | 0.57s | Yes | Core | `Locomotion` (8.2 m/s) | 17° forward lean, 80° rear knee bend, 68° sprint fist |
| 5 | `Jump` | 0.53s | No | Core | `Jump` | Takeoff tuck |
| 6 | `Fall` | 0.83s | Yes | Core | `Fall` | Mid-air fall loop |
| 7 | `ANIM_LAND_SOFT` | 0.43s | No | Landing | `Land` | Auto `Fall -> Land -> Locomotion` on floor contact |
| 8 | `ANIM_DODGE_FORWARD` | 0.63s | No | Dodge | `DodgeForward` | Triggered via `Ctrl` / mobile `Dodge` button |
| 9 | `ANIM_DODGE_LEFT` | 0.50s | No | Dodge | `DodgeLeft` | Lateral quick-step left |
| 10 | `ANIM_DODGE_RIGHT` | 0.50s | No | Dodge | `DodgeRight` | Lateral quick-step right |
| 11 | `ANIM_CLIMB_IDLE` | 1.03s | Yes | Prototype | `ClimbIdle` | Animation-only prototype (no climb physics yet) |
| 12 | `ANIM_CLIMB_UP` | 1.23s | Yes | Prototype | `ClimbUp` | Animation-only prototype (no climb physics yet) |
| 13 | `ANIM_SWIM_IDLE` | 1.03s | Yes | Prototype | `SwimIdle` | Animation-only prototype (no swim physics yet) |
| 14 | `ANIM_SWIM_FORWARD` | 1.17s | Yes | Prototype | `SwimForward` | Animation-only prototype (no swim physics yet) |

## Authoring Scripts
- `blender/scripts/characters/validate_rig_actions.py` — Read-only rig spec generator (`documentation/CHARACTER_RIG_SPEC.md`)
- `blender/scripts/characters/create_locomotion_actions.py` — Core 6 locomotion clips (arm drop, forearm roll, wrist follow-through, finger curl)
- `blender/scripts/characters/create_traversal_actions.py` — Traversal & landing clips appended cleanly to NLA tracks
