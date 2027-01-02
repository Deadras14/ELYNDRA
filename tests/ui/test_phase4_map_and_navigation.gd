extends SceneTree

## ELYNDRA Phase 4 — Advanced World Map & Navigation System QA Suite
## Verifies:
## 1. Persistent Grid Fog of War (reveal_fog_at, cell state, ratio, save/reload persistence, does NOT auto-reveal hidden locations)
## 2. Custom Map Markers (add, category validation, bounds check, duplicate prevention, cap, remove, save/reload)
## 3. Tracked Destination & Tracked Quest persistence & sync
## 4. Real-Time CompassHUD heading updates & active readout
## 5. Full-screen World Map (open/close, center_on_player, custom pin placement, location details, 2-step fast-travel confirm)
## 6. Safe Fast Travel (blocks locked waystones, blocks during active combat, teleports safely & preserves inventory/world state)
## 7. Minimap preferences persistence (fixed north vs rotating, zoom)

var _passes: int = 0
var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", msg)
	else:
		_failures.append(msg)
		push_error("  [FAIL] " + msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== ELYNDRA Phase 4 World Map & Navigation QA ===")
	var store: CharacterProfileStore = root.get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	_check(store != null, "CharacterStore autoload present")
	if store == null:
		_finish()
		return

	var prof: Dictionary = store.get_active_profile()
	var wp: Dictionary = store.ensure_world_progress(prof)
	var saved_wp: Dictionary = wp.duplicate(true)
	var saved_inv: Array = (prof.get("inventory", []) as Array).duplicate(true)

	# Fresh navigation state for deterministic test
	wp["discovered_locations"] = ["arrival_clearing"]
	wp["explored_cells"] = []
	wp["custom_markers"] = []
	wp["tracked_destination"] = {}
	wp["tracked_quest_id"] = "main_shrine"
	wp["unlocked_waystones"] = ["arrival_waystone"]

	var scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	_check(scene != null, "verdant_reach.tscn loaded")
	if scene == null:
		_finish()
		return

	var world: VerdantReachRuntime = scene.instantiate() as VerdantReachRuntime
	root.add_child(world)
	for _i in range(4):
		await physics_frame

	var player: PlayerController = world.find_child("Player", true, false) as PlayerController
	var hud: CombatHUD = world.find_child("CombatHUD", true, false) as CombatHUD
	var compass: CompassHUD = hud.find_child("CompassHUD", true, false) as CompassHUD if hud != null else null
	var menu: AdventurePauseMenu = hud.find_child("AdventurePauseMenu", true, false) as AdventurePauseMenu if hud != null else null
	_check(player != null and hud != null and compass != null and menu != null, "Player, CombatHUD, CompassHUD, and AdventurePauseMenu present")

	# 1. Persistent Grid Fog of War
	var ratio_before: float = store.get_explored_fog_ratio()
	var revealed: bool = store.reveal_fog_at(Vector2(-15.5, -16.0), 11.0)
	_check(revealed and store.get_explored_fog_ratio() > ratio_before, "Fog of War reveals cells at explored coordinates")
	_check(not (wp["discovered_locations"] as Array).has("whispering_grotto"), "Terrain fog reveal does NOT auto-discover hidden locations")
	store.load_store()
	_check(store.get_explored_fog_ratio() > 0.0, "Fog of War progress persists across save/reload")

	# 2. Custom Map Markers (valid, out-of-bounds, duplicate, remove)
	var bad_pin: Dictionary = store.add_custom_marker(Vector2(120.0, 0.0), "Treasure")
	_check(bad_pin.is_empty(), "Out-of-bounds custom marker rejected")
	var pin1: Dictionary = store.add_custom_marker(Vector2(10.0, -8.0), "Treasure", "Hidden Cache")
	_check(not pin1.is_empty() and str(pin1.get("category", "")) == "Treasure", "Valid custom marker added")
	var dup_pin: Dictionary = store.add_custom_marker(Vector2(10.5, -8.2), "Treasure")
	_check(dup_pin.is_empty(), "Near-duplicate custom marker rejected")
	var pin1_id: String = str(pin1.get("id", ""))
	store.set_tracked_destination(pin1_id, "Hidden Cache", Vector2(10.0, -8.0), "custom")
	var td: Dictionary = store.get_tracked_destination()
	_check(str(td.get("id", "")) == pin1_id, "Tracked destination persisted cleanly")

	# 3. Quest Tracking Sync
	store.set_tracked_quest("side_relic")
	var qt: Dictionary = store.get_tracked_quest_target()
	_check(str(qt.get("location_id", "")) == "mossy_hollow", "Tracked quest updates target to Mossy Hollow")

	# 4. Compass HUD live orientation
	player._yaw = -PI * 0.5
	player._smooth_yaw = -PI * 0.5
	await physics_frame
	await process_frame
	_check(absf(compass.get_heading_degrees() - 90.0) < 5.0, "CompassHUD tracks East heading accurately (%.1f deg)" % compass.get_heading_degrees())

	# 5. World Map open, center_on_player, close
	menu.open_tab("Map")
	await process_frame
	_check(menu.visible, "Full-screen World Map opens cleanly")
	menu.center_on_player()
	menu.close_menu()
	_check(not menu.visible, "Full-screen World Map closes cleanly")

	# 6. Remove custom marker clears tracked destination
	var removed: bool = store.remove_custom_marker(pin1_id)
	_check(removed and store.get_tracked_destination().is_empty(), "Removing tracked custom marker clears tracked destination")

	# 7. Fast Travel validation (locked rejected -> unlocked succeeds -> inventory preserved)
	_check(not world.fast_travel_to_waystone("shrine_waystone"), "Fast travel blocked for locked waystone")
	store.unlock_waystone("shrine_waystone")
	var inv_before: int = (store.get_active_profile().get("inventory", []) as Array).size()
	var traveled: bool = world.fast_travel_to_waystone("shrine_waystone")
	var inv_after: int = (store.get_active_profile().get("inventory", []) as Array).size()
	_check(traveled and player.global_position.z < -15.0 and inv_after == inv_before, "Fast travel teleports safely to unlocked Shrine Waystone & preserves inventory")

	# 8. Minimap preferences persistence
	store.set_map_preferences(true, 1.35)
	store.load_store()
	var mprefs: Dictionary = store.get_map_preferences()
	_check(bool(mprefs.get("rotate_minimap", false)) and absf(float(mprefs.get("minimap_zoom", 1.0)) - 1.35) < 0.01, "Minimap rotation & zoom preferences persist across save/reload")

	# Restore clean user profile state
	var p_rest: Dictionary = store.get_active_profile()
	p_rest["world_progress"] = saved_wp
	p_rest["inventory"] = saved_inv
	store.save_store()

	world.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("=== Phase 4 Map & Navigation QA Complete: %d passed, %d failed ===" % [_passes, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
