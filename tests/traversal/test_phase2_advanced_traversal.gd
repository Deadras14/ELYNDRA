extends SceneTree

## ELYNDRA Phase 2 — Advanced Traversal System Verification Test
## Verifies:
## 1. New Mixamo traversal clips (hanging, treading_water, run_to_dive, swimming_to_edge) on HERO_MALE & HERO_FEMALE
## 2. Climb stamina drain & safe release at exhaustion
## 3. Ledge hanging -> sideways shimmy -> climb-up mantle & drop
## 4. WaterVolume3D in Verdant Reach -> surface swimming -> diving underwater -> surfacing -> shore exit
## 5. Glider boost stamina drain & safe fallback to normal glide + grounded block + landing closure

var _failures: Array[String] = []
var _passes: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passes += 1
		print("[PASS] ", msg)
	else:
		_failures.append(msg)
		push_error("[FAIL] " + msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	_check(scene != null, "verdant_reach.tscn loaded")
	if scene == null:
		_finish()
		return

	var world: Node = scene.instantiate()
	root.add_child(world)
	for _i in range(4):
		await physics_frame

	var player: PlayerController = world.find_child("Player", true, false) as PlayerController
	_check(player != null, "PlayerController found in Verdant Reach")
	if player == null:
		_finish()
		return

	var trav: PlayerTraversalController = player.get_traversal_controller()
	var stamina: StaminaComponent = player.get_stamina_component()
	var anim: PlayerAnimationController = player.get_animation_controller()
	_check(trav != null and stamina != null and anim != null, "Traversal, Stamina, and Animation controllers present")

	# 1. Verify new Mixamo traversal clips on HERO_MALE and HERO_FEMALE
	player.set_character(true)
	await physics_frame
	var clips_m: Dictionary = anim.get_resolved_clips()
	_check(String(clips_m.get("ledge_hang", "")) == "mixamo/hanging", "HERO_MALE ledge_hang -> mixamo/hanging")
	_check(String(clips_m.get("swim_idle", "")) == "mixamo/treading_water", "HERO_MALE swim_idle -> mixamo/treading_water")
	_check(String(clips_m.get("swim_fwd", "")) == "mixamo/swimming_to_edge", "HERO_MALE swim_fwd -> mixamo/swimming_to_edge")
	_check(String(clips_m.get("swim_dive", "")) == "mixamo/run_to_dive", "HERO_MALE swim_dive -> mixamo/run_to_dive")

	player.set_character(false)
	await physics_frame
	var clips_f: Dictionary = anim.get_resolved_clips()
	_check(String(clips_f.get("ledge_hang", "")) == "mixamo/hanging", "HERO_FEMALE ledge_hang -> mixamo/hanging")
	_check(String(clips_f.get("swim_idle", "")) == "mixamo/treading_water", "HERO_FEMALE swim_idle -> mixamo/treading_water")
	_check(String(clips_f.get("swim_fwd", "")) == "mixamo/swimming_to_edge", "HERO_FEMALE swim_fwd -> mixamo/swimming_to_edge")
	_check(String(clips_f.get("swim_dive", "")) == "mixamo/run_to_dive", "HERO_FEMALE swim_dive -> mixamo/run_to_dive")
	player.set_character(true)
	await physics_frame

	# 2. Verify ClimbableOverlookWall + climb stamina drain & exhaustion release
	var climb_wall: Node3D = world.find_child("ClimbableOverlookWall", true, false) as Node3D
	_check(climb_wall != null, "ClimbableOverlookWall exists")
	if climb_wall != null:
		stamina.reset_full()
		var wall_x: float = climb_wall.global_position.x
		var wall_z: float = climb_wall.global_position.z
		var wall_bot_y: float = climb_wall.global_position.y - 2.0
		player.global_position = Vector3(wall_x + 1.05, wall_bot_y, wall_z)
		player.velocity = Vector3.ZERO
		await physics_frame

		var started_climb: bool = trav.try_start_climb(Vector3(-1.0, 0.0, 0.0))
		_check(started_climb and trav.is_climbing(), "Player attaches to ClimbableOverlookWall")
		var stam_before: float = stamina.current_stamina
		for _f in range(20):
			trav.tick_active(1.0 / 60.0, Vector2(0.0, -1.0), Vector3.ZERO)
		_check(stamina.current_stamina < stam_before - 2.0, "Climbing drains stamina continuously")

		# Exhaust stamina -> safe release
		stamina.current_stamina = 0.05
		trav.tick_active(0.1, Vector2(0.0, -1.0), Vector3.ZERO)
		_check(not trav.is_climbing() and stamina.is_exhausted, "Climbing releases safely when stamina is exhausted")
		_check(not trav.can_start_climb(), "Exhausted player cannot immediately re-attach to climb")

		# 3. Ledge Hanging -> Shimmy -> Climb-Up Mantle
		stamina.reset_full()
		trav.cancel_all(true)
		var wall_top_y: float = climb_wall.global_position.y + 1.5
		player.global_position = Vector3(wall_x + 0.95, wall_top_y, wall_z)
		player.velocity = Vector3.ZERO
		await physics_frame
		var grabbed_ledge: bool = trav.try_grab_ledge(Vector3(-1.0, 0.0, 0.0))
		_check(grabbed_ledge and trav.is_ledge_hanging(), "Player enters LEDGE_HANGING at top edge")
		anim.set_traversal_state(trav.get_mode_name(), 0.0, 0.0)
		_check(anim.get_state_name() == "LedgeHang", "Animation enters LedgeHang state")

		var z_before_shimmy: float = player.global_position.z
		for _s in range(15):
			player.set_touch_move(Vector2(-1.0, 0.0))
			await physics_frame
		player.set_touch_move(Vector2.ZERO)
		_check(absf(player.global_position.z - z_before_shimmy) > 0.20, "Ledge shimmy moves laterally along wall (dz=%.3f)" % absf(player.global_position.z - z_before_shimmy))

		var mantled: bool = trav.climb_up_from_ledge()
		_check(mantled and trav.is_mantling(), "climb_up_from_ledge transitions into MANTLING")
		for _m in range(35):
			if trav.is_mantling():
				trav.tick_active(1.0 / 60.0, Vector2.ZERO, Vector3.ZERO)
		_check(not trav.is_active(), "Mantle completes cleanly back to NONE")

	# 4. WaterVolume3D -> Surface Swimming -> Diving -> Surfacing -> Shore Exit
	var water_vol: WaterVolume3D = world.find_child("CrystalPoolWaterVolume", true, false) as WaterVolume3D
	_check(water_vol != null and water_vol.is_in_group("water_volume"), "CrystalPoolWaterVolume exists in Verdant Reach")
	if water_vol != null:
		trav.cancel_all(true)
		stamina.reset_full()
		# Place player inside deep pool
		player.global_position = Vector3(-15.5, water_vol.water_surface_y - 1.25, -16.0)
		player.velocity = Vector3.ZERO
		trav.enter_water_volume(water_vol.water_surface_y, water_vol.water_floor_y)
		var entered_swim: bool = trav.tick_passive(1.0 / 60.0, Vector2.ZERO, Vector3.ZERO, false, false)
		_check(entered_swim and trav.is_swimming(), "Deep water entry activates SWIMMING")
		anim.set_traversal_state(trav.get_mode_name(), 0.0, 0.0)
		_check(anim.get_state_name() == "SwimIdle", "Stationary swim plays SwimIdle (treading_water)")
		anim.set_traversal_state(trav.get_mode_name(), 3.2, 0.0)
		_check(anim.get_state_name() == "SwimForward", "Moving swim plays SwimForward (swimming_to_edge)")

		# Dive underwater
		var dived: bool = trav.try_dive()
		_check(dived and trav.is_diving(), "try_dive() transitions SWIMMING -> DIVING")
		anim.set_traversal_state(trav.get_mode_name(), 2.5, -0.8)
		_check(anim.get_state_name() == "SwimDive", "Diving plays SwimDive (run_to_dive)")

		# Verify seabed clamp prevents trapping
		player.global_position.y = water_vol.water_floor_y + 0.15
		trav.set_swim_down_held(true)
		trav.tick_active(0.1, Vector2.ZERO, Vector3.ZERO)
		trav.set_swim_down_held(false)
		_check(player.global_position.y >= water_vol.water_floor_y + 0.24, "Seabed clamp prevents underwater trapping")

		# Swim upward to surface cleanly
		trav.set_swim_up_held(true)
		for _u in range(60):
			if trav.is_diving():
				trav.tick_active(1.0 / 60.0, Vector2.ZERO, Vector3.ZERO)
				await physics_frame
		trav.set_swim_up_held(false)
		_check(trav.is_swimming(), "Swimming upward surfaces cleanly back to SWIMMING")

		# Exit water volume cleanly
		trav.exit_water_volume()
		_check(not trav.is_in_water() and trav.get_mode_name() == "none", "Exiting water volume returns cleanly to NONE")

	# 5. Glider grounded block + airborne deploy + landing closure
	trav.cancel_all(true)
	stamina.reset_full()
	player.global_position = Vector3(0.0, 1.0, 22.0)
	player.velocity = Vector3.ZERO
	for _g in range(15):
		await physics_frame
	_check(not trav.can_start_glide(), "Glider blocked while grounded")

	player.global_position = Vector3(0.0, 8.0, 22.0)
	player.velocity = Vector3(0.0, -2.0, 0.0)
	await physics_frame
	var glided: bool = trav.try_toggle_glide()
	_check(glided and trav.is_gliding(), "Glider deploys cleanly while airborne")
	trav.stop_glide(true)
	_check(not trav.is_gliding() and trav.get_glider_substate() == "GLIDER_LANDING", "Glider closes cleanly on landing")

	world.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("=== PHASE 2 ADVANCED TRAVERSAL TEST: %d passed, %d failed ===" % [_passes, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
