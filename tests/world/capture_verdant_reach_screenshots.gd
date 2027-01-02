extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/Users/emerson/development/ELYNDRA/docs/phase6/screenshots")
	var packed: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	if packed == null:
		quit(1)
		return
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	for _i in range(25):
		await process_frame

	# 1. Desktop / Tablet Landscape (1280x720)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	for _i in range(8):
		await process_frame
	var img1: Image = root.get_texture().get_image()
	if img1 != null:
		img1.save_png("/Users/emerson/development/ELYNDRA/docs/phase6/screenshots/verdant_reach_1280x720.png")
		print("SAVED: docs/phase6/screenshots/verdant_reach_1280x720.png (%dx%d)" % [img1.get_width(), img1.get_height()])

	# 2. Mobile Phone Landscape (844x390 — iPhone 14/15 aspect ratio)
	DisplayServer.window_set_size(Vector2i(844, 390))
	for _i in range(8):
		await process_frame
	var img2: Image = root.get_texture().get_image()
	if img2 != null:
		img2.save_png("/Users/emerson/development/ELYNDRA/docs/phase6/screenshots/verdant_reach_mobile_844x390.png")
		print("SAVED: docs/phase6/screenshots/verdant_reach_mobile_844x390.png (%dx%d)" % [img2.get_width(), img2.get_height()])

	world.queue_free()
	await process_frame
	quit(0)
