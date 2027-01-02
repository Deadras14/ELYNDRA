# ELYNDRA — World Map & Navigation Audit (`ELYNDRA_NAVIGATION_AUDIT.md`)

**Date:** 2027-01-02  
**Project:** ELYNDRA — Echoes of the Forgotten Realm (`/Users/emerson/development/ELYNDRA`)  
**Engine:** Godot 4.8 (`4.8.stable.official.6b1d9928d`)  
**Baseline Commit:** `ce0d663` (Phases 0, 1, 2, and 3 complete & verified)

---

## 1. Existing Navigation Architecture Inspected
| Component | File | Current Capability |
|---|---|---|
| Full-Screen World Map | `ui/adventure/adventure_pause_menu.gd` | Aged-parchment Verdant Reach atlas (`[-48..+48]` world bounds), zoom (`0.75x–2.25x`), pan, reset, discovered locations list, Waystone fast-travel button |
| Live Minimap | `ui/combat/combat_hud.gd` | Top-right minimap rendering live player position, camera-rotation vs fixed-north toggle, zoom, unlocked waystones, quest marker, enemy dot |
| Discovery & Regions | `scripts/world/exploration_manager.gd` | 5 interconnected regions (`verdant_wilds`, `whispering_marshes`, `frostfall_highlands`, `ashen_wastelands`, `forgotten_kingdom`), 15 locations, 6 signals |
| Persistence | `scripts/systems/character_profile_store.gd` | `VERDANT_LOCATIONS`, `discovered_locations`, `unlocked_waystones`, `discovered_regions`, `opened_chests`, `discovered_lore` persisted to `user://elyndra_characters.json` |
| Fast Travel | `scripts/world/verdant_reach_runtime.gd` | `fast_travel_to_waystone(waystone_id)` teleports player between unlocked waystones |

## 2. Gaps Identified for Phase 4 Upgrade
1. **Grid-Based Persistent Fog of War**: Currently draws circles over unvisited landmarks rather than a true explored-terrain grid persisted across saves/reloads.
2. **Real-Time Compass HUD**: No top-center compass ribbon showing cardinal/intercardinal directions, tracked destination, tracked quest direction, and nearby discovered landmarks.
3. **Custom Map Markers**: No ability to place, categorize, track, remove, and persist personal map pins.
4. **Quest & Destination Tracking Sync**: No shared tracked-destination / tracked-quest state syncing World Map, Minimap, and Compass.
5. **World Map UX & Safe Fast Travel**: Missing `Center on Player`, custom marker placement/removal UI, live distance + region name in Location Details, fast-travel confirmation, and combat-state restriction check.
6. **Persistent Minimap Preferences**: Minimap orientation (fixed north vs rotating) and zoom are not persisted in `CharacterStore`.
