# ELYNDRA — Phase 4 Combat System Specification

**Engine**: Godot 4.8 | **3D Authoring**: Blender 5.3.1 | **Mode**: Offline Single-Player (Android & iOS target)

## 1. Architecture
- `combat/components/health_component.gd`: authoritative HP, clamped healing, invulnerability timer, single-emission `died` signal.
- `combat/components/hurtbox_component.gd`: receives `DamageInfo`, applies block damage reduction, emits `hit_received`.
- `combat/components/hitbox_component.gd`: `Area3D` active strictly during attack windows; tracks `_already_hit` per swing to prevent multi-hit and rejects self-hits.
- `combat/player/player_combat_controller.gd`: 3-hit light combo chain, heavy attack, block hold/release (with focus-loss cleanup), dodge notification.
- `combat/enemies/enemy_base.gd` + `enemy_state_machine.gd` + 9 explicit state scripts (`combat/enemies/enemy_states/`).
- `combat/feedback/combat_feedback.gd`: hit-stop (`ignore_time_scale` timer + `_busy` guard), `FastNoiseLite` trauma-based camera shake (accessibility toggle), bounded self-cleaning impact puffs, and audio event hook signals.
- `ui/combat/combat_hud.gd`: top-center enemy HP bar (shown when engaged, hidden on disengage/defeat) and `F2` debug overlay.

## 2. InputMap Table
| Action | Keyboard / Mouse | Mobile |
| --- | --- | --- |
| `combat_light_attack` | `J` / Left Mouse Button | HUD Light Attack (planned UI expansion) |
| `combat_heavy_attack` | `K` / `Shift + LMB` | HUD Heavy Attack (planned UI expansion) |
| `combat_block` | `Q` (hold) | Hold Block (releases cleanly on focus loss) |
| `combat_dodge` | `Ctrl` / `C` | `Dodge` button (`FOCUS_NONE`, `button_down`) |

## 3. Collision Layers & Masks
| Node | `collision_layer` | `collision_mask` | Purpose |
| --- | --- | --- | --- |
| Terrain / Rocks / Trees / Walls | `1` (`1 << 0`) | `0` | Static world collision |
| `Player` / `EnemyBase` bodies | `1` (`1 << 0`) | `1` (`1 << 0`) | Ground & wall-slide movement |
| Interactables | `2` (`1 << 1`) | `0` | `InteractionDetector` area overlap |
| `PlayerHurtbox` | `4` (`1 << 2`) | `0` | Receives enemy melee hits |
| Enemy `HurtboxComponent` | `8` (`1 << 3`) | `0` | Receives player melee hits |
| Player `HitboxComponent` | `16` (`1 << 4`) | `8` (`1 << 3`) | Hits enemy hurtboxes only |
| Enemy `HitboxComponent` | `32` (`1 << 5`) | `4` (`1 << 2`) | Hits player hurtbox only |

## 4. Attack Timing & Damage Data
| Attack ID | Damage | Startup | Active | Recovery | Combo Window | Knockback | Category |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `light_1` | `12.0` | `0.10s` | `0.14s` | `0.22s` | `0.18s – 0.46s` | `2.2` | `light` |
| `light_2` | `15.0` | `0.11s` | `0.14s` | `0.24s` | `0.18s – 0.48s` | `2.6` | `light` |
| `light_3` | `22.0` | `0.14s` | `0.18s` | `0.34s` | — | `4.5` | `light_finisher` |
| `heavy_1` | `34.0` | `0.30s` | `0.20s` | `0.42s` | — | `6.2` | `heavy` |
| `forest_scout_strike` | `14.0` | `0.60s` (telegraph) | `0.22s` | `0.85s` | — | `3.5` | `melee` |

## 5. Player Cancel & Safety Rules
- **Dodge**: cancels active attacks and block (`interrupt()`), disables hitbox, grants `0.20s` i-frames, active burst `0.34s` (`15.0 m/s`), recovery `0.08s`, separate post-dodge cooldown `0.35s`.
- **Block**: reduces incoming damage by `70%` (`block_damage_reduction = 0.70`), slows movement to `45%`, releases automatically on `NOTIFICATION_APPLICATION_FOCUS_OUT` / `NOTIFICATION_WM_WINDOW_FOCUS_OUT`.
- **Hit-Stop**: `0.04s` light / `0.08s` heavy at `Engine.time_scale = 0.05`; guaranteed reset to `1.0` via `ignore_time_scale` timer and `_exit_tree()`.

## 6. Forest Scout 9-State AI Diagram
```mermaid
stateDiagram-v2
    [*] --> Patrol
    Patrol --> Idle : Reached waypoint
    Idle --> Patrol : Wait timer expired
    Idle --> Detect : Player in detection_range + LOS
    Patrol --> Detect : Player in detection_range + LOS
    Detect --> Chase : detect_duration elapsed
    Detect --> Patrol : Target lost
    Chase --> Telegraph : In attack_range + LOS + cooldown ready
    Chase --> Patrol : Distance > lose_aggro_range
    Telegraph --> Attack : telegraph_duration elapsed
    Attack --> Recovery : attack_active_duration elapsed
    Recovery --> Chase : Target in lose_aggro_range
    Recovery --> Patrol : Target out of range
    Idle --> Hurt : Damaged
    Patrol --> Hurt : Damaged
    Detect --> Hurt : Damaged
    Chase --> Hurt : Damaged
    Telegraph --> Hurt : Damaged
    Attack --> Hurt : Damaged
    Recovery --> Hurt : Damaged
    Hurt --> Chase : hurt_duration elapsed (in range)
    Hurt --> Idle : hurt_duration elapsed (out of range)
    Hurt --> Defeated : Health == 0 (locked)
```

