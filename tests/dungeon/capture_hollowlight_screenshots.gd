extends SceneTree

## Captures live Metal 4.0 GPU screenshots of The Hollowlight Sanctum
## (Central Atrium, Resonance Chamber Puzzle One, Seal Chamber Puzzle Two, and Heart Chamber).

const OUT_DIR := "/Users/emerson/development/ELYNDRA/docs/phase8/screenshots"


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
	var d_ps: PackedScene = load("res://scenes/dungeons/hollowlight_sanctum.tscn") as PackedScene
	var dungeon: HollowlightSanctumRuntime = d_ps.instantiate() as HollowlightSanctumRuntime
	root.add_child(dungeon)
	current_scene = dungeon
	await _wait_frames(14)

	var player: PlayerController = dungeon.get_node("Player") as PlayerController

	# 1. Resonance Chamber (Puzzle One pylons with golden band clues)
	player.global_position = Vector3(-11.2, 0.15, 16.0)
	player._yaw = deg_to_rad(90.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-12.0)
	player._smooth_pitch = player._pitch
	await _wait_frames(12)
	await _capture("2_hollowlight_resonance_puzzle.png")

	# 2. Seal Chamber (Puzzle Two rotating conduit dials & glowing beams)
	player.global_position = Vector3(-10.0, 0.15, -10.0)
	player._yaw = deg_to_rad(90.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-18.0)
	player._smooth_pitch = player._pitch
	await _wait_frames(12)
	await _capture("3_hollowlight_seal_puzzle.png")

	# 3. Heart Chamber (Heart of Hollowlight rotating astrolabe crystal centerpiece + Glyphlux Holy Circle)
	player.global_position = Vector3(0.0, 0.15, -20.5)
	player._yaw = deg_to_rad(0.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-12.0)
	player._smooth_pitch = player._pitch
	await _wait_frames(14)
	await _capture("4_hollowlight_heart_chamber.png")

	quit(0)
