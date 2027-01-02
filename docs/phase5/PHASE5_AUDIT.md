# ELYNDRA — Phase 5 Audit (Pre-Implementation)

**Project Root**: `/Users/emerson/development/ELYNDRA`  
**Engine**: Godot `4.8.stable` | **3D Authoring**: Blender `5.3.1` | **Mode**: Offline Single-Player (Android & iOS)

## 1. Existing Systems Audited & Reused
- **Player Controller**: `scripts/player/player_controller.gd` (`HERO_MALE_ANIMATED.glb` & `HERO_FEMALE_ANIMATED.glb`, `SpringArm3D` + `Camera3D`, `trigger_dodge()`, `get_combat_controller()`, `get_animation_controller()`).
- **Animation Pipeline**: `scripts/player/player_animation_controller.gd` with `ELYNDRA_MIXAMO_LIB.glb` (66 retargeted Mixamo clips including `sword_and_shield_casting`, `sword_and_shield_casting_2`, and `sword_and_shield_power_up`).
- **Combat Core (Phase 4A)**:
  - `combat/components/health_component.gd`: `apply_damage(info: DamageInfo) -> bool`, `heal(amount: float)`, `set_invulnerable_for(duration: float)`, signals `health_changed`, `damaged`, `died`.
  - `combat/components/hurtbox_component.gd`: `receive_hit(info: DamageInfo) -> float`, `is_blocking`, `block_reduction = 0.70`, layers `1 << 2` (player) & `1 << 3` (enemy).
  - `combat/components/hitbox_component.gd`: layer `1 << 4` (player) / `1 << 5` (enemy), masks `1 << 3` / `1 << 2`.
  - `combat/data/damage_info.gd`: `DamageInfo.create(amount, attack_id, source, category, knockback)`.
- **Enemy AI (Phase 4B-1/2/3)**: `combat/enemies/enemy_base.gd` (`ForestScout`, 9-state AI, `hurt_cooldown = 0.65 s`, active `attack` hyper-armor, `patrol_speed = 2.2`, `chase_speed = 4.5`).
- **HUD & Arena**: `ui/combat/combat_hud.gd` (dark-slate + muted-gold fantasy theme, delayed HP drain trails, `F2` debug), `scripts/ui/mobile_controls.gd` (action-RPG thumb arc, `F3` controls), `scenes/combat/combat_test_arena.gd` (Forgotten Courtyard).

## 2. Gaps Identified for Phase 5
- No `combat/abilities/` framework, `AbilityDefinition` resource, or cooldown tracker existed.
- No mana/stamina pool exists → **Decision**: Use **cooldown-only** abilities in Phase 5 rather than inventing an unnecessary mana pool.
- No reversible slow status existed on `EnemyBase` → Add minimal `_move_speed_mult` + `_slow_timer` (never mutating base `patrol_speed`/`chase_speed`).
- No external ward mitigation hook existed on `HurtboxComponent` → Add minimal `external_damage_reduction: float = 0.0` combined safely via `maxf(block_reduction, external_damage_reduction)`.
- No weapon/staff mesh exists on either hero → Launch Ember Bolt from a safe forward chest/hand marker derived from `_visual_root` global transform.
