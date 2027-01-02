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
	print("=== MAIN MENU, CHARACTER SELECT & STORE VERIFICATION ===")
	var store: CharacterProfileStore = root.get_node_or_null("CharacterStore") as CharacterProfileStore
	_check(store != null, "CharacterStore autoload active")
	if store != null:
		var count_before: int = store.profiles.size()
		_check(count_before >= 2, "Default hero profiles seeded (count=%d)" % count_before)
		var kaelen: Dictionary = store.get_profile_by_id("char_kaelen")
		var lyra: Dictionary = store.get_profile_by_id("char_lyra")
		if not kaelen.is_empty() and not lyra.is_empty():
			var k_stats: Dictionary = store.get_total_stats(kaelen)
			var l_stats: Dictionary = store.get_total_stats(lyra)
			var k_eq: Dictionary = kaelen.get("equipped", {}) as Dictionary
			var l_eq: Dictionary = lyra.get("equipped", {}) as Dictionary
			_check(str(k_eq.get("weapon", "")) != str(l_eq.get("weapon", "")), "Kaelen and Lyra have distinct equipped weapons (%s vs %s)" % [str(k_eq.get("weapon", "")), str(l_eq.get("weapon", ""))])
			_check(int(k_stats.get("atk", 0)) != int(l_stats.get("atk", 0)) or int(k_stats.get("hp", 0)) != int(l_stats.get("hp", 0)), "Kaelen and Lyra have distinct attributes")
		var created: Dictionary = store.create_character("Aelindra", false, "Royal Cobalt")
		var cid: String = str(created.get("id", ""))
		_check(not cid.is_empty() and store.profiles.size() == count_before + 1, "Created custom character Aelindra (Female, Royal Cobalt)")
		var atk_before: int = int(store.get_total_stats().get("atk", 0))
		store.equip_item("oakhaven_longsword")
		var atk_after: int = int(store.get_total_stats().get("atk", 0))
		_check(atk_after > atk_before, "Equipping Oakhaven Runed Blade increased ATK (%d -> %d)" % [atk_before, atk_after])
		var deleted: bool = store.delete_character(cid)
		_check(deleted and store.profiles.size() == count_before, "Deleted temporary character cleanly")

	# 1. Main Menu scene
	var mm_packed: PackedScene = load("res://scenes/ui/main_menu.tscn") as PackedScene
	var mm: Node = mm_packed.instantiate()
	root.add_child(mm)
	await process_frame
	_check(mm.find_child("ElyndraLogo", true, false) != null, "Main Menu has ELYNDRA logo")
	_check(mm.find_child("EnterWorldButton", true, false) != null, "Main Menu has EnterWorldButton")
	_check(mm.find_child("CharacterSelectButton", true, false) != null, "Main Menu has CharacterSelectButton")
	var set_btn: Button = mm.find_child("SettingsButton", true, false) as Button
	var set_modal: Control = mm.find_child("SettingsModal", true, false) as Control
	_check(set_btn != null and set_modal != null, "Main Menu has Settings modal")
	set_btn.pressed.emit()
	_check(set_modal.visible, "Settings modal opens")
	var cred_btn: Button = mm.find_child("CreditsButton", true, false) as Button
	var cred_modal: Control = mm.find_child("CreditsModal", true, false) as Control
	cred_btn.pressed.emit()
	_check(cred_modal.visible and not set_modal.visible, "Credits modal opens and closes Settings")
	mm.queue_free()
	await process_frame

	# 2. Character Selection & Creation scene
	var cs_packed: PackedScene = load("res://scenes/ui/character_select.tscn") as PackedScene
	var cs: Node = cs_packed.instantiate()
	root.add_child(cs)
	await process_frame
	await process_frame
	_check(cs.find_child("PreviewHeroModel", true, false) != null, "Character Select renders 3D full-body hero model")
	_check(cs.find_child("RotateLeftButton", true, false) != null and cs.find_child("RotateRightButton", true, false) != null, "Character Select has rotation buttons")
	var create_btn: Button = cs.find_child("CreateCharacterButton", true, false) as Button
	var create_panel: Control = cs.find_child("CharacterCreatePanel", true, false) as Control
	create_btn.pressed.emit()
	_check(create_panel.visible, "Create Character panel opens cleanly")
	var cancel_btn: Button = cs.find_child("CancelCreateButton", true, false) as Button
	cancel_btn.pressed.emit()
	_check(not create_panel.visible, "Create Character panel closes cleanly")
	var del_btn: Button = cs.find_child("DeleteCharacterButton", true, false) as Button
	var del_modal: Control = cs.find_child("DeleteConfirmModal", true, false) as Control
	del_btn.pressed.emit()
	_check(del_modal.visible, "Delete confirmation modal opens cleanly")
	cs.queue_free()
	await process_frame

	if _failures == 0:
		print("MENU_AND_CHARACTER_FLOW_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("MENU_AND_CHARACTER_FLOW_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)
