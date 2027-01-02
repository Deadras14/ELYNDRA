# ELYNDRA — Phase 6 Pre-Implementation Audit

**Date:** 2027-01-02  
**Project Root:** `/Users/emerson/development/ELYNDRA`  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**3D Authoring:** Blender `5.3.1` (`2026-12-08`)  
**Target:** Android & iOS (Offline Single-Player)

---

## 1. Completed Earlier Phases Verified

| Phase | System / Assets | Status | Key Verified Paths |
| --- | --- | --- | --- |
| Phase 0 | Project foundation, `AGENTS.md`, `project.godot` | Complete | `project.godot`, `AGENTS.md` |
| Phase 1 | `HERO_MALE` & `HERO_FEMALE` rigged GLBs, stylized nature & ruins assets | Complete | `assets/characters/male/HERO_MALE_ANIMATED.glb`, `assets/characters/female/HERO_FEMALE_ANIMATED.glb`, `assets/environments/stylized_nature/`, `assets/models/ruins/mossback_ruins/` |
| Phase 2 | `PlayerController`, third-person `SpringArm3D` camera, `InteractableProp`, `MobileControls` | Complete | `scripts/player/player_controller.gd`, `scripts/world/interactable_prop.gd`, `scripts/ui/mobile_controls.gd` |
| Phase 3 | `PlayerAnimationController`, Mixamo humanoid retarget library (`66` clips) | Complete | `scripts/player/player_animation_controller.gd`, `assets/animations/mixamo/ELYNDRA_MIXAMO_LIB.glb` |
| Phase 4A/4B/4C | `HealthComponent`, `HitboxComponent`, `HurtboxComponent`, `PlayerCombatController`, `EnemyBase` (Forest Scout 9-state AI), `CombatHUD`, `CombatFeedback`, `CombatSFXBank` | Complete | `combat/`, `scenes/enemies/forest_scout.tscn`, `ui/combat/combat_hud.gd`, `scripts/audio/combat_sfx_bank.gd` |
| Phase 5 | `PlayerAbilityController` (`Ember Bolt`, `Frost Pulse`, `Aegis Ward`), stylized toon/grass/shield shaders | Complete | `combat/abilities/`, `shaders/stylized/` |

---

## 2. Existing Interaction, Save & UI Architecture

- **Interaction Framework:** `InteractableProp` (`scripts/world/interactable_prop.gd`) extends `Area3D`, registers in group `"interactable"`, uses `collision_layer = 2`, `monitorable = true`, and exposes `get_interaction_prompt() -> String` and `interact(player: Node) -> String`. `PlayerController` detects overlapping `"interactable"` areas via `InteractionDetector` (`collision_mask = 2`, sphere radius `1.5m`), selects the closest target, emits `interaction_target_changed(prompt)` and `interacted(target, message)`, and triggers via keyboard `[E]` or the MobileControls `Inspect` button.
  - **Phase 6 Integration:** Subclass `InteractableProp` for Lore Tablet, Shrine Mechanism, Collectible Relic, Ancient Gate, and Arrival Waystone — no parallel interaction system.
- **Save / Checkpoint & Inventory Architecture:** No persistent disk save/load system or full item inventory exists yet (the Bag/Gear drawer in `CombatHUD` is currently a static preview drawer).
  - **Phase 6 Policy:** Do not invent a disk save format or full inventory system. Use isolated scene-local session state (`VerdantReach` runtime) for checkpoint respawn, relic collection, and shrine/gate state, and document the clean handoff points for a future Save System phase.
- **UI & Mobile Controls:** `CombatHUD` (`ui/combat/combat_hud.gd`) and `MobileControls` (`scripts/ui/mobile_controls.gd`) are already verified on `forest_movement_test.tscn` and `combat_test_arena.tscn`. Phase 6 will extend `CombatHUD` cleanly for the dismissible Lore Panel and subtle region title banner without overlapping mobile movement, dodge, or skill buttons.

---

## 3. Baseline Validation (Pre-Phase 6)

- Git HEAD before Phase 6: `687d2a4` (clean working tree).
- `tests/ui/test_all_buttons.gd`: `PASS (0 failure(s))`, exit code `0`.
- `tests/test_phase2_controller.gd`: `PASS`, exit code `0`.
- `scenes/world/forest_movement_test.tscn` & `scenes/combat/combat_test_arena.tscn`: exit code `0`, `0` script warnings/errors (only standard macOS headless sandbox logs for `user://logs/godot.log` and `get_system_ca_certificates`).

---

## 4. Reusable Assets & New Blender 5.3.1 Asset Needs

- **Reused:** Mossback Ruins CC0 (`MR_Temple_Platform`, `MR_Temple_Stair`, `MR_Temple_Dais`, `MR_Gateway_Double`, `MR_Gateway_Small`, `MR_Alcove`, `MR_Column_*`, `MR_Wall_*`), Stylized Nature trees/rocks/bushes/ferns/flowers, Stylized Grass `MultiMeshInstance3D` (`elyndra_grass.gdshader`), CC0/Renka Water shaders, `forest_ground.gdshader`, `forest_riverbed.gdshader`, `FOREST_SCOUT.glb`.
- **New Original Blender 5.3.1 Assets to Author:**
  1. `blender/environments/verdant_reach/VERDANT_LORE_TABLET.blend` → `assets/environments/verdant_reach/VERDANT_LORE_TABLET.glb`
  2. `blender/environments/verdant_reach/VERDANT_SHRINE_SEAL.blend` → `assets/environments/verdant_reach/VERDANT_SHRINE_SEAL.glb`
  3. `blender/environments/verdant_reach/VERDANT_RELIC_PEDESTAL.blend` → `assets/environments/verdant_reach/VERDANT_RELIC_PEDESTAL.glb`
  4. `blender/environments/verdant_reach/VERDANT_ANCIENT_GATE.blend` → `assets/environments/verdant_reach/VERDANT_ANCIENT_GATE.glb`
