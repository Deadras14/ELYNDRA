# ELYNDRA — Development Log

## 2027-01-02 — Phase 0: Project Audit & Architecture Baseline
- Audited full ELYNDRA project at commit `4f0ba12` (126 `.gd` scripts, 32 `.tscn` scenes, 66 `.glb` models, 18 `.blend` sources, 7 VFX addons).
- Verified all 4 core playable scenes (`main_menu.tscn`, `character_select.tscn`, `verdant_reach.tscn`, `hollowlight_sanctum.tscn`) pass Godot 4.8 headless validation with exit code `0` and zero script errors.
- Created `EXISTING_SYSTEMS_REPORT.md`, `ELYNDRA_MASTER_ROADMAP.md`, `ELYNDRA_DEVELOPMENT_LOG.md`, `ELYNDRA_FEATURE_STATUS.md`, and `ELYNDRA_BUG_TRACKER.md`.
- Ready to proceed sequentially starting with **Phase 1 (Advanced Character Movement)** & **Phase 2 (Swimming)**.

## 2027-01-02 — Phase 1: Advanced Character Movement System
- Extracted & retargeted 4 new directional dodge Mixamo FBX clips (`standing_dodge_forward`, `standing_dodge_backward`, `standing_dodge_left`, `standing_dodge_right`) into `ELYNDRA_MIXAMO_LIB.glb` (75 total Mixamo clips).
- Created reusable `StaminaComponent` (`scripts/player/stamina_component.gd`) wired to sprint drain, exhaustion hysteresis, dodge cost, regeneration delay, and a new amber stamina bar in `CombatHUD`.
- Implemented Crouch/Stealth (`KEY_CTRL`) in `PlayerController` with capsule resize (`1.75m <-> 1.12m`), overhead ceiling clearance raycast, and `CrouchIdle`/`CrouchWalk` animations.
- Verified via `test_phase1_advanced_movement.gd`, `test_phase4_combat.gd`, and `test_all_buttons.gd`.

## 2027-01-02 — Phase 2: Advanced Traversal System (Climbing Stamina, Ledge Hang, Swimming, Diving & Glider Boost)
- Extracted & retargeted 3 new Mixamo traversal FBX clips (`Hanging.fbx` -> `hanging`, `Treading Water.fbx` -> `treading_water`, `Run To Dive.fbx` -> `run_to_dive`) into `ELYNDRA_MIXAMO_LIB.glb` (78 total Mixamo clips), wired into `PlayerAnimationController` (`LedgeHang`, `SwimIdle`, `SwimForward`, `SwimDive`) for both `HERO_MALE` and `HERO_FEMALE`.
- Upgraded `PlayerTraversalController` with `StaminaComponent` drain/exhaustion release during climbing & ledge hanging, `LEDGE_HANGING` (sideways shimmy, mantle-up, drop), `SWIMMING` & `DIVING` (buoyancy, seabed clamp, mobile-safe underwater tint & bubbles, shore exit), and stamina-backed Glider Shift-boost fallback.
- Created reusable `WaterVolume3D` (`scripts/world/water_volume_3d.gd`) and carved the **Crystal Pool** deep swim/dive basin along northern Whispering Brook in `verdant_reach_runtime.gd`.
- Verified via `test_phase2_advanced_traversal.gd` (33/33 PASS), `test_phase7_traversal.gd` (33/33 PASS), `test_phase1_advanced_movement.gd` (27/27 PASS), `test_phase6_verdant_reach.gd` (PASS), and `test_phase4_combat.gd` (PASS).

