extends SceneTree

func _init() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var scene := load("res://scenes/world/forest_movement_test.tscn") as PackedScene
	if scene == null:
		print("FAIL: Could not load forest_movement_test.tscn")
		quit(1)
		return

	var world := scene.instantiate()
	root.add_child(world)
	await process_frame
	await physics_frame
	await physics_frame

	var player := world.get_node_or_null("Player") as PlayerController
	if player == null:
		print("FAIL: Missing Player node")
		quit(1)
		return

	var hud := world.get_node_or_null("MobileControls")
	var spring_arm := player.get_node_or_null("CameraPivot/SpringArm3D") as SpringArm3D
	var cam := player.get_node_or_null("CameraPivot/SpringArm3D/PlayerCamera") as Camera3D
	var male_skel := _find_skeleton(player)
	var male_bone_count := male_skel.get_bone_count() if male_skel != null else 0
	var interactables := get_nodes_in_group("interactable")

	print("TEST_INIT hero=%s bones=%d state=%s spring_arm=%s cam=%s hud=%s interactables=%d" % [
		player.get_active_hero_name(),
		male_bone_count,
		player.get_current_state(),
		spring_arm != null,
		cam != null,
		hud != null,
		interactables.size(),
	])

	# Simulate run
	player.set_touch_move(Vector2(0.0, -1.0))
	for _i in range(25):
		await physics_frame
	print("TEST_RUN state=%s speed=%.2f pos=%s" % [
		player.get_current_state(),
		Vector2(player.velocity.x, player.velocity.z).length(),
		str(player.global_position),
	])

	# Simulate sprint
	player.set_touch_sprint(true)
	for _i in range(25):
		await physics_frame
	print("TEST_SPRINT state=%s speed=%.2f" % [
		player.get_current_state(),
		Vector2(player.velocity.x, player.velocity.z).length(),
	])

	# Simulate jump
	player.trigger_jump()
	for _i in range(4):
		await physics_frame
	print("TEST_JUMP state=%s vy=%.2f on_floor=%s" % [
		player.get_current_state(),
		player.velocity.y,
		player.is_on_floor(),
	])

	# Swap to HERO_FEMALE
	player.set_touch_sprint(false)
	player.set_touch_move(Vector2.ZERO)
	player.toggle_character()
	await process_frame
	await process_frame
	var female_skel := _find_skeleton(player)
	print("TEST_SWAP hero=%s bones=%d" % [
		player.get_active_hero_name(),
		female_skel.get_bone_count() if female_skel != null else 0,
	])

	var ok := (
		male_bone_count == 215
		and female_skel != null and female_skel.get_bone_count() == 311
		and spring_arm != null and cam != null and hud != null
		and interactables.size() >= 3
	)
	print("PHASE2_TEST_RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null
