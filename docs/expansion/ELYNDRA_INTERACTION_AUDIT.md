# ELYNDRA — Physics & Interaction Audit (`ELYNDRA_INTERACTION_AUDIT.md`)

**Date:** 2027-01-02  
**Project:** ELYNDRA — Echoes of the Forgotten Realm (`/Users/emerson/development/ELYNDRA`)  
**Engine:** Godot 4.8 (`4.8.stable.official.6b1d9928d`) | **3D Authoring:** Blender 5.3.1  
**Baseline Commit:** `600002a` (Phases 0–4 complete & verified)

---

## 1. Existing Interaction & Physics Architecture Inspected
| Component | File | Current Capability |
|---|---|---|
| Base Interactable | `scripts/world/interactable_prop.gd` (`InteractableProp`) | `Area3D` on Layer 2 (`collision_layer = 2`), `"interactable"` group, `get_interaction_prompt()`, `interact(player)` |
| Existing Interactables | `scripts/world/interactables/*` | `LoreTabletInteractable`, `ShrineMechanismInteractable`, `CollectibleRelicInteractable`, `AncientGateInteractable`, `CheckpointInteractable`, `TreasureChestInteractable` |
| Player Detector | `scripts/player/player_controller.gd` | `InteractionDetector` (`Area3D`, `collision_mask = 2`, radius `1.5m`), `KEY_E` (`_perform_interact()`), `interact_prompt_changed` signal |
| Physics Layers | Project-wide | Layer 1: World/Terrain/Player/Enemies; Layer 2: Interactables; Layers 3–5: Combat Hurtbox/Hitbox; Layer 6: Climbable Surfaces |
| Persistence | `scripts/systems/character_profile_store.gd` | `user://elyndra_characters.json` (`world_progress`, `inventory`, `opened_chests`, `discovered_lore`, `explored_cells`, `custom_markers`) |
| Newly Imported Interaction Animations | `assets/animations/mixamo/interaction/` | `Carrying.fbx` (`carrying`), `Dropping.fbx` (`dropping`), `Throw In.fbx` (`throw_in`), `Push.fbx` (`push`), `Pull Heavy Object.fbx` (`pull_heavy_object`), `Spinning.fbx` (`spinning`) merged into `ELYNDRA_MIXAMO_LIB.glb` (84 total Mixamo clips) |

## 2. Gaps Identified for Phase 5
1. **Universal Interaction Capabilities & Line-of-Sight**: `InteractableProp` lacks capability categories (`PICKUP`, `CARRYABLE`, `PUSHABLE`, `PULLABLE`, `ROTATABLE`, `LEVER`, `PRESSURE_PLATE`, `DESTRUCTIBLE`, `MECHANISM`), priority sorting, and wall line-of-sight checks.
2. **Pickup, Carry, Rotate, Drop & Throw**: No `PhysicsInteractionController` child of `PlayerController` or `PhysicsPropBody` (`RigidBody3D`) supporting real physical carrying, weight-scaled throwing, dropping, and safe release.
3. **Push, Pull & Rotatable Mechanisms**: No push/pull mode for heavy stone blocks/crates or rotatable snap-angle pillars/mechanisms.
4. **Weight-Based Pressure Plates, Multi-Target Levers & Mechanism Gates**: No reusable `PressurePlate3D`, `MechanicalLever3D`, or `MechanismGate3D` driven by signals (no hardcoded paths).
5. **Destructible Props**: No controlled `DestructibleProp3D` (crates/pots with health/impact threshold, burst debris, optional loot, persistent destruction state).
6. **Object State Persistence**: Need `world_progress["mechanism_states"]` and `world_progress["destroyed_props"]` in `CharacterStore` so solved puzzles & broken destructibles persist across reloads without duplicate loot.
