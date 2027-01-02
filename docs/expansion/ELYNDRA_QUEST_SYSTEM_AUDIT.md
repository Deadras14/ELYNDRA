# ELYNDRA — Quest & Narrative System Audit (`ELYNDRA_QUEST_SYSTEM_AUDIT.md`)

**Date:** 2027-01-02  
**Project:** ELYNDRA — Echoes of the Forgotten Realm (`/Users/emerson/development/ELYNDRA`)  
**Engine:** Godot 4.8 (`4.8.stable.official.6b1d9928d`)  
**Baseline Commit:** `570543d` (Phases 0–7 complete & verified)

---

## 1. Existing Quest, Lore & UI Systems Inspected
| Component | File | Current Capability |
|---|---|---|
| Quest Data (v1) | `scripts/systems/character_profile_store.gd` (`get_quests()`) | 3 static quests (`main_shrine`, `side_relic`, `side_scout`) derived from boolean world flags |
| Adventure Journal UI | `ui/adventure/adventure_pause_menu.gd` (`_build_journal_page`, `_refresh_journal`) | Filter tabs (`All`, `Main`, `Side`, `Completed`) rendering quest cards |
| Tracked Quest Navigation | `CharacterProfileStore.get_tracked_quest_target()`, `CompassHUD`, `CombatHUD` Minimap, `AdventurePauseMenu` World Map | Displays tracked quest target on compass, minimap, and full-screen map |
| Lore & Discovery Events | `ExplorationManager` (6 signals), `LoreTabletInteractable`, `ShrineTrialController`, `TreasureChestInteractable` | Emits discovery, lore, shrine, and treasure events persisted in `CharacterStore` |
| Dedicated Folders | `scripts/quests/`, `scripts/npcs/`, `scripts/dialogue/` | Present and ready for modular Phase 8 scripts |

## 2. Gaps Identified for Phase 8
1. **Data-Driven Quest Engine**: Need `QuestDefinition` + `QuestObjectiveData` (`Resource`) and event-driven `QuestManager` supporting all 7 categories, sequential objectives, optional objectives, quest chains, hidden quest discovery, failure/retry, and world consequences.
2. **Branching Dialogue & Friendly Quest-Giver NPCs**: Need `DialogueManager`, `QuestNPC` (Elder Rowan & Escort Scout Mara in Sunfall Hamlet), and interactive branching choice UI in `CombatHUD`.
3. **Escort Objective Support**: Need reusable obstacle-aware NPC escort following (`start_escort()`, `fail_escort()`, `retry_escort()`).
4. **Full Journal & Persistence**: Need `quest_state` persistence (active, discovered, completed, failed, objective counts, recorded choices, world consequences) in `CharacterStore` and Track Quest buttons + category filters in `AdventurePauseMenu`.
