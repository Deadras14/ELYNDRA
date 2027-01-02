extends SceneTree

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: %s" % msg)
	else:
		print("FAIL: %s" % msg)
		_failures.append(msg)


func _step(frames: int) -> void:
	for _i in range(frames):
		await physics_frame
		await process_frame


func _count_current_cameras(node: Node) -> int:
	var count: int = 0
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Camera3D and (n as Camera3D).current:
			count += 1
		for c in n.get_children():
			stack.append(c)
	return count


func _run_all() -> void:
	print("=== ELYNDRA Third-Person Camera & World Entry QA ===")

	# TEST 1 & 4: World entry via WorldLoadingManager + Repeated Exit & Re-Entry (3 cycles)
	for cycle in range(1, 4):
		var loader := WorldLoadingManager.new()
		root.add_child(loader)
		var started: bool = loader.begin_load("res://scenes/world/verdant_reach.tscn")
		_check(started, "Cycle %d: WorldLoadingManager started loading verdant_reach.tscn" % cycle)

		var ticks: int = 0
		while loader.get_loaded_world() == null and not loader.is_failed() and ticks < 180:
			await process_frame
			ticks += 1

		var world: Node = loader.get_loaded_world()
		_check(world != null and not loader.is_failed(), "Cycle %d: World loaded and passed Render Readiness Gate" % cycle)
		if world != null:
			await _step(4)
			var player: PlayerController = world.find_child("Player", true, false) as PlayerController
			_check(player != null, "Cycle %d: Player spawned cleanly" % cycle)
			if player != null:
				var diag: Dictionary = player.get_camera_diagnostics()
				var dist: float = float(diag.get("actual_distance", 0.0))
				var is_cur: bool = bool(diag.get("is_current", false))
				var clipping: bool = bool(diag.get("is_clipping_player", true))
				var cam_count: int = _count_current_cameras(world)
				_check(dist >= 4.0 and dist <= 5.2, "Cycle %d: Camera starts cleanly behind player (dist=%.2fm in [4.0, 5.2])" % [cycle, dist])
				_check(is_cur and cam_count == 1, "Cycle %d: Exactly 1 active gameplay Camera3D (count=%d)" % [cycle, cam_count])
				_check(not clipping, "Cycle %d: Zero camera clipping inside player on spawn" % cycle)
				_check(float(diag.get("character_transparency", 1.0)) <= 0.01, "Cycle %d: Player character 100%% visible at normal distance" % cycle)

				if cycle == 3:
					# TEST 2 & 3: Character swap (Male & Female) preserves clean third-person framing
					player.set_character(false)
					player.initialize_world_camera(0.0)
					await _step(3)
					var f_dist: float = float(player.get_camera_diagnostics().get("actual_distance", 0.0))
					_check(f_dist >= 4.0, "Female hero maintains clean third-person camera distance (dist=%.2fm)" % f_dist)
					player.set_character(true)
					player.initialize_world_camera(0.0)
					await _step(3)

					# TEST 5 & 6: Solid wall behind player -> SpringArm3D smoothly pulls camera closer & restores when clear
					var wall := StaticBody3D.new()
					wall.name = "CameraTestWall"
					wall.collision_layer = 1
					wall.collision_mask = 0
					var col := CollisionShape3D.new()
					var bs := BoxShape3D.new()
					bs.size = Vector3(6.0, 4.0, 0.5)
					col.shape = bs
					wall.add_child(col)
					world.add_child(wall)
					wall.global_position = player.global_position + Vector3(0.0, 1.8, 2.0)
					await _step(6)
					var obs_dist: float = float(player.get_camera_diagnostics().get("actual_distance", 0.0))
					_check(obs_dist < 2.2 and obs_dist > 0.8, "Solid wall behind player pulls camera smoothly forward without clipping wall (dist=%.2fm)" % obs_dist)

					# Extreme tight wall (< 0.9m) triggers controlled temporary character fade, then restores automatically
					wall.global_position = player.global_position + Vector3(0.0, 1.8, 0.95)
					await _step(12)
					var tight_alpha: float = float(player.get_camera_diagnostics().get("character_transparency", 0.0))
					_check(tight_alpha > 0.05, "Controlled close-up visibility fade activates when backed tightly into wall (fade=%.2f)" % tight_alpha)

					wall.queue_free()
					await _step(12)
					var restored_dist: float = float(player.get_camera_diagnostics().get("actual_distance", 0.0))
					var restored_alpha: float = float(player.get_camera_diagnostics().get("character_transparency", 1.0))
					_check(restored_dist >= 4.0, "Camera automatically restores full distance once obstacle clears (dist=%.2fm)" % restored_dist)
					_check(restored_alpha <= 0.02, "Player character visibility automatically restores to 100%% (fade=%.2f)" % restored_alpha)

					# TEST 7 & 9: Desktop & Mobile camera look input + pitch clamp
					var before_yaw: float = player.get_camera_controller().yaw
					player.add_touch_look(Vector2(150.0, -80.0))
					await _step(4)
					var after_yaw: float = player.get_camera_controller().yaw
					var after_pitch: float = player.get_camera_controller().pitch
					_check(absf(after_yaw - before_yaw) > 0.2, "Camera responds smoothly to touch/mouse horizontal rotation")
					_check(after_pitch >= PlayerCameraController.MIN_PITCH and after_pitch <= PlayerCameraController.MAX_PITCH, "Camera pitch cleanly clamped within safe bounds (%.2f)" % after_pitch)

					# TEST 8: Combat attack, jump & reset keep camera outside character body
					player.initialize_world_camera(0.0)
					player.request_camera_effect(2.5, 0.4, 0.25)
					await _step(4)
					var act_dist: float = float(player.get_camera_diagnostics().get("actual_distance", 0.0))
					_check(act_dist >= 4.0, "Combat/action camera effect stays cleanly outside character body (dist=%.2fm)" % act_dist)

			world.queue_free()
		loader.queue_free()
		await _step(3)

	print("\nTHIRD_PERSON_CAMERA_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)