## 2027-01-02 — Phase 3: Open-World Exploration System
- Audited existing world architecture in `docs/expansion/ELYNDRA_WORLD_AUDIT.md`.
- Created modular `ExplorationManager` (`scripts/world/exploration_manager.gd`) supporting 5 interconnected geographic regions (**The Verdant Wilds**, **The Whispering Marshes**, **The Frostfall Highlands**, **The Ashen Wastelands**, **The Forgotten Kingdom**) with smooth sun/fog atmosphere blending, 15 discoverable locations, exploration milestones, and 6 integration signals for future phases.
- Added **Frostfall Highlands** alpine snow/ice ridge + 3 enterable hidden locations (**Whispering Grotto**, **Frostfall Ice Alcove**, **Abandoned Ashen Camp**) featuring persistent `TreasureChestInteractable` rewards (`warden_moss_charm`, `frostfall_crystal_pendant`, `ember_forged_signet`) and original ELYNDRA lore inscriptions persisted in `CharacterStore`.
- Created lightweight, distance-culled `AmbientWildlifeController` (`scripts/world/ambient_wildlife.gd`, strict cap `max_wildlife = 8`, soaring birds + wandering/fleeing meadow critters) and `CombatHUD.show_discovery_banner()`.
- Verified via `test_phase3_open_world_exploration.gd` (26/26 PASS), `test_phase2_advanced_traversal.gd` (33/33 PASS), and `test_phase6_verdant_reach.gd` (PASS, avg `16.56 ms/frame`).

## 2027-01-02 — Phase 4: Advanced World Map & Navigation System
- Audited existing navigation & map systems in `docs/expansion/ELYNDRA_NAVIGATION_AUDIT.md`.
- Upgraded `CharacterProfileStore` with backward-compatible persistence for `16×16` grid Fog of War (`explored_cells`, `reveal_fog_at()`, `get_explored_fog_ratio()`), Custom Map Markers (`8` categories, capped at `12`, bounds & duplicate validation), Tracked Destination, Tracked Quest Target, and Minimap preferences (`rotate_minimap`, `minimap_zoom`).
- Created real-time `CompassHUD` (`ui/navigation/compass_hud.gd`) displaying N/NE/E/SE/S/SW/W/NW bearings, tracked destination + distance, tracked quest diamond, and nearby discovered landmarks; upgraded `CombatHUD` Minimap with discovered landmarks, custom markers, tracked destination, and persisted preferences.
- Upgraded `AdventurePauseMenu` full-screen World Map with grid Fog of War, `Center` on player, `Add Pin` + category selector, `Remove Custom Pin`, `Track Destination`, enhanced Location Details (distance, explored %, category), and 2-step Fast Travel confirmation; added combat-state safety (`can_fast_travel()`) in `VerdantReachRuntime`.
- Verified via `test_phase4_map_and_navigation.gd` (18/18 PASS), `test_phase3_open_world_exploration.gd` (26/26 PASS), and `test_phase2_advanced_traversal.gd` (33/33 PASS).

## 2027-01-02 — Phase 5: Advanced Physics-Based Interaction System
- Audited existing interaction & physics systems in `docs/expansion/ELYNDRA_INTERACTION_AUDIT.md`.
- Extracted & retargeted 6 new Mixamo interaction FBX clips from `~/Downloads/` (`Carrying.fbx`, `Dropping.fbx`, `Throw In.fbx`, `Push.fbx`, `Pull Heavy Object.fbx`, `Spinning.fbx`) into `ELYNDRA_MIXAMO_LIB.glb` (**84 total Mixamo clips**), wired into `PlayerAnimationController` for both `HERO_MALE` and `HERO_FEMALE`.
- Upgraded `InteractableProp` with 14 capability categories, `interact_priority`, range, and wall line-of-sight checks in `PlayerController._refresh_interactable()`.
- Created modular `PlayerInteractionController`, `PhysicsPropBody` (carry, drop, weight-scaled throw, push/pull, snapped rotation, Phase 6 remote hooks), `PressurePlate3D` (weight threshold), `MechanicalLever3D`, `MechanismGate3D` (multi-input latched sliding door), and `DestructibleProp3D` (combat + thrown-impact breaking with persistent deduplication).
- Built the playable **Ancient Mechanism Courtyard** in `VerdantReachRuntime` with persistent state in `CharacterProfileStore` (`mechanism_states`, `destroyed_props`, `prop_transforms`).
- Verified via `test_phase5_physics_interaction.gd` (33/33 PASS), `test_phase4_map_and_navigation.gd` (18/18 PASS), and `test_phase3_open_world_exploration.gd` (26/26 PASS).

