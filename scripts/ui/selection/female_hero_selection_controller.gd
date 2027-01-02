class_name FemaleHeroSelectionController
extends Node

## Dedicated, independent Character Selection Animation Controller for the FEMALE HERO.
## Owns its own AnimationPlayer (FemaleSelectionAnimPlayer), FemaleFootContactController,
## and distinct 11-state female showcase animation library so male and female heroes
## never share animation resources or foot-contact state.

signal animation_changed(anim_name: String)
signal weapon_swing_started()
signal weapon_swing_ended()

const MIXAMO_LIB_PATH := "res://assets/animations/mixamo/ELYNDRA_MIXAMO_LIB.glb"
const LIB_NAME: StringName = &"female_hero"

const REQUIRED_ANIMS: Array[String] = [
	"FEMALE_SELECTION_IDLE",
	"FEMALE_SELECTION_BREATHING",
	"FEMALE_SELECTION_WEIGHT_SHIFT",
	"FEMALE_SELECTION_HEAD_TURN",
	"FEMALE_SELECTION_WEAPON_READY",
	"FEMALE_SELECTION_WEAPON_SHOWCASE",
	"FEMALE_SELECTION_WEAPON_SWING",
	"FEMALE_SELECTION_WEAPON_RECOVERY",
	"FEMALE_SELECTION_LOOK_AROUND",
	"FEMALE_SELECTION_VICTORY",
	"FEMALE_SELECTION_RETURN_IDLE",
]

const LOOPING_ANIMS: Array[String] = [
	"FEMALE_SELECTION_IDLE",
	"FEMALE_SELECTION_BREATHING",
	"FEMALE_SELECTION_WEIGHT_SHIFT",
]

# Distinct graceful female swordswoman clip mapping (outward slash, graceful casting/inspect)
const CLIP_SOURCES: Dictionary = {
	"FEMALE_SELECTION_IDLE": "breathing_idle",
	"FEMALE_SELECTION_BREATHING": "breathing_idle",
	"FEMALE_SELECTION_WEIGHT_SHIFT": "sword_and_shield_idle_3",
	"FEMALE_SELECTION_HEAD_TURN": "sword_and_shield_idle_4",
	"FEMALE_SELECTION_WEAPON_READY": "draw_sword_2",
	"FEMALE_SELECTION_WEAPON_SHOWCASE": "sword_and_shield_block_idle",
	"FEMALE_SELECTION_WEAPON_SWING": "stable_sword_outward_slash",
	"FEMALE_SELECTION_WEAPON_RECOVERY": "sword_and_shield_idle_2",
	"FEMALE_SELECTION_LOOK_AROUND": "sword_and_shield_idle_4",
	"FEMALE_SELECTION_VICTORY": "sword_and_shield_casting_2",
	"FEMALE_SELECTION_RETURN_IDLE": "breathing_idle",
}

const SHOWCASE_SEQUENCE: Array[String] = [
	"FEMALE_SELECTION_WEAPON_READY",
	"FEMALE_SELECTION_WEAPON_SHOWCASE",
	"FEMALE_SELECTION_WEAPON_SWING",
	"FEMALE_SELECTION_WEAPON_RECOVERY",
	"FEMALE_SELECTION_RETURN_IDLE",
]

const CALM_VARIATIONS: Array[String] = [
	"FEMALE_SELECTION_BREATHING",
	"FEMALE_SELECTION_WEIGHT_SHIFT",
	"FEMALE_SELECTION_HEAD_TURN",
	"FEMALE_SELECTION_LOOK_AROUND",
]

var foot_contact: FemaleFootContactController = null
var _hero_root: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _sword: Node3D = null
var _current_anim: String = ""
var _active: bool = false
var _rng := RandomNumberGenerator.new()

var _variation_timer: float = 5.4
var _weapon_showcase_cooldown: float = 12.5
var _variation_index: int = 0
var _in_showcase_sequence: bool = false
var _sequence_step: int = -1
var _one_shot_timer: float = 0.0
var _trail_active: bool = false


func _ready() -> void:
	foot_contact = FemaleFootContactController.new()
	foot_contact.name = "FemaleFootContactController"
	add_child(foot_contact)


