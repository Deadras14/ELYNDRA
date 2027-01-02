# ELYNDRA — Phase 6 Implementation Summary

**Region:** The Verdant Reach (`res://scenes/world/verdant_reach.tscn`)  
**Runtime Controller:** `res://scripts/world/verdant_reach_runtime.gd` (`class_name VerdantReachRuntime`)

---

## 1. Architecture & Reuse

- **Zero Parallel Systems:** Reuses `PlayerController`, `PlayerAnimationController`, `PlayerCombatController`, `PlayerAbilityController`, `EnemyBase` (`forest_scout.tscn`), `InteractableProp`, `MobileControls`, `CombatHUD`, `CombatFeedback`, `CombatSFXBank`, and `QualitySettings`.
- **Minimal `.tscn` Compliance:** `scenes/world/verdant_reach.tscn` contains only the root `Node3D` + attached `verdant_reach_runtime.gd`; all geometry, colliders, interactables, navigation, and HUD nodes are assembled cleanly in `_ready()`.
- **Terrain & Collision:** Procedural `96m × 96m` (`72 × 72` quads) `ArrayMesh` with matching `create_trimesh_shape()` `StaticBody3D` (`collision_layer = 1`), natural rising rim cliffs (`r > 35m`), gentle playable slopes (`< 18°`), and a shallow fordable brook (`WhisperingBrookWater`, `WATER_LEVEL = -0.30`).
- **Navigation & Encounter:** Lightweight `NavigationRegion3D` (`WatchpostNavRegion`) covering the Sunken Watchpost (`X: 7..24, Z: -11..8`) with a patrolling **Forest Scout** (`patrol_waypoints` + `set_target(_player)` + direct-steering fallback).
- **Atmosphere & Mobile Optimization:**
  - Golden-hour `DirectionalLight3D` (`#fff1d0`, subtle slow energy breathing `±0.06` in `_process`) + `ProceduralSkyMaterial` + `FOG_MODE_DEPTH` haze.
  - GPU-instanced `VerdantStylizedGrass` (`MultiMeshInstance3D` with `elyndra_grass.gdshader`, `380` high / `220` mobile instances, shadow casting off).
  - Single-draw-call `AmbientPollenMotes` (`36` instances, no per-particle scripts, shadow casting off).

---

## 2. Checkpoint & Session State Limitations

- Because ELYNDRA does not yet have a persistent disk save/load system or full item inventory, Phase 6 intentionally uses isolated scene-local session state on `VerdantReachRuntime`:
  - `respawn_position: Vector3` (defaults to Arrival Clearing `(0, y, 22)`, updated by `ArrivalWaystone`)
  - `collected_relics: Array[StringName]`
  - `shrine_activated: bool`
  - `gate_opened: bool`
- On player defeat (`health.died`), a `2.2s` timer restores the player to `respawn_position` with full HP via `health.reset_full()`.
- **Future Save-System Handoff:** A future Save System phase can serialize these four fields directly without refactoring the interactable classes.

---

## 3. UI Extensions (`ui/combat/combat_hud.gd`)

- Added dismissible **Lore Reader Panel** (`show_lore_panel`, `hide_lore_panel`, `is_lore_panel_open`, closes via `[ESC]` or `LoreCloseButton`), positioned in the upper-center safe zone (`offset_top = 92..290`) so it never overlaps the Virtual Joystick, action buttons, or skill medallions.
- Added auto-fading **Region Banner** (`show_region_banner("THE VERDANT REACH", "Forgotten Frontier of the Ancients")`) and `set_quest_text()` for live exploration objective tracking.
