extends SceneTree

const OUT_DIR := "/Users/emerson/.gemini/antigravity/brain/faecb7b0-b0c9-4216-9f99-79bbe7150b71"


func _init() -> void:
	call_deferred("_run")


func _step(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _run() -> void:
	var world_scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var world: VerdantReachRuntime = world_scene.instantiate() as VerdantReachRuntime
	root.add_child(world)
	await _step(12)

	# Hide HUD layers for clean architectural verification screenshots
	for child in world.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false

	var castle: RoyalCastleBuilder = world.get_royal_castle()
	var c: Vector3 = castle.global_position if castle != null else Vector3(2.0, 0.0, 32.5)

	var cam := Camera3D.new()
	cam.fov = 58.0
	cam.far = 260.0
	world.add_child(cam)
	cam.current = true

	var shots: Array[Dictionary] = [
		{
			"file": OUT_DIR + "/royal_castle_entrance.png",
			"pos": c + Vector3(0.0, 4.2, -16.2),
			"look": c + Vector3(0.0, 3.6, -5.0),
		},
		{
			"file": OUT_DIR + "/royal_castle_courtyard.png",
			"pos": c + Vector3(-5.8, 3.6, -16.6),
			"look": c + Vector3(1.5, 2.0, -9.5),
		},
		{
			"file": OUT_DIR + "/royal_castle_throne_room.png",
			"pos": c + Vector3(0.0, 2.8, -2.5),
			"look": c + Vector3(0.0, 2.0, 5.2),
		},
		{
			"file": OUT_DIR + "/royal_castle_aerial.png",
			"pos": c + Vector3(-19.0, 16.5, -24.5),
			"look": c + Vector3(0.0, 3.5, -2.5),
		},
	]

	for s in shots:
		var p: Vector3 = s["pos"] as Vector3
		var target: Vector3 = s["look"] as Vector3
		cam.global_position = p
		cam.look_at(target, Vector3.UP)
		await _step(6)
		var img: Image = root.get_viewport().get_texture().get_image()
		if img != null:
			var err: Error = img.save_png(String(s["file"]))
			print("SAVED: %s (err=%d, %dx%d)" % [String(s["file"]), int(err), img.get_width(), img.get_height()])

	world.queue_free()
	await _step(2)
	quit(0)
