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
	print("=== PHASE 2.5 CHARACTER, DELETION (4->0), VFX & LOGO VERIFICATION ===")

	# 1. Verify all 5 official transparent ELYNDRA logo variants
	for logo_path in [
		"res://assets/ui/branding/elyndra_logo_main.png",
		"res://assets/ui/branding/elyndra_logo_charselect.png",
		"res://assets/ui/branding/elyndra_logo_loading.png",
		"res://assets/ui/branding/elyndra_app_icon.png",
		"res://assets/ui/branding/elyndra_hud_emblem.png",
	]:
		var tex: Texture2D = load(logo_path) as Texture2D
		_check(tex != null and tex.get_width() >= 128, "Logo loaded cleanly: %s (%dx%d)" % [logo_path.get_file(), tex.get_width() if tex != null else 0, tex.get_height() if tex != null else 0])

	var store: CharacterProfileStore = root.get_node_or_null("CharacterStore") as CharacterProfileStore
	_check(store != null, "CharacterStore autoload active")
	if store == null:
		quit(1)
		return

	# Snapshot original profiles so test leaves clean state
	var orig_profiles: Array[Dictionary] = []
	for p in store.profiles:
		orig_profiles.append(p.duplicate(true))
	var orig_active: String = store.active_character_id

	# 2. Verify Kaelen & Lyra distinct attributes & equipment
	var kaelen: Dictionary = store.get_profile_by_id("char_kaelen")
	var lyra: Dictionary = store.get_profile_by_id("char_lyra")
	if not kaelen.is_empty() and not lyra.is_empty():
		var k_eq: Dictionary = kaelen.get("equipped", {}) as Dictionary
		var l_eq: Dictionary = lyra.get("equipped", {}) as Dictionary
		_check(str(k_eq.get("weapon", "")) != str(l_eq.get("weapon", "")), "Kaelen & Lyra have distinct weapons")

	# 3. Verify 4 -> 3 -> 2 -> 1 -> 0 full deletion workflow (no minimum-1 restriction!)
	while store.profiles.size() < 4:
		store.create_character("TempHero%d" % (store.profiles.size() + 1), store.profiles.size() % 2 == 0, "Royal Cobalt")
	_check(store.profiles.size() == 4, "Filled roster to 4 characters")

	var cs_packed: PackedScene = load("res://scenes/ui/character_select.tscn") as PackedScene
	var cs: CharacterSelectScene = cs_packed.instantiate() as CharacterSelectScene
	root.add_child(cs)
	await process_frame
	await process_frame

	_check(cs.find_child("CharSelectLogo", true, false) != null, "Character Select displays new logo")
	_check(cs.find_child("SelectionMagicRing", true, false) != null, "SelectionMagicRing present")
	_check(cs.find_child("SelectionMagicParticles", true, false) != null, "SelectionMagicParticles present")
	_check(cs.find_child("SelectionChimePlayer", true, false) != null, "SelectionChimePlayer present")
	_check(cs.find_child("PreviewHeroModel", true, false) != null, "3D Hero Preview active")

	# Delete all 4 characters down to 0 via the actual UI confirmation workflow
	var del_btn: Button = cs.find_child("DeleteCharacterButton", true, false) as Button
	var yes_btn: Button = cs.find_child("ConfirmDeleteYesBtn", true, false) as Button
	var empty_panel: Control = cs.find_child("EmptyRosterPanel", true, false) as Control
	var enter_btn: Button = cs.find_child("EnterWorldFromSelectBtn", true, false) as Button

	for expected_left in [3, 2, 1, 0]:
		_check(not del_btn.disabled, "Delete button enabled with %d characters" % (expected_left + 1))
		del_btn.pressed.emit()
		yes_btn.pressed.emit()
		await process_frame
		_check(store.profiles.size() == expected_left, "Deleted character cleanly -> %d remaining" % expected_left)

	_check(store.profiles.is_empty() and not store.has_valid_active_character(), "Roster is genuinely empty with no stale active ID")
	_check(empty_panel != null and empty_panel.visible, "EmptyRosterPanel visible when 0 characters remain")
	_check(enter_btn != null and enter_btn.disabled, "Enter World disabled when roster is empty")
	_check(cs.find_child("PreviewHeroModel", true, false) == null, "3D hero preview cleared when roster is empty")

	# 4. Verify Main Menu disables Enter World when roster is empty
	var mm_packed: PackedScene = load("res://scenes/ui/main_menu.tscn") as PackedScene
	var mm: Node = mm_packed.instantiate()
	root.add_child(mm)
	await process_frame
	var mm_enter: Button = mm.find_child("EnterWorldButton", true, false) as Button
	_check(mm.find_child("ElyndraLogo", true, false) != null, "Main Menu displays new transparent logo")
	_check(mm_enter != null and mm_enter.disabled, "Main Menu disables Enter World when 0 characters exist")
	mm.queue_free()
	await process_frame

	# 5. Recover from empty state by creating a new character
	var empty_create: Button = cs.find_child("EmptyCreateCharacterBtn", true, false) as Button
	var create_panel: Control = cs.find_child("CharacterCreatePanel", true, false) as Control
	var name_input: LineEdit = cs.find_child("CreateNameInput", true, false) as LineEdit
	var confirm_create: Button = cs.find_child("ConfirmCreateButton", true, false) as Button
	empty_create.pressed.emit()
	_check(create_panel.visible, "Empty state Create Character button opens creation panel")
	name_input.text = "Aelindra"
	confirm_create.pressed.emit()
	await process_frame
	_check(store.profiles.size() == 1 and store.has_valid_active_character(), "Created new hero Aelindra after emptying roster")
	_check(not empty_panel.visible and not enter_btn.disabled, "UI recovered cleanly after creating hero")

	cs.queue_free()
	await process_frame

	# Restore original roster so user's Kaelen & Lyra remain intact
	store.profiles = orig_profiles
	store.active_character_id = orig_active
	store.save_store()

	if _failures == 0:
		print("PHASE25_OVERHAUL_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("PHASE25_OVERHAUL_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)
