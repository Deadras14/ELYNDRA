extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots")
	DisplayServer.window_set_size(Vector2i(1280, 720))

	# 1. Main Menu
	var mm_packed: PackedScene = load("res://scenes/ui/main_menu.tscn") as PackedScene
	var mm: Node = mm_packed.instantiate()
	root.add_child(mm)
	for _i in range(20):
		await process_frame
	var img_mm: Image = root.get_texture().get_image()
	if img_mm != null:
		img_mm.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/main_menu_1280x720.png")
		print("SAVED: main_menu_1280x720.png")
	mm.queue_free()
	await process_frame

	# 2. Character Selection (Full-body 3D Preview)
	var cs_packed: PackedScene = load("res://scenes/ui/character_select.tscn") as PackedScene
	var cs: Node = cs_packed.instantiate()
	root.add_child(cs)
	for _i in range(22):
		await process_frame
	var img_cs: Image = root.get_texture().get_image()
	if img_cs != null:
		img_cs.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/character_select_1280x720.png")
		print("SAVED: character_select_1280x720.png")
	cs.queue_free()
	await process_frame

	# 3. Gameplay HUD in The Verdant Reach (improved hero skin/hair/cloth + no Swap button)
	var vr_packed: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var vr: Node = vr_packed.instantiate()
	root.add_child(vr)
	for _i in range(25):
		await process_frame
	var img_vr: Image = root.get_texture().get_image()
	if img_vr != null:
		img_vr.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/gameplay_hud_1280x720.png")
		print("SAVED: gameplay_hud_1280x720.png")
	vr.queue_free()
	await process_frame

	quit(0)
