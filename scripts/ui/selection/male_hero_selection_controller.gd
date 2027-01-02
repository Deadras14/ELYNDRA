class_name MaleHeroSelectionController
extends Node

## Dedicated, independent Character Selection Animation Controller for the MALE HERO.
## Uses real, retargeted humanoid swordsman animations from ELYNDRA_MIXAMO_LIB.glb
## loaded into an independent AnimationPlayer so it never shares resources with
## FemaleHeroSelectionController or gameplay PlayerAnimationController, and eliminates T-pose completely.

signal animation_changed(anim_name: String)
signal sword_swing_started()
signal sword_swing_ended()

const MIXAMO_LIB_PATH := "res://assets/animations/mixamo/ELYNDRA_MIXAMO_LIB.glb"
const LIB_NAME: StringName = &"male_hero"

const REQUIRED_ANIMS: Array[String] = [
	"MALE_HERO_IDLE",
	"MALE_HERO_BREATHING",
	"MALE_HERO_WEIGHT_SHIFT",
	"MALE_HERO_SWORD_READY",
	"MALE_HERO_SWORD_RAISE",
	"MALE_HERO_SWORD_SWING",
	"MALE_HERO_SWORD_RECOVERY",
	"MALE_HERO_SWORD_INSPECT",
	"MALE_HERO_LOOK_AROUND",
	"MALE_HERO_VICTORY",
]

const LOOPING_ANIMS: Array[String] = [
	"MALE_HERO_IDLE",
	"MALE_HERO_BREATHING",
	"MALE_HERO_WEIGHT_SHIFT",
]

# Maps each required Male Hero showcase state to a verified retargeted humanoid clip in ELYNDRA_MIXAMO_LIB.glb
const CLIP_SOURCES: Dictionary = {
	"MALE_HERO_IDLE": "breathing_idle",
	"MALE_HERO_BREATHING": "breathing_idle",
	"MALE_HERO_WEIGHT_SHIFT": "sword_and_shield_idle_2",
	"MALE_HERO_SWORD_READY": "sword_and_shield_idle",
	"MALE_HERO_SWORD_RAISE": "sword_and_shield_casting",
	"MALE_HERO_SWORD_SWING": "stable_sword_inward_slash",
	"MALE_HERO_SWORD_RECOVERY": "sword_and_shield_idle_3",
	"MALE_HERO_SWORD_INSPECT": "sword_and_shield_block_idle",
	"MALE_HERO_LOOK_AROUND": "sword_and_shield_idle_4",
	"MALE_HERO_VICTORY": "sword_and_shield_power_up",
}

const SHOWCASE_SEQUENCE: Array[String] = [
	"MALE_HERO_SWORD_READY",
	"MALE_HERO_SWORD_RAISE",
	"MALE_HERO_SWORD_SWING",
	"MALE_HERO_SWORD_RECOVERY",
]

const CALM_VARIATIONS: Array[String] = [
	"MALE_HERO_BREATHING",
	"MALE_HERO_WEIGHT_SHIFT",
	"MALE_HERO_LOOK_AROUND",
	"MALE_HERO_SWORD_INSPECT",
]

var _hero_root: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _sword: Node3D = null
var _current_anim: String = ""
var _active: bool = false
var _rng := RandomNumberGenerator.new()

var _variation_timer: float = 5.0
var _sword_showcase_cooldown: float = 12.0
var _variation_index: int = 0
var _in_showcase_sequence: bool = false
var _sequence_step: int = -1
var _one_shot_timer: float = 0.0
var _trail_active: bool = false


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

	# Stop any imported GLB AnimationPlayer/AnimationTree so there are zero conflicts
	_stop_other_animation_players(hero_model)

	# Create dedicated independent AnimationPlayer for the Male Hero
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "MaleSelectionAnimPlayer"
	_hero_root.add_child(_anim_player)

	var lib: AnimationLibrary = _build_male_animation_library()
	_anim_player.add_animation_library(LIB_NAME, lib)
	_anim_player.animation_finished.connect(_on_animation_finished)

	_active = true
	_in_showcase_sequence = false
	_sequence_step = -1
	_variation_timer = _rng.randf_range(4.8, 6.8)
	_sword_showcase_cooldown = _rng.randf_range(10.0, 14.0)
	_variation_index = 0
	play_state("MALE_HERO_IDLE", 0.0)
	# Immediately advance 0.01s so skeleton pose evaluates out of T-pose on frame 0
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
			_variation_timer = _rng.randf_range(5.2, 7.6)
			play_state(next_var, 0.40)
			if LOOPING_ANIMS.has(next_var):
				_one_shot_timer = _rng.randf_range(3.6, 5.0)


