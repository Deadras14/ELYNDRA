extends SceneTree

## Captures live Metal 4.0 GPU screenshots of Phase 7 Climbing & Aetherwing Mantle Gliding
## in The Verdant Reach for both HERO_MALE (Kaelen) and HERO_FEMALE (Lyra).

const OUT_DIR := "/Users/emerson/development/ELYNDRA/docs/phase7/screenshots"


func _init() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _capture(filename: String) -> void:
	await _wait_frames(6)
	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/" + filename)
		print("Saved screenshot: ", OUT_DIR + "/" + filename)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var world: Node3D = scene.instantiate() as Node3D
	root.add_child(world)
	await _wait_frames(12)

	var player: PlayerController = world.get_node("Player") as PlayerController
	var trav: PlayerTraversalController = player.get_traversal_controller()
	var climb_wall: StaticBody3D = world.get_node("WardensOverlookCourse/ClimbableOverlookWall") as StaticBody3D
	var wall_pos: Vector3 = climb_wall.global_position
	var wall_top_y: float = wall_pos.y + 2.7

	# 1. Kaelen climbing ClimbableOverlookWall
	player.set_character(true)
	await _wait_frames(6)
	player.global_position = Vector3(wall_pos.x + 0.72, wall_pos.y - 0.5, wall_pos.z)
	player.velocity = Vector3.ZERO
	await _wait_frames(4)
	trav.try_start_climb(Vector3(-1.0, 0.0, 0.0))
	player.set_touch_move(Vector2(0.0, -1.0))
	player._yaw = deg_to_rad(52.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-10.0)
	player._smooth_pitch = player._pitch
	await _wait_frames(18)
	await _capture("1_overlook_climb_male.png")

	# 2. Kaelen gliding over Whispering Brook with Aetherwing Mantle
	player.set_touch_move(Vector2.ZERO)
	trav.cancel_all(true)
	player.global_position = Vector3(wall_pos.x + 5.5, wall_top_y + 1.2, wall_pos.z - 1.2)
	player.velocity = Vector3(4.0, -1.0, 0.0)
	await _wait_frames(3)
	trav.try_toggle_glide()
	if trav.get_glider_node() != null:
		trav.get_glider_node().set_deployed(true, true)
	player._yaw = deg_to_rad(-65.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-16.0)
	player._smooth_pitch = player._pitch
	player.set_touch_move(Vector2(0.0, -1.0))
	await _wait_frames(14)
	await _capture("2_aetherwing_glide_male.png")

	# 3. Lyra gliding over Whispering Brook with Aetherwing Mantle
	player.set_touch_move(Vector2.ZERO)
	trav.cancel_all(true)
	player.set_character(false)
	await _wait_frames(6)
	player.global_position = Vector3(wall_pos.x + 5.5, wall_top_y + 1.2, wall_pos.z - 1.2)
	player.velocity = Vector3(4.0, -1.0, 0.0)
	await _wait_frames(3)
	trav.try_toggle_glide()
	if trav.get_glider_node() != null:
		trav.get_glider_node().set_deployed(true, true)
	player._yaw = deg_to_rad(-55.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-14.0)
	player._smooth_pitch = player._pitch
	await _wait_frames(12)
	await _capture("3_aetherwing_glide_female.png")

	quit(0)
