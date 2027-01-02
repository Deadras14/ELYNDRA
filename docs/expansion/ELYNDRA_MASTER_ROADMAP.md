# ELYNDRA — 24-Phase Master Expansion Roadmap

| Phase | Title | Current Status | Notes / Next Concrete Step |
|---:|---|---|---|
| 0 | Project Audit and Architecture | **COMPLETE** | Audited at `4f0ba12`; `EXISTING_SYSTEMS_REPORT.md` & trackers created |
| 1 | Advanced Character Movement | **COMPLETE** | Reusable `StaminaComponent`, sprint/dodge stamina, Crouch/Stealth + clearance check, 4-way Mixamo dodge (`75` clips), HUD stamina bar |
| 2 | Climbing, Swimming and Gliding | **COMPLETE** | Climbing stamina & safe exhaustion release, Ledge Hanging + sideways shimmy (`mixamo/hanging`), WaterVolume3D + Crystal Pool swim/dive/surface (`mixamo/treading_water`, `mixamo/swimming_to_edge`, `mixamo/run_to_dive`, 78 Mixamo clips), Glider boost stamina fallback (`test_phase2_advanced_traversal.gd` 33/33) |
| 3 | Open-World Exploration | **COMPLETE** | 5 interconnected regions (Verdant Wilds, Whispering Marshes, Frostfall Highlands, Ashen Wastelands, Forgotten Kingdom) + smooth atmospheric transitions, `ExplorationManager` (6 signals + milestones), 3 enterable hidden locations with persistent `TreasureChestInteractable` & lore, `AmbientWildlifeController` (capped at 8), `CombatHUD` Discovery Banner (`test_phase3_open_world_exploration.gd` 26/26) |
| 4 | Map and Navigation | **COMPLETE** | Persistent `16×16` grid Fog of War, real-time `CompassHUD` (cardinals, tracked pin, tracked quest, nearby landmarks), Custom Map Markers (`8` categories, capped at `12`, persistent), World Map Center/Pin/Track/Remove/2-step Fast Travel confirm + combat-safe `can_fast_travel()`, persisted Minimap prefs (`test_phase4_map_and_navigation.gd` 18/18) |
| 5 | Physics-Based Interaction | **COMPLETE** | 6 new Mixamo interaction clips (`carrying`, `dropping`, `throw_in`, `push`, `pull_heavy_object`, `spinning`, 84 total), `PlayerInteractionController`, `PhysicsPropBody`, `PressurePlate3D`, `MechanicalLever3D`, `MechanismGate3D`, `DestructibleProp3D`, Ancient Mechanism Courtyard & persistence (`test_phase5_physics_interaction.gd` 33/33) |
| 6 | Ancient Powers and Abilities | **COMPLETE** | `AetherEnergyComponent` (bound to HUD MP bar), `AncientPowerData` Resource, `AncientPowersController` with 5 original powers (**Ether Grip**, **Echo Pulse**, **Chrono Seal**, **Rift Step**, **Aether Sight**), unlock/upgrade persistence, HUD power pill & world integration (`test_phase6_ancient_powers.gd` 20/20) |
| 7 | Shrines and Puzzle Systems | **COMPLETE** | `ShrineDefinition` + `ShrineTrialController`, geometric `MirrorBeamPuzzle` (Sunbeam Mirror Sanctum), hydraulic `WaterRoutingPuzzle` (Brook Sluice Trial), 3-level `PuzzleHintStone`, `DungeonKeyInteractable` + `LockedDungeonDoor` (Hollowlight Side Vault), persistence (`test_phase7_shrines_and_puzzles.gd` 19/19, `test_phase8_hollowlight_sanctum.gd` 21/21) |
| 8 | Complete Questing System | **COMPLETE** | Data-driven `QuestDefinition`/`QuestObjectiveData`, event-driven `QuestManager` (7 quests: Main Ch.I->Ch.II chain, branching *Sunleaf Verdict*, hidden *Whispering Grotto*, escort *Scout Mara*, hunting, shrine trial), `DialogueManager` + `QuestNPC` (Elder Rowan & Scout Mara), branching `CombatHUD` Dialogue Panel, full Journal UI + Track Quest sync, `CharacterStore` persistence (`test_phase8_quest_system.gd` 21/21) |
| 9 | NPC Intelligence and World Simulation | **COMPLETE** | `WorldTimeManager` (game-world day/night clock, weather & emergency hooks), `NPCProfileData` Resource, upgraded `QuestNPC` (state machine, schedules, patrol/travel routes, social cooldown, merchant hours, distance throttling, debug snapshot), 5 living Sunfall Hamlet villagers (Blacksmith, Merchant, Farmer, Guard, Traveler) + Elder Rowan & Scout Mara, persistent NPC memory & relationships (`test_phase9_living_npcs.gd` 21/21) |
| 10 | Advanced Combat | **COMPLETE** | `WeaponStyleData` (6 weapon style presets), `LockOnController` (`[TAB]`/`[N]`, 3D reticle, LOS check, smooth camera tracking), Charged Attacks (`[L]`), Timed Parry (`[Q]`) & Perfect Dodge -> Counterattack (`counter_1`), Aerial Attack (`aerial_1`), HUD callouts (`test_phase10_action_combat.gd` 21/21, `test_phase4_combat.gd` PASS) |
| 11 | Enemy AI | **COMPLETE (v1)** | 9-state AI, CombatSlotManager, territory leash, 3-tier distance throttling |
| 12 | Boss Battles | **COMPLETE (v1)** | 4.32m Infernal Demon Lord, 2-phase AI, `guillotine_crown`, Boss HUD bar |
| 13 | Dungeons and Ancient Temples | **COMPLETE (v1)** | 8-room Hollowlight Sanctum connected to overworld |
| 14 | Weapons and Equipment | **PARTIAL** | Dragon Sword (`LOD0–LOD3`) & equip slots exist; add multi-weapon/loot drops |
| 15 | Cooking and Food | **NOT STARTED** | Campfire cooking station, recipes, consumable food buffs/healing |
| 16 | Gathering and Crafting | **NOT STARTED** | Gatherable plants/ore nodes, monster drops, crafting bench |
| 17 | Weather and Environmental Systems | **NOT STARTED** | Dynamic sky/time-of-day, rain/wind states, environmental impact |
| 18 | Mounts and Transportation | **NOT STARTED** | Rideable mount controller, mount/dismount, trail riding |
| 19 | Character Progression | **PARTIAL** | Level/EXP bars exist; wire EXP gain, level-up stat growth & skill unlocks |
| 20 | Economy and Merchants | **NOT STARTED** | Gold wallet in CharacterStore, Sunfall Hamlet Merchant shop UI |
| 21 | Modern UI/UX | **COMPLETE (v1)** | Title screen, 3D CharSelect, 3D Loading Screen, Pause Menu, Mobile HUD |
| 22 | Audio and Cinematics | **PARTIAL** | Procedural CombatSFXBank + Slime WAVs; add ambient music & biome audio |
| 23 | Saving and World Persistence | **COMPLETE (v1)** | `CharacterStore` JSON persistence for slots, equipment, flags, discovery, dungeon |
| 24 | Optimization and Final QA | **ONGOING** | 3-tier `QualitySettings`, LODs, headless & Metal 4.0 GPU QA per phase |
