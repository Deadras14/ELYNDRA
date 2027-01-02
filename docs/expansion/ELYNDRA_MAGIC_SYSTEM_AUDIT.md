# ELYNDRA — Ancient Powers & Magic System Audit (`ELYNDRA_MAGIC_SYSTEM_AUDIT.md`)

**Date:** 2027-01-02  
**Project:** ELYNDRA — Echoes of the Forgotten Realm (`/Users/emerson/development/ELYNDRA`)  
**Engine:** Godot 4.8 (`4.8.stable.official.6b1d9928d`)  
**Baseline Commit:** `ad82d2f` (Phases 0–5 complete & verified)

---

## 1. Existing Magic, Energy & Physics Architecture Inspected
| Component | File | Current Capability |
|---|---|---|
| Elemental Combat Skills | `combat/abilities/player_ability_controller.gd`, `ability_definition.gd` | 3 combat skills (`Ember Bolt`, `Frost Pulse`, `Aegis Ward`) with cooldowns, VFX (`EmberBoltProjectile`, `FrostPulseEffect`, `AegisWardEffect`), and Mixamo casting clips (`cast_fast`, `cast_heavy`, `power_up`) |
| Energy / MP Display | `ui/combat/combat_hud.gd` (`_player_mp_bar`) | HUD-only MP bar (`0..100`) with local regen; no authoritative gameplay `AetherEnergyComponent` yet |
| Physics Interaction (Phase 5) | `scripts/world/physics/physics_prop_body.gd`, `pressure_plate_3d.gd`, `mechanical_lever_3d.gd`, `mechanism_gate_3d.gd`, `destructible_prop_3d.gd` | Real `RigidBody3D` props with `set_remote_held()` & `apply_external_impulse()` hooks ready for Ether Grip & Chrono Seal |
| Persistence | `scripts/systems/character_profile_store.gd` | `user://elyndra_characters.json` storing `world_progress`, `inventory`, `mechanism_states`, `destroyed_props`, `prop_transforms` |

## 2. Gaps Identified for Phase 6
1. **Authoritative Aether Energy Resource**: Need a reusable `AetherEnergyComponent` on `PlayerController` bound directly to `CombatHUD._player_mp_bar` (zero duplicate energy pools).
2. **Resource-Driven Ancient Power Framework**: Need `AncientPowerData` (`Resource`) and `AncientPowersController` (child of `PlayerController`) with shared line-of-sight targeting, cooldowns, energy deduction guards, and unlock/upgrade progression.
3. **5 Distinct Gameplay Powers**: **Ether Grip** (remote Phase 5 physics manipulation), **Echo Pulse** (expanding environmental scan for `"echo_detectable"` targets), **Chrono Seal** (localized per-object time freeze preserving linear/angular velocity), **Rift Step** (collision-validated short-range spatial dash), and **Aether Sight** (mystical perception revealing `"aether_hidden"` runes/pathways).
4. **Persistence & UI**: Persist unlocked powers, power levels, and selected power in `CharacterStore`; surface active power & cooldown in `CombatHUD`.