## 2027-01-02 — Phase 6: Ancient Powers & Special Abilities System
- Audited existing combat skills, MP HUD bar, and Phase 5 physics hooks in `docs/expansion/ELYNDRA_MAGIC_SYSTEM_AUDIT.md`.
- Created authoritative `AetherEnergyComponent` (`scripts/magic/aether_energy_component.gd`, bound directly to `CombatHUD._player_mp_bar`), reusable `AncientPowerData` Resource (`scripts/magic/ancient_power_data.gd`), and `AncientPowersController` (`scripts/magic/ancient_powers_controller.gd`).
- Implemented all 5 original ELYNDRA Ancient Powers (`[V]` switch, `[T]` cast, `[Z]` cancel, `[R]` rotate gripped): **Ether Grip** (remote Phase 5 `PhysicsPropBody` manipulation with wall collision check), **Echo Pulse** (expanding scan ring for `"echo_detectable"` mechanisms), **Chrono Seal** (localized per-object freeze preserving velocity without touching `Engine.time_scale`), **Rift Step** (wall/ground/headroom/bounds-validated spatial dash), and **Aether Sight** (mystical vision revealing `"aether_hidden"` runes).
- Added unlock/upgrade/selection persistence in `CharacterProfileStore`, compact Ancient Power HUD pill in `CombatHUD`, and `"echo_detectable"` / `"aether_hidden"` integration in `VerdantReachRuntime`.
- Verified via `test_phase6_ancient_powers.gd` (20/20 PASS), `test_phase5_physics_interaction.gd` (33/33 PASS), and `test_phase4_map_and_navigation.gd` (18/18 PASS).

## 2027-01-02 — Phase 7: Ancient Shrines, Dungeons & Advanced Puzzle System
- Audited existing 8-room `HollowlightSanctum`, `ResonanceArrayPuzzle`, `SealAlignmentPuzzle`, and Phase 5/6 hooks in `docs/expansion/ELYNDRA_DUNGEON_AUDIT.md`.
- Created reusable `ShrineDefinition` (`Resource`) + `ShrineTrialController` (trial completion, reward altar, duplicate-proof persistence), `PuzzleHintStone` (3-level gradual hints without auto-solving), real geometric `MirrorBeamPuzzle` (emitter -> rotatable mirror reflection -> receiver), `WaterRoutingPuzzle` (sluice valve -> aqueduct channel -> reservoir fill), and `DungeonKeyInteractable` + `LockedDungeonDoor` (inventory/key validation, optional key consumption, persistent unlock).
- Integrated **Sunbeam Mirror Sanctum** and **Brook Sluice Trial** into `VerdantReachRuntime`, plus **Sanctum Bronze Key**, **Locked Side Vault Door**, **Hollowlight Vault Chest**, and **Resonance Hint Stone** into `HollowlightSanctumRuntime`.
- Added persistent `completed_shrines`, `solved_puzzles`, `dungeon_keys`, and `unlocked_doors` in `CharacterProfileStore`.
- Verified via `test_phase7_shrines_and_puzzles.gd` (19/19 PASS) and `test_phase8_hollowlight_sanctum.gd` (21/21 PASS, avg `16.79 ms/frame`).

## 2027-01-02 — Phase 8: Complete Questing, Storyline & Mission System
- Audited existing quest flags & Journal UI in `docs/expansion/ELYNDRA_QUEST_SYSTEM_AUDIT.md` and authored original 3-chapter storyline in `docs/expansion/ELYNDRA_MAIN_STORY_STRUCTURE.md`.
- Created modular `QuestObjectiveData` & `QuestDefinition` Resources (`scripts/quests/`), event-driven `QuestManager` (7 playable quests across Main, Side, Hidden, Dungeon, Shrine, Escort, and Hunting categories with sequential objectives, prerequisites, quest chains, branching choice outcomes, failure/retry, and world consequences), `DialogueManager` (`scripts/dialogue/dialogue_manager.gd`), and `QuestNPC` (`scripts/npcs/quest_npc.gd`).
- Added **Elder Rowan** and escort-capable **Scout Mara** in Sunfall Hamlet (`VerdantReachRuntime`), interactive branching **Dialogue Panel** in `CombatHUD`, upgraded **Quest Journal** (`All/Main/Side/Hidden/Dungeon/Shrine/Completed` + `Track` button) in `AdventurePauseMenu`, and full `quest_state` persistence in `CharacterProfileStore`.
- Verified via `test_phase8_quest_system.gd` (21/21 PASS), `test_phase7_shrines_and_puzzles.gd` (19/19 PASS), and `test_phase6_ancient_powers.gd` (20/20 PASS).

