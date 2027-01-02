# ELYNDRA — Existing Systems Audit Report (Phase 0)

- **Project Root**: `/Users/emerson/development/ELYNDRA`
- **Engine**: Godot `4.8.stable.official.6b1d9928d`
- **3D Authoring**: Blender `5.3.1`
- **Baseline Commit**: `4f0ba12` (main)
- **Inventory**: 126 `.gd` scripts, 32 `.tscn` scenes, 66 `.glb` models, 18 `.blend` sources, 31 `.gdshader` shaders, 7 VFX addons.

---

## 1. Fully Working Systems (Preserve & Extend)
- **Core App Flow & Threaded Loading**: `scenes/ui/main_menu.tscn` (`run/main_scene`) -> `scenes/ui/character_select.tscn` (4-slot roster, Kaelen & Lyra, create/delete `4->0`, outfit tint, zoom/rotate) -> `scenes/ui/loading_screen.tscn` (live 3D sanctuary backdrop + real `ResourceLoader.load_threaded_request()`, finishes visibly at `100%` + fade-out).
- **Character & Locomotion (`scripts/player/player_controller.gd`, `player_animation_controller.gd`)**:
  - `HERO_MALE_ANIMATED.glb` (Kaelen, 215 bones) & `HERO_FEMALE_ANIMATED.glb` (Lyra, 311 bones) sharing 71 retargeted Mixamo clips (`ELYNDRA_MIXAMO_LIB.glb` + `SkeletonProfileHumanoid`).
  - Walk/run/sprint `BlendSpace1D` speed-sync, Zelda-style variable jump + coyote time + jump buffer + smart roll/soft landing, snappy combat dodge with i-frames, single-source camera framing & `h_offset`/`v_offset` shake (no camera hair-clipping bug).
- **Climbing, Ledge Mantle & 3D Glider (`player_traversal_controller.gd`, `aetherwing_mantle.gd`)**:
  - Explicit Layer 6 (`bit 32`) + `"climbable_surface"` climbing with retargeted `climbing_up_wall`, `climbing_down_wall`, `climbing_to_top` ledge mantle, overhang rejection, and Warden's Overlook traversal course.
  - Original Blender 5.3.1 **Aetherwing Mantle** 3D glider (`448` tris) with wingtip `GPUParticles3D` trails, Shift boost (`9.2 m/s`), air drag, 8 glider states, and clean landing closure.
- **Combat, Abilities & Dragon Sword (`combat/`, `scripts/weapons/dragon_sword.gd`)**:
  - Authoritative `HealthComponent` (`reset()` / `reset_full()`), `HitboxComponent`, `HurtboxComponent`, `PlayerCombatController` (3-hit light combo, heavy, block, dodge), `DragonSword` (`LOD0–LOD3`, `RightHand`/`UpperChest` `[X]` toggle).
  - 3 elemental abilities (`Ember Bolt`, `Frost Pulse`, `Aegis Ward`) + 7 integrated VFX addons (`KromaFX3D`, `Glyphlux`, `Vulnalux`, `Cinelux`, `Arcflux` merged, `Vefects`, `VFXKit Boss Arsenal`).
- **Enemies, Combat Slots & Boss Battle (`combat/enemies/`)**:
  - `EnemyBase` + 9-state `EnemyStateMachine` + `CombatSlotManager` (8 radial non-overlapping slots) + territory leash + 3-tier AI distance throttling.
  - 5 animated enemies: `Forest Scout`, `Azure Slime`, `Goblin Skirmisher`, `Stone Sentinel`, and `4.32m` `Infernal Demon Lord` Boss (`DORMANT -> INTRO -> PHASE_1 -> PHASE_2 Enrage -> DEFEATED` + `guillotine_crown` boss attack).
- **Open World & Ancient Dungeon**:
  - `scenes/world/verdant_reach.tscn` (`96m × 96m`): Forest of Clearing + Sunfall Outpost Hamlet, Warden's Overlook, Ancient Ruins & Forgotten Shrine, Watchpost, Corrupted Boss Sanctum, expanded `NavigationRegion3D`, Waystones, Lore Tablet, Sunleaf Sigil Relic.
  - `scenes/dungeons/hollowlight_sanctum.tscn`: 8 connected rooms, **Puzzle One (Resonance Array)**, **Sunken Passage** timed hazards + climb bypass, **Guardian Hall (Stone Sentinel)**, **Puzzle Two (Seal Alignment)**, **Heart Chamber (`Heart of Hollowlight` relic)** & Overworld portals.
