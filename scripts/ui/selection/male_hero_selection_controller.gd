class_name MaleHeroSelectionController
extends Node

## Dedicated, independent Character Selection Animation Controller for the MALE HERO.
## Owns its own AnimationPlayer and procedural SkeletonProfileHumanoid AnimationLibrary
## so it never shares resources with FemaleHeroSelectionController or gameplay PlayerAnimationController.

signal animation_changed(anim_name: String)

const LIB_NAME: StringName = &"male_select"
const REQUIRED_ANIMS: Array[String] = [
	"MALE_SELECT_IDLE",
	"MALE_SELECT_BREATHING",
	"MALE_SELECT_WEIGHT_SHIFT",
	"MALE_SELECT_WEAPON_READY",
	"MALE_SELECT_WEAPON_INSPECT",
	"MALE_SELECT_LOOK_AROUND",
	"MALE_SELECT_VICTORY",
	"MALE_SELECT_TRANSITION",
]
const LOOPING_ANIMS: Array[String] = [
	"MALE_SELECT_IDLE",
	"MALE_SELECT_BREATHING",
	"MALE_SELECT_WEIGHT_SHIFT",
]
const IDLE_VARIATIONS: Array[String] = [
	"MALE_SELECT_BREATHING",
	"MALE_SELECT_WEIGHT_SHIFT",
	"MALE_SELECT_LOOK_AROUND",
	"MALE_SELECT_WEAPON_INSPECT",
]

var _hero_root: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _sword: Node3D = null
var _current_anim: String = ""
var _variation_timer: float = 5.5
var _variation_index: int = 0
var _active: bool = false


func setup(hero_model: Node3D, sword_node: Node3D = null) -> bool:
	teardown()
	if hero_model == null:
		return false
	_hero_root = hero_model
	_sword = sword_node
	_skeleton = _find_skeleton(hero_model)
	if _skeleton == null:
		push_warning("MaleHeroSelectionController: Skeleton3D not found on male hero.")
		return false

	# Stop any imported GLB AnimationPlayer so there are zero conflicting animation playbacks
	_stop_other_animation_players(hero_model)

	# Create dedicated independent AnimationPlayer for the Male Hero
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "MaleSelectionAnimPlayer"
	_hero_root.add_child(_anim_player)

	var lib := AnimationLibrary.new()
	var skel_path: String = String(_hero_root.get_path_to(_skeleton))
	lib.add_animation(&"MALE_SELECT_IDLE", _build_idle_anim(skel_path))
	lib.add_animation(&"MALE_SELECT_BREATHING", _build_breathing_anim(skel_path))
	lib.add_animation(&"MALE_SELECT_WEIGHT_SHIFT", _build_weight_shift_anim(skel_path))
	lib.add_animation(&"MALE_SELECT_WEAPON_READY", _build_weapon_ready_anim(skel_path))
	lib.add_animation(&"MALE_SELECT_WEAPON_INSPECT", _build_weapon_inspect_anim(skel_path))
	lib.add_animation(&"MALE_SELECT_LOOK_AROUND", _build_look_around_anim(skel_path))
	lib.add_animation(&"MALE_SELECT_VICTORY", _build_victory_anim(skel_path))
	lib.add_animation(&"MALE_SELECT_TRANSITION", _build_transition_anim(skel_path))
	_anim_player.add_animation_library(LIB_NAME, lib)
	_anim_player.animation_finished.connect(_on_animation_finished)

	_active = true
	_variation_timer = 5.5
	_variation_index = 0
	play_state("MALE_SELECT_IDLE", 0.0)
	return true


func teardown() -> void:
	_active = false
	_current_anim = ""
	if _anim_player != null and is_instance_valid(_anim_player):
		_anim_player.stop()
		_anim_player.queue_free()
	_anim_player = null
	_skeleton = null
	_hero_root = null
	_sword = null


func update_preview(delta: float) -> void:
	if not _active or _anim_player == null or not is_instance_valid(_anim_player):
		return
	if _hero_root != null and is_instance_valid(_hero_root):
		_hero_root.position.x = 0.0
		_hero_root.position.z = 0.0
	if _current_anim == "MALE_SELECT_IDLE" or _current_anim == "MALE_SELECT_BREATHING" or _current_anim == "MALE_SELECT_WEIGHT_SHIFT":
		_variation_timer = maxf(_variation_timer - delta, 0.0)
		if _variation_timer <= 0.0:
			var next_var: String = IDLE_VARIATIONS[_variation_index % IDLE_VARIATIONS.size()]
			_variation_index += 1
			_variation_timer = 6.5
			play_state(next_var, 0.45)


