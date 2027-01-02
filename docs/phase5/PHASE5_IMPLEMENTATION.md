# ELYNDRA — Phase 5 Implementation Summary

## 1. Architecture
- `combat/abilities/ability_definition.gd` (`AbilityDefinition` Resource): Data-driven config with `ability_id`, `display_name`, `element`, `cast_mode` (`INSTANT`, `PROJECTILE`, `AREA`, `DEFENSIVE`), `cooldown`, `damage`, `range_distance`, `radius`, `projectile_speed`, `projectile_lifetime`, `status_duration`, `status_strength`, `defense_reduction`, `active_duration`, `cast_startup`, `cast_recovery`, `cast_anim_key`, `effect_color`, `input_action`, `key_hint`, and `is_valid()`.
- `combat/abilities/player_ability_controller.gd` (`PlayerAbilityController`): Cooldown-only ability runner attached inside `PlayerController._ready()`. Separates active cast state (`_is_casting`, `_cast_timer`, `_cast_released`) from per-ability cooldown timers (`_cooldowns`). Handles cleanup on `interrupt()` and `_exit_tree()`.
- `combat/abilities/ember_bolt_projectile.gd` (`EmberBoltProjectile`): `Area3D` projectile (`layer 1<<4`, `mask 1 | (1<<3)`), single-hit guaranteed, ignores enemy `CharacterBody3D` bodies in `_on_body_entered()` so damage routes cleanly through `HurtboxComponent.receive_hit()`.
- `combat/abilities/frost_pulse_effect.gd` (`FrostPulseEffect`): Expanding cyan ground wave + translucent frost disc with self-freeing `Tween`.
- `combat/abilities/aegis_ward_effect.gd` (`AegisWardEffect`): Rotating warm-gold/blue-white runic barrier shell attached to the player while `Aegis Ward` is active.

## 2. Minimal Integration Edits
- `combat/components/hurtbox_component.gd`: Added `external_damage_reduction: float = 0.0`, combined safely via `maxf(block_reduction, external_damage_reduction)` (never exceeds `0.95`).
- `combat/enemies/enemy_base.gd`: Added reversible `apply_slow(speed_mult, duration)` and `get_move_speed_multiplier()`. Base `patrol_speed` and `chase_speed` are never mutated; resets cleanly on expiry, defeat, and `_exit_tree()`.
- `scripts/player/player_animation_controller.gd`: Added `cast_fast` (`mixamo/sword_and_shield_casting_2`), `cast_heavy` (`mixamo/sword_and_shield_casting`), and `power_up` (`mixamo/sword_and_shield_power_up`) states.
- `scripts/player/player_controller.gd`: Attached `PlayerAbilityController`, added `get_ability_controller()`, wired `interrupt()` on dodge/swap.
- `ui/combat/combat_hud.gd`: Added bottom-center `AbilityBar` (`EMBER [1]`, `FROST [2]`, `AEGIS [3]`) with live cooldown overlays, countdown numbers, ward active glow, and touch/click triggers.

## 3. Adding a Future Ability
1. Create an `AbilityDefinition` Resource (or factory method) with a unique `ability_id`.
2. Register it in `PlayerAbilityController._register_default_abilities()` and bind its `input_action`.
3. Add a matching slot entry in `CombatHUD._build_ability_bar()`.