## 7. Phase 4A-3 Signal Flow & Training Dummy
```mermaid
flowchart LR
    P["PlayerController + PlayerCombatController"] -->|health_changed| HUD["CombatHUD (PlayerHealthPanel)"]
    P -->|HitboxComponent area_entered| D["TrainingDummy (HurtboxComponent)"]
    D -->|dummy_hit / dummy_defeated / dummy_reset| HUD
    HUD -->|Reset Dummy R / Button| D
```
- `HealthComponent.apply_damage(info: DamageInfo) -> bool` (returns `true` if damage applied; ignores `<= 0.0`, dead, or invulnerable; emits `died` once).
- `HurtboxComponent.receive_hit(info: DamageInfo) -> float` (creates a copied `DamageInfo` so shared damage objects are never mutated; returns actual damage dealt).
- `TrainingDummy` (`combat/enemies/training_dummy.gd`): stationary `StaticBody3D` target with `max_health = 60.0`, real `HurtboxComponent` on layer `1 << 3`, hit flash + recoil tilt, defeat knock-over (`monitorable = false`), manual reset (`R` key or `Reset Dummy [R]` button), and `auto_reset_delay = 3.0s`.
- `CombatHUD` (`ui/combat/combat_hud.gd`): `PlayerHealthPanel` (top-left, shifts green → amber `<= 60%` → red `<= 30%`, shows `DEFEATED` at `0 HP`), `EnemyHealthPanel` (top-center, hidden when disengaged/reset), `ResetDummyButton` (top-right below Swap Hero), and safe `_unbind_actors()` before rebinding.

## 9. Phase 4B-3 Forest Scout Combat Polish & Tuning
### Baseline vs. Final Values (`combat/enemies/enemy_base.gd`)
| Parameter | Value | Purpose |
| --- | --- | --- |
| `max_health` | `80.0` | Short early-game learning encounter (~4–6 light hits) |
| `patrol_speed` / `chase_speed` | `2.2` / `4.5 m/s` | Readable patrol & fair chase slower than player sprint |
| `detection_range` / `lose_aggro_range` | `11.0` / `16.0 m` | Bounded aggro radius with safe disengage |
| `attack_range` | `2.4 m` | Matches spear reach & hitbox box (`1.5 × 1.4 × 2.2 m`) |
| `preferred_attack_distance` | `1.95 m` | Stops Scout cleanly before overlapping player capsule |
| `attack_range_hysteresis` | `0.45 m` | Resumes chase only above `2.40 m` (prevents range jitter) |
| `attack_facing_dot` | `0.55` | Requires forward alignment before entering `telegraph` |
| `telegraph_cancel_distance_mult` | `1.65` (`3.96 m`) | Cancels wind-up cleanly if player retreats out of range |
| `telegraph_duration` / `attack_active_duration` / `recovery_duration` | `0.60 s` / `0.22 s` / `0.85 s` | Clear wind-up, brief active swing, generous counter window |
| `attack_cooldown` | `1.15 s` | Prevents instant re-attack after recovery |
| `hurt_duration` / `hurt_cooldown` | `0.30 s` / `0.65 s` | Bounded stagger reaction with separate cooldown (no stun-lock) |
| `turn_speed` | `8.0 rad/s` | Smooth facing via `lerp_angle()` |
| `last_nav_target` threshold | `0.35 m` | Avoids per-frame `NavigationAgent3D` path recalculations |

### Interruption & Hyper-Armor Policy
- **Defeated**: Always takes priority; `StateMachine.lock()` prevents any subsequent `hurt` or AI transition.
- **Interruptible states** (`idle`, `patrol`, `detect`, `chase`, `telegraph`, `recovery`): Valid damage triggers `hurt` (cancelling `telegraph` and disabling `hitbox`) if `hurt_cooldown <= 0.0`.
- **Hyper-armor** (`attack`): Active swing frames still apply full damage and hit-flash without cancelling the attack animation.
- **Stun-lock prevention**: Repeated hits during `hurt_cooldown` deal damage and flash without resetting the `hurt` timer.
- **LOS attack guard**: `EnemyAttackState` activates `HitboxComponent` only if `has_line_of_sight_to_target()` succeeds.
- **Optional second attack**: `NOT NEEDED` — Forest Scout has one verified attack clip (`ANIM_ATTACK`) paired with `ANIM_TELEGRAPH`.
- **Debug visuals**: `EnemyBase.set_debug_visible(enabled)` lazily creates/toggles `DebugRanges` (`DetectionRing`, `LoseAggroRing`, `AttackRing`, `FacingArrow`), hidden and unallocated by default.

### Verified Test Results (Phase 4B-3)
- `tests/enemies/test_phase4b3_polish.gd`: **PASS (0 failure(s))** (`120` headless physics frames: `2000.82 ms`, `avg=16.674 ms/frame`).
- `tests/enemies/test_forest_scout_asset.gd`: **PASS (0 failure(s))**.
- `tests/combat/test_phase4_combat.gd`: Updated hurt check to hit during `recovery` (respecting `attack` hyper-armor); **re-verified PASS (0 failure(s))**.

## 10. Known Limitations
- Combat attack animations currently run on timing/state machine logic; no Mixamo sword/slash FBX clips were present in `~/Downloads` yet.
- Audio signals (`sfx_swing`, `sfx_hit_light`, `sfx_hit_heavy`, `sfx_block`, `sfx_dodge`, `sfx_hurt`, `sfx_enemy_defeated`) are emitted with no audio streams attached yet.
- Android/iOS physical device validation has not been performed in this CLI environment.