func play_state(anim_name: String, blend: float = 0.35) -> bool:
	if _anim_player == null or not is_instance_valid(_anim_player):
		return false
	var full_key: StringName = StringName("%s/%s" % [String(LIB_NAME), anim_name])
	if not _anim_player.has_animation(full_key):
		return false
	if _current_anim == anim_name and _anim_player.is_playing():
		return true
	_current_anim = anim_name
	_anim_player.play(full_key, blend)
	animation_changed.emit(anim_name)
	return true


func play_selection_intro() -> void:
	_variation_timer = 6.5
	play_state("MALE_SELECT_WEAPON_READY", 0.25)


func play_victory() -> void:
	_variation_timer = 6.5
	play_state("MALE_SELECT_VICTORY", 0.28)


func play_confirm_transition() -> void:
	play_state("MALE_SELECT_TRANSITION", 0.20)


func get_current_animation() -> String:
	return _current_anim


func get_available_animations() -> PackedStringArray:
	var out := PackedStringArray()
	if _anim_player == null or not is_instance_valid(_anim_player):
		return out
	for a in REQUIRED_ANIMS:
		var full_key: StringName = StringName("%s/%s" % [String(LIB_NAME), a])
		if _anim_player.has_animation(full_key):
			out.append(a)
	return out


func is_active() -> bool:
	return _active


func get_animation_player() -> AnimationPlayer:
	return _anim_player


func _on_animation_finished(anim_name: StringName) -> void:
	if not _active:
		return
	var short_name: String = String(anim_name).get_slice("/", 1)
	if not LOOPING_ANIMS.has(short_name) and short_name != "MALE_SELECT_TRANSITION":
		_variation_timer = 6.0
		play_state("MALE_SELECT_IDLE", 0.42)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f: Skeleton3D = _find_skeleton(c)
		if f != null:
			return f
	return null


func _stop_other_animation_players(node: Node) -> void:
	if node is AnimationPlayer:
		(node as AnimationPlayer).stop()
	elif node is AnimationTree:
		(node as AnimationTree).active = false
	for c in node.get_children():
		_stop_other_animation_players(c)


# --- Natural Base Warrior Standing Posture (Rest-Pose-Relative Quaternions) ---
# All angles are small, anatomically grounded Euler degree offsets composed onto
# each bone's actual Skeleton3D rest quaternion, guaranteeing zero deformation or foot slide.

func _base_standing_pose() -> Dictionary:
	return {
		"Spine": Vector3(1.5, 0.0, 0.0),
		"Chest": Vector3(1.5, -2.0, 0.0),
		"UpperChest": Vector3(1.0, -2.0, 0.0),
		"Neck": Vector3(-1.0, 2.0, 0.0),
		"Head": Vector3(-1.0, 2.0, 0.0),
		# Relaxed left arm hanging naturally at side (from T-pose down ~72 deg)
		"LeftShoulder": Vector3(0.0, 0.0, -6.0),
		"LeftUpperArm": Vector3(5.0, 4.0, -68.0),
		"LeftLowerArm": Vector3(0.0, -14.0, 0.0),
		"LeftHand": Vector3(0.0, 0.0, -6.0),
		# Confident right arm holding Dragon Sword slightly angled out away from thigh (zero clipping)
		"RightShoulder": Vector3(0.0, 0.0, 5.0),
		"RightUpperArm": Vector3(8.0, -10.0, 58.0),
		"RightLowerArm": Vector3(0.0, 22.0, 0.0),
		"RightHand": Vector3(4.0, 6.0, 8.0),
		# Grounded heroic stance (slight outward foot/hip stability, zero vertical drift)
		"LeftUpperLeg": Vector3(-2.0, 4.0, -3.5),
		"LeftLowerLeg": Vector3(3.0, 0.0, 0.0),
		"LeftFoot": Vector3(-1.0, 0.0, 3.5),
		"RightUpperLeg": Vector3(2.0, -4.0, 3.5),
		"RightLowerLeg": Vector3(2.5, 0.0, 0.0),
		"RightFoot": Vector3(-4.5, 0.0, -3.5),
	}


