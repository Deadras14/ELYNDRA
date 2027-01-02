# ELYNDRA — Bug Tracker

## Open Bugs
- None (0 script errors across all 4 core scenes at commit `4f0ba12`).

## Known Non-Blocking Environment Logs
- macOS sandboxed headless Godot prints `user://logs/godot.log`, `get_system_ca_certificates`, and 1 dummy-renderer `DummyShaderE` RID leak at headless exit (environment-only; not present in windowed Metal 4.0 GPU runs).

## Recently Resolved Bugs
- **Camera snapping behind hero hair on attack/skill** (`d364b1e`): Fixed `CombatFeedback` to shake via `Camera3D.h_offset`/`v_offset` instead of overwriting `SpringArm3D` child `position.z`.
- **`HealthComponent.reset_full()` nonexistent function** (`53d15a4`): Implemented `reset_full()` cleanly in `HealthComponent`.
- **LoadingScreen transitioning before reaching 100%** (`66111e5`): Added smooth 100% completion + fade-out hold before `change_scene_to_packed()`.
- **Crystal Pool placement overlapping Warden's Overlook climb base** (Phase 2): Relocated Crystal Pool swim/dive basin to northern Whispering Brook (`-15.5, -16.0`) and synced `water_floor_y` to `_sample_height(-15.5, -16.0)` so climbing and swimming stay cleanly separated.
- **Duplicate lore signal emission on hidden notes** (Phase 3): Fixed `_spawn_lore_note()` to display `CombatHUD.show_lore_panel()` directly after recording `lore_id` so each lore discovery emits `lore_discovered` exactly once.
- **`CompassHUD.get_heading_degrees()` stale before first `_process` frame** (Phase 4): Extracted `_update_heading()` and called it on both `_process()` and `get_heading_degrees()` so heading queries are always live.
- **`InteractableProp` shadowing `Area3D.priority` & `HurtboxComponent` wiring in `DestructibleProp3D`** (Phase 5): Renamed to `interact_priority` and assigned `HurtboxComponent.team/owner_node/health_component` directly with `DamageInfo.create()`.
- **VFX `global_position` set before `add_child()` in Echo Pulse / Rift Step** (Phase 6): Reordered `add_child()` before setting `global_position` to eliminate `!is_inside_tree()` warnings.
- **`MirrorBeamPuzzle` initial 45° angle already reflecting toward receiver** (Phase 7): Changed initial misaligned angle to `135°` (reflects South) so exactly 2 × 45° rotations (`225°`) focus the beam North into the crystal receiver.
- **Local variable name collision (`d_vb`) in `CombatHUD`** (Phase 8): Renamed dialogue container variable to `dlg_vb` so `CombatHUD` compiles cleanly with zero warnings.
- **Phase 9 clean first-pass verification**: Zero new bugs or warnings introduced across `WorldTimeManager`, `NPCProfileData`, `QuestNPC`, `DialogueManager`, and `VerdantReachRuntime`.
- **`LockOnController` querying `"enemy"` instead of `"enemies"` group** (Phase 10): Aligned to `EnemyBase`'s actual `"enemies"` group so Lock-On acquires all live enemies cleanly.
- **`HealthComponent` ratio calculation & investigation AI throttling** (Phase 11): Replaced nonexistent `get_health_ratio()` call in `EnemyBase._on_damaged()` with `health.current_health / maxf(health.max_health, 1.0)` and exempted active investigation targets from far-distance AI throttling so investigate->search->patrol transitions complete responsively.
- **Typed `Array[Dictionary]` inventory push in `QuestNPC.purchase_shop_item()`** (Realistic 3D NPCs): Appended structured `{id, name, qty, category}` Dictionary entries with stacking instead of raw `String` IDs to match `CharacterProfileStore`'s inventory schema cleanly.
- **Unnatural Male Hero animation in Character Selection** (`character_select.gd`): Replaced shared gameplay `PlayerAnimationController` with dedicated `MaleHeroSelectionController` (8 rest-pose-relative animations, zero foot slide / sword clip), exclusive `MALE_HERO_SELECTION_VFX`, and isolated `FemaleHeroSelectionController`.
- **Male Hero T-Pose in Character Selection** (`male_hero_selection_controller.gd`): Replaced procedural Euler Z arm offsets (which rotated horizontally on `SkeletonProfileHumanoid` `LeftShoulder`/`RightShoulder` axes, leaving hands at `1.74m`) with real retargeted humanoid mocap clips from `ELYNDRA_MIXAMO_LIB.glb` (verified natural hand drop `0.42m` below shoulders at `1.25m`/`1.27m`) + live curved `ImmediateMesh` sword swing trail.
- **Male Hero Foot Sliding in Character Selection** (`male_hero_selection_controller.gd`): Locked lower-body tracks (`Root`, `Hips`, `Left/Right UpperLeg/LowerLeg/Foot/Toes`) to the canonical grounded frame-0 stance of `breathing_idle` across all 8 `MALE_SELECTION_*` animations, reducing measured foot drift from `0.101m–0.199m` to **`0.0000m`**.
- **Unnatural NPC Arm Swing, Stationary Patrol Pause & World Loading Gray Screen** (`rig_and_animate_npcs.py`, `quest_npc.gd`, `world_loading_manager.gd`, `loading_screen.gd`): Converted NPC Blender keyframes to world-space sagittal rotations for natural opposite arm-leg swing; added velocity-synchronized NPC animations, role wandering & immediate patrol start; replaced premature `change_scene_to_packed()` with `WorldLoadingManager`'s 7-stage readiness gate & 2-frame render warmup behind `LoadingScreen`.
- **Gameplay HUD/Buttons Bleed-Through During Loading & NPC Ghosting Through Solid Objects** (`loading_screen.gd`, `world_loading_manager.gd`, `quest_npc.gd`): Placed `LoadingScreen` on top-level `CanvasLayer` (`layer = 128`) and suppressed all world `CanvasLayer` HUDs until `reveal_world_ui()` on completion; added solid `NPCBodyCollider` (`StaticBody3D`) and dual-height `PhysicsDirectSpaceState3D` obstacle raycast + tangent detouring so NPCs never pass through walls, buildings, rocks, or trees.