func setup(hero_model: Node3D, play_intro: bool = false, sword_node: Node3D = null) -> bool:
	teardown()
	if hero_model == null:
		return false
	_rng.randomize()
	_hero_root = hero_model
	_sword = sword_node
	_skeleton = _find_skeleton(hero_model)
	if _skeleton == null:
		push_warning("FemaleHeroSelectionController: Skeleton3D not found on female hero.")
		return false

	if foot_contact == null:
		foot_contact = FemaleFootContactController.new()
		foot_contact.name = "FemaleFootContactController"
		add_child(foot_contact)
	foot_contact.bind_skeleton(_skeleton)

	_stop_other_animation_players(hero_model)

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "FemaleSelectionAnimPlayer"
	_hero_root.add_child(_anim_player)

	var lib: AnimationLibrary = _build_grounded_female_library()
	_anim_player.add_animation_library(LIB_NAME, lib)
	_anim_player.animation_finished.connect(_on_animation_finished)

	_active = true
	_in_showcase_sequence = false
	_sequence_step = -1
	_variation_timer = _rng.randf_range(5.0, 7.2)
	_weapon_showcase_cooldown = _rng.randf_range(11.0, 15.0)
	_variation_index = 0
	play_state("FEMALE_SELECTION_IDLE", 0.0)
	_anim_player.advance(0.01)
	if play_intro:
		play_selection_intro()
	return true


func teardown() -> void:
	if _trail_active:
		_trail_active = false
		weapon_swing_ended.emit()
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

	_weapon_showcase_cooldown = maxf(_weapon_showcase_cooldown - delta, 0.0)
	_variation_timer = maxf(_variation_timer - delta, 0.0)
	if _variation_timer <= 0.0:
		if _weapon_showcase_cooldown <= 0.0:
			start_weapon_showcase_sequence()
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

	if _trail_active and anim_name != "FEMALE_SELECTION_WEAPON_SWING":
		_trail_active = false
		weapon_swing_ended.emit()

	_current_anim = anim_name
	_one_shot_timer = 0.0
	var speed: float = 0.90 if anim_name == "FEMALE_SELECTION_WEAPON_SWING" else 1.0
	_anim_player.play(full_key, blend, speed)
	if anim_name == "FEMALE_SELECTION_WEAPON_SWING":
		_trail_active = true
		weapon_swing_started.emit()
	animation_changed.emit(anim_name)
	return true


func play_selection_intro() -> void:
	_in_showcase_sequence = false
	_sequence_step = -1
	_weapon_showcase_cooldown = _rng.randf_range(10.0, 14.0)
	_variation_timer = _rng.randf_range(4.5, 6.2)
	play_state("FEMALE_SELECTION_IDLE", 0.25)


func start_weapon_showcase_sequence() -> void:
	if not _active or _in_showcase_sequence:
		return
	_in_showcase_sequence = true
	_sequence_step = 0
	_weapon_showcase_cooldown = _rng.randf_range(18.0, 24.0)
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


func get_animation_player() -> AnimationPlayer:
	return _anim_player


func _on_animation_finished(anim_name: StringName) -> void:
	if not _active:
		return
	var short_name: String = String(anim_name).get_slice("/", 1)
	_handle_clip_complete(short_name)


func _handle_clip_complete(short_name: String) -> void:
	if _trail_active and short_name == "FEMALE_SELECTION_WEAPON_SWING":
		_trail_active = false
		weapon_swing_ended.emit()

	if _in_showcase_sequence:
		_sequence_step += 1
		if _sequence_step < SHOWCASE_SEQUENCE.size():
			play_state(SHOWCASE_SEQUENCE[_sequence_step], 0.26)
			return
		_in_showcase_sequence = false
		_sequence_step = -1
		_variation_timer = _rng.randf_range(5.5, 8.0)
		play_state("FEMALE_SELECTION_IDLE", 0.42)
		return

	if short_name != "FEMALE_SELECTION_IDLE":
		_variation_timer = _rng.randf_range(5.0, 7.5)
		play_state("FEMALE_SELECTION_IDLE", 0.42)


func _build_grounded_female_library() -> AnimationLibrary:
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

		if target_name == "FEMALE_SELECTION_WEAPON_READY" and dup.length > 1.35:
			dup.length = 1.35
		elif target_name == "FEMALE_SELECTION_WEAPON_SHOWCASE" and dup.length > 2.0:
			dup.length = 2.0
		elif target_name == "FEMALE_SELECTION_WEAPON_RECOVERY" and dup.length > 1.25:
			dup.length = 1.25
		elif target_name == "FEMALE_SELECTION_RETURN_IDLE" and dup.length > 0.85:
			dup.length = 0.85
		elif (target_name == "FEMALE_SELECTION_HEAD_TURN" or target_name == "FEMALE_SELECTION_LOOK_AROUND") and dup.length > 2.4:
			dup.length = 2.4
		lib.add_animation(StringName(target_name), dup)

	return lib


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
