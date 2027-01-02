# ELYNDRA — Enemy AI & Creature Behavior Audit (Phase 11)

**Project**: ELYNDRA — Echoes of the Forgotten Realm  
**Engine**: Godot 4.8 (`4.8.stable.official.6b1d9928d`)  
**Scope**: Pre-implementation audit of existing enemy architecture prior to Phase 11 upgrades.

---

## 1. Existing Enemy Types & Scenes

| Enemy Class | Script | Model Asset | Base HP | Role |
|---|---|---|---|---|
| `EnemyBase` (Forest Scout) | `combat/enemies/enemy_base.gd` | `res://assets/enemies/forest_scout/FOREST_SCOUT.glb` | 80 | Balanced woodland melee scout |
| `GoblinSkirmisherEnemy` | `combat/enemies/goblin_skirmisher_enemy.gd` | `res://assets/enemies/goblin_skirmisher/GoblinSkirmisher.scn` | 65 | Fast agile melee skirmisher |
| `StoneSentinelEnemy` | `combat/enemies/stone_sentinel_enemy.gd` | `res://assets/enemies/stone_sentinel/StoneSentinel.scn` | 165 | Heavy ruin guardian + rock burst VFX |
| `BlueSlimeEnemy` | `combat/enemies/blue_slime_enemy.gd` | `res://assets/enemies/blue_slime/Slime_Blue.glb` | 45 | Agile creature with bundled WAV SFX |
| `InfernalDemonLordBoss` | `combat/enemies/infernal_demon_lord_boss.gd` | `res://assets/enemies/infernal_demon_lord/infernal_demon_lord.glb` | 320 | Multi-phase boss with VFXBoss arsenal |
| `TrainingDummy` | `combat/enemies/training_dummy.gd` | Procedural dummy | 60 | Combat arena target |

All `EnemyBase` instances join group `"enemies"` and are owned by `CharacterBody3D` physics (with `strip_hips_root_motion` for root-motion clips).

---

## 2. Existing AI State Machine & Coordination

- **State Machine** (`combat/enemies/enemy_state_machine.gd`):
  - 9 existing states under `combat/enemies/enemy_states/`: `idle`, `patrol`, `detect`, `chase`, `telegraph`, `attack`, `recovery`, `hurt`, `defeated`.
  - Defeat locks the state machine (`state_machine.lock()`) and disables hurtbox (`set_deferred("monitorable", false)`).
  - Hyper-armor during active attack frames; bounded `hurt_cooldown` prevents stun-lock.
- **Navigation & Territory**:
  - `NavigationAgent3D` with fallback direct steering when no navigation map is baked.
  - `territory_radius` leash returns enemy to `home_position`.
  - Distance-tiered AI throttling (`> 24m`: 0.10s, `> 42m`: 0.25s) when unengaged.
- **Group Spacing** (`combat/enemies/combat_slot_manager.gd`):
  - 8 radial melee slots around target prevent enemies from stacking on the exact same coordinates.
- **Combat Integration**:
  - `HealthComponent`, `HurtboxComponent` (layer 4, supports `is_blocking`), `HitboxComponent` (layer 5), `DamageInfo`.
  - Phase 10 `LockOnController` queries group `"enemies"`.

---

## 3. Gaps Identified for Phase 11

1. **No Reusable AI Profile / Difficulty Tier Resource**: Parameters are hardcoded per subclass with no `EnemyProfileData` resource or `Standard` / `Veteran` / `Elite` / `Champion` scaling.
2. **Omnidirectional Vision & No Stealth/Sound Perception**: `can_see_target()` checks only distance + LOS raycast without FOV cone, player crouch stealth modifier, or sound/disturbance awareness.
3. **No Investigation / Search / Memory States**: Enemies jump directly between `patrol` and `detect`/`chase` with no `investigate` or `search` states, no `last_known_player_pos` memory decay, and no `retreat` behavior for low-HP skirmishers.
4. **No Tactical Defense**: Enemies never utilize `hurtbox.is_blocking` for brief defensive stances.
5. **No Group Alert Propagation or Camp Controller**: Nearby enemies in the same camp do not alert each other when one engages, and there is no `EnemyCampController` to track camp completion or reward persistence.
6. **No Enemy/Camp Persistence**: `CharacterProfileStore` does not yet persist `cleared_camps` or `defeated_unique_enemies`.
7. **No Structured AI Debug Snapshot**: Debug rings exist (`set_debug_visible`), but no `get_ai_debug_info()` inspection dictionary.

---

## 4. Phase 11 Upgrade Strategy (Non-Destructive)

- Preserve all existing enemy models, scenes, animations, `CombatSlotManager`, and `test_phase4_combat.gd` / `test_phase10_action_combat.gd` contracts.
- Add `EnemyProfileData` (`combat/data/enemy_profile_data.gd`).
- Add `EnemyInvestigateState`, `EnemySearchState`, and `EnemyRetreatState` to `combat/enemies/enemy_states/`.
- Upgrade `EnemyBase` with FOV + crouch stealth + LOS perception, sound disturbance handling, short-term memory, tactical guard/block, group alert propagation, unique enemy persistence, and `get_ai_debug_info()`.
- Add `EnemyCampController` (`combat/enemies/enemy_camp_controller.gd`) + `cleared_camps` / `defeated_unique_enemies` in `CharacterProfileStore`.
- Wire a playable **Sunleaf Raider Camp** in `VerdantReachRuntime` and verify via `tests/combat/test_phase11_enemy_ai.gd`.
