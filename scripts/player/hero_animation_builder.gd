class_name HeroAnimationBuilder
extends RefCounted

## Builds a reusable AnimationLibrary targeting VRM-style J_Bip_* bones
## on both HERO_MALE.glb and HERO_FEMALE.glb without modifying source assets.


static func build_library_for_skeleton(skel: Skeleton3D, skel_path: String) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	lib.add_animation(&"idle", _make_idle(skel, skel_path))
	lib.add_animation(&"walk", _make_locomotion(skel, skel_path, 0.9, 0.42, 0.55, 0.35, 0.03, 0.05, 0.25))
	lib.add_animation(&"run", _make_locomotion(skel, skel_path, 0.62, 0.72, 0.92, 0.75, 0.06, 0.14, 0.85))
	lib.add_animation(&"sprint", _make_locomotion(skel, skel_path, 0.46, 0.92, 1.15, 0.95, 0.08, 0.24, 1.05))
	lib.add_animation(&"jump", _make_air_pose(skel, skel_path, 0.45, -0.35, 0.55, 0.35, 0.45, -0.45, 0.12))
	lib.add_animation(&"fall", _make_air_pose(skel, skel_path, 0.6, -0.15, 0.35, -0.25, 0.65, -0.65, 0.0))
	lib.add_animation(&"land", _make_land(skel, skel_path))
	return lib


static func create_state_machine_tree(anim_player: AnimationPlayer) -> AnimationTree:
	var sm := AnimationNodeStateMachine.new()
	var states := [&"idle", &"walk", &"run", &"sprint", &"jump", &"fall", &"land"]
	for i in range(states.size()):
		var node := AnimationNodeAnimation.new()
		node.animation = states[i]
		sm.add_node(states[i], node, Vector2(float(i) * 140.0, 0.0))

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"idle", start_tr)

	for from_state in states:
		for to_state in states:
			if from_state == to_state:
				continue
			var transition := AnimationNodeStateMachineTransition.new()
			transition.xfade_time = 0.12
			sm.add_transition(from_state, to_state, transition)

	var tree := AnimationTree.new()
	tree.name = "AnimationTree"
	tree.tree_root = sm
	tree.anim_player = NodePath("../AnimationPlayer")
	tree.active = true
	return tree


static func _add_rot_track(anim: Animation, skel: Skeleton3D, skel_path: String, bone_name: String, times: Array[float], euler_offsets: Array[Vector3]) -> void:
	var idx := skel.find_bone(bone_name)
	if idx < 0:
		return
	var rest_q := skel.get_bone_rest(idx).basis.get_rotation_quaternion()
	var track := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(track, NodePath("%s:%s" % [skel_path, bone_name]))
	for i in range(times.size()):
		var off_q := Quaternion.from_euler(euler_offsets[i])
		anim.rotation_track_insert_key(track, times[i], (rest_q * off_q).normalized())


static func _add_pos_track(anim: Animation, skel: Skeleton3D, skel_path: String, bone_name: String, times: Array[float], pos_offsets: Array[Vector3]) -> void:
	var idx := skel.find_bone(bone_name)
	if idx < 0:
		return
	var rest_p := skel.get_bone_rest(idx).origin
	var track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(track, NodePath("%s:%s" % [skel_path, bone_name]))
	for i in range(times.size()):
		anim.position_track_insert_key(track, times[i], rest_p + pos_offsets[i])


static func _make_idle(skel: Skeleton3D, skel_path: String) -> Animation:
	var anim := Animation.new()
	anim.length = 2.4
	anim.loop_mode = Animation.LOOP_LINEAR
	var t: Array[float] = [0.0, 1.2, 2.4]
	_add_pos_track(anim, skel, skel_path, "J_Bip_C_Hips", t, [
		Vector3.ZERO,
		Vector3(0.0, -0.015, 0.0),
		Vector3.ZERO,
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_C_Spine", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.03, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_C_Chest", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-0.025, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_L_UpperArm", t, [
		Vector3(0.0, 0.0, -1.15),
		Vector3(0.0, 0.0, -1.08),
		Vector3(0.0, 0.0, -1.15),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_R_UpperArm", t, [
		Vector3(0.0, 0.0, 1.15),
		Vector3(0.0, 0.0, 1.08),
		Vector3(0.0, 0.0, 1.15),
	])
	return anim


