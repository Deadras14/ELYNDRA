extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _step(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/Users/emerson/development/ELYNDRA/docs/weapons/screenshots")
	DisplayServer.window_set_size(Vector2i(1280, 720))

	# 1. Character Selection holding Dragon Sword (LOD0 close-up)
	var store: CharacterProfileStore = root.get_node_or_null("CharacterStore") as CharacterProfileStore
	if store != null:
		store.select_character("char_kaelen")
	var cs: CharacterSelectScene = (load("res://scenes/ui/character_select.tscn") as PackedScene).instantiate() as CharacterSelectScene
	root.add_child(cs)
	for _i in range(22):
		await process_frame
	var img1: Image = root.get_texture().get_image()
	if img1 != null:
		img1.save_png("/Users/emerson/development/ELYNDRA/docs/weapons/screenshots/1_charselect_dragon_sword.png")
		print("SAVED: 1_charselect_dragon_sword.png")
	cs.queue_free()
	await process_frame

	# 2. Idle Gameplay in The Verdant Reach
	var vr: VerdantReachRuntime = (load("res://scenes/world/verdant_reach.tscn") as PackedScene).instantiate() as VerdantReachRuntime
	root.add_child(vr)
	await _step(24)
	var player: PlayerController = vr.get_node_or_null("Player") as PlayerController
	var img2: Image = root.get_texture().get_image()
	if img2 != null:
		img2.save_png("/Users/emerson/development/ELYNDRA/docs/weapons/screenshots/2_idle_gameplay_dragon_sword.png")
		print("SAVED: 2_idle_gameplay_dragon_sword.png")

	# 3. Walking Gameplay holding Dragon Sword
	player.set_touch_move(Vector2(0.0, -1.0))
	await _step(18)
	var img3: Image = root.get_texture().get_image()
	if img3 != null:
		img3.save_png("/Users/emerson/development/ELYNDRA/docs/weapons/screenshots/3_walking_dragon_sword.png")
		print("SAVED: 3_walking_dragon_sword.png")
	player.set_touch_move(Vector2.ZERO)
	await _step(8)

	# 4. Attack Animation swinging Dragon Sword
	player.get_combat_controller().request_light_attack()
	await _step(10)
	var img4: Image = root.get_texture().get_image()
	if img4 != null:
		img4.save_png("/Users/emerson/development/ELYNDRA/docs/weapons/screenshots/4_attack_dragon_sword.png")
		print("SAVED: 4_attack_dragon_sword.png")

	vr.queue_free()
	await process_frame
	quit(0)
