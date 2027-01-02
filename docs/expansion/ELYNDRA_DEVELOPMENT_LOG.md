# ELYNDRA — Development Log

## 2027-01-02 — Phase 0: Project Audit & Architecture Baseline
- Audited full ELYNDRA project at commit `4f0ba12` (126 `.gd` scripts, 32 `.tscn` scenes, 66 `.glb` models, 18 `.blend` sources, 7 VFX addons).
- Verified all 4 core playable scenes (`main_menu.tscn`, `character_select.tscn`, `verdant_reach.tscn`, `hollowlight_sanctum.tscn`) pass Godot 4.8 headless validation with exit code `0` and zero script errors.
- Created `EXISTING_SYSTEMS_REPORT.md`, `ELYNDRA_MASTER_ROADMAP.md`, `ELYNDRA_DEVELOPMENT_LOG.md`, `ELYNDRA_FEATURE_STATUS.md`, and `ELYNDRA_BUG_TRACKER.md`.
- Ready to proceed sequentially starting with **Phase 1 (Advanced Character Movement)** & **Phase 2 (Swimming)**.

## 2027-01-02 — Phase 1: Advanced Character Movement System
- Extracted & retargeted 4 new directional dodge Mixamo FBX clips (`standing_dodge_forward`, `standing_dodge_backward`, `standing_dodge_left`, `standing_dodge_right`) into `ELYNDRA_MIXAMO_LIB.glb` (75 total Mixamo clips).
- Created reusable `StaminaComponent` (`scripts/player/stamina_component.gd`) wired to sprint drain, exhaustion hysteresis, dodge cost, regeneration delay, and a new amber stamina bar in `CombatHUD`.
- Implemented Crouch/Stealth (`KEY_CTRL`) in `PlayerController` with capsule resize (`1.75m <-> 1.12m`), overhead ceiling clearance raycast, and `CrouchIdle`/`CrouchWalk` animations.
- Verified via `test_phase1_advanced_movement.gd`, `test_phase4_combat.gd`, and `test_all_buttons.gd`.
