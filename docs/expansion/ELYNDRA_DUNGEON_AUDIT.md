# ELYNDRA — Shrines, Dungeons & Puzzles Audit (`ELYNDRA_DUNGEON_AUDIT.md`)

**Date:** 2027-01-02  
**Project:** ELYNDRA — Echoes of the Forgotten Realm (`/Users/emerson/development/ELYNDRA`)  
**Engine:** Godot 4.8 (`4.8.stable.official.6b1d9928d`)  
**Baseline Commit:** `155fc33` (Phases 0–6 complete & verified)

---

## 1. Existing Dungeon & Puzzle Architecture Inspected
| Component | File | Current Capability |
|---|---|---|
| Major Dungeon Scene | `scenes/dungeons/hollowlight_sanctum.tscn` + `scripts/dungeon/hollowlight_sanctum_runtime.gd` | Connected 8-room ancient temple (`Vestibule`, `Resonance Hall`, `Sunken Passage`, `Guardian Hall`, `Seal Chamber`, `Heart Chamber`) entered via overworld portal in Verdant Reach |
| Existing Puzzles | `scripts/dungeon/resonance_array_puzzle.gd`, `seal_alignment_puzzle.gd`, `timed_energy_hazard.gd` | Ordered resonance sequence puzzle (with failure hints), 3-dial rotating seal alignment puzzle, timed hazard corridor |
| Guardian Encounter | `HollowlightSanctumRuntime._build_guardian_hall()` | `StoneSentinel` guardian encounter using `EnemyBase` AI |
| Physics & Ability Hooks | Phases 5 & 6 (`PhysicsPropBody`, `PressurePlate3D`, `MechanicalLever3D`, `MechanismGate3D`, `AncientPowersController`) | Carry/push/rotate props, weight plates, levers, gates, Ether Grip, Echo Pulse, Chrono Seal, Rift Step, Aether Sight |
| Persistence | `scripts/systems/character_profile_store.gd` | JSON save (`user://elyndra_characters.json`) with `world_progress`, `inventory`, `mechanism_states`, `opened_chests` |

## 2. Gaps Identified for Phase 7
1. **Reusable Ancient Shrine Trial Framework**: Need `ShrineDefinition` (`Resource`) + `ShrineTrialController` for standalone overworld shrines with trial completion & duplicate-proof rewards.
2. **Optical Mirror & Energy Beam Puzzle**: Need real geometric ray-reflection `MirrorBeamPuzzle` (Emitter -> Rotatable Mirrors -> Receiver Crystal).
3. **Environmental Water Routing Puzzle**: Need `WaterRoutingPuzzle` (Source -> Sluice Valve -> Channel Fill -> Reservoir Rise).
4. **Dungeon Key & Locked Door System**: Need `DungeonKeyInteractable` + `LockedDungeonDoor` integrated with `CharacterStore` inventory & persistent unlock states (for optional hidden vaults in Hollowlight Sanctum).
5. **3-Level Gradual Hint & Accessibility System**: Need `PuzzleHintStone` offering progressive Level 1/2/3 clues without auto-solving puzzles, using shape/pattern cues rather than color alone.