## 2027-01-02 — Phase 9: Advanced NPC Intelligence & Living World Simulation
- Audited existing Sunfall Hamlet NPCs & dialogue in `docs/expansion/ELYNDRA_NPC_SYSTEM_AUDIT.md`.
- Created authoritative `WorldTimeManager` (`scripts/world/world_time_manager.gd`) driving game-world hours, days, 5 time periods, sun lighting mood, and weather/emergency event hooks, plus reusable `NPCProfileData` Resource (`scripts/npcs/npc_profile_data.gd`).
- Upgraded `QuestNPC` (`scripts/npcs/quest_npc.gd`) with explicit behavior states (`IDLE`, `WALKING`, `WORKING`, `TRADING`, `SOCIALIZING`, `PATROLLING`, `TRAVELING`, `RESTING`, `SLEEPING`, `FLEEING`, `ESCORTING`), hourly schedule evaluation, patrol/travel waypoints, weather shelter & emergency flee/patrol reactions, merchant business hours, social cooldowns, distance-based AI culling, and `get_debug_info()`.
- Populated **Sunfall Hamlet** with 5 living villagers (**Bram the Blacksmith**, **Talia the Merchant**, **Corin the Farmer**, **Warden Hal**, **Vesper the Traveler**) alongside **Elder Rowan** and **Scout Mara**, wired contextual time/occupation/relationship dialogue in `DialogueManager`, and persisted `npc_relationships` & anti-spam `npc_memory` in `CharacterProfileStore`.
- Verified via `test_phase9_living_npcs.gd` (21/21 PASS), `test_phase8_quest_system.gd` (21/21 PASS), and `test_phase7_shrines_and_puzzles.gd` (19/19 PASS).

## 2027-01-02 — Phase 10: Advanced Action Combat System
- Audited existing combat pipeline, Dragon Sword, and Mixamo combat clips in `docs/expansion/ELYNDRA_COMBAT_AUDIT.md`.
- Created `WeaponStyleData` Resource (`combat/data/weapon_style_data.gd`) supporting 6 configurable weapon styles (`sword`, `greatsword`, `dual_blades`, `spear`, `bow`, `magic_staff`) and `LockOnController` (`combat/player/lock_on_controller.gd`, `[TAB]` toggle / `[N]` switch, LOS + `"enemies"` group check, 3D reticle, smooth camera yaw tracking).
- Upgraded `PlayerCombatController` & `HurtboxComponent` with Charged Attacks (`[L]` hold/release, `1.2x–2.0x` damage, single stamina deduction, safe cancel), Timed Parry (`[Q]` window negating damage + opening counter window), Perfect Dodge (negates hit, `+15` stamina, counter window), Counterattack (`counter_1` -> `mixamo/standing_melee_attack_360_low`), and Aerial Attack (`aerial_1` -> `mixamo/jump_attack`, 1-per-jump guard + grounded reset).
- Wired parry, perfect-dodge, and lock-on notifications into `CombatHUD`.
- Verified via `test_phase10_action_combat.gd` (21/21 PASS), `test_phase4_combat.gd` (PASS, 0 failures), and `test_phase9_living_npcs.gd` (21/21 PASS).

## 2027-01-02 — Phase 11: Advanced Enemy AI & Creature Behavior System
- Audited existing enemy classes, state machine, `CombatSlotManager`, and spawning in `docs/expansion/ELYNDRA_ENEMY_AI_AUDIT.md`.
- Created reusable `EnemyProfileData` Resource (`combat/data/enemy_profile_data.gd`) supporting 4 difficulty tiers (`Standard`, `Veteran`, `Elite`, `Champion`) and archetype presets (`forest_scout`, `goblin_skirmisher`, `stone_sentinel`, `blue_slime`).
- Added 3 new enemy AI states (`EnemyInvestigateState`, `EnemySearchState`, `EnemyRetreatState`) and upgraded `EnemyBase` & `EnemyChaseState` with FOV cone + crouch stealth + LOS wall perception, sound disturbance investigation (`notify_sound_disturbance()` / `broadcast_sound_disturbance()`), short-term memory decay, non-omniscient LOS-break investigation, tactical guard/block (`hurtbox.is_blocking`), low-HP retreat, group alert propagation, unique enemy persistence, and `get_ai_debug_info()`.
- Created `EnemyCampController` (`combat/enemies/enemy_camp_controller.gd`) managing camp roster, bounded group alerts, duplicate-proof camp clear rewards, and `QuestManager` notifications; added `cleared_camps` & `defeated_unique_enemies` persistence in `CharacterProfileStore`.
- Integrated playable **Sunleaf Raider Camp** (`camp_sunleaf_raiders`, including Veteran unique `SunleafRaiderCaptain`) and profile presets into `VerdantReachRuntime`.
- Verified via `test_phase11_enemy_ai.gd` (30/30 PASS), `test_phase10_action_combat.gd` (21/21 PASS), `test_phase4_combat.gd` (PASS, 0 failures), and `verdant_reach.tscn --quit --scene` (exit code 0).