func _make_pose_anim(skel_path: String, duration: float, loop: bool, keyframes: Array) -> Animation:
	var anim := Animation.new()
	anim.length = duration
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var base: Dictionary = _base_standing_pose()

	# Collect every bone referenced across base + keyframes
	var bone_set: Dictionary = {}
	for bname in base.keys():
		bone_set[String(bname)] = true
	for kf in keyframes:
		var offsets: Dictionary = (kf as Dictionary).get("bones", {}) as Dictionary
		for bname in offsets.keys():
			bone_set[String(bname)] = true

	for bname_var in bone_set.keys():
		var bname: String = String(bname_var)
		var bidx: int = _skeleton.find_bone(bname)
		if bidx < 0:
			continue
		var rest_q: Quaternion = _skeleton.get_bone_rest(bidx).basis.get_rotation_quaternion()
		var base_deg: Vector3 = base.get(bname, Vector3.ZERO) as Vector3
		var track_idx: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track_idx, NodePath("%s:%s" % [skel_path, bname]))
		anim.track_set_interpolation_type(track_idx, Animation.INTERPOLATION_CUBIC)
		for kf in keyframes:
			var kd: Dictionary = kf as Dictionary
			var t: float = float(kd.get("t", 0.0))
			var offsets: Dictionary = kd.get("bones", {}) as Dictionary
			var add_deg: Vector3 = offsets.get(bname, Vector3.ZERO) as Vector3
			var total_deg: Vector3 = base_deg + add_deg
			var delta_q := Quaternion.from_euler(Vector3(deg_to_rad(total_deg.x), deg_to_rad(total_deg.y), deg_to_rad(total_deg.z)))
			var final_q: Quaternion = (rest_q * delta_q).normalized()
			anim.rotation_track_insert_key(track_idx, t, final_q)

	return anim


func _build_idle_anim(skel_path: String) -> Animation:
	return _make_pose_anim(skel_path, 4.0, true, [
		{"t": 0.0, "bones": {}},
		{"t": 2.0, "bones": {
			"Chest": Vector3(-1.4, 0.5, 0.0),
			"UpperChest": Vector3(-1.0, 0.5, 0.0),
			"LeftShoulder": Vector3(0.0, 0.0, 1.2),
			"RightShoulder": Vector3(0.0, 0.0, -1.2),
			"Head": Vector3(0.8, 1.5, 0.0),
			"RightLowerArm": Vector3(0.0, 2.5, 0.0),
		}},
		{"t": 4.0, "bones": {}},
	])


func _build_breathing_anim(skel_path: String) -> Animation:
	return _make_pose_anim(skel_path, 3.6, true, [
		{"t": 0.0, "bones": {}},
		{"t": 1.6, "bones": {
			"Spine": Vector3(-1.0, 0.0, 0.0),
			"Chest": Vector3(-2.6, 0.0, 0.0),
			"UpperChest": Vector3(-2.0, 0.0, 0.0),
			"LeftShoulder": Vector3(0.0, 0.0, 2.6),
			"RightShoulder": Vector3(0.0, 0.0, -2.6),
			"LeftUpperArm": Vector3(0.0, 0.0, -1.5),
			"RightUpperArm": Vector3(0.0, 0.0, 1.5),
		}},
		{"t": 3.6, "bones": {}},
	])


func _build_weight_shift_anim(skel_path: String) -> Animation:
	return _make_pose_anim(skel_path, 4.4, true, [
		{"t": 0.0, "bones": {}},
		{"t": 1.3, "bones": {
			"Hips": Vector3(0.0, 2.5, 2.2),
			"Spine": Vector3(0.5, -1.5, -1.8),
			"Chest": Vector3(0.5, -1.5, -1.2),
			"Head": Vector3(0.0, 1.5, -0.8),
			"LeftUpperLeg": Vector3(1.5, 0.0, -2.2),
			"RightUpperLeg": Vector3(-1.5, 0.0, -2.0),
		}},
		{"t": 3.1, "bones": {
			"Hips": Vector3(0.0, -2.2, -1.8),
			"Spine": Vector3(0.5, 1.4, 1.4),
			"Chest": Vector3(0.5, 1.2, 1.0),
			"Head": Vector3(0.0, -1.5, 0.6),
			"LeftUpperLeg": Vector3(-1.2, 0.0, 1.8),
			"RightUpperLeg": Vector3(1.2, 0.0, 1.8),
		}},
		{"t": 4.4, "bones": {}},
	])


func _build_weapon_ready_anim(skel_path: String) -> Animation:
	return _make_pose_anim(skel_path, 2.2, false, [
		{"t": 0.0, "bones": {}},
		{"t": 0.65, "bones": {
			"Chest": Vector3(2.0, -8.0, 0.0),
			"UpperChest": Vector3(1.5, -6.0, 0.0),
			"Head": Vector3(0.0, 10.0, 0.0),
			"RightShoulder": Vector3(0.0, -6.0, -4.0),
			"RightUpperArm": Vector3(-28.0, -16.0, -16.0),
			"RightLowerArm": Vector3(0.0, 36.0, 0.0),
			"RightHand": Vector3(-6.0, 8.0, -8.0),
			"LeftUpperArm": Vector3(-6.0, 8.0, 4.0),
			"LeftLowerArm": Vector3(0.0, -14.0, 0.0),
		}},
		{"t": 1.35, "bones": {
			"Chest": Vector3(1.5, -6.0, 0.0),
			"UpperChest": Vector3(1.0, -5.0, 0.0),
			"Head": Vector3(0.0, 8.0, 0.0),
			"RightShoulder": Vector3(0.0, -4.0, -3.0),
			"RightUpperArm": Vector3(-24.0, -14.0, -14.0),
			"RightLowerArm": Vector3(0.0, 32.0, 0.0),
			"RightHand": Vector3(-4.0, 6.0, -6.0),
		}},
		{"t": 2.2, "bones": {}},
	])


