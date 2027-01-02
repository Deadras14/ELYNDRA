extends SceneTree

const GLBS: Array[String] = [
	"res://assets/characters/male/HERO_MALE_ANIMATED.glb",
	"res://assets/characters/female/HERO_FEMALE_ANIMATED.glb",
]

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
	for path in GLBS:
		print("\n=== 3D World-Space Check: %s ===" % path.get_file())
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			_check(false, "Could not load %s" % path)
			continue
		var inst: Node = scene.instantiate()
		root.add_child(inst)
		await process_frame

		var ap: AnimationPlayer = _find_anim_player(inst)
		var skel: Skeleton3D = _find_skeleton(inst)
		if ap == null or skel == null:
			_check(false, "%s missing AnimationPlayer or Skeleton3D" % path.get_file())
			inst.queue_free()
			await process_frame
			continue

		var lh: int = skel.find_bone("LeftHand")
		var rh: int = skel.find_bone("RightHand")
		var lf: int = skel.find_bone("LeftFoot")
		var rf: int = skel.find_bone("RightFoot")
		if lh < 0 or rh < 0 or lf < 0 or rf < 0:
			lh = skel.find_bone("J_Bip_L_Hand")
			rh = skel.find_bone("J_Bip_R_Hand")
			lf = skel.find_bone("J_Bip_L_Foot")
			rf = skel.find_bone("J_Bip_R_Foot")
		if lh < 0 or rh < 0 or lf < 0 or rf < 0:
			_check(false, "%s missing hand/foot bones" % path.get_file())
			inst.queue_free()
			await process_frame
			continue

		# Sample Idle baseline
		var idle_clip: String = _pick(ap, "Idle", "ANIM_IDLE_RELAXED")
		var idle_stats: Dictionary = _sample_clip(ap, skel, idle_clip, lh, rh, lf, rf)
		var idle_hand_y: float = (idle_stats["l_hand_avg_y"] + idle_stats["r_hand_avg_y"]) * 0.5
		var idle_foot_y: float = minf(idle_stats["l_foot_min_y"], idle_stats["r_foot_min_y"])
		print("  BASELINE [%s]: avg_hand_y=%.3fm | min_foot_y=%.3fm" % [idle_clip, idle_hand_y, idle_foot_y])

		# 1. Sprint Hand Swing (horizontal forward/back travel Z)
		var sprint_clip: String = _pick(ap, "Sprint", "ANIM_SPRINT_FORWARD")
		var sp: Dictionary = _sample_clip(ap, skel, sprint_clip, lh, rh, lf, rf)
		print("  [%s]: L_hand_z_travel=%.3fm | R_hand_z_travel=%.3fm" % [sprint_clip, sp["l_hand_z_travel"], sp["r_hand_z_travel"]])
		_check(sp["l_hand_z_travel"] >= 0.30, "%s L_Hand sprint Z travel >= 0.30m (got %.3fm)" % [path.get_file(), sp["l_hand_z_travel"]])
		_check(sp["r_hand_z_travel"] >= 0.30, "%s R_Hand sprint Z travel >= 0.30m (got %.3fm)" % [path.get_file(), sp["r_hand_z_travel"]])

		# 2. Walk Hand Swing
		var walk_clip: String = _pick(ap, "Walk", "ANIM_WALK_FORWARD")
		var wk: Dictionary = _sample_clip(ap, skel, walk_clip, lh, rh, lf, rf)
		print("  [%s]: L_hand_z_travel=%.3fm | R_hand_z_travel=%.3fm" % [walk_clip, wk["l_hand_z_travel"], wk["r_hand_z_travel"]])
		_check(wk["l_hand_z_travel"] >= 0.15, "%s L_Hand walk Z travel >= 0.15m (got %.3fm)" % [path.get_file(), wk["l_hand_z_travel"]])
		_check(wk["r_hand_z_travel"] >= 0.15, "%s R_Hand walk Z travel >= 0.15m (got %.3fm)" % [path.get_file(), wk["r_hand_z_travel"]])

		# 3. Jump & Fall Hand Lift (>= 0.25m higher than Idle)
		var jump_clip: String = _pick(ap, "Jump", "ANIM_JUMP_START")
		var jp: Dictionary = _sample_clip(ap, skel, jump_clip, lh, rh, lf, rf)
		var j_l_lift: float = jp["l_hand_max_y"] - idle_hand_y
		var j_r_lift: float = jp["r_hand_max_y"] - idle_hand_y
		print("  [%s]: L_hand_lift=+%.3fm | R_hand_lift=+%.3fm" % [jump_clip, j_l_lift, j_r_lift])
		_check(j_l_lift >= 0.25 and j_r_lift >= 0.25, "%s %s hand lift >= 0.25m (L=%.3fm, R=%.3fm)" % [path.get_file(), jump_clip, j_l_lift, j_r_lift])

		var fall_clip: String = _pick(ap, "Fall", "ANIM_FALL_LOOP")
		var fl: Dictionary = _sample_clip(ap, skel, fall_clip, lh, rh, lf, rf)
		var f_l_lift: float = fl["l_hand_max_y"] - idle_hand_y
		var f_r_lift: float = fl["r_hand_max_y"] - idle_hand_y
		print("  [%s]: L_hand_lift=+%.3fm | R_hand_lift=+%.3fm" % [fall_clip, f_l_lift, f_r_lift])
		_check(f_l_lift >= 0.25 and f_r_lift >= 0.25, "%s %s hand lift >= 0.25m (L=%.3fm, R=%.3fm)" % [path.get_file(), fall_clip, f_l_lift, f_r_lift])

		# 4. Landing Foot Floor (>= -0.02m relative to Idle foot height)
		var land_clip: String = _pick(ap, "ANIM_LAND_SOFT", "Land")
		var ld: Dictionary = _sample_clip(ap, skel, land_clip, lh, rh, lf, rf)
		var l_foot_rel: float = ld["l_foot_min_y"] - idle_foot_y
		var r_foot_rel: float = ld["r_foot_min_y"] - idle_foot_y
		print("  [%s]: L_foot_min_rel=%.3fm | R_foot_min_rel=%.3fm" % [land_clip, l_foot_rel, r_foot_rel])
		_check(l_foot_rel >= -0.02 and r_foot_rel >= -0.02, "%s %s foot floor >= -0.02m (L=%.3fm, R=%.3fm)" % [path.get_file(), land_clip, l_foot_rel, r_foot_rel])

		inst.queue_free()
		await process_frame

	print("\nHAND_AND_LANDING_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _sample_clip(ap: AnimationPlayer, skel: Skeleton3D, clip_name: String, lh: int, rh: int, lf: int, rf: int) -> Dictionary:
	var anim: Animation = ap.get_animation(StringName(clip_name))
	var length: float = anim.length if anim != null else 0.1
	var steps: int = 20

	var l_min_z: float = 1e+9
	var l_max_z: float = -1e+9
	var r_min_z: float = 1e+9
	var r_max_z: float = -1e+9
	var l_max_y: float = -1e+9
	var r_max_y: float = -1e+9
	var l_sum_y: float = 0.0
	var r_sum_y: float = 0.0
	var lf_min_y: float = 1e+9
	var rf_min_y: float = 1e+9

	ap.play(StringName(clip_name))
	for i in range(steps + 1):
		var t: float = length * (float(i) / float(steps))
		ap.seek(t, true)
		ap.advance(0.0)
		var lhp: Vector3 = skel.get_bone_global_pose(lh).origin
		var rhp: Vector3 = skel.get_bone_global_pose(rh).origin
		var lfp: Vector3 = skel.get_bone_global_pose(lf).origin
		var rfp: Vector3 = skel.get_bone_global_pose(rf).origin

		l_min_z = minf(l_min_z, lhp.z)
		l_max_z = maxf(l_max_z, lhp.z)
		r_min_z = minf(r_min_z, rhp.z)
		r_max_z = maxf(r_max_z, rhp.z)
		l_max_y = maxf(l_max_y, lhp.y)
		r_max_y = maxf(r_max_y, rhp.y)
		l_sum_y += lhp.y
		r_sum_y += rhp.y
		lf_min_y = minf(lf_min_y, lfp.y)
		rf_min_y = minf(rf_min_y, rfp.y)

	ap.stop()
	var n: float = float(steps + 1)
	return {
		"l_hand_z_travel": l_max_z - l_min_z,
		"r_hand_z_travel": r_max_z - r_min_z,
		"l_hand_max_y": l_max_y,
		"r_hand_max_y": r_max_y,
		"l_hand_avg_y": l_sum_y / n,
		"r_hand_avg_y": r_sum_y / n,
		"l_foot_min_y": lf_min_y,
		"r_foot_min_y": rf_min_y,
	}


func _pick(ap: AnimationPlayer, primary: String, alt: String) -> String:
	if ap.has_animation(StringName(primary)):
		return primary
	if ap.has_animation(StringName(alt)):
		return alt
	return ""


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f: AnimationPlayer = _find_anim_player(c)
		if f != null:
			return f
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f: Skeleton3D = _find_skeleton(c)
		if f != null:
			return f
	return null
