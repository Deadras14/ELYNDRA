extends SceneTree

## Captures live Metal 4.0 GPU screenshots of ELYNDRA's integrated VFX addons
## and 4 new monsters (Goblin Skirmisher, Stone Sentinel, Azure Slime, Infernal Demon Lord + guillotine_crown).

const OUT_DIR := "/Users/emerson/development/ELYNDRA/docs/phase6_vfx/screenshots"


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
	await _wait_frames(18)

	var player: PlayerController = world.get_node("Player") as PlayerController
	var boss: InfernalDemonLordBoss = world.get_node("SanctumInfernalDemonLord") as InfernalDemonLordBoss
	var sentinel: StoneSentinelEnemy = world.get_node("ShrineStoneSentinel") as StoneSentinelEnemy

	# 1. Arrival Clearing: Glyphlux Holy Circle + KromaFX3D Campfire + Kaelen with Dragon Sword
	player.global_position = Vector3(0.5, 0.2, 21.8)
	player._yaw = deg_to_rad(18.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-14.0)
	player._smooth_pitch = player._pitch
	await _wait_frames(16)
	await _capture("1_waystone_campfire_vfx.png")

	# 2. Stone Sentinel & Shrine Aura encounter
	player.global_position = sentinel.global_position + Vector3(0.0, 0.1, 4.5)
	player._yaw = deg_to_rad(0.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-10.0)
	player._smooth_pitch = player._pitch
	sentinel.play_anim("ANIM_TELEGRAPH")
	await _wait_frames(14)
	await _capture("2_stone_sentinel_encounter.png")

	# 3. Infernal Demon Lord Boss casting VFXKit guillotine_crown in Dark Summon Circle
	player.global_position = boss.global_position + Vector3(0.0, 0.1, 5.5)
	player._yaw = deg_to_rad(0.0)
	player._smooth_yaw = player._yaw
	player._pitch = deg_to_rad(-16.0)
	player._smooth_pitch = player._pitch
	var fx: VfxBossAttack = boss.cast_guillotine_crown(player)
	if fx != null:
		await _wait_frames(45)
	await _capture("3_boss_demon_lord_guillotine.png")

	quit(0)
