# ELYNDRA — Phase 5 Asset Register

No external models, textures, animations, audio, or plugins were downloaded. All Phase 5 VFX are lightweight procedural Godot 4.8 meshes/tweens with self-cleanup:

| Asset / Script | Type | Path |
| --- | --- | --- |
| `AbilityDefinition` | GDScript Resource | `combat/abilities/ability_definition.gd` |
| `PlayerAbilityController` | GDScript Node | `combat/abilities/player_ability_controller.gd` |
| `EmberBoltProjectile` | Procedural Fire Projectile (`Area3D`) | `combat/abilities/ember_bolt_projectile.gd` |
| `FrostPulseEffect` | Procedural Expanding Frost Wave (`Node3D`) | `combat/abilities/frost_pulse_effect.gd` |
| `AegisWardEffect` | Procedural Runic Barrier Shell (`Node3D`) | `combat/abilities/aegis_ward_effect.gd` |
| `cast_fast` / `cast_heavy` / `power_up` | Retargeted Mixamo clips | `assets/animations/mixamo/ELYNDRA_MIXAMO_LIB.glb` |
| Phase 5 Test Suite | Automated Headless Test | `tests/abilities/test_phase5_abilities.gd` |

Audio hooks (`sfx_ability_cast`) are emitted cleanly with no external audio files attached.