- **HUD, World Map, Minimap, Pause Menu & Persistence (`ui/`, `scripts/systems/`)**:
  - `CombatHUD` (HP/MP/EXP, dynamic Boss/Target bar, live parchment Minimap, quest tracker, Inventory/Equipment drawers), `MobileControls` (ornamental medallions, virtual joystick, contextual Interact/Climb/Glide pills), `AdventurePauseMenu` (Map with Fog of War + Waystone fast travel, Inventory, Journal, Status, Abilities, System).
  - `CharacterStore` (`user://elyndra_characters.json`) + 3-tier `QualitySettings` (`PERFORMANCE` / `BALANCED` / `HIGH`).

---

## 2. Partially Implemented Systems (Need Expansion in Upcoming Phases)
- **Swimming (Phase 2)**: `mixamo/swimming_to_edge` and `ANIM_SWIM_IDLE` are retargeted and wired in `PlayerAnimationController`, but gameplay water-volume swimming controller (water buoyancy, swim movement, surface exit) is not yet active in `PlayerTraversalController`.
- **Advanced Movement (Phase 1)**: Crouch (`mixamo/crouching_idle`, `mixamo/crouched_walking`) clips are loaded in `AnimationTree`, but crouch toggle input & stealth capsule height are not yet wired in `PlayerController`.
- **Questing & Progression (Phases 8 & 19)**: `CharacterStore` tracks world flags & basic exploration quests; needs structured multi-stage quest state machine (accept, track objectives, turn-in, EXP/level-up stat scaling).
- **Inventory & Equipment (Phase 14)**: Basic equip/unequip & relic storage exist in `CharacterStore`; needs loot drops from defeated enemies, weapon/armor stat variety, and consumables.
- **Audio (Phase 22)**: `CombatSFXBank` procedural SFX + Blue Slime WAVs exist; needs ambient biome soundscapes, music layers, and UI/puzzle audio cues.

---

## 3. Broken Systems
- **None** at baseline `4f0ba12`: all 4 core scenes (`main_menu.tscn`, `character_select.tscn`, `verdant_reach.tscn`, `hollowlight_sanctum.tscn`) pass Godot 4.8 headless validation with exit code `0` and zero script errors.

---

## 4. Missing Systems (Targeted by Expansion Phases)
- **Phase 5**: Physics-based object interaction (grab, carry, throw, push/pull crates/boulders, pressure plates).
- **Phase 9**: Friendly NPCs with dialogue UI, schedules, and quest givers (e.g. Sunfall Hamlet villagers/elders).
- **Phase 15**: Cooking & Food system (campfire cooking pot interaction, ingredient recipes, temporary buffs/healing food).
- **Phase 16**: Gathering & Crafting (harvestable herbs, ore nodes, enemy material drops, crafting recipes).
- **Phase 17**: Dynamic Weather & Day/Night environmental system (rain, wind gusts, sun cycle, gameplay effects).
- **Phase 18**: Mounts & Transportation (rideable mount entity, mount/dismount, stamina/gallop).
- **Phase 20**: Economy & Merchants (gold currency, merchant shop UI in Sunfall Hamlet, buy/sell).

---

## 5. Scene & Dependency Map
- `main_menu.tscn` -> `character_select.tscn` / `loading_screen.tscn`
- `loading_screen.tscn` -> `verdant_reach.tscn` <-> `hollowlight_sanctum.tscn`
- `verdant_reach.tscn` & `hollowlight_sanctum.tscn` instantiate `player.tscn`, `CombatHUD`, `MobileControls`, `CombatFeedback` (`ElyndraVFXHub`), `CombatSFXBank`, and enemy scenes under `scenes/enemies/`.
- Autoload: `CharacterStore` (`scripts/systems/character_profile_store.gd`).
