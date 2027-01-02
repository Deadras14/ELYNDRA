# ELYNDRA — NPC Intelligence & Living World Audit (`ELYNDRA_NPC_SYSTEM_AUDIT.md`)

**Date:** 2027-01-02  
**Project:** ELYNDRA — Echoes of the Forgotten Realm (`/Users/emerson/development/ELYNDRA`)  
**Engine:** Godot 4.8 (`4.8.stable.official.6b1d9928d`)  
**Baseline Commit:** `9fdf258` (Phases 0–8 complete & verified)

---

## 1. Existing NPC, Dialogue & World Systems Inspected
| Component | File | Current Capability |
|---|---|---|
| Friendly NPC Base | `scripts/npcs/quest_npc.gd` (`QuestNPC`, `extends InteractableProp`) | Stylized 3D NPCs (**Elder Rowan**, **Scout Mara**) in Sunfall Hamlet with idle breathing, quest beacon, and terrain-following escort |
| Dialogue & Quests | `scripts/dialogue/dialogue_manager.gd`, `scripts/quests/quest_manager.gd` | Contextual branching dialogue connected to 7 Phase 8 quests & world consequences |
| Village Environment | `scripts/world/verdant_reach_runtime.gd` (`Sunfall Hamlet`) | Riverside village with cottages, wooden watermill, well, market stall, and hay cart |
| Persistence | `scripts/systems/character_profile_store.gd` | JSON persistence (`user://elyndra_characters.json`) for characters, inventory, quests, world flags |
| Enemy AI (Preserved) | `combat/enemies/enemy_base.gd`, `combat_slot_manager.gd` | Separate 9-state hostile AI with 3-tier distance throttling (never duplicated for friendly NPCs) |

## 2. Gaps Identified for Phase 9
1. **Authoritative In-Game Day/Night Clock**: No reusable `WorldTimeManager` (game hour, minute, day, time periods, weather/emergency event hooks).
2. **Data-Driven NPC Profiles & Individual Schedules**: Need `NPCProfileData` (`Resource`) defining occupation, personality, home/work/social/patrol locations, and hourly routines.
3. **Behavior State Machine, Social AI, Weather/Emergency Reactions & Distance Throttling**: Need `QuestNPC` upgraded with explicit states (`IDLE`, `WALKING`, `WORKING`, `SOCIALIZING`, `PATROLLING`, `TRAVELING`, `RESTING`, `SLEEPING`, `FLEEING`, `TRADING`, `ESCORTING`), merchant hours, social cooldowns, and distance culling.
4. **Lightweight NPC Memory & Relationship Tiers**: Need persistent `npc_relationships` (`STRANGER` → `SPECIAL_RELATIONSHIP`) & `npc_memory` in `CharacterStore` with anti-spam guards.
5. **Populated Living Village**: Add Blacksmith, Merchant, Farmer, Patrolling Guard, and Traveling Scholar alongside Elder Rowan and Scout Mara in Sunfall Hamlet.