static func _make_locomotion(
	skel: Skeleton3D,
	skel_path: String,
	length: float,
	leg_swing: float,
	knee_bend: float,
	arm_swing: float,
	bob: float,
	lean: float,
	elbow_bend: float
) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR
	var t: Array[float] = [0.0, length * 0.25, length * 0.5, length * 0.75, length]

	_add_pos_track(anim, skel, skel_path, "J_Bip_C_Hips", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, bob, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, bob, 0.0),
		Vector3(0.0, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_C_Spine", t, [
		Vector3(lean, 0.06, 0.0),
		Vector3(lean * 1.1, 0.0, 0.0),
		Vector3(lean, -0.06, 0.0),
		Vector3(lean * 1.1, 0.0, 0.0),
		Vector3(lean, 0.06, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_L_UpperLeg", t, [
		Vector3(-leg_swing, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(leg_swing, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(-leg_swing, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_R_UpperLeg", t, [
		Vector3(leg_swing, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(-leg_swing, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(leg_swing, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_L_LowerLeg", t, [
		Vector3(0.05, 0.0, 0.0),
		Vector3(knee_bend, 0.0, 0.0),
		Vector3(0.15, 0.0, 0.0),
		Vector3(0.08, 0.0, 0.0),
		Vector3(0.05, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_R_LowerLeg", t, [
		Vector3(0.15, 0.0, 0.0),
		Vector3(0.08, 0.0, 0.0),
		Vector3(0.05, 0.0, 0.0),
		Vector3(knee_bend, 0.0, 0.0),
		Vector3(0.15, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_L_UpperArm", t, [
		Vector3(arm_swing, 0.0, -1.15),
		Vector3(0.0, 0.0, -1.15),
		Vector3(-arm_swing, 0.0, -1.15),
		Vector3(0.0, 0.0, -1.15),
		Vector3(arm_swing, 0.0, -1.15),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_R_UpperArm", t, [
		Vector3(-arm_swing, 0.0, 1.15),
		Vector3(0.0, 0.0, 1.15),
		Vector3(arm_swing, 0.0, 1.15),
		Vector3(0.0, 0.0, 1.15),
		Vector3(-arm_swing, 0.0, 1.15),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_L_LowerArm", t, [
		Vector3(0.0, elbow_bend, 0.0),
		Vector3(0.0, elbow_bend * 0.9, 0.0),
		Vector3(0.0, elbow_bend, 0.0),
		Vector3(0.0, elbow_bend * 0.9, 0.0),
		Vector3(0.0, elbow_bend, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_R_LowerArm", t, [
		Vector3(0.0, -elbow_bend, 0.0),
		Vector3(0.0, -elbow_bend * 0.9, 0.0),
		Vector3(0.0, -elbow_bend, 0.0),
		Vector3(0.0, -elbow_bend * 0.9, 0.0),
		Vector3(0.0, -elbow_bend, 0.0),
	])
	return anim


static func _make_air_pose(
	skel: Skeleton3D,
	skel_path: String,
	length: float,
	leg_l: float,
	knee_l: float,
	leg_r: float,
	knee_r: float,
	arm_z_off: float,
	hip_y: float
) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_NONE
	var t: Array[float] = [0.0, length]
	_add_pos_track(anim, skel, skel_path, "J_Bip_C_Hips", t, [
		Vector3(0.0, hip_y, 0.0),
		Vector3(0.0, hip_y, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_L_UpperLeg", t, [
		Vector3(leg_l, 0.0, 0.0),
		Vector3(leg_l, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_L_LowerLeg", t, [
		Vector3(knee_l, 0.0, 0.0),
		Vector3(knee_l, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_R_UpperLeg", t, [
		Vector3(leg_r, 0.0, 0.0),
		Vector3(leg_r, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_R_LowerLeg", t, [
		Vector3(knee_r, 0.0, 0.0),
		Vector3(knee_r, 0.0, 0.0),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_L_UpperArm", t, [
		Vector3(0.0, 0.0, -1.15 - arm_z_off),
		Vector3(0.0, 0.0, -1.15 - arm_z_off),
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_R_UpperArm", t, [
		Vector3(0.0, 0.0, 1.15 + arm_z_off),
		Vector3(0.0, 0.0, 1.15 + arm_z_off),
	])
	return anim


static func _make_land(skel: Skeleton3D, skel_path: String) -> Animation:
	var anim := Animation.new()
	anim.length = 0.28
	anim.loop_mode = Animation.LOOP_NONE
	var t: Array[float] = [0.0, 0.1, 0.28]
	_add_pos_track(anim, skel, skel_path, "J_Bip_C_Hips", t, [
		Vector3(0.0, -0.05, 0.0),
		Vector3(0.0, -0.18, 0.0),
		Vector3.ZERO,
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_L_UpperLeg", t, [
		Vector3(-0.2, 0.0, 0.0),
		Vector3(-0.5, 0.0, 0.0),
		Vector3.ZERO,
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_R_UpperLeg", t, [
		Vector3(-0.2, 0.0, 0.0),
		Vector3(-0.5, 0.0, 0.0),
		Vector3.ZERO,
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_L_LowerLeg", t, [
		Vector3(0.3, 0.0, 0.0),
		Vector3(0.75, 0.0, 0.0),
		Vector3.ZERO,
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_R_LowerLeg", t, [
		Vector3(0.3, 0.0, 0.0),
		Vector3(0.75, 0.0, 0.0),
		Vector3.ZERO,
	])
	_add_rot_track(anim, skel, skel_path, "J_Bip_C_Spine", t, [
		Vector3(0.08, 0.0, 0.0),
		Vector3(0.22, 0.0, 0.0),
		Vector3.ZERO,
	])
	return anim