## 2027-01-02 — Realistic 3D NPC Character System Upgrade
- Inspected 10 downloaded realistic 3D PBR `.glb` NPC models from `~/Downloads` (verified all 10 were initially unrigged static meshes, with `jungle-explorer.glb` at 337,327 verts / 22.6 MB).
- Authored Blender 5.3.1 rigging, mobile-optimization, and animation pipeline (`blender/scripts/npcs/rig_and_animate_npcs.py`): normalized human heights (`1.70m–1.83m`) with feet aligned to `Y=0.0`, decimated `jungle-explorer.glb` (`337,327 -> 27,434` verts), capped textures at `1024px`, rigged all 10 models with a 17-bone humanoid `Skeleton3D`, and authored 11 NPC animations (`Idle`, `Walking`, `Running`, `Talking`, `Greeting`, `Waving`, `Pointing`, `Sitting`, `Standing`, `Working`, `Interacting`) exported to `assets/npcs/rigged/`.
- Upgraded `QuestNPC` (`scripts/npcs/quest_npc.gd`), `NPCProfileData`, and `scenes/npcs/elyndra_npc.tscn` with real 3D GLB model loading, `AnimationTree` (`AnimationNodeStateMachine`), `NavigationAgent3D`, distance-based LOD & `AnimationTree` culling for Android/iOS, player approach reactions, and interactive merchant shop purchasing.
- Integrated all 10 realistic 3D NPCs in Sunfall Hamlet (`VerdantReachRuntime` + `DialogueManager`): **Elder Rowan** (Wizard/Story), **Scout Mara** (Elf/Escort), **Bram the Blacksmith** (Blacksmith/Elf), **Talia the Merchant** (Interactive Shop), **Corin the Farmer**, **Warden Hal** (Guard), **Vesper the Traveler**, **Maren the Villager**, **Lyris the Healer** (HP Blessing), and **Lady Seraphina** (Royal/Story).
- Verified via `test_realistic_3d_npcs.gd` (18/18 PASS), `test_phase9_living_npcs.gd` (21/21 PASS), and `verdant_reach.tscn --quit --scene` (exit code 0).

## 2027-01-02 — Male Hero Character Selection Animation & Exclusive VFX Overhaul
- Diagnosed root cause of unnatural Male Hero animation in `scripts/ui/character_select.gd`: a single shared gameplay `PlayerAnimationController` was driving both heroes with Mixamo `power_up` / unarmed `breathing_idle` clips in `_process()`, causing arm/sword clipping and unnatural motion on `HERO_MALE_ANIMATED.glb`.
- Created dedicated `MaleHeroSelectionController` (`scripts/ui/selection/male_hero_selection_controller.gd`) with its own independent `AnimationPlayer` and 8 rest-pose-relative `SkeletonProfileHumanoid` animations (`MALE_SELECT_IDLE`, `MALE_SELECT_BREATHING`, `MALE_SELECT_WEIGHT_SHIFT`, `MALE_SELECT_WEAPON_READY`, `MALE_SELECT_WEAPON_INSPECT`, `MALE_SELECT_LOOK_AROUND`, `MALE_SELECT_VICTORY`, `MALE_SELECT_TRANSITION`) plus calm automatic idle variations.
- Created exclusive `MaleHeroSelectionVFX` (`scripts/ui/selection/male_hero_selection_vfx.gd`, node `MALE_HERO_SELECTION_VFX`) with golden foot particles, emerald platform ring, sword-attached particles, armor reflection light, golden silhouette rim light, and selection pulse.
- Separated female selection playback into `FemaleHeroSelectionController` (`scripts/ui/selection/female_hero_selection_controller.gd`) and wired strict male/female separation in `character_select.gd`.
- Verified via `test_male_hero_selection.gd` (12/12 PASS), `test_menu_and_character_flow.gd` (PASS, 0 failures), and `character_select.tscn --quit --scene` (exit code 0).

