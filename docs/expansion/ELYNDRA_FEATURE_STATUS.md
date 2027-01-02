# ELYNDRA — Feature Status Matrix

| Category | Feature | Status | Verified Scene / Test |
|---|---|---|---|
| Core | Main Menu, 3D CharSelect, 3D Loading Screen (100% finish) | Working | `main_menu.tscn`, `loading_screen.tscn` |
| Movement | Walk / Run / Sprint / Jump / Roll-Land / Dodge | Working | `verdant_reach.tscn` |
| Movement | Crouch, Stealth, Stamina & 4-Way Directional Dodge | Working | `test_phase1_advanced_movement.gd` |
| Traversal | Climbing (Stamina), Ledge Hang + Shimmy, Mantle & 3D Glider | Working | `test_phase7_traversal.gd` (33/33), `test_phase2_advanced_traversal.gd` (33/33) |
| Traversal | Gameplay Water Swimming, Diving & Underwater FX (`WaterVolume3D`) | Working | `test_phase2_advanced_traversal.gd` (33/33), Crystal Pool in `verdant_reach.tscn` |
| Exploration | 5 Interconnected Regions, `ExplorationManager`, 3 Hidden Locations, Persistent Chests & Lore, Ambient Wildlife, Discovery Banner | Working | `test_phase3_open_world_exploration.gd` (26/26), `verdant_reach.tscn` |
| Navigation | Grid Fog of War, Real-Time `CompassHUD`, Custom Map Markers, Quest/Pin Tracking, Safe Fast Travel & Minimap Prefs | Working | `test_phase4_map_and_navigation.gd` (18/18), `verdant_reach.tscn` |
| Physics & Puzzles | Carry/Drop/Throw/Push/Pull/Rotate Props, Pressure Plates, Levers, Mechanism Gates, Destructibles & 6 Mixamo Clips (84 total) | Working | `test_phase5_physics_interaction.gd` (33/33), `verdant_reach.tscn` |
| Ancient Powers | `AetherEnergyComponent` + **Ether Grip**, **Echo Pulse**, **Chrono Seal**, **Rift Step**, **Aether Sight**, Progression & HUD Pill | Working | `test_phase6_ancient_powers.gd` (20/20), `verdant_reach.tscn` |
| Shrines & Puzzles | `ShrineTrialController`, `MirrorBeamPuzzle`, `WaterRoutingPuzzle`, 3-Level `PuzzleHintStone`, `DungeonKeyInteractable` + `LockedDungeonDoor` | Working | `test_phase7_shrines_and_puzzles.gd` (19/19), `test_phase8_hollowlight_sanctum.gd` (21/21) |
| Quests & Story | `QuestManager`, `DialogueManager`, `QuestNPC` (Elder Rowan & Scout Mara), Branching Choices, Hidden Quests, Escort, Journal UI & Persistence | Working | `test_phase8_quest_system.gd` (21/21), `verdant_reach.tscn` |
| Living NPCs | 13 Realistic Rigged 3D PBR NPCs (9 Sunfall Village + 4 Royal Castle): `QueenResidenceController` (Queen Seraphina strictly in Royal Castle across 6 royal zones), King Aldric, 2 animated `SK_Knight_Animated.glb` Royal Guards (`RoyalGuardController`, 67 bones, 4 clips), `NPCDestinationReservationManager`, Blacksmith Workshop/Forge/Anvil, Quest Board, Healer Cauldron, solid obstacle collision | Working | `test_royal_castle_and_village_life.gd` (35/35), `test_npc_movement_and_world_loading.gd` (19/19), `test_realistic_3d_npcs.gd` (18/18), `test_phase9_living_npcs.gd` (21/21) |
| Castle & Medieval World | Modular AN Castle Vol4 Royal Castle, `medieval-throne.glb`, LastWizard interiors/props & `CastleFireVFX` (fireplace, torches, candles), Medieval Buildings Sampler (Avonmere House, Granite Watchtower, Wolfhold Barracks), and 9 Medieval Ruins GLBs (`WorldAssetValidator` 569 meshes, 0 issues) | Working | `test_royal_castle_and_village_life.gd` (35/35), `verdant_reach.tscn` |
| Combat | Dragon Sword, 6 `WeaponStyleData` Presets, Combos, Charged Attack, Block, Timed Parry, Perfect Dodge, Counterattack, Aerial Attack, `LockOnController`, 3 Elemental Skills & 7 VFX Addons | Working | `test_phase10_action_combat.gd` (21/21), `test_phase4_combat.gd` |
| Enemies & Boss | `EnemyProfileData` (4 Difficulty Tiers), 12-State AI (FOV, Crouch Stealth, LOS, Sound Investigate/Search, Tactical Guard/Retreat), `EnemyCampController` (**Sunleaf Raider Camp**), Persistent Clears/Uniques, Slime, Goblin, Scout, Stone Sentinel, 4.32m Demon Lord Boss | Working | `test_phase11_enemy_ai.gd` (30/30), `test_phase7_world_boss_perf.gd` (21/21) |
| Dungeon | 8-Room Hollowlight Sanctum (2 Puzzles, Hazards, Guardian, Reward) | Working | `test_phase8_hollowlight_sanctum.gd` (21/21) |
| World RPG | Physics Interaction, NPCs, Cooking, Gathering, Weather, Mounts, Shop | Pending (Phases 5–20) | Scheduled sequentially |
