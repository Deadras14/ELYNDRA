# ELYNDRA — PHASE TRACKER

## Phase 0: Project Setup & Character Source Verification
- **Status:** ✅ COMPLETE
- **Deliverables:**
  - Verified real rigged protagonists exist at `blender/characters/male/HERO_MALE.glb` (10.9 MB, 215 bones) and `blender/characters/female/HERO_FEMALE.glb` (13.3 MB, 311 bones).
  - Note: `assets/characters/*/HERO_*.glb` were earlier blockout primitives (393 KB / 358 KB); Phase 2 switches runtime loading to the real rigged GLBs in `blender/characters/` without modifying or deleting any source files.

## Phase 1: Toon Shader, Character Roster & Modular Environment Kit
- **Status:** ✅ COMPLETE (repaired & verified)
- **Deliverables:**
  - Valid Godot 4.8 spatial cel shader at `assets/shaders/toon_character.gdshader`
  - Recursive shader applier at `scripts/apply_toon_shader.gd` preserving `BaseMaterial3D` albedo textures
  - 16 modular Forgotten Forest GLBs in `assets/environments/forgotten_forest/`
  - 4 minimal Godot 4.8 `.tscn` preview scenes with runtime `.gd` scripts (`hero_male_preview.tscn`, `hero_female_preview.tscn`, `character_roster_preview.tscn`, `forgotten_forest_entrance_preview.tscn`)
  - All 4 scenes verified with `--headless --quit --scene` and `--import` (zero errors)

## Phase 2: Reusable Third-Person Controller & Forest Movement Test
- **Status:** ✅ COMPLETE (not proceeding to Phase 3 automatically)
- **Deliverables:**
  - `scripts/player/hero_animation_builder.gd` — Procedural `AnimationLibrary` (`idle`, `walk`, `run`, `sprint`, `jump`, `fall`, `land`) and `AnimationNodeStateMachine` `AnimationTree` targeting the shared 53 `J_Bip_*` humanoid bones on both protagonists
  - `scripts/player/player_controller.gd` — Single reusable `CharacterBody3D` controller supporting both `HERO_MALE` and `HERO_FEMALE`, camera-relative movement, walk/run/sprint/jump/fall/land with coyote time & jump buffer, `SpringArm3D` camera with collision, `AnimationTree` state playback, contextual `Area3D` interaction detection, and unified keyboard/mouse + touch input API
  - `scenes/player/player.tscn` — Reusable minimal `CharacterBody3D` scene
  - `scripts/ui/mobile_controls.gd` — Responsive touchscreen HUD (virtual thumbstick, right-side touch-look drag, Jump/Sprint/Inspect/Swap Hero buttons, status label)
  - `scripts/world/interactable_prop.gd` — Reusable contextual `Area3D` interactable prop (`interactable` group)
  - `scripts/world/forest_movement_test_runtime.gd` + `scenes/world/forest_movement_test.tscn` — Playable Forgotten Forest test arena with solid ground/platform/wall/pillar/rock collisions, `MultiMeshInstance3D` bushes, 3 interactables, and `Player` + `MobileControls`
  - `project.godot` updated: `run/main_scene="res://scenes/world/forest_movement_test.tscn"`
  - Automated headless test (`tests/test_phase2_controller.gd`): **PASS** (exit code 0, zero animation warnings)
- **Note:** `ELYNDRA_PHASE2_THIRD_PERSON_CONTROLLER_PROMPT.md` was not present in the project root, so Phase 2 was implemented directly from the user's 14 requirements. Procedural `J_Bip_*` animations are used locally (0 external downloads) and can be swapped with baked Blender/Mixamo clips later without changing `PlayerController`.

## Phase 3A & 3B: Animated Characters, AnimationTree & Animation Lab
- **Status:** ✅ COMPLETE
- **Deliverables:**
  - `documentation/CHARACTER_RIG_SPEC.md` (verified identical 53 `J_Bip_*` bones & hierarchy)
  - `blender/scripts/characters/validate_rig_actions.py` & `create_locomotion_actions.py`
  - `assets/characters/male/HERO_MALE_ANIMATED.glb` (11.12 MB, 6 clips) & `assets/characters/female/HERO_FEMALE_ANIMATED.glb` (13.64 MB, 6 clips)
  - `scripts/player/player_animation_controller.gd` (`AnimationTree` + `BlendSpace1D` + hysteresis)
  - `scripts/player/player_animation_events.gd` (decoupled event hooks)
  - `scenes/player/animation_lab.tscn` & `scripts/player/animation_lab.gd`
  - `documentation/PHASE3_ANIMATION_REPORT.md`
  - Verified zero warnings/errors in `--import`, `animation_lab.tscn`, `forest_movement_test.tscn`, and `tests/test_phase2_controller.gd`

