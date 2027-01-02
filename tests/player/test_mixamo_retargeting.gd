extends SceneTree

const MIXAMO_CLIPS: Array[String] = [
	"breathing_idle",
	"crouched_walking",
	"crouching_idle",
	"falling_idle",
	"falling_to_landing",
	"falling_to_roll",
	"fast_run",
	"jumping_up",
	"running",
	"standing_jump",
	"walking",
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
	var player_scene: PackedScene = load("res://scenes/player/player.tscn") as PackedScene
	_check(player_scene != null, "Loaded player.tscn")
	if player_scene == null:
		quit(1)
		return

	var player: PlayerController = player_scene.instantiate() as PlayerController
	root.add_child(player)
	await process_frame
	await process_frame

	for is_male in [true, false]:
		player.set_character(is_male)
		await process_frame
		await process_frame
		var hero_name: String = player.get_active_hero_name()
		print("\n=== Verifying Mixamo Retargeting on %s ===" % hero_name)

		var ctrl: PlayerAnimationController = player.get_animation_controller()
		var ap: AnimationPlayer = ctrl.anim_player if ctrl != null else null
		var skel: Skeleton3D = _find_skel(player)
		_check(ctrl != null and ap != null and skel != null, "%s has controller, AnimationPlayer, and Skeleton3D" % hero_name)
		if ctrl == null or ap == null or skel == null:
			continue

		var resolved: Dictionary = ctrl.get_resolved_clips()
		var resolved_vals: Array[String] = []
		for v in resolved.values():
			resolved_vals.append(String(v))

		for clip in MIXAMO_CLIPS:
			var full_key: String = "mixamo/" + clip
			_check(ap.has_animation(StringName(full_key)), "%s has %s in AnimationPlayer" % [hero_name, full_key])
			_check(resolved_vals.has(full_key), "%s maps %s in PlayerAnimationController" % [hero_name, full_key])

		# Confirm standard humanoid bone names exist
		for bn in ["Hips", "Spine", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftFoot", "RightFoot"]:
			_check(skel.find_bone(bn) >= 0, "%s has humanoid bone '%s'" % [hero_name, bn])

		# Disable AnimationTree temporarily to sample raw retargeted AnimationPlayer clips directly
		var prev_active: bool = ctrl.anim_tree.active if ctrl.anim_tree != null else false
		if ctrl.anim_tree != null:
			ctrl.anim_tree.active = false

		for test_clip in ["walking", "running", "fast_run", "jumping_up"]:
			var full_name: String = "mixamo/" + test_clip
			var travel: float = _measure_hand_travel(ap, skel, full_name)
			var hips_xz: float = _measure_hips_xz_drift(ap, skel, full_name)
			print("  [%s] %s hand_3d_travel=%.3fm | hips_xz_drift=%.3fm" % [hero_name, test_clip, travel, hips_xz])
			_check(travel > 0.08, "%s %s hands move cleanly (travel=%.3fm > 0.08m)" % [hero_name, test_clip, travel])
			_check(hips_xz <= 0.01, "%s %s is strictly in-place (hips_xz=%.3fm <= 0.01m)" % [hero_name, test_clip, hips_xz])

		if ctrl.anim_tree != null:
			ctrl.anim_tree.active = prev_active

	player.queue_free()
	await process_frame
	print("\nMIXAMO_RETARGETING_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _measure_hand_travel(ap: AnimationPlayer, skel: Skeleton3D, clip_name: String) -> float:
	var anim: Animation = ap.get_animation(StringName(clip_name))
	if anim == null:
		return 0.0
	var lh: int = skel.find_bone("LeftHand")
	var rh: int = skel.find_bone("RightHand")
	if lh < 0 or rh < 0:
		return 0.0
	var min_l := Vector3(1e+6, 1e+6, 1e+6)
	var max_l := Vector3(-1e+6, -1e+6, -1e+6)
	var min_r := Vector3(1e+6, 1e+6, 1e+6)
	var max_r := Vector3(-1e+6, -1e+6, -1e+6)

	ap.play(StringName(clip_name))
	var steps: int = 16
	for i in range(steps + 1):
		ap.seek(anim.length * float(i) / float(steps), true)
		ap.advance(0.0)
		var lp: Vector3 = skel.get_bone_global_pose(lh).origin
		var rp: Vector3 = skel.get_bone_global_pose(rh).origin
		min_l = min_l.min(lp)
		max_l = max_l.max(lp)
		min_r = min_r.min(rp)
		max_r = max_r.max(rp)
	ap.stop()
	return maxf((max_l - min_l).length(), (max_r - min_r).length())


func _measure_hips_xz_drift(ap: AnimationPlayer, skel: Skeleton3D, clip_name: String) -> float:
	var anim: Animation = ap.get_animation(StringName(clip_name))
	if anim == null:
		return 0.0
	var hips: int = skel.find_bone("Hips")
	if hips < 0:
		return 0.0
	var min_xz := Vector2(1e+6, 1e+6)
	var max_xz := Vector2(-1e+6, -1e+6)
	ap.play(StringName(clip_name))
	var steps: int = 16
	for i in range(steps + 1):
		ap.seek(anim.length * float(i) / float(steps), true)
		ap.advance(0.0)
		var p: Vector3 = skel.get_bone_global_pose(hips).origin
		min_xz.x = minf(min_xz.x, p.x)
		min_xz.y = minf(min_xz.y, p.z)
		max_xz.x = maxf(max_xz.x, p.x)
		max_xz.y = maxf(max_xz.y, p.z)
	ap.stop()
	return (max_xz - min_xz).length()


func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f: Skeleton3D = _find_skel(c)
		if f != null:
			return f
	return null
