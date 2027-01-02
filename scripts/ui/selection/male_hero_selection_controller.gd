class_name MaleHeroSelectionController
extends Node

## Dedicated, independent Character Selection Animation Controller for the MALE HERO.
## Uses real retargeted humanoid mocap animations from ELYNDRA_MIXAMO_LIB.glb with
## mathematical lower-body foot locking so both boots remain 100% planted (zero foot
## sliding, zero walking-in-place, zero pedestal penetration) across all standing &
## sword showcase states while the upper body breathes, shifts, turns, and swings naturally.

signal animation_changed(anim_name: String)
signal sword_swing_started()
signal sword_swing_ended()

const MIXAMO_LIB_PATH := "res://assets/animations/mixamo/ELYNDRA_MIXAMO_LIB.glb"
const LIB_NAME: StringName = &"male_hero"

# Dedicated Phase 2 grounded male selection animation set
const REQUIRED_ANIMS: Array[String] = [
	"MALE_SELECTION_IDLE",
	"MALE_SELECTION_BREATHING",
	"MALE_SELECTION_WEIGHT_SHIFT",
	"MALE_SELECTION_HEAD_TURN",
	"MALE_SELECTION_SWORD_READY",
	"MALE_SELECTION_SWORD_SWING",
	"MALE_SELECTION_SWORD_RECOVERY",
	"MALE_SELECTION_RETURN_IDLE",
]

const LOOPING_ANIMS: Array[String] = [
	"MALE_SELECTION_IDLE",
	"MALE_SELECTION_BREATHING",
	"MALE_SELECTION_WEIGHT_SHIFT",
]

const CLIP_SOURCES: Dictionary = {
	"MALE_SELECTION_IDLE": "breathing_idle",
	"MALE_SELECTION_BREATHING": "breathing_idle",
	"MALE_SELECTION_WEIGHT_SHIFT": "sword_and_shield_idle_2",
	"MALE_SELECTION_HEAD_TURN": "sword_and_shield_idle_4",
	"MALE_SELECTION_SWORD_READY": "sword_and_shield_idle",
	"MALE_SELECTION_SWORD_SWING": "stable_sword_inward_slash",
	"MALE_SELECTION_SWORD_RECOVERY": "sword_and_shield_idle_3",
	"MALE_SELECTION_RETURN_IDLE": "breathing_idle",
}

const SHOWCASE_SEQUENCE: Array[String] = [
	"MALE_SELECTION_SWORD_READY",
	"MALE_SELECTION_SWORD_SWING",
	"MALE_SELECTION_SWORD_RECOVERY",
	"MALE_SELECTION_RETURN_IDLE",
]

const CALM_VARIATIONS: Array[String] = [
	"MALE_SELECTION_BREATHING",
	"MALE_SELECTION_WEIGHT_SHIFT",
	"MALE_SELECTION_HEAD_TURN",
]

# Lower-body bones locked to the exact grounded stance of frame 0 of breathing_idle
# so both feet remain planted on the sanctuary platform with <1mm drift across all states.
const LOCKED_LOWER_BONES: Array[String] = [
	"Root",
	"Hips",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"LeftToes",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
	"RightToes",
]

var foot_contact: MaleFootContactController = null
var _hero_root: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _sword: Node3D = null
var _current_anim: String = ""
var _active: bool = false
var _rng := RandomNumberGenerator.new()

var _variation_timer: float = 5.2
var _sword_showcase_cooldown: float = 12.0
var _variation_index: int = 0
var _in_showcase_sequence: bool = false
var _sequence_step: int = -1
var _one_shot_timer: float = 0.0
var _trail_active: bool = false


func _ready() -> void:
	foot_contact = MaleFootContactController.new()
	foot_contact.name = "MaleFootContactController"
	add_child(foot_contact)


func setup(hero_model: Node3D, sword_node: Node3D = null) -> bool:
	teardown()
	if hero_model == null:
		return false
	_rng.randomize()
	_hero_root = hero_model
	_sword = sword_node
	_skeleton = _find_skeleton(hero_model)
	if _skeleton == null:
		push_warning("MaleHeroSelectionController: Skeleton3D not found on male hero.")
		return false
	if foot_contact == null:
		foot_contact = MaleFootContactController.new()
		foot_contact.name = "MaleFootContactController"
		add_child(foot_contact)
	foot_contact.bind_skeleton(_skeleton)

	_stop_other_animation_players(hero_model)

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "MaleSelectionAnimPlayer"
	_hero_root.add_child(_anim_player)

	var lib: AnimationLibrary = _build_grounded_male_library()
	_anim_player.add_animation_library(LIB_NAME, lib)
	_anim_player.animation_finished.connect(_on_animation_finished)

	_active = true
	_in_showcase_sequence = false
	_sequence_step = -1
	_variation_timer = _rng.randf_range(5.0, 7.0)
	_sword_showcase_cooldown = _rng.randf_range(11.0, 15.0)
	_variation_index = 0
	play_state("MALE_SELECTION_IDLE", 0.0)
	_anim_player.advance(0.01)
	return true