## 2027-01-02 — Male Hero Zero-T-Pose Fix & Cinematic Sword Showcase
- Measured live world bone transforms on `HERO_MALE_ANIMATED.glb` (`GeneralSkeleton`): discovered `LeftShoulder`/`RightShoulder` rest Y-axis points along `±X`, so procedural Euler Z offsets left `LeftHand.y = 1.74m` / `RightHand.y = 1.76m` (T-pose).
- Replaced procedural arm offsets in `MaleHeroSelectionController` (`scripts/ui/selection/male_hero_selection_controller.gd`) with real retargeted humanoid mocap clips from `ELYNDRA_MIXAMO_LIB.glb` (horizontal root motion stripped) across all 10 required states (`MALE_HERO_IDLE`, `MALE_HERO_BREATHING`, `MALE_HERO_WEIGHT_SHIFT`, `MALE_HERO_SWORD_READY`, `MALE_HERO_SWORD_RAISE`, `MALE_HERO_SWORD_SWING`, `MALE_HERO_SWORD_RECOVERY`, `MALE_HERO_SWORD_INSPECT`, `MALE_HERO_LOOK_AROUND`, `MALE_HERO_VICTORY`) + automatic 4-step sword showcase sequence (`READY -> RAISE -> SWING -> RECOVERY -> IDLE`).
- Verified mathematically zero T-pose: `LeftHand.y = 1.25m` (`0.42m` below `LeftUpperArm = 1.67m`) and `RightHand.y = 1.27m` (`0.42m` below `RightUpperArm = 1.69m`).
- Upgraded `MaleHeroSelectionVFX` (`scripts/ui/selection/male_hero_selection_vfx.gd`) with emerald-gold sword blade glow aura + light, live curved `ImmediateMesh` sword swing trail synchronized to `MALE_HERO_SWORD_SWING`, golden hero + emerald platform particles, selection pulse, and subtle hero aura.
- Verified via `test_male_hero_selection.gd` (21/21 PASS), `test_menu_and_character_flow.gd` (PASS, 0 failures), and `character_select.tscn --quit --scene` (exit code 0).

## 2027-01-02 — Male Hero Foot Sliding Fix & Premium 3D Character Selection Overhaul
- Measured foot sliding on `HERO_MALE_ANIMATED.glb` (`LeftFoot`/`RightFoot`): Mixamo leg/pelvis tracks combined with horizontal `Hips` locking caused `0.101m` side-to-side sliding in idle and `0.199m` vertical foot drift/pedestal penetration in sword swing.
- Implemented canonical lower-body stance locking (`_capture_grounded_lower_pose` + `_lock_lower_body_tracks` on `Root`, `Hips`, `Left/Right UpperLeg/LowerLeg/Foot/Toes`) across all 8 dedicated grounded states (`MALE_SELECTION_IDLE`, `MALE_SELECTION_BREATHING`, `MALE_SELECTION_WEIGHT_SHIFT`, `MALE_SELECTION_HEAD_TURN`, `MALE_SELECTION_SWORD_READY`, `MALE_SELECTION_SWORD_SWING`, `MALE_SELECTION_SWORD_RECOVERY`, `MALE_SELECTION_RETURN_IDLE`) while preserving full upper-body breathing, head turns, and sword showcase motion -> measured max foot drift reduced to **`0.0000m`** across all 7 showcase states.
- Created `MaleHeroSelectionPresentation` (`scripts/ui/selection/male_hero_selection_presentation.gd`) coordinating grounded animation, sword showcase sequence, and exclusive `MALE_HERO_SELECTION_VFX` independently from `FemaleHeroSelectionController`.
- Upgraded platform & stage visuals in `MaleHeroSelectionVFX` and `character_select.gd`: procedural ancient glowing emerald rune ring (`MalePlatformRunes`), boot contact shadow (`MaleFootContactShadow`), emerald ground up-light (`MaleGroundEmeraldLight`), periodic ambient energy pulse, 3-point studio fill light (`CharacterFillLight`), and desktop-safe `SSAO`.
- Verified via `test_male_hero_selection.gd` (15/15 PASS, `0.0000m` foot drift, `0.42m` arm drop), `test_menu_and_character_flow.gd` (PASS), and `character_select.tscn --quit --scene` (exit code 0).

