extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots")
	DisplayServer.window_set_size(Vector2i(1280, 720))

	# 1. Polished Main Menu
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

	# 2. Character Selection — Kaelen (Desktop 1280x720)
	var store: CharacterProfileStore = root.get_node_or_null("CharacterStore") as CharacterProfileStore
	if store != null:
		store.select_character("char_kaelen")
	var cs_packed: PackedScene = load("res://scenes/ui/character_select.tscn") as PackedScene
	var cs: Node = cs_packed.instantiate()
	root.add_child(cs)
	for _i in range(24):
		await process_frame
	var img_k: Image = root.get_texture().get_image()
	if img_k != null:
		img_k.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/character_select_kaelen_1280x720.png")
		print("SAVED: character_select_kaelen_1280x720.png")

	# 3. Character Selection — Lyra (Desktop 1280x720)
	var lyra_btn: Button = cs.find_child("SlotBtn_char_lyra", true, false) as Button
	if lyra_btn != null:
		lyra_btn.pressed.emit()
	for _i in range(18):
		await process_frame
	var img_l: Image = root.get_texture().get_image()
	if img_l != null:
		img_l.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/character_select_lyra_1280x720.png")
		print("SAVED: character_select_lyra_1280x720.png")

	# 4. Character Selection — Mobile Landscape (844x390)
	DisplayServer.window_set_size(Vector2i(844, 390))
	for _i in range(10):
		await process_frame
	var img_m: Image = root.get_texture().get_image()
	if img_m != null:
		img_m.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/character_select_mobile_844x390.png")
		print("SAVED: character_select_mobile_844x390.png")

	if store != null:
		store.select_character("char_kaelen")
	cs.queue_free()
	await process_frame
	quit(0)
