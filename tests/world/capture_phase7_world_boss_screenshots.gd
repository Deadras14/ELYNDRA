extends SceneTree

## Captures live Metal 4.0 GPU screenshots of Sunfall Hamlet Village
## and the 4.32m Infernal Demon Lord inside the Dedicated Corrupted Boss Sanctum.

const OUT_DIR := "/Users/emerson/development/ELYNDRA/docs/phase7_world/screenshots"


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
	var world_ps: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var world: Node3D = world_ps.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _wait_frames(18)

	var player: PlayerController = world.get_node("Player") as PlayerController
	var boss: InfernalDemonLordBoss = world.get_node("SanctumInfernalDemonLord") as InfernalDemonLordBoss

	# 1. Sunfall Outpost Hamlet (Watermill, Amber & Teal Cottages, Well, Market Stall)
	player.global_position = Vector3(-1.5, 0.2, 22.8)
	player._yaw = deg_to_rad(25.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-14.0)
	player._smooth_pitch = player._pitch
	await _wait_frames(16)
	await _capture("1_sunfall_hamlet_village.png")

	# 2. Dedicated Corrupted Boss Sanctum — 4.32m Infernal Demon Lord towering over 1.75m Kaelen
	player.global_position = boss.global_position + Vector3(0.0, 0.1, 6.2)
	player._yaw = deg_to_rad(0.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-8.0)
	player._smooth_pitch = player._pitch
	await _wait_frames(24)
	await _capture("2_corrupted_boss_sanctum_scale.png")

	quit(0)
