# ELYNDRA — Action Combat System Audit (`ELYNDRA_COMBAT_AUDIT.md`)

**Date:** 2027-01-02  
**Project:** ELYNDRA — Echoes of the Forgotten Realm (`/Users/emerson/development/ELYNDRA`)  
**Engine:** Godot 4.8 (`4.8.stable.official.6b1d9928d`)  
**Baseline Commit:** `ee3d417` (Phases 0–9 complete & verified)

---

## 1. Existing Combat, Weapon & Animation Systems Inspected
| Component | File | Current Capability |
|---|---|---|
| Player Combat Controller | `combat/player/player_combat_controller.gd` | 6-state machine (`IDLE`, `STARTUP`, `ACTIVE`, `RECOVERY`, `BLOCKING`, `DODGING`), 3-hit light combo (`light_1..3`), heavy attack (`heavy_1`), blocking (`70%` reduction), dodge i-frames (`0.20s`) |
| Hit/Hurt & Health | `combat/components/hitbox_component.gd`, `hurtbox_component.gd`, `health_component.gd`, `combat/data/damage_info.gd`, `attack_definition.gd` | Collision-based Area3D hitboxes/hurtboxes (Layers 3–5), self-hit prevention, per-swing hit deduplication |
| Weapon & Equipment | `scripts/weapons/dragon_sword.gd`, `weapon_attachment_helper.gd`, `CharacterProfileStore` | Equipped Dragon Sword (`LOD0–LOD3`) attached to right hand (`HERO_MALE` & `HERO_FEMALE`) |
| Combat Animations | `assets/animations/mixamo/ELYNDRA_MIXAMO_LIB.glb` (84 clips) | Verified `sword_and_shield_slash`, `slash_2..5`, `attack`, `attack_2..4`, `block`, `block_idle`, `impact`, `death`, `jump_attack`, `standing_melee_attack_360_low` |
| Feedback & Audio | `combat/feedback/combat_feedback.gd`, `combat_sfx_bank.gd` | Hit-stop, trauma camera shake (`h_offset`/`v_offset`), hit-flash, KromaFX/Vulnalux/Cinelux VFX |
| Enemies | `combat/enemies/enemy_base.gd`, `forest_scout.gd`, `goblin_skirmisher.gd`, `stone_sentinel.gd`, `blue_slime.gd`, `infernal_demon_lord_boss.gd` | 9-state enemy AI with Hurt/Stagger/Defeat reactions |

## 2. Gaps Identified for Phase 10
1. **Weapon-Style Resource Configuration**: Need `WeaponStyleData` (`Resource`) so combat parameters (damage, speed, parry window, block efficiency, stamina costs) scale from equipped weapon category cleanly.
2. **Charged Attacks**: Need `CHARGING` state with configurable min/max charge duration, damage scaling (`1.2x–2.0x`), single stamina deduction, and safe cancel.
3. **Timed Parrying, Perfect Dodge & Counterattacks**: Need parry window (`0.24s`) and perfect-dodge window (`0.22s`) in `HurtboxComponent`/`PlayerCombatController` that negate damage, open a `counter_window`, and unlock `counter_1` (`standing_melee_attack_360_low`).
4. **Aerial Combat**: Need airborne `aerial_1` (`jump_attack`) with 1-per-jump guard and clean landing recovery.
5. **Third-Person Lock-On Targeting**: Need `LockOnController` with range/LOS validation, target switching, auto-release on death/out-of-range, 3D reticle, and smooth camera yaw tracking.
6. **Missing Weapon Models Note**: Only the Dragon Sword 3D model is currently authored; `greatsword`, `dual_blades`, `spear`, `bow`, and `magic_staff` styles are supported cleanly as data-driven `WeaponStyleData` extension points without adding placeholder meshes.