func teardown() -> void:
	if _trail_active:
		_trail_active = false
		sword_swing_ended.emit()
	_active = false
	_in_showcase_sequence = false
	_sequence_step = -1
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

	if _one_shot_timer > 0.0:
		_one_shot_timer = maxf(_one_shot_timer - delta, 0.0)
		if _one_shot_timer <= 0.0:
			_handle_clip_complete(_current_anim)
		return

	if _in_showcase_sequence:
		return

	_sword_showcase_cooldown = maxf(_sword_showcase_cooldown - delta, 0.0)
	_variation_timer = maxf(_variation_timer - delta, 0.0)
	if _variation_timer <= 0.0:
		if _sword_showcase_cooldown <= 0.0:
			start_sword_showcase_sequence()
		else:
			var next_var: String = CALM_VARIATIONS[_variation_index % CALM_VARIATIONS.size()]
			_variation_index += 1
			_variation_timer = _rng.randf_range(5.4, 7.8)
			play_state(next_var, 0.42)
			if LOOPING_ANIMS.has(next_var):
				_one_shot_timer = _rng.randf_range(3.6, 5.0)


func play_state(anim_name: String, blend: float = 0.35) -> bool:
	if _anim_player == null or not is_instance_valid(_anim_player):
		return false
	var full_key: StringName = StringName("%s/%s" % [String(LIB_NAME), anim_name])
	if not _anim_player.has_animation(full_key):
		return false
	if _current_anim == anim_name and _anim_player.is_playing():
		return true

	if _trail_active and anim_name != "MALE_SELECTION_SWORD_SWING":
		_trail_active = false
		sword_swing_ended.emit()

	_current_anim = anim_name
	_one_shot_timer = 0.0
	var speed: float = 0.88 if anim_name == "MALE_SELECTION_SWORD_SWING" else 1.0
	_anim_player.play(full_key, blend, speed)
	if anim_name == "MALE_SELECTION_SWORD_SWING":
		_trail_active = true
		sword_swing_started.emit()
	animation_changed.emit(anim_name)
	return true


func play_selection_intro() -> void:
	_in_showcase_sequence = false
	_sequence_step = -1
	_sword_showcase_cooldown = _rng.randf_range(10.0, 14.0)
	_variation_timer = _rng.randf_range(4.5, 6.2)
	play_state("MALE_SELECTION_IDLE", 0.25)


func start_sword_showcase_sequence() -> void:
	if not _active or _in_showcase_sequence:
		return
	_in_showcase_sequence = true
	_sequence_step = 0
	_sword_showcase_cooldown = _rng.randf_range(18.0, 24.0)
	play_state(SHOWCASE_SEQUENCE[0], 0.32)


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


func is_in_showcase_sequence() -> bool:
	return _in_showcase_sequence


func is_sword_trail_active() -> bool:
	return _trail_active


func get_animation_player() -> AnimationPlayer:
	return _anim_player


func _on_animation_finished(anim_name: StringName) -> void:
	if not _active:
		return
	var short_name: String = String(anim_name).get_slice("/", 1)
	_handle_clip_complete(short_name)


func _handle_clip_complete(short_name: String) -> void:
	if _trail_active and short_name == "MALE_SELECTION_SWORD_SWING":
		_trail_active = false
		sword_swing_ended.emit()

	if _in_showcase_sequence:
		_sequence_step += 1
		if _sequence_step < SHOWCASE_SEQUENCE.size():
			play_state(SHOWCASE_SEQUENCE[_sequence_step], 0.26)
			return
		_in_showcase_sequence = false
		_sequence_step = -1
		_variation_timer = _rng.randf_range(5.5, 8.0)
		play_state("MALE_SELECTION_IDLE", 0.42)
		return

	if short_name != "MALE_SELECTION_IDLE":
		_variation_timer = _rng.randf_range(5.0, 7.5)
		play_state("MALE_SELECTION_IDLE", 0.42)


