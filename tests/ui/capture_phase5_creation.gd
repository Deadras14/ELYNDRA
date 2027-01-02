extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots")
	DisplayServer.window_set_size(Vector2i(1280, 720))

	var cs: CharacterSelectScene = (load("res://scenes/ui/character_select.tscn") as PackedScene).instantiate() as CharacterSelectScene
	root.add_child(cs)
	for _i in range(14):
		await process_frame

	# Open Character Creation mode, select Female + Royal Cobalt + slight zoom in
	var create_btn: Button = cs.find_child("CreateCharacterButton", true, false) as Button
	if create_btn != null:
		create_btn.pressed.emit()
	await process_frame
	var fem_btn: Button = cs.find_child("ModelFemaleBtn", true, false) as Button
	if fem_btn != null:
		fem_btn.pressed.emit()
	var outfit_btn: Button = cs.find_child("OutfitBtn_Royal_Cobalt", true, false) as Button
	if outfit_btn != null:
		outfit_btn.pressed.emit()
	var zoom_in: Button = cs.find_child("ZoomInButton", true, false) as Button
	if zoom_in != null:
		zoom_in.pressed.emit()

	for _i in range(20):
		await process_frame

	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/phase5_character_creation_1280x720.png")
		print("SAVED: phase5_character_creation_1280x720.png")

	cs.queue_free()
	await process_frame
	quit(0)