func play_state(anim_name: String, blend: float = 0.32) -> bool:
	if _anim_player == null or not is_instance_valid(_anim_player):
		return false
	var full_key: StringName = StringName("%s/%s" % [String(LIB_NAME), anim_name])
	if not _anim_player.has_animation(full_key):
		return false
	if _current_anim == anim_name and _anim_player.is_playing():
		return true

	# Manage curved sword trail strictly during MALE_HERO_SWORD_SWING
	if _trail_active and anim_name != "MALE_HERO_SWORD_SWING":
		_trail_active = false
		sword_swing_ended.emit()

	_current_anim = anim_name
	_one_shot_timer = 0.0
	var speed: float = 0.90 if anim_name == "MALE_HERO_SWORD_SWING" else 1.0
	_anim_player.play(full_key, blend, speed)
	if anim_name == "MALE_HERO_SWORD_SWING":
		_trail_active = true
		sword_swing_started.emit()
	animation_changed.emit(anim_name)
	return true


func play_selection_intro() -> void:
	# Start smoothly on MALE_HERO_IDLE (never T-pose), then calmly ready the sword after a beat
	_in_showcase_sequence = false
	_sequence_step = -1
	_sword_showcase_cooldown = _rng.randf_range(9.0, 13.0)
	_variation_timer = _rng.randf_range(4.2, 5.8)
	play_state("MALE_HERO_IDLE", 0.25)


func start_sword_showcase_sequence() -> void:
	if not _active or _in_showcase_sequence:
		return
	_in_showcase_sequence = true
	_sequence_step = 0
	_sword_showcase_cooldown = _rng.randf_range(18.0, 24.0)
	play_state(SHOWCASE_SEQUENCE[0], 0.30)


func play_victory() -> void:
	_in_showcase_sequence = false
	_sequence_step = -1
	play_state("MALE_HERO_VICTORY", 0.28)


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
	if _trail_active and short_name == "MALE_HERO_SWORD_SWING":
		_trail_active = false
		sword_swing_ended.emit()

	if _in_showcase_sequence:
		_sequence_step += 1
		if _sequence_step < SHOWCASE_SEQUENCE.size():
			play_state(SHOWCASE_SEQUENCE[_sequence_step], 0.24)
			return
		_in_showcase_sequence = false
		_sequence_step = -1
		_variation_timer = _rng.randf_range(5.5, 8.0)
		play_state("MALE_HERO_IDLE", 0.40)
		return

	if short_name != "MALE_HERO_IDLE":
		_variation_timer = _rng.randf_range(5.0, 7.5)
		play_state("MALE_HERO_IDLE", 0.40)


func _build_male_animation_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	var src_anims: Dictionary = {}

	# Load real retargeted humanoid swordsman clips from ELYNDRA_MIXAMO_LIB.glb
	if ResourceLoader.exists(MIXAMO_LIB_PATH):
		var mixamo_scene: PackedScene = load(MIXAMO_LIB_PATH) as PackedScene
		if mixamo_scene != null:
			var temp_inst: Node = mixamo_scene.instantiate()
			var src_ap: AnimationPlayer = _find_animation_player(temp_inst)
			if src_ap != null:
				for a_name in src_ap.get_animation_list():
					src_anims[String(a_name)] = src_ap.get_animation(a_name)
			temp_inst.free()

	# Also fall back to hero's own Idle clip if Mixamo library were ever unavailable
	var hero_ap: AnimationPlayer = _find_animation_player(_hero_root)
	var fallback_idle: Animation = null
	if hero_ap != null and hero_ap.has_animation(&"Idle"):
		fallback_idle = hero_ap.get_animation(&"Idle")

	for target_name in REQUIRED_ANIMS:
		var src_key: String = String(CLIP_SOURCES.get(target_name, "sword_and_shield_idle"))
		var src_anim: Animation = src_anims.get(src_key, null) as Animation
		if src_anim == null:
			src_anim = src_anims.get("sword_and_shield_idle", fallback_idle) as Animation
		if src_anim == null:
			continue
		var dup: Animation = src_anim.duplicate() as Animation
		_strip_horizontal_root_motion(dup)
		var is_loop: bool = LOOPING_ANIMS.has(target_name)
		dup.loop_mode = Animation.LOOP_LINEAR if is_loop else Animation.LOOP_NONE
		# Trim long recovery/inspect/look clips cleanly so showcase pacing stays crisp
		if target_name == "MALE_HERO_SWORD_RECOVERY" and dup.length > 1.35:
			dup.length = 1.35
		elif target_name == "MALE_HERO_SWORD_INSPECT" and dup.length > 2.2:
			dup.length = 2.2
		elif target_name == "MALE_HERO_LOOK_AROUND" and dup.length > 2.6:
			dup.length = 2.6
		lib.add_animation(StringName(target_name), dup)

	return lib


func _strip_horizontal_root_motion(anim: Animation) -> void:
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var pstr: String = String(anim.track_get_path(t))
		if not pstr.ends_with(":Hips") and not pstr.ends_with(":Root"):
			continue
		var kc: int = anim.track_get_key_count(t)
		if kc <= 0:
			continue
		var base_pos: Vector3 = anim.track_get_key_value(t, 0) as Vector3
		for k in range(kc):
			var v: Vector3 = anim.track_get_key_value(t, k) as Vector3
			anim.track_set_key_value(t, k, Vector3(base_pos.x, v.y, base_pos.z))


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