func _build_grounded_male_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	var src_anims: Dictionary = {}

	if ResourceLoader.exists(MIXAMO_LIB_PATH):
		var mixamo_scene: PackedScene = load(MIXAMO_LIB_PATH) as PackedScene
		if mixamo_scene != null:
			var temp_inst: Node = mixamo_scene.instantiate()
			var src_ap: AnimationPlayer = _find_animation_player(temp_inst)
			if src_ap != null:
				for a_name in src_ap.get_animation_list():
					src_anims[String(a_name)] = src_ap.get_animation(a_name)
			temp_inst.free()

	var ref_anim: Animation = src_anims.get("breathing_idle", null) as Animation
	if foot_contact != null:
		foot_contact.capture_grounded_stance(ref_anim)

	for target_name in REQUIRED_ANIMS:
		var src_key: String = String(CLIP_SOURCES.get(target_name, "breathing_idle"))
		var src_anim: Animation = src_anims.get(src_key, ref_anim) as Animation
		if src_anim == null:
			continue
		var dup: Animation = src_anim.duplicate() as Animation
		if foot_contact != null:
			foot_contact.lock_animation_feet(dup)
		var is_loop: bool = LOOPING_ANIMS.has(target_name)
		dup.loop_mode = Animation.LOOP_LINEAR if is_loop else Animation.LOOP_NONE

		if target_name == "MALE_SELECTION_SWORD_READY" and dup.length > 1.35:
			dup.length = 1.35
		elif target_name == "MALE_SELECTION_SWORD_RECOVERY" and dup.length > 1.25:
			dup.length = 1.25
		elif target_name == "MALE_SELECTION_RETURN_IDLE" and dup.length > 0.85:
			dup.length = 0.85
		elif target_name == "MALE_SELECTION_HEAD_TURN" and dup.length > 2.4:
			dup.length = 2.4
		lib.add_animation(StringName(target_name), dup)

	return lib


func _capture_grounded_lower_pose(ref_anim: Animation) -> Dictionary:
	# Maps "pos:<bone>" -> Vector3 and "rot:<bone>" -> Quaternion from t=0 of breathing_idle
	var pose: Dictionary = {}
	if ref_anim == null:
		return pose
	for t in range(ref_anim.get_track_count()):
		var bname: String = _track_bone_name(ref_anim.track_get_path(t))
		if not LOCKED_LOWER_BONES.has(bname):
			continue
		if ref_anim.track_get_key_count(t) <= 0:
			continue
		var tt: Animation.TrackType = ref_anim.track_get_type(t)
		if tt == Animation.TYPE_POSITION_3D:
			pose["pos:" + bname] = ref_anim.track_get_key_value(t, 0)
		elif tt == Animation.TYPE_ROTATION_3D:
			pose["rot:" + bname] = ref_anim.track_get_key_value(t, 0)
	return pose


func _lock_lower_body_tracks(anim: Animation, grounded_lower: Dictionary) -> void:
	# Locks Hips & leg/foot tracks to the canonical grounded stance so feet NEVER slide,
	# float, walk-in-place, or penetrate the platform across any animation or transition.
	for t in range(anim.get_track_count()):
		var bname: String = _track_bone_name(anim.track_get_path(t))
		if not LOCKED_LOWER_BONES.has(bname):
			continue
		var kc: int = anim.track_get_key_count(t)
		if kc <= 0:
			continue
		var tt: Animation.TrackType = anim.track_get_type(t)
		if tt == Animation.TYPE_POSITION_3D:
			var lock_p: Vector3 = grounded_lower.get("pos:" + bname, anim.track_get_key_value(t, 0)) as Vector3
			for k in range(kc):
				anim.track_set_key_value(t, k, lock_p)
		elif tt == Animation.TYPE_ROTATION_3D:
			var lock_q: Quaternion = grounded_lower.get("rot:" + bname, anim.track_get_key_value(t, 0)) as Quaternion
			for k in range(kc):
				anim.track_set_key_value(t, k, lock_q)


func _track_bone_name(np: NodePath) -> String:
	var s: String = String(np)
	var colon: int = s.rfind(":")
	return s.substr(colon + 1) if colon >= 0 else s


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f: Skeleton3D = _find_skeleton(c)
		if f != null:
			return f
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer and node != _anim_player:
		return node as AnimationPlayer
	for c in node.get_children():
		var f: AnimationPlayer = _find_animation_player(c)
		if f != null:
			return f
	return null


func _stop_other_animation_players(node: Node) -> void:
	if node is AnimationPlayer and node != _anim_player:
		(node as AnimationPlayer).stop()
	elif node is AnimationTree:
		(node as AnimationTree).active = false
	for c in node.get_children():
		_stop_other_animation_players(c)