## 2027-01-02 — Complete Male & Female Character Selection Animation & VFX Overhaul
- Created independent foot-contact controllers: `MaleFootContactController` (`scripts/ui/selection/male_foot_contact_controller.gd`) and `FemaleFootContactController` (`scripts/ui/selection/female_foot_contact_controller.gd`), each inspecting its own hero skeleton (`HERO_MALE_ANIMATED.glb` 215 bones vs `HERO_FEMALE_ANIMATED.glb` 311 bones) and locking lower-body tracks to `0.0000m` drift across all showcase states.
- Upgraded `FemaleHeroSelectionController` (`scripts/ui/selection/female_hero_selection_controller.gd`) with its own `FemaleSelectionAnimPlayer` and all 11 dedicated female showcase animations (`FEMALE_SELECTION_IDLE`, `BREATHING`, `WEIGHT_SHIFT`, `HEAD_TURN`, `WEAPON_READY`, `WEAPON_SHOWCASE`, `WEAPON_SWING`, `WEAPON_RECOVERY`, `LOOK_AROUND`, `VICTORY`, `RETURN_IDLE`) with graceful outward sword swing personality.
- Created exclusive `FemaleHeroSelectionVFX` (`scripts/ui/selection/female_hero_selection_vfx.gd`, node `FEMALE_HERO_SELECTION_VFX`) featuring emerald particles, golden accents, rotating runes, boot contact shadow, balanced lighting (equal brightness to Male Hero), weapon glow aura, live curved ribbon swing trail (`FemaleWeaponSwingTrail`), and unique selection pulse.
- Verified via `test_male_hero_selection.gd` (`DUAL_HERO_SELECTION_TEST`: 21/21 PASS — Male `0.0000m` drift / `0.42m` drop / 8 clips, Female `0.0000m` drift / `0.38m` drop / 11 clips, all 5 outfits & repeated switches isolated), `test_menu_and_character_flow.gd` (PASS), and `character_select.tscn --quit --scene` (exit code 0).

## 2027-01-02 — NPC Animation Overhaul, NPC AI Movement Fix & WorldLoadingManager (Gray-World Fix)
- Re-authored all 10 rigged NPC `.glb` animations in Blender 5.3.1 (`blender/scripts/npcs/rig_and_animate_npcs.py`) using world-space-axis similarity transforms (`world_euler_to_bone_quat`) so arms swing naturally forward/backward opposite the legs with restrained elbow bends (and gentler swing on robed/staffed NPCs: Queen, Wizard, Merchant).
- Upgraded `QuestNPC` (`scripts/npcs/quest_npc.gd`) with role-based town wandering (`NPC_WANDERING`, `NPC_WAITING`, `NPC_RETURNING_HOME`), immediate patrol waypoint advance when spawning on `waypoint[0]`, soft NPC-to-NPC collision avoidance, and authoritative horizontal velocity-to-animation synchronization (`_sync_animation_to_velocity` + speed-scaled playback so stationary NPCs never walk in place).
- Created `WorldLoadingManager` (`scripts/systems/world_loading_manager.gd`) and upgraded `LoadingScreen` (`scripts/ui/loading_screen.gd`) to run a true 7-stage asynchronous world-loading & 10-point Render Readiness Gate behind the loading screen overlay (`WorldEnvironment`, `Sky`, `DirectionalLight3D`, visible terrain meshes, active `Camera3D`, valid `Player` spawn, 10 NPCs, + 2 rendered warmup frames), preventing any transition into an incomplete/gray world and surfacing clear Retry errors on failure.
- Verified via `test_npc_movement_and_world_loading.gd` (14/14 PASS), `test_realistic_3d_npcs.gd` (18/18 PASS), `test_phase9_living_npcs.gd` (21/21 PASS), and `verdant_reach.tscn --quit --scene` (exit code 0).
