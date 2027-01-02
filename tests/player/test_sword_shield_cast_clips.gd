extends SceneTree

const CLIPS: Array[String] = [
	"mixamo/sword_and_shield_casting",
	"mixamo/sword_and_shield_casting_2",
	"mixamo/sword_and_shield_power_up",
]

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS: %s" % msg)
	else:
		print("  FAIL: %s" % msg)
		_failures += 1


func _init() -> void:
	call_deferred("_run")


func _find_skel(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f: Skeleton3D = _find_skel(c)
		if f != null:
			return f
	return null


func _run() -> void:
	print("=== SWORD & SHIELD CASTING / POWER-UP RETARGET TEST ===")
	var packed: PackedScene = load("res://scenes/player/player.tscn") as PackedScene
	var player: PlayerController = packed.instantiate() as PlayerController
	root.add_child(player)
	await process_frame

	for is_male in [true, false]:
		player.set_character(is_male)
		await process_frame
		var hero_name: String = "HERO_MALE" if is_male else "HERO_FEMALE"
		var ac: PlayerAnimationController = player.get_animation_controller()
		var ap: AnimationPlayer = ac.anim_player
		var skel: Skeleton3D = _find_skel(player)
		print("\n--- %s ---" % hero_name)
		_check(ap != null and skel != null, "%s AnimationPlayer & Skeleton3D present" % hero_name)
		if ap == null or skel == null:
			continue
		var hips_idx: int = skel.find_bone("Hips")
		var rh_idx: int = skel.find_bone("RightHand")
		var lh_idx: int = skel.find_bone("LeftHand")
		var lf_idx: int = skel.find_bone("LeftFoot")
		var rf_idx: int = skel.find_bone("RightFoot")
		_check(hips_idx >= 0 and rh_idx >= 0 and lh_idx >= 0 and lf_idx >= 0 and rf_idx >= 0, "%s humanoid bones found" % hero_name)

		# Baseline Idle foot Y
		ac.anim_tree.active = false
		ap.play(&"mixamo/breathing_idle")
		ap.seek(0.0, true)
		ap.advance(0.0)
		var idle_foot_y: float = minf(skel.get_bone_global_pose(lf_idx).origin.y, skel.get_bone_global_pose(rf_idx).origin.y)

		for clip in CLIPS:
			var exists: bool = ap.has_animation(StringName(clip))
			_check(exists, "%s clip exists: %s" % [hero_name, clip])
			if not exists:
				continue
			var anim: Animation = ap.get_animation(StringName(clip))
			ap.play(StringName(clip))
			var base_h: Vector3 = Vector3.ZERO
			var max_drift: float = 0.0
			var min_foot_y: float = 1e+6
			var min_rh_y: float = 1e+6
			var max_rh_y: float = -1e+6
			var min_lh_z: float = 1e+6
			var max_lh_z: float = -1e+6
			for step in range(9):
				var t: float = (float(step) / 8.0) * anim.length
				ap.seek(t, true)
				ap.advance(0.0)
				var hp: Vector3 = skel.get_bone_global_pose(hips_idx).origin
				if step == 0:
					base_h = hp
				max_drift = maxf(max_drift, Vector2(hp.x - base_h.x, hp.z - base_h.z).length())
				var fy: float = minf(skel.get_bone_global_pose(lf_idx).origin.y, skel.get_bone_global_pose(rf_idx).origin.y)
				min_foot_y = minf(min_foot_y, fy)
				var rhp: Vector3 = skel.get_bone_global_pose(rh_idx).origin
				var lhp: Vector3 = skel.get_bone_global_pose(lh_idx).origin
				min_rh_y = minf(min_rh_y, rhp.y)
				max_rh_y = maxf(max_rh_y, rhp.y)
				min_lh_z = minf(min_lh_z, lhp.z)
				max_lh_z = maxf(max_lh_z, lhp.z)
			var foot_delta: float = min_foot_y - idle_foot_y
			var rh_lift: float = max_rh_y - min_rh_y
			var lh_travel: float = max_lh_z - min_lh_z
			_check(max_drift <= 0.01, "%s %s in-place drift=%.4fm (dur=%.2fs)" % [hero_name, clip, max_drift, anim.length])
			_check(rh_lift > 0.10 or lh_travel > 0.15, "%s %s real motion (RH_lift=%.3fm LH_z=%.3fm foot_dY=%.3fm)" % [hero_name, clip, rh_lift, lh_travel, foot_delta])

		ac.anim_tree.active = true

	player.queue_free()
	await process_frame

	if _failures == 0:
		print("\nSWORD_SHIELD_CAST_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("\nSWORD_SHIELD_CAST_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)