## Phase 3C: Traversal Animation Prototypes & Final Phase 3 Gate
- **Status:** ✅ COMPLETE (stopped before Phase 4)
- **Deliverables:**
  - `blender/scripts/characters/create_traversal_actions.py` — Appended 8 clips (`ANIM_LAND_SOFT`, `ANIM_DODGE_FORWARD/LEFT/RIGHT`, `ANIM_CLIMB_IDLE/UP`, `ANIM_SWIM_IDLE/FORWARD`) → **14 total clips** on both `HERO_MALE_ANIMATED.glb` (11.97 MB) & `HERO_FEMALE_ANIMATED.glb` (14.75 MB)
  - Extended `PlayerAnimationController` with `Land` (auto `Fall -> Land -> Locomotion`), `DodgeForward/Left/Right` (`Ctrl` / mobile `Dodge` button), and animation-only prototype states `ClimbIdle/Up` & `SwimIdle/Forward`
  - Updated `animation_lab.gd` loop flags for one-shot landing/dodge clips
  - `tests/player/test_animation_assets.gd` — **PASS** (14/14 clips verified on both GLBs)
  - `documentation/ANIMATION_LIBRARY.md` & finalized `documentation/PHASE3_ANIMATION_REPORT.md`

## Phase 4: Combat Foundation, Forest Scout AI, Feedback & Tests
- **Status:** ✅ COMPLETE (stopped before Phase 5)
- **Deliverables:**
  - **Phase 4A (Combat Core):** `combat/components/health_component.gd`, `hurtbox_component.gd`, `hitbox_component.gd`, `combat/data/damage_info.gd`, `attack_definition.gd`, `combat/player/player_combat_controller.gd`
  - **Phase 4B (Forest Scout & 9-State AI):**
    - Blender 5.3.1 asset `blender/scripts/enemies/build_forest_scout.py` → `assets/enemies/forest_scout/FOREST_SCOUT.glb` (13 bones, 2,392 tris, 4 materials, 3×`512×512` packed textures, 8 NLA animations incl. `ANIM_ALERT`; `documentation/FOREST_SCOUT_SPEC.md`, `scenes/enemies/forest_scout_preview.tscn`, `tests/enemies/test_forest_scout_asset.gd` **PASS**)
    - `combat/enemies/enemy_base.gd`, `enemy_state.gd`, `enemy_state_machine.gd` + 9 states in `combat/enemies/enemy_states/`
    - `scenes/enemies/forest_scout.tscn`, `scenes/combat/combat_test_arena.tscn`, `scenes/combat/combat_test_arena.gd`, `ui/combat/combat_hud.gd`
    - **Phase 4B-3 (Polish & Stagger):** Bounded `hurt_cooldown = 0.65s` (no stun-lock), active `attack` hyper-armor, `preferred_attack_distance = 1.95m` + `0.45m` hysteresis, facing tolerance (`dot >= 0.55`), telegraph cancel (`1.65×`), LOS guard on `HitboxComponent`, throttled nav target updates, and lazy `DebugRanges` visuals (`tests/enemies/test_phase4b3_polish.gd` **PASS**)
  - **Phase 4C (Feedback, Tests & Docs):**
    - `combat/feedback/combat_feedback.gd` — hit-stop (`0.04s`/`0.08s`, `ignore_time_scale` + `_busy` guard), `FastNoiseLite` trauma camera shake (with `camera_shake_enabled` toggle), bounded self-cleaning impact puffs (`MAX_ACTIVE_PUFFS = 6`), and 7 combat audio event hook signals
    - `tests/combat/test_phase4_combat.gd` — **PASS (0 failure(s))** across Health/Damage, Hitbox/Hurtbox, Player Combat (`HERO_MALE` & `HERO_FEMALE`), Forest Scout 9-state AI, and 4-enemy stress + hit-stop recovery
    - `documentation/COMBAT_SYSTEM_SPEC.md` — architecture, InputMap, collision layers/masks, attack data, cancel rules, and Mermaid AI state diagram
  - **Also completed in this cycle:** Mixamo batch import & `SkeletonProfileHumanoid` retargeting (`assets/animations/mixamo/ELYNDRA_MIXAMO_LIB.glb`, 10 clips wired, 0.000m Hips XZ drift) + dodge/jump sync polish + prop convex/trunk collisions

## Phase 5: Player Skills, Magic Abilities & Elemental Combat
- **Status:** ✅ COMPLETE (headless verified; visual/device QA pending)
- **Deliverables:**
  - `combat/abilities/`: `ability_definition.gd`, `player_ability_controller.gd`, `ember_bolt_projectile.gd`, `frost_pulse_effect.gd`, `aegis_ward_effect.gd`
  - **Abilities:** `Ember Bolt` (`[1]`, fire projectile, `22.0` dmg), `Frost Pulse` (`[2]`, radial `4.5m`, `16.0` dmg + reversible `45%` slow), `Aegis Ward` (`[3]`, `55%` damage reduction, `4.0s`)
  - Minimal hooks in `hurtbox_component.gd` (`external_damage_reduction`), `enemy_base.gd` (`apply_slow()`), `player_animation_controller.gd` (`cast_fast`, `cast_heavy`, `power_up`), `player_controller.gd`, and `ui/combat/combat_hud.gd` (`AbilityBar`)
  - `tests/abilities/test_phase5_abilities.gd` — **PASS (0 failure(s))**, `tests/combat/test_phase4_combat.gd` — **PASS (0 failure(s))**
  - Docs: `docs/phase5/PHASE5_{AUDIT,IMPLEMENTATION,CONTROLS,TEST_REPORT,ASSET_REGISTER}.md`
