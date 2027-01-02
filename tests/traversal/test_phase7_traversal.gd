extends SceneTree

## ELYNDRA Phase 7 — Automated Traversal QA Test Suite
## Verifies Climbing, Ledge Mantle, Overhang Rejection, Aetherwing Mantle Gliding,
## Damage Interrupt, and HERO_MALE + HERO_FEMALE parity in The Verdant Reach.

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		printerr("  [FAIL] ", label)


func _init() -> void:
	call_deferred("_run")


func _step_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _run() -> void:
	print("=== ELYNDRA Phase 7 Traversal QA Suite ===")
	var scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	_assert(scene != null, "Load verdant_reach.tscn")
	if scene == null:
		quit(1)
		return

	var world: Node3D = scene.instantiate() as Node3D
	root.add_child(world)
	await _step_physics(6)

	var player: PlayerController = world.get_node_or_null("Player") as PlayerController
	_assert(player != null, "Player spawned in Verdant Reach")
	var trav: PlayerTraversalController = player.get_traversal_controller()
	_assert(trav != null, "PlayerTraversalController attached to PlayerController")

	var course: Node3D = world.get_node_or_null("WardensOverlookCourse") as Node3D
	var climb_wall: StaticBody3D = world.get_node_or_null("WardensOverlookCourse/ClimbableOverlookWall") as StaticBody3D
	var terrace: StaticBody3D = world.get_node_or_null("WardensOverlookCourse/WardensOverlookTerrace") as StaticBody3D
	_assert(course != null and climb_wall != null and terrace != null, "WardensOverlookCourse nodes present")
	_assert(climb_wall.is_in_group("climbable_surface"), "ClimbableOverlookWall tagged in climbable_surface group")
	_assert((climb_wall.collision_layer & 32) != 0, "ClimbableOverlookWall uses Layer 6 (bit 32)")
	_assert(not terrace.is_in_group("climbable_surface"), "Non-climbable terrace is NOT tagged climbable_surface")

	# 1. Glider attached & hidden at rest on HERO_MALE
	player.set_character(true)
	await _step_physics(3)
	var glider_m: AetherwingMantle = trav.get_glider_node()
	_assert(glider_m != null, "HERO_MALE has AetherwingMantle attached")
	_assert(glider_m != null and not glider_m.visible, "AetherwingMantle hidden when grounded")

	# 2. Reject climbing non-climbable wall (south face of terrace)
	var wall_pos: Vector3 = climb_wall.global_position
	var wall_bot_y: float = wall_pos.y - 2.7
	var wall_top_y: float = wall_pos.y + 2.7
	player.global_position = Vector3(terrace.global_position.x, wall_bot_y + 0.1, terrace.global_position.z + 3.65)
	player.velocity = Vector3.ZERO
	await _step_physics(2)
	var bad_climb: bool = trav.try_start_climb(Vector3(0.0, 0.0, -1.0))
	_assert(not bad_climb and not trav.is_climbing(), "Non-climbable surface rejected")

	# 3. Climb entry & upward climb on ClimbableOverlookWall (+X face, pushing -X)
	player.global_position = Vector3(wall_pos.x + 0.72, wall_bot_y + 0.15, wall_pos.z)
	player.velocity = Vector3.ZERO
	await _step_physics(2)
	var entered: bool = trav.try_start_climb(Vector3(-1.0, 0.0, 0.0))
	_assert(entered and trav.is_climbing(), "Climb starts cleanly on ClimbableOverlookWall")
	_assert(not player.is_weapon_drawn(), "Dragon Sword auto-holstered while climbing")

	var start_y: float = player.global_position.y
	player.set_touch_move(Vector2(0.0, -1.0)) # Climb up
	await _step_physics(28)
	_assert(player.global_position.y > start_y + 0.8, "Climbing upward raises player altitude (%.2f -> %.2f)" % [start_y, player.global_position.y])
	var anim_state: String = player.get_animation_controller().get_state_name()
	_assert(anim_state == "ClimbUp" or anim_state == "ClimbIdle", "Climb animation state active (%s)" % anim_state)

	# 4. Detach jump-off & re-entry cooldown prevents instant re-grab loop
	player.set_touch_move(Vector2.ZERO)
	trav.detach_climb(true)
	_assert(not trav.is_climbing(), "Detach jump-off exits climbing state")
	_assert(player.velocity.y > 2.0 and player.velocity.x > 1.0, "Jump-off applies outward + upward velocity")
	_assert(not trav.try_start_climb(Vector3(-1.0, 0.0, 0.0)), "Re-entry cooldown blocks instant re-grab")
	await _step_physics(30) # Wait for cooldown expiry

	# 5. Ledge Mantle onto WardensOverlookTerrace
	player.global_position = Vector3(wall_pos.x + 0.72, wall_top_y - 1.25, wall_pos.z)
	player.velocity = Vector3.ZERO
	await _step_physics(2)
	_assert(trav.try_start_climb(Vector3(-1.0, 0.0, 0.0)), "Re-enter climb near top ledge")
	player.set_touch_move(Vector2(0.0, -1.0))
	var saw_mantle: bool = false
	for _f in range(70):
		await physics_frame
		if trav.is_mantling():
			saw_mantle = true
		if saw_mantle and not trav.is_active():
			break
	player.set_touch_move(Vector2.ZERO)
	await _step_physics(6)
	_assert(saw_mantle, "Top-edge Ledge Mantle triggered cleanly")
	_assert(not trav.is_active(), "Ledge Mantle finishes cleanly into grounded locomotion")
	_assert(player.global_position.y >= wall_top_y - 0.15, "Player landed on top terrace (y=%.2f vs top=%.2f)" % [player.global_position.y, wall_top_y])

	# 6. Overhang blocks invalid ledge mantle
	var blocker := StaticBody3D.new()
	blocker.collision_layer = 1
	var b_col := CollisionShape3D.new()
	var b_box := BoxShape3D.new()
	b_box.size = Vector3(3.0, 0.5, 3.0)
	b_col.shape = b_box
	blocker.add_child(b_col)
	blocker.position = Vector3(wall_pos.x - 0.4, wall_top_y + 0.8, wall_pos.z)
	world.add_child(blocker)
	await _step_physics(30)
	player.global_position = Vector3(wall_pos.x + 0.72, wall_top_y - 1.15, wall_pos.z)
	player.velocity = Vector3.ZERO
	await _step_physics(2)
	_assert(trav.try_start_climb(Vector3(-1.0, 0.0, 0.0)), "Enter climb below overhang")
	player.set_touch_move(Vector2(0.0, -1.0))
	var bad_mantle: bool = false
	for _f in range(18):
		await physics_frame
		if trav.is_mantling():
			bad_mantle = true
	player.set_touch_move(Vector2.ZERO)
	trav.cancel_all(true)
	blocker.queue_free()
	await _step_physics(2)
	_assert(not bad_mantle, "Blocked overhang safely rejected ledge mantle")

	# 7. Aetherwing Mantle Gliding from OverlookGlideLedge
	player.global_position = Vector3(wall_pos.x + 3.2, wall_top_y + 1.2, wall_pos.z - 1.6)
	player.velocity = Vector3(2.0, -0.5, 0.0)
	await _step_physics(2)
	_assert(trav.can_start_glide(), "Glide eligible when airborne above min_glide_height")
	var deployed: bool = trav.try_toggle_glide()
	_assert(deployed and trav.is_gliding(), "Aetherwing Mantle deploys cleanly")
	_assert(glider_m.visible and glider_m.is_deployed(), "Aetherwing Mantle mesh becomes visible on deploy")

	var glide_start_x: float = player.global_position.x
	var glide_start_y: float = player.global_position.y
	player.set_touch_move(Vector2(1.0, 0.0))
	await _step_physics(35)
	_assert(player.global_position.y < glide_start_y, "Gliding maintains controlled descent (no altitude gain)")
	_assert(player.velocity.y >= trav.glide_fall_speed - 0.35 and player.velocity.y < 0.0, "Glide fall speed clamped (vy=%.2f)" % player.velocity.y)
	_assert(player.global_position.x > glide_start_x + 1.5, "Gliding carries player forward across brook")

	# 8. Damage interrupts glide cleanly
	var dmg := DamageInfo.new()
	dmg.amount = 5.0
	player.get_combat_controller().health.apply_damage(dmg)
	await _step_physics(4)
	_assert(not trav.is_gliding(), "Taking damage cancels glide cleanly")

	# 9. HERO_FEMALE (Lyra) full parity check
	player.set_character(false)
	await _step_physics(4)
	var glider_f: AetherwingMantle = trav.get_glider_node()
	_assert(glider_f != null, "HERO_FEMALE has AetherwingMantle attached")
	player.global_position = Vector3(wall_pos.x + 3.2, wall_top_y + 1.5, wall_pos.z - 1.6)
	player.velocity = Vector3(0.0, -0.5, 0.0)
	await _step_physics(2)
	_assert(trav.try_toggle_glide() and trav.is_gliding() and glider_f.visible, "HERO_FEMALE deploys Aetherwing Mantle cleanly")
	trav.stop_glide()
	await _step_physics(3)
	_assert(not trav.is_gliding(), "HERO_FEMALE retracts Aetherwing Mantle cleanly")

	print("=== Phase 7 QA Complete: %d passed, %d failed ===" % [_passed, _failed])
	world.queue_free()
	await _step_physics(2)
	quit(0 if _failed == 0 else 1)
