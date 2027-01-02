# ELYNDRA — Open-World Exploration Audit (`ELYNDRA_WORLD_AUDIT.md`)

**Date:** 2027-01-02  
**Project:** ELYNDRA — Echoes of the Forgotten Realm (`/Users/emerson/development/ELYNDRA`)  
**Engine:** Godot 4.8 (`4.8.stable.official.6b1d9928d`) | **3D Authoring:** Blender 5.3.1  
**Baseline Commit:** `84ae4f1` (Phases 0, 1, and 2 complete & verified)

---

## 1. Existing World Scenes & Architecture
| Scene / Script | Role | Status |
|---|---|---|
| `scenes/world/verdant_reach.tscn` + `scripts/world/verdant_reach_runtime.gd` | Primary continuous 96m × 96m open-world overworld (`VerdantReachRuntime`) | Working |
| `scenes/dungeons/hollowlight_sanctum.tscn` + `scripts/dungeons/hollowlight_sanctum_runtime.gd` | Connected 8-room ancient dungeon entered via portal in Verdant Reach | Working |
| `scenes/world/forest_movement_test.tscn` | Legacy movement/animation sandbox | Preserved |
| `scripts/systems/character_profile_store.gd` (`CharacterStore` autoload) | Authoritative JSON persistence (`user://elyndra_characters.json`) for characters, inventory, equipment, `VERDANT_LOCATIONS`, waystones, and world flags | Working |
| `scripts/world/interactable_prop.gd` + `scripts/world/interactables/*` | Reusable interaction system (`LoreTabletInteractable`, `ShrineMechanismInteractable`, `CollectibleRelicInteractable`, `AncientGateInteractable`, `CheckpointInteractable`) | Working |
| `scripts/world/water_volume_3d.gd` | Reusable `Area3D` deep-water detector wired to `PlayerTraversalController` | Working |

## 2. Verified Phase 1 & Phase 2 Player Capabilities
All core movement and traversal systems were inspected and verified via automated Godot 4.8 headless tests before Phase 3 changes:
- **Walking, Running, Sprinting + Stamina** (`StaminaComponent`, amber HUD bar): Verified (`test_phase1_advanced_movement.gd`, 27/27 PASS).
- **Crouch/Stealth + Ceiling Clearance Raycast & 4-Way Directional Dodge**: Verified (27/27 PASS).
- **Climbing + Stamina Drain & Exhaustion Release, Ledge Hang + Sideways Shimmy + Mantle**: Verified (`test_phase2_advanced_traversal.gd` 33/33 PASS, `test_phase7_traversal.gd` 33/33 PASS).
- **Surface Swimming, Diving, Seabed Clamp, Underwater FX & Shore Exit** (`WaterVolume3D` + Crystal Pool): Verified (33/33 PASS).
- **3D Aetherwing Mantle Glider + Shift Boost Stamina Fallback**: Verified (33/33 PASS).
- **Camera Framing Transitions** (grounded, crouch, climb, ledge hang, swim, dive, glide): Verified in `PlayerController._update_traversal_camera_framing()`.

## 3. Existing Locations & Reusable Assets
- **10 Existing Locations** in `CharacterProfileStore.VERDANT_LOCATIONS`: `arrival_clearing`, `whispering_brook`, `mossy_hollow`, `sunken_watchpost`, `forgotten_shrine`, `sanctum_overlook`, `sunfall_hamlet`, `wardens_overlook`, `corrupted_boss_sanctum`, `hollowlight_sanctum`.
- **Reusable 3D Asset Packs**: `stylized_nature/` (trees, rocks, flowers), `sunfall_village/` (cottages, watermill, stalls), `hand_painted_ruins/` (crystals, arches, boulders), `verdant_reach/` (custom Blender 5.3.1 shrine, gate, lore tablet, waystone, relic), `mossback_ruins/`.
- **Existing Enemy & Boss Systems**: `ForestScout`, `GoblinSkirmisher`, `StoneSentinel`, `BlueSlime`, `InfernalDemonLordBoss`, `CombatSlotManager` (3-tier distance throttling).

## 4. Gaps Identified for Phase 3 (Open-World Exploration)
1. **Region Structure & Atmospheric Transitions**: Verdant Reach currently uses one uniform lighting/fog profile. Phase 3 introduces 5 interconnected geographic sub-regions (**Verdant Wilds**, **Whispering Marshes**, **Frostfall Highlands**, **Ashen Wastelands**, **Forgotten Kingdom**) with smooth lighting/fog transitions and a new **Frostfall Highlands** snowy ridge area.
2. **Modular `ExplorationManager` & Event Bus**: Discovery is currently a simple distance loop in `VerdantReachRuntime`. Phase 3 adds a reusable `ExplorationManager` emitting `landmark_discovered`, `hidden_location_found`, `treasure_collected`, `lore_discovered`, `region_entered`, and `exploration_milestone_reached`.
3. **Enterable Hidden Locations & Persistent Treasure Chests**: No `TreasureChestInteractable` or concealed caves/camps with persistent chest-loot deduplication exist yet.
4. **Expandable Lore Entry Persistence**: `LoreTabletInteractable` displays text but does not persist discovered lore entries in `CharacterStore`.
5. **Ambient Wildlife**: No lightweight, distance-culled non-hostile birds/critters with idle/wander/flee behaviors exist yet.
6. **Discovery Notification Banner**: `CombatHUD` has plain toast notifications but benefits from a dedicated atmospheric discovery banner (title + subtitle) for landmarks and regions.
