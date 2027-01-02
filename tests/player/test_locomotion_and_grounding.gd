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


func _run_all() -> void:
	var scene_path: String = "res://scenes/world/forest_movement_test.tscn"
	var scene: PackedScene = load(scene_path) as PackedScene
	_check(scene != null, "Loaded %s" % scene_path)
	if scene == null:
		quit(1)
		return

	var world: Node = scene.instantiate()
	root.add_child(world)
	await _step_physics(15)

	var player: PlayerController = world.get_node_or_null("Player") as PlayerController
	_check(player != null, "Player node found")
	if player == null:
		quit(1)
		return

	# === CHECK 1: ARM SWING & ELBOW BEND ===
	var anim_ctrl: PlayerAnimationController = player.get_animation_controller()
	var ap: AnimationPlayer = anim_ctrl.anim_player if anim_ctrl != null else null
	var skel: Skeleton3D = _find_skeleton(player)
	_check(ap != null and skel != null, "AnimationPlayer and Skeleton3D found on active hero")

	if ap != null and skel != null:
		var upper_name: String = "LeftUpperArm" if skel.find_bone("LeftUpperArm") >= 0 else "J_Bip_L_UpperArm"
		var lower_name: String = "LeftLowerArm" if skel.find_bone("LeftLowerArm") >= 0 else "J_Bip_L_LowerArm"
		var upper_idx: int = skel.find_bone(upper_name)
		var lower_idx: int = skel.find_bone(lower_name)
		_check(upper_idx >= 0 and lower_idx >= 0, "Found %s and %s" % [upper_name, lower_name])

		var clips_to_check: Array[Array] = [
			["Walk", "ANIM_WALK_FORWARD", false],
			["Run", "ANIM_RUN_FORWARD", true],
			["Sprint", "ANIM_SPRINT_FORWARD", true],
			["Jump", "ANIM_JUMP_START", false],
		]
		for entry in clips_to_check:
			var clip_name: String = _pick_clip(ap, entry[0], entry[1])
			var anim: Animation = ap.get_animation(StringName(clip_name)) if not clip_name.is_empty() else null
			if anim == null:
				_check(false, "Missing clip for %s / %s" % [entry[0], entry[1]])
				continue
			var swing_deg: float = _measure_bone_rot_range_deg(anim, upper_name)
			var elbow_deg: float = _measure_max_angle_from_rest_deg(anim, skel, lower_idx, lower_name)
			print("MEASURE [%s]: upper_arm_swing=%.1f deg | max_elbow_bend=%.1f deg" % [clip_name, swing_deg, elbow_deg])
			_check(swing_deg > 25.0, "%s upper-arm swing range > 25 deg (got %.1f)" % [clip_name, swing_deg])
			if entry[2]:
				_check(elbow_deg > 45.0, "%s elbow bend > 45 deg (got %.1f)" % [clip_name, elbow_deg])

	# === CHECK 2: GROUNDING ON MOSSY PATH ===
	player.global_position = Vector3(0.0, 0.2, 0.0)
	player.velocity = Vector3.ZERO
	await _step_physics(25)

	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var ray_query := PhysicsRayQueryParameters3D.create(
		player.global_position + Vector3(0.0, 1.5, 0.0),
		player.global_position + Vector3(0.0, -2.0, 0.0),
		1,
		[player.get_rid()]
	)
	var hit: Dictionary = space.intersect_ray(ray_query)
	_check(not hit.is_empty(), "Raycast hit mossy path / terrain surface")
	if not hit.is_empty():
		var surface_y: float = (hit["position"] as Vector3).y
		var boot_sole_y: float = _compute_visual_min_y(player)
		var foot_offset: float = absf(boot_sole_y - surface_y)
		print("MEASURE [Grounding]: surface_y=%.4f | boot_sole_y=%.4f | abs_diff=%.4f m" % [surface_y, boot_sole_y, foot_offset])
		_check(foot_offset <= 0.03, "Boot sole flush with path surface <= 0.03m (diff=%.4f)" % foot_offset)

	# === CHECK 3: JUMP HEIGHT, ANIMATION & CLEAN LANDING ===
	var start_y: float = player.global_position.y
	var max_y: float = start_y
	var saw_jump_or_fall: bool = false
	player.trigger_jump()
	for _i in range(60):
		await physics_frame
		max_y = maxf(max_y, player.global_position.y)
		var st: String = player.get_current_state()
		if st == "jump" or st == "fall":
			saw_jump_or_fall = true
	var peak_height: float = max_y - start_y
	print("MEASURE [Jump]: start_y=%.3f | max_y=%.3f | peak_height=%.3f m | end_state=%s" % [start_y, max_y, peak_height, player.get_current_state()])
	_check(peak_height > 1.0, "Jump rises > 1.0m (got %.3fm)" % peak_height)
	_check(saw_jump_or_fall, "Player entered jump/fall state during jump")
	_check(player.is_on_floor() and player.get_current_state() == "idle", "Player landed cleanly back in idle (on_floor=%s, state=%s)" % [player.is_on_floor(), player.get_current_state()])

	world.queue_free()
	await process_frame
	print("LOCOMOTION_AND_GROUNDING_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _pick_clip(ap: AnimationPlayer, primary: String, alt: String) -> String:
	if ap.has_animation(StringName(primary)):
		return primary
	if ap.has_animation(StringName(alt)):
		return alt
	return ""


func _measure_bone_rot_range_deg(anim: Animation, bone_substr: String) -> float:
	var track: int = _find_rot_track(anim, bone_substr)
	if track < 0:
		return 0.0
	var count: int = anim.track_get_key_count(track)
	var max_angle: float = 0.0
	for i in range(count):
		var qi: Quaternion = anim.track_get_key_value(track, i) as Quaternion
		for j in range(i + 1, count):
			var qj: Quaternion = anim.track_get_key_value(track, j) as Quaternion
			var ang: float = rad_to_deg(qi.angle_to(qj))
			max_angle = maxf(max_angle, ang)
	return max_angle


func _measure_max_angle_from_rest_deg(anim: Animation, skel: Skeleton3D, bone_idx: int, bone_substr: String) -> float:
	var track: int = _find_rot_track(anim, bone_substr)
	if track < 0:
		return 0.0
	var rest_q: Quaternion = skel.get_bone_rest(bone_idx).basis.get_rotation_quaternion()
	var count: int = anim.track_get_key_count(track)
	var max_angle: float = 0.0
	for i in range(count):
		var qi: Quaternion = anim.track_get_key_value(track, i) as Quaternion
		max_angle = maxf(max_angle, rad_to_deg(rest_q.angle_to(qi)))
	return max_angle


func _find_rot_track(anim: Animation, bone_substr: String) -> int:
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var p: String = String(anim.track_get_path(t))
			if p.ends_with(":" + bone_substr):
				return t
	return -1


func _compute_visual_min_y(player: PlayerController) -> float:
	var vr: Node3D = player.get_node_or_null("VisualRoot") as Node3D
	if vr == null:
		return player.global_position.y
	var best: float = 1e+64
	best = _min_mesh_world_y(vr, best)
	return best


func _min_mesh_world_y(node: Node, best: float) -> float:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var aabb: AABB = mi.mesh.get_aabb()
			for ix in [0.0, 1.0]:
				for iy in [0.0, 1.0]:
					for iz in [0.0, 1.0]:
						var c: Vector3 = aabb.position + Vector3(aabb.size.x * ix, aabb.size.y * iy, aabb.size.z * iz)
						best = minf(best, (mi.global_transform * c).y)
	for child in node.get_children():
		best = _min_mesh_world_y(child, best)
	return best


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f: Skeleton3D = _find_skeleton(c)
		if f != null:
			return f
	return null


func _step_physics(count: int) -> void:
	for _i in range(count):
		await physics_frame
