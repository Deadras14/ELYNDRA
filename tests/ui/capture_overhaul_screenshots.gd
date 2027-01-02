extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots")
	DisplayServer.window_set_size(Vector2i(1280, 720))

	# 1. Main Menu with new transparent ELYNDRA logo
	var mm_packed: PackedScene = load("res://scenes/ui/main_menu.tscn") as PackedScene
	var mm: Node = mm_packed.instantiate()
	root.add_child(mm)
	for _i in range(28):
		await process_frame
	var img_mm: Image = root.get_texture().get_image()
	if img_mm != null:
		img_mm.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/main_menu_1280x720.png")
		print("SAVED: main_menu_1280x720.png")
	mm.queue_free()
	await process_frame

	# 2. Character Selection — Kaelen (with selection ring + particles!)
	var store: CharacterProfileStore = root.get_node_or_null("CharacterStore") as CharacterProfileStore
	var orig_profiles: Array[Dictionary] = []
	var orig_active: String = ""
	if store != null:
		for p in store.profiles:
			orig_profiles.append(p.duplicate(true))
		orig_active = store.active_character_id
		store.select_character("char_kaelen")

	var cs_packed: PackedScene = load("res://scenes/ui/character_select.tscn") as PackedScene
	var cs: CharacterSelectScene = cs_packed.instantiate() as CharacterSelectScene
	root.add_child(cs)
	for _i in range(18):
		await process_frame
	# Trigger Lyra selection to capture live selection VFX + intro
	var lyra_btn: Button = cs.find_child("SlotBtn_char_lyra", true, false) as Button
	if lyra_btn != null:
		lyra_btn.pressed.emit()
	for _i in range(8):
		await process_frame
	var img_l: Image = root.get_texture().get_image()
	if img_l != null:
		img_l.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/character_select_lyra_vfx_1280x720.png")
		print("SAVED: character_select_lyra_vfx_1280x720.png")

	# Switch back to Kaelen (idle settled)
	var kaelen_btn: Button = cs.find_child("SlotBtn_char_kaelen", true, false) as Button
	if kaelen_btn != null:
		kaelen_btn.pressed.emit()
	for _i in range(28):
		await process_frame
	var img_k: Image = root.get_texture().get_image()
	if img_k != null:
		img_k.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/character_select_kaelen_1280x720.png")
		print("SAVED: character_select_kaelen_1280x720.png")

	# 3. Empty Character Roster State (after deleting all characters)
	if store != null:
		while not store.profiles.is_empty():
			store.delete_character(str(store.profiles[0].get("id", "")))
		cs._refresh_slot_list()
		cs._load_active_preview(false)
	for _i in range(8):
		await process_frame
	var img_empty: Image = root.get_texture().get_image()
	if img_empty != null:
		img_empty.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/character_select_empty_1280x720.png")
		print("SAVED: character_select_empty_1280x720.png")

	# Restore original roster cleanly
	if store != null:
		store.profiles = orig_profiles
		store.active_character_id = orig_active
		store.save_store()
	cs.queue_free()
	await process_frame
	quit(0)
