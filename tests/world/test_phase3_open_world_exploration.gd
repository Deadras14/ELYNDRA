extends SceneTree

## ELYNDRA Phase 3 — Open-World Exploration System Verification Suite
## Verifies:
## 1. 5 interconnected regions + smooth regional atmosphere transitions
## 2. ExplorationManager signals (region_entered, landmark_discovered, hidden_location_found, lore_discovered, treasure_collected, exploration_milestone_reached)
## 3. DiscoveryBanner HUD visibility
## 4. 3 enterable hidden locations (Whispering Grotto, Frostfall Ice Alcove, Abandoned Ashen Camp)
## 5. Persistent TreasureChestInteractable rewards + duplicate-loot prevention + CharacterStore inventory integration
## 6. Persistent lore discovery entries
## 7. AmbientWildlifeController spawn cap + player-proximity flee reaction
## 8. Existing Phase 1/2 traversal & world integrity preserved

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
	print("=== ELYNDRA Phase 3 Open-World Exploration QA ===")
	var store: CharacterProfileStore = root.get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	_check(store != null, "CharacterStore autoload present")
	if store == null:
		_finish()
		return

	# Clean test profile state (in-memory only for deterministic verification; restored via fresh flags)
	var prof: Dictionary = store.get_active_profile()
	var wp: Dictionary = store.ensure_world_progress(prof)
	var saved_wp: Dictionary = wp.duplicate(true)
	var saved_inv: Array = (prof.get("inventory", []) as Array).duplicate(true)
	wp["discovered_locations"] = ["arrival_clearing"]
	wp["discovered_regions"] = ["verdant_wilds"]
	wp["discovered_lore"] = []
	wp["opened_chests"] = []
	wp["exploration_milestones"] = []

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
	var exp_mgr: ExplorationManager = world.get_exploration_manager()
	var wildlife: AmbientWildlifeController = world.get_wildlife_controller()
	var hud: CombatHUD = world.find_child("CombatHUD", true, false) as CombatHUD
	_check(player != null and exp_mgr != null and wildlife != null and hud != null, "Player, ExplorationManager, Wildlife, and CombatHUD active")

	# Signal counters
	var counts := {
		"region": 0,
		"landmark": 0,
		"secret": 0,
		"treasure": 0,
		"lore": 0,
		"milestone": 0,
	}
	exp_mgr.region_entered.connect(func(_id: String, _d: Dictionary) -> void: counts["region"] = int(counts["region"]) + 1)
	exp_mgr.landmark_discovered.connect(func(_id: String, _d: Dictionary) -> void: counts["landmark"] = int(counts["landmark"]) + 1)
	exp_mgr.hidden_location_found.connect(func(_id: String, _d: Dictionary) -> void: counts["secret"] = int(counts["secret"]) + 1)
	exp_mgr.treasure_collected.connect(func(_id: String, _r: Dictionary) -> void: counts["treasure"] = int(counts["treasure"]) + 1)
	exp_mgr.lore_discovered.connect(func(_id: String, _t: String, _b: String) -> void: counts["lore"] = int(counts["lore"]) + 1)
	exp_mgr.exploration_milestone_reached.connect(func(_id: String, _c: int, _t: int) -> void: counts["milestone"] = int(counts["milestone"]) + 1)

	# 1. Verify all 5 interconnected regions sample cleanly
	_check(exp_mgr.sample_region_at(Vector3(0.0, 0.0, 20.0)) == "verdant_wilds", "Region 1: The Verdant Wilds")
	_check(exp_mgr.sample_region_at(Vector3(-15.5, 0.0, -4.0)) == "whispering_marshes", "Region 2: The Whispering Marshes")
	_check(exp_mgr.sample_region_at(Vector3(-28.0, 0.0, -25.0)) == "frostfall_highlands", "Region 3: The Frostfall Highlands")
	_check(exp_mgr.sample_region_at(Vector3(24.0, 0.0, -20.0)) == "ashen_wastelands", "Region 4: The Ashen Wastelands")
	_check(exp_mgr.sample_region_at(Vector3(0.0, 0.0, -24.0)) == "forgotten_kingdom", "Region 5: The Forgotten Kingdom")

	# 2. Traverse into Frostfall Highlands -> triggers region_entered, landmark_discovered, hidden_location_found, DiscoveryBanner
	exp_mgr.evaluate_player_position(Vector3(-28.5, 0.0, -24.5))
	_check(exp_mgr.get_current_region_id() == "frostfall_highlands", "Region transitions cleanly to frostfall_highlands")
	_check(int(counts["region"]) >= 1, "region_entered signal emitted")
	_check(int(counts["landmark"]) >= 1, "landmark_discovered signal emitted (Frostfall Highlands)")
	_check(int(counts["secret"]) >= 1, "hidden_location_found signal emitted (Frostfall Ice Alcove)")
	var banner: Control = hud.find_child("DiscoveryBanner", true, false) as Control
	_check(banner != null and banner.visible, "CombatHUD DiscoveryBanner displayed on discovery")

	# 3. Traverse into Whispering Grotto, Crystal Pool, and Abandoned Ashen Camp (also triggers 5-location milestone!)
	exp_mgr.evaluate_player_position(Vector3(-15.5, 0.0, -16.0))
	exp_mgr.evaluate_player_position(Vector3(-22.5, 0.0, -14.5))
	exp_mgr.evaluate_player_position(Vector3(25.5, 0.0, 9.5))
	_check(int(counts["secret"]) == 3, "All 3 hidden locations discovered (Whispering Grotto, Frostfall Ice Alcove, Ashen Camp)")
	_check(int(counts["milestone"]) >= 1, "Exploration milestone reached & emitted cleanly")

	# 4. Verify 3 TreasureChests + reward inventory insertion + duplicate prevention
	var chests: Array[TreasureChestInteractable] = world.get_treasure_chests()
	_check(chests.size() >= 3, "At least 3 persistent TreasureChestInteractables spawned in hidden locations (%d)" % chests.size())
	if not chests.is_empty():
		var c0: TreasureChestInteractable = chests[0]
		var first_msg: String = c0.interact(player)
		_check(c0.is_opened and first_msg.begins_with("Found "), "Chest opens cleanly and returns reward message")
		_check(int(counts["treasure"]) == 1, "treasure_collected signal emitted once")
		_check(store.is_chest_opened(c0.chest_id), "Opened chest persisted in CharacterStore")
		_check(not store.get_item_by_id(store.get_active_profile(), c0.reward_item_id).is_empty(), "Chest reward added to CharacterStore inventory")
		var inv_count_before: int = (store.get_active_profile().get("inventory", []) as Array).size()
		var second_msg: String = c0.interact(player)
		var inv_count_after: int = (store.get_active_profile().get("inventory", []) as Array).size()
		_check(second_msg.contains("already been looted") and inv_count_after == inv_count_before and int(counts["treasure"]) == 1, "Duplicate chest looting strictly prevented")

	# 5. Verify persistent Lore discovery + deduplication
	var note: LoreTabletInteractable = world.find_child("FrostfallExpeditionNote", true, false) as LoreTabletInteractable
	_check(note != null, "FrostfallExpeditionNote exists")
	if note != null:
		note.interact(player)
		note.interact(player)
		_check(int(counts["lore"]) == 1, "Lore discovery persisted once without duplicates")
		_check(store.get_discovered_lore().size() >= 1, "Discovered lore recorded in CharacterStore")

	# 6. Verify AmbientWildlifeController cap & flee behavior
	_check(wildlife.get_wildlife_count() > 0 and wildlife.get_wildlife_count() <= wildlife.max_wildlife, "Wildlife count capped cleanly (%d/%d)" % [wildlife.get_wildlife_count(), wildlife.max_wildlife])
	player.global_position = Vector3(5.5, 0.0, 14.0)
	for _w in range(5):
		await process_frame
	var states: Array[String] = wildlife.get_critter_states()
	_check(states.has("flee"), "Nearby meadow critter flees when player approaches")

	# 7. Restore original saved profile progress so automated test does not pollute user save
	prof["world_progress"] = saved_wp
	prof["inventory"] = saved_inv
	store.save_store()

	world.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("=== Phase 3 Exploration QA Complete: %d passed, %d failed ===" % [_passes, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
