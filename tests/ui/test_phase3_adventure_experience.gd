extends SceneTree

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS: %s" % msg)
	else:
		print("  FAIL: %s" % msg)
		_failures += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== PHASE 3 ADVENTURE PAUSE MENU, WORLD MAP, JOURNAL & FAST TRAVEL QA ===")
	var store: CharacterProfileStore = root.get_node_or_null("CharacterStore") as CharacterProfileStore
	_check(store != null, "CharacterStore active")
	if store == null:
		quit(1)
		return

	# Snapshot original state
	var orig_profiles: Array[Dictionary] = []
	for p in store.profiles:
		orig_profiles.append(p.duplicate(true))
	var orig_active: String = store.active_character_id

	# 1. Main Title Screen Continue/New + Ambient Audio
	var mm: Node = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(mm)
	await process_frame
	var enter_btn: Button = mm.find_child("EnterWorldButton", true, false) as Button
	_check(enter_btn != null and enter_btn.text == "Continue Adventure", "Main Title has Continue Adventure button")
	_check(mm.find_child("TitleAmbientMusic", true, false) != null, "Main Title has ambient audio player")
	mm.queue_free()
	await process_frame

	# 2. Verdant Reach: Pause Menu tabs, World Map zoom, Journal, Save Game, Waystone Unlock & Fast Travel
	var vr: VerdantReachRuntime = (load("res://scenes/world/verdant_reach.tscn") as PackedScene).instantiate() as VerdantReachRuntime
	root.add_child(vr)
	for _i in range(6):
		await physics_frame

	var player: PlayerController = vr.get_node_or_null("Player") as PlayerController
	var hud: CombatHUD = vr.get_node_or_null("CombatHUD") as CombatHUD
	var pause_menu: AdventurePauseMenu = hud.get_adventure_menu()
	var shrine_ws: CheckpointInteractable = vr.get_node_or_null("ShrineWaystone") as CheckpointInteractable
	_check(pause_menu != null, "AdventurePauseMenu mounted in CombatHUD")
	_check(shrine_ws != null, "Northern ShrineWaystone present in Verdant Reach")

	# Verify locked Waystone cannot be fast-traveled to before unlocking
	var blocked_travel: bool = vr.fast_travel_to_waystone("shrine_waystone")
	_check(not blocked_travel or store.is_waystone_unlocked("shrine_waystone"), "Locked ShrineWaystone blocks unauthorized fast travel")

	# Unlock ShrineWaystone via real interact()
	shrine_ws.interact(player)
	_check(store.is_waystone_unlocked("shrine_waystone"), "ShrineWaystone unlocked via interaction")

	# Fast travel from Arrival Clearing to Forgotten Shrine Waystone
	var start_z: float = player.global_position.z
	var traveled: bool = vr.fast_travel_to_waystone("shrine_waystone")
	_check(traveled and player.global_position.z < -15.0 and absf(player.global_position.z - start_z) > 20.0, "Fast travel moved player to Forgotten Shrine (z=%.1f -> %.1f)" % [start_z, player.global_position.z])

	# Open Pause Menu and test every tab (Map, Inventory, Journal, Status, Abilities, System + Save Game)
	pause_menu.open_tab("Map")
	_check(pause_menu.visible, "AdventurePauseMenu opens on World Map")
	var zin: Button = pause_menu.find_child("MapZoomInBtn", true, false) as Button
	if zin != null:
		zin.pressed.emit()
	_check(pause_menu.find_child("WorldMapCanvas", true, false) != null, "WorldMapCanvas active")

	for tab in ["Inventory", "Journal", "Status", "Abilities", "System"]:
		var tb: Button = pause_menu.find_child("PauseTab_" + tab, true, false) as Button
		_check(tb != null, "Pause tab found: %s" % tab)
		if tb != null:
			tb.pressed.emit()

	var save_btn: Button = pause_menu.find_child("PauseSaveGameBtn", true, false) as Button
	_check(save_btn != null, "Save Game button found in System tab")
	if save_btn != null:
		save_btn.pressed.emit()

	var ret_btn: Button = pause_menu.find_child("PauseReturnBtn", true, false) as Button
	ret_btn.pressed.emit()
	_check(not pause_menu.visible, "Return to Game closes AdventurePauseMenu cleanly")

	vr.queue_free()
	await process_frame

	# Restore original profiles cleanly
	store.profiles = orig_profiles
	store.active_character_id = orig_active
	store.save_store()

	if _failures == 0:
		print("PHASE3_ADVENTURE_QA_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("PHASE3_ADVENTURE_QA_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)