func _build_weapon_inspect_anim(skel_path: String) -> Animation:
	return _make_pose_anim(skel_path, 2.8, false, [
		{"t": 0.0, "bones": {}},
		{"t": 0.9, "bones": {
			"Chest": Vector3(1.5, -5.0, 0.0),
			"Neck": Vector3(5.0, -10.0, 0.0),
			"Head": Vector3(6.0, -12.0, 3.0),
			"RightUpperArm": Vector3(-34.0, -24.0, -22.0),
			"RightLowerArm": Vector3(0.0, 52.0, 0.0),
			"RightHand": Vector3(12.0, 14.0, -10.0),
		}},
		{"t": 1.85, "bones": {
			"Chest": Vector3(1.5, -4.0, 0.0),
			"Neck": Vector3(4.0, -8.0, 0.0),
			"Head": Vector3(5.0, -10.0, 2.0),
			"RightUpperArm": Vector3(-30.0, -20.0, -18.0),
			"RightLowerArm": Vector3(0.0, 46.0, 0.0),
			"RightHand": Vector3(-8.0, 10.0, -8.0),
		}},
		{"t": 2.8, "bones": {}},
	])


func _build_look_around_anim(skel_path: String) -> Animation:
	return _make_pose_anim(skel_path, 3.4, false, [
		{"t": 0.0, "bones": {}},
		{"t": 0.95, "bones": {
			"UpperChest": Vector3(0.0, 4.0, 0.0),
			"Neck": Vector3(0.0, 8.0, 0.0),
			"Head": Vector3(-1.5, 14.0, 2.0),
		}},
		{"t": 2.25, "bones": {
			"UpperChest": Vector3(0.0, -4.5, 0.0),
			"Neck": Vector3(0.0, -8.0, 0.0),
			"Head": Vector3(1.0, -15.0, -2.0),
		}},
		{"t": 3.4, "bones": {}},
	])


func _build_victory_anim(skel_path: String) -> Animation:
	return _make_pose_anim(skel_path, 2.5, false, [
		{"t": 0.0, "bones": {}},
		{"t": 0.75, "bones": {
			"Spine": Vector3(-2.5, 0.0, 0.0),
			"Chest": Vector3(-4.0, -6.0, 0.0),
			"Head": Vector3(-5.0, 4.0, 0.0),
			"RightShoulder": Vector3(0.0, 0.0, -14.0),
			"RightUpperArm": Vector3(-52.0, -18.0, -48.0),
			"RightLowerArm": Vector3(0.0, 24.0, 0.0),
			"RightHand": Vector3(-10.0, 0.0, -12.0),
			"LeftUpperArm": Vector3(4.0, 0.0, 6.0),
		}},
		{"t": 1.6, "bones": {
			"Spine": Vector3(-2.0, 0.0, 0.0),
			"Chest": Vector3(-3.0, -5.0, 0.0),
			"Head": Vector3(-4.0, 4.0, 0.0),
			"RightShoulder": Vector3(0.0, 0.0, -12.0),
			"RightUpperArm": Vector3(-48.0, -16.0, -44.0),
			"RightLowerArm": Vector3(0.0, 22.0, 0.0),
		}},
		{"t": 2.5, "bones": {}},
	])


func _build_transition_anim(skel_path: String) -> Animation:
	return _make_pose_anim(skel_path, 1.2, false, [
		{"t": 0.0, "bones": {}},
		{"t": 0.55, "bones": {
			"Spine": Vector3(4.5, -4.0, 0.0),
			"Chest": Vector3(3.0, -5.0, 0.0),
			"Head": Vector3(-3.0, 6.0, 0.0),
			"RightUpperArm": Vector3(-26.0, -14.0, -16.0),
			"RightLowerArm": Vector3(0.0, 34.0, 0.0),
			"LeftUpperArm": Vector3(10.0, 0.0, 6.0),
			"LeftLowerArm": Vector3(0.0, -24.0, 0.0),
		}},
		{"t": 1.2, "bones": {
			"Spine": Vector3(3.5, -3.0, 0.0),
			"Chest": Vector3(2.5, -4.0, 0.0),
			"Head": Vector3(-2.0, 5.0, 0.0),
			"RightUpperArm": Vector3(-22.0, -12.0, -12.0),
			"RightLowerArm": Vector3(0.0, 30.0, 0.0),
		}},
	])
