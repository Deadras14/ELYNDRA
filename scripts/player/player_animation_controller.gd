class_name PlayerAnimationController
extends Node

## Drives an AnimationTree (AnimationNodeStateMachine + BlendSpace1D) using the
## imported GLB AnimationPlayer clips from HERO_MALE_ANIMATED.glb / HERO_FEMALE_ANIMATED.glb.
## Gameplay movement stays owned by CharacterBody3D (no double root motion).
## Climb and Swim are previewable animation-only prototype states.

signal animation_state_changed(state_name: String)

const MIXAMO_LIB_PATH: String = "res://assets/animations/mixamo/ELYNDRA_MIXAMO_LIB.glb"

const CLIP_CANDIDATES := {
	"idle": ["mixamo/breathing_idle", "Idle", "ANIM_IDLE_RELAXED"],
	"walk": ["mixamo/walking", "Walk", "ANIM_WALK_FORWARD"],
	"run": ["mixamo/running", "Run", "ANIM_RUN_FORWARD"],
	"sprint": ["mixamo/fast_run", "Sprint", "ANIM_SPRINT_FORWARD"],
	"jump": ["mixamo/jumping_up", "Jump", "ANIM_JUMP_START"],
	"fall": ["mixamo/falling_idle", "Fall", "ANIM_FALL_LOOP"],
	"land": ["mixamo/falling_to_landing", "ANIM_LAND_SOFT", "Land"],
	"land_roll": ["mixamo/falling_to_roll", "ANIM_DODGE_FORWARD"],
	"dodge_fwd": ["mixamo/standing_dodge_forward", "mixamo/falling_to_roll", "ANIM_DODGE_FORWARD"],
	"dodge_back": ["mixamo/standing_dodge_backward", "mixamo/falling_to_roll", "ANIM_DODGE_FORWARD"],
	"dodge_left": ["mixamo/standing_dodge_left", "ANIM_DODGE_LEFT"],
	"dodge_right": ["mixamo/standing_dodge_right", "ANIM_DODGE_RIGHT"],
	"standing_jump_mixamo": ["mixamo/standing_jump"],
	"crouch_idle": ["mixamo/crouching_idle"],
	"crouch_walk": ["mixamo/crouched_walking"],
	"light_1": ["mixamo/sword_and_shield_slash"],
	"light_2": ["mixamo/sword_and_shield_slash_2", "mixamo/stable_sword_outward_slash"],
	"light_3": ["mixamo/sword_and_shield_attack", "mixamo/sword_and_shield_slash_3"],
	"heavy_1": ["mixamo/sword_and_shield_slash_4", "mixamo/sword_and_shield_attack_2"],
	"aerial_1": ["mixamo/jump_attack", "mixamo/sword_and_shield_slash_5"],
	"counter_1": ["mixamo/standing_melee_attack_360_low", "mixamo/sword_and_shield_attack_3"],
	"block_start": ["mixamo/sword_and_shield_block"],
	"block_idle": ["mixamo/sword_and_shield_block_idle"],
	"hurt": ["mixamo/sword_and_shield_impact"],
	"death": ["mixamo/sword_and_shield_death"],
	"combat_idle": ["mixamo/sword_and_shield_idle"],
	"cast_fast": ["mixamo/sword_and_shield_casting_2"],
	"cast_heavy": ["mixamo/sword_and_shield_casting"],
	"power_up": ["mixamo/sword_and_shield_power_up"],
	"climb_idle": ["ANIM_CLIMB_IDLE"],
	"climb_up": ["mixamo/climbing_up_wall", "ANIM_CLIMB_UP"],
	"climb_down": ["mixamo/climbing_down_wall", "ANIM_CLIMB_UP"],
	"climb_top": ["mixamo/climbing_to_top", "ANIM_CLIMB_UP"],
	"ledge_hang": ["mixamo/hanging", "ANIM_CLIMB_IDLE"],
	"swim_idle": ["mixamo/treading_water", "ANIM_SWIM_IDLE"],
	"swim_fwd": ["mixamo/swimming_to_edge", "ANIM_SWIM_FORWARD"],
	"swim_dive": ["mixamo/run_to_dive", "mixamo/swimming_to_edge", "ANIM_SWIM_FORWARD"],
	"interact_carry": ["mixamo/carrying"],
	"interact_drop": ["mixamo/dropping"],
	"interact_throw": ["mixamo/throw_in"],
	"interact_push": ["mixamo/push"],
	"interact_pull": ["mixamo/pull_heavy_object"],
	"interact_spin": ["mixamo/spinning"],
	"special_pull": ["mixamo/sumo_high_pull"],
}

const LOOPING_KEYS := ["idle", "walk", "run", "sprint", "fall", "crouch_idle", "crouch_walk", "block_idle", "combat_idle", "climb_idle", "climb_up", "climb_down", "ledge_hang", "swim_idle", "swim_fwd", "swim_dive", "interact_carry", "interact_push", "interact_pull"]

@export var walk_speed_point := 2.4
@export var run_speed_point := 5.2
@export var sprint_speed_point := 8.2
@export var blend_damp_speed := 18.0

var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var events: PlayerAnimationEvents

var _playback: AnimationNodeStateMachinePlayback
var _resolved_clips: Dictionary = {}
var _current_sm_state := "Locomotion"
var _smoothed_speed := 0.0
var _phase_clock := 0.0
var _was_grounded := true
var _jump_timer := 0.0
var _land_timer := 0.0
var _land_is_roll := false
var _dodge_timer := 0.0
var _combat_timer := 0.0
var _block_start_timer := 0.0
var _is_blocking := false
var _is_dead := false
var _is_crouching := false
var _prototype_state := ""
var _traversal_state := ""
var _interaction_state := ""
var _interaction_timer := 0.0


func setup(hero_root: Node, events_node: PlayerAnimationEvents = null) -> bool:
	teardown()
	events = events_node
	if events != null:
		events.reset()

	anim_player = _find_animation_player(hero_root)
	if anim_player == null:
		push_warning("PlayerAnimationController: no AnimationPlayer found under %s" % hero_root.name)
		return false

	_attach_mixamo_library()
	_resolve_clips()
	if not _resolved_clips.has("idle"):
		push_warning("PlayerAnimationController: missing idle clip on %s" % hero_root.name)
		return false

	for plant_key in ["land", "land_roll", "dodge_fwd", "dodge_back", "dodge_left", "dodge_right"]:
		if _resolved_clips.has(plant_key):
			_plant_clip_feet(hero_root, _resolved_clips[plant_key] as StringName)

	for key in CLIP_CANDIDATES.keys():
		if _resolved_clips.has(key):
			var anim := anim_player.get_animation(_resolved_clips[key])
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR if LOOPING_KEYS.has(key) else Animation.LOOP_NONE

	_build_animation_tree()
	return true


func teardown() -> void:
	if anim_tree != null:
		anim_tree.active = false
		if anim_tree.get_parent() != null:
			anim_tree.get_parent().remove_child(anim_tree)
		anim_tree.queue_free()
		anim_tree = null
	_playback = null
	anim_player = null
	_resolved_clips.clear()
	_smoothed_speed = 0.0
	_phase_clock = 0.0
	_was_grounded = true
	_jump_timer = 0.0
	_land_timer = 0.0
	_land_is_roll = false
	_dodge_timer = 0.0
	_combat_timer = 0.0
	_block_start_timer = 0.0
	_is_blocking = false
	_is_dead = false
	_is_crouching = false
	_prototype_state = ""
	_traversal_state = ""
	_interaction_state = ""
	_interaction_timer = 0.0
	_current_sm_state = "Locomotion"


func _dodge_clip_key(direction: String) -> String:
	if direction == "backward" and _resolved_clips.has("dodge_back"):
		return "dodge_back"
	if direction == "left" and _resolved_clips.has("dodge_left"):
		return "dodge_left"
	if direction == "right" and _resolved_clips.has("dodge_right"):
		return "dodge_right"
	return "dodge_fwd" if _resolved_clips.has("dodge_fwd") else ""


func get_dodge_clip_duration(direction: String) -> float:
	var clip_key: String = _dodge_clip_key(direction)
	if clip_key.is_empty() or anim_player == null:
		return 0.0
	var anim: Animation = anim_player.get_animation(_resolved_clips[clip_key])
	if anim == null:
		return 0.0
	return maxf(anim.length, 0.05)


func trigger_dodge(direction: String = "forward", duration_override: float = -1.0, speed_scale: float = 1.5) -> bool:
	var clip_key: String = _dodge_clip_key(direction)
	if clip_key.is_empty():
		return false
	var target: String = "DodgeForward"
	if clip_key == "dodge_back":
		target = "DodgeBackward"
	elif clip_key == "dodge_left":
		target = "DodgeLeft"
	elif clip_key == "dodge_right":
		target = "DodgeRight"

	_prototype_state = ""
	if anim_tree != null:
		anim_tree.set("parameters/%s/time_scale/scale" % target, maxf(speed_scale, 0.25))
	var dur: float = get_dodge_clip_duration(direction) / maxf(speed_scale, 0.25)
	if dur <= 0.0:
		dur = 0.55 / maxf(speed_scale, 0.25)
	if duration_override > 0.0:
		dur = maxf(duration_override, 0.05)
	_dodge_timer = dur
	_travel(target)
	return true


func cancel_dodge() -> void:
	_dodge_timer = 0.0
	if _current_sm_state.begins_with("Dodge"):
		_travel("Locomotion")


func trigger_combat_action(action_key: String, duration_override: float = -1.0, speed_scale: float = 1.0) -> bool:
	if _is_dead and action_key != "death":
		return false
	var state_map: Dictionary = {
		"light_1": "Light1",
		"light_2": "Light2",
		"light_3": "Light3",
		"heavy_1": "Heavy1",
		"aerial_1": "Aerial1",
		"counter_1": "Counter1",
		"hurt": "Hurt",
		"death": "Death",
		"cast_fast": "CastFast",
		"cast_heavy": "CastHeavy",
		"power_up": "PowerUp",
	}
	if not state_map.has(action_key) or not _resolved_clips.has(action_key):
		return false
	var target: String = String(state_map[action_key])
	_prototype_state = ""
	_is_blocking = false
	_block_start_timer = 0.0
	if anim_tree != null:
		anim_tree.set("parameters/%s/time_scale/scale" % target, maxf(speed_scale, 0.25))
	var anim: Animation = anim_player.get_animation(_resolved_clips[action_key]) if anim_player != null else null
	var dur: float = (anim.length / maxf(speed_scale, 0.25)) if anim != null else 0.45
	if duration_override > 0.0:
		dur = maxf(duration_override, 0.05)
	if action_key == "death":
		_is_dead = true
		_combat_timer = 0.0
	else:
		_combat_timer = dur
	_travel(target)
	return true


func set_blocking(active: bool) -> void:
	if _is_dead:
		return
	_is_blocking = active
	if active:
		_combat_timer = 0.0
		if _resolved_clips.has("block_start"):
			var b_anim: Animation = anim_player.get_animation(_resolved_clips["block_start"]) if anim_player != null else null
			_block_start_timer = minf(b_anim.length * 0.55 if b_anim != null else 0.20, 0.25)
			_travel("BlockStart")
		elif _resolved_clips.has("block_idle"):
			_block_start_timer = 0.0
			_travel("BlockIdle")
	else:
		_block_start_timer = 0.0
		if _current_sm_state == "BlockStart" or _current_sm_state == "BlockIdle":
			_travel("Locomotion")


func cancel_combat_action() -> void:
	if _is_dead:
		return
	_combat_timer = 0.0
	_block_start_timer = 0.0
	_is_blocking = false
	if _current_sm_state in ["Light1", "Light2", "Light3", "Heavy1", "Aerial1", "Counter1", "BlockStart", "BlockIdle", "Hurt", "CastFast", "CastHeavy", "PowerUp"]:
		_travel("Locomotion")


func reset_from_death() -> void:
	_is_dead = false
	_combat_timer = 0.0
	_block_start_timer = 0.0
	_is_blocking = false
	_dodge_timer = 0.0
	_traversal_state = ""
	if _playback != null:
		_current_sm_state = "Locomotion"
		_playback.start(&"Locomotion")
		animation_state_changed.emit("Locomotion")


## Animation-only prototype preview states: "ClimbIdle", "ClimbUp", "SwimIdle", "SwimForward", or "" to clear.
func set_prototype_state(state_name: String) -> void:
	_prototype_state = state_name
	if not state_name.is_empty():
		_travel(state_name)


## Authoritative gameplay traversal animation state: "climb", "ledge_hang", "mantle", "swim", "dive", "glide", or "none" / "".
func set_traversal_state(mode: String, climb_move_speed: float = 0.0, climb_vertical_dir: float = 0.0) -> void:
	if mode.is_empty() or mode == "none":
		_traversal_state = ""
		return
	match mode:
		"climb":
			if climb_move_speed > 0.2:
				if climb_vertical_dir < -0.15 and _resolved_clips.has("climb_down"):
					_traversal_state = "ClimbDown"
				elif _resolved_clips.has("climb_up"):
					_traversal_state = "ClimbUp"
				else:
					_traversal_state = "ClimbIdle" if _resolved_clips.has("climb_idle") else ""
			elif _resolved_clips.has("climb_idle"):
				_traversal_state = "ClimbIdle"
			else:
				_traversal_state = "ClimbUp" if _resolved_clips.has("climb_up") else ""
		"ledge_hang":
			_traversal_state = "LedgeHang" if _resolved_clips.has("ledge_hang") else ("ClimbIdle" if _resolved_clips.has("climb_idle") else "")
		"mantle":
			_traversal_state = "Mantle" if _resolved_clips.has("climb_top") else ("ClimbUp" if _resolved_clips.has("climb_up") else "")
			if anim_tree != null and _traversal_state == "Mantle":
				anim_tree.set("parameters/Mantle/time_scale/scale", 1.85)
		"swim":
			if climb_move_speed > 0.25 and _resolved_clips.has("swim_fwd"):
				_traversal_state = "SwimForward"
			elif _resolved_clips.has("swim_idle"):
				_traversal_state = "SwimIdle"
			else:
				_traversal_state = "SwimForward" if _resolved_clips.has("swim_fwd") else ""
		"dive":
			if _resolved_clips.has("swim_dive"):
				_traversal_state = "SwimDive"
				if anim_tree != null:
					anim_tree.set("parameters/SwimDive/time_scale/scale", 0.90 if climb_move_speed > 0.25 else 0.50)
			elif _resolved_clips.has("swim_fwd"):
				_traversal_state = "SwimForward"
			else:
				_traversal_state = "SwimIdle" if _resolved_clips.has("swim_idle") else ""
		"glide":
			_traversal_state = "Glide" if _resolved_clips.has("fall") else ""
			if anim_tree != null and _traversal_state == "Glide":
				anim_tree.set("parameters/Glide/time_scale/scale", 0.45)
		_:
			_traversal_state = ""
	if not _traversal_state.is_empty():
		_travel(_traversal_state)


func set_crouching(active: bool) -> void:
	_is_crouching = active


func set_interaction_state(mode: String) -> void:
	if mode.is_empty():
		_interaction_state = ""
		return
	match mode:
		"carry":
			_interaction_state = "InteractCarry" if _resolved_clips.has("interact_carry") else ""
		"push":
			_interaction_state = "InteractPush" if _resolved_clips.has("interact_push") else ""
		"pull":
			_interaction_state = "InteractPull" if _resolved_clips.has("interact_pull") else ""
		_:
			_interaction_state = ""


func trigger_interaction_action(clip_key: String, duration: float = 0.42) -> bool:
	var sm_map := {
		"interact_drop": "InteractDrop",
		"interact_throw": "InteractThrow",
		"interact_spin": "InteractSpin",
	}
	if not sm_map.has(clip_key) or not _resolved_clips.has(clip_key):
		return false
	var target: String = String(sm_map[clip_key])
	_interaction_timer = maxf(duration, 0.1)
	if anim_tree != null:
		anim_tree.set("parameters/%s/time_scale/scale" % target, 1.35)
	_travel(target)
	return true


func is_dodging() -> bool:
	return _dodge_timer > 0.0


func notify_land(use_roll: bool) -> void:
	if _dodge_timer > 0.0:
		return
	_land_is_roll = use_roll
	if use_roll and _resolved_clips.has("land_roll"):
		_land_timer = 0.42
		if anim_tree != null:
			anim_tree.set("parameters/LandRoll/time_scale/scale", 2.2)
		_travel("LandRoll")
	elif _resolved_clips.has("land"):
		_land_timer = 0.36
		if anim_tree != null:
			anim_tree.set("parameters/Land/time_scale/scale", 1.6)
		_travel("Land")


func update_locomotion(delta: float, horizontal_speed: float, vertical_velocity: float, is_on_floor: bool) -> void:
	if anim_tree == null or _playback == null:
		return

	_smoothed_speed = move_toward(_smoothed_speed, horizontal_speed, blend_damp_speed * delta)
	anim_tree.set("parameters/Locomotion/loco_bs/blend_position", _smoothed_speed)
	# Match locomotion playback speed to actual movement speed to eliminate foot sliding
	var loco_scale: float = 1.0
	if _smoothed_speed > 0.35:
		if _smoothed_speed < run_speed_point:
			loco_scale = clampf(_smoothed_speed / maxf(walk_speed_point, 0.5), 0.85, 1.15)
		else:
			loco_scale = clampf(_smoothed_speed / maxf(run_speed_point, 0.5), 0.92, 1.18)
	anim_tree.set("parameters/Locomotion/time_scale/scale", loco_scale)

	if _dodge_timer > 0.0:
		_dodge_timer = maxf(_dodge_timer - delta, 0.0)
	if _combat_timer > 0.0:
		_combat_timer = maxf(_combat_timer - delta, 0.0)
	if _block_start_timer > 0.0:
		_block_start_timer = maxf(_block_start_timer - delta, 0.0)
	if _jump_timer > 0.0:
		_jump_timer = maxf(_jump_timer - delta, 0.0)
	if _land_timer > 0.0:
		_land_timer = maxf(_land_timer - delta, 0.0)
	if _interaction_timer > 0.0:
		_interaction_timer = maxf(_interaction_timer - delta, 0.0)

	# Auto soft landing fallback if notify_land() wasn't already called this frame
	if is_on_floor and not _was_grounded and _land_timer <= 0.0 and _dodge_timer <= 0.0:
		notify_land(false)

	_was_grounded = is_on_floor

	var target_state := _current_sm_state
	if _is_dead:
		target_state = "Death"
	elif not _traversal_state.is_empty():
		target_state = _traversal_state
	elif not _prototype_state.is_empty():
		target_state = _prototype_state
	elif _dodge_timer > 0.0:
		target_state = _current_sm_state
	elif _combat_timer > 0.0:
		target_state = _current_sm_state
	elif _interaction_timer > 0.0:
		target_state = _current_sm_state
	elif not _interaction_state.is_empty():
		target_state = _interaction_state
	elif _is_blocking:
		target_state = "BlockStart" if (_block_start_timer > 0.0 and _resolved_clips.has("block_start")) else ("BlockIdle" if _resolved_clips.has("block_idle") else "Locomotion")
	elif is_on_floor:
		if _land_timer > 0.0:
			# Soft landing cancels immediately on movement input; roll landing holds briefly
			if not _land_is_roll and horizontal_speed > 0.5:
				_land_timer = 0.0
				target_state = "Locomotion"
			else:
				target_state = "LandRoll" if _land_is_roll else "Land"
		elif _is_crouching:
			if horizontal_speed > 0.25 and _resolved_clips.has("crouch_walk"):
				target_state = "CrouchWalk"
			elif _resolved_clips.has("crouch_idle"):
				target_state = "CrouchIdle"
			else:
				target_state = "Locomotion"
		else:
			target_state = "Locomotion"
	else:
		if _current_sm_state == "Locomotion" or _current_sm_state == "Land" or _current_sm_state == "LandRoll":
			target_state = "Jump" if vertical_velocity > 0.5 else "Fall"
		elif _current_sm_state == "Jump" and (vertical_velocity <= 0.5 or _jump_timer <= 0.0):
			target_state = "Fall"
		elif _current_sm_state == "Fall" and vertical_velocity > 1.2:
			target_state = "Jump"

	if target_state != _current_sm_state:
		if target_state == "Jump":
			var j_anim: Animation = anim_player.get_animation(_resolved_clips["jump"]) if _resolved_clips.has("jump") else null
			var j_len: float = j_anim.length if j_anim != null else 0.23
			_jump_timer = j_len / 1.25
			if anim_tree != null:
				anim_tree.set("parameters/Jump/time_scale/scale", 1.25)
		_travel(target_state)

	var cycle_duration := _estimate_cycle_duration(horizontal_speed)
	if cycle_duration > 0.01:
		_phase_clock = fposmod(_phase_clock + delta / cycle_duration, 1.0)
	if events != null:
		events.update_phase(_current_sm_state, _phase_clock, is_on_floor, vertical_velocity)


func _travel(target: String) -> void:
	if _playback == null or target == _current_sm_state:
		return
	_current_sm_state = target
	_playback.travel(StringName(target))
	animation_state_changed.emit(target)


func get_state_name() -> String:
	return _current_sm_state


func get_resolved_clips() -> Dictionary:
	return _resolved_clips.duplicate()


func _estimate_cycle_duration(speed: float) -> float:
	if speed < 0.25:
		return 2.03
	if speed < (walk_speed_point + run_speed_point) * 0.5:
		return 0.97
	if speed < (run_speed_point + sprint_speed_point) * 0.5:
		return 0.70
	return 0.57


func _attach_mixamo_library() -> void:
	if anim_player == null:
		return
	var mixamo_scene: PackedScene = load(MIXAMO_LIB_PATH) as PackedScene
	if mixamo_scene == null:
		push_warning("PlayerAnimationController: could not load %s" % MIXAMO_LIB_PATH)
		return
	var temp_inst: Node = mixamo_scene.instantiate()
	var src_ap: AnimationPlayer = _find_animation_player(temp_inst)
	if src_ap == null:
		temp_inst.free()
		return
	var lib := AnimationLibrary.new()
	for anim_name in src_ap.get_animation_list():
		var src_anim: Animation = src_ap.get_animation(anim_name)
		if src_anim != null:
			var dup: Animation = src_anim.duplicate() as Animation
			_strip_horizontal_root_motion(dup)
			if String(anim_name) in ["jumping_up", "falling_idle", "falling_to_landing"]:
				_remove_hips_yaw(dup)
			if String(anim_name) == "falling_to_landing" and dup.length > 0.6:
				# Trim early tucked airborne frames so landing starts right at foot contact
				dup = _slice_animation(dup, 0.26, dup.length)
			lib.add_animation(StringName(anim_name), dup)
			if String(anim_name) == "standing_jump" and dup.length > 1.2:
				_remove_hips_yaw(dup)
				var takeoff: Animation = _slice_animation(dup, 0.55, 1.10)
				var air_hold: Animation = _slice_animation(dup, 0.85, 1.05)
				air_hold.loop_mode = Animation.LOOP_LINEAR
				var land_slice: Animation = _slice_animation(dup, 1.10, 1.85)
				lib.add_animation(&"standing_jump_takeoff", takeoff)
				lib.add_animation(&"standing_jump_air", air_hold)
				lib.add_animation(&"standing_jump_land", land_slice)
	temp_inst.free()
	if anim_player.has_animation_library(&"mixamo"):
		anim_player.remove_animation_library(&"mixamo")
	anim_player.add_animation_library(&"mixamo", lib)


func _remove_hips_yaw(anim: Animation) -> void:
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		if not String(anim.track_get_path(t)).ends_with(":Hips"):
			continue
		var kc: int = anim.track_get_key_count(t)
		for k in range(kc):
			var q: Quaternion = anim.track_get_key_value(t, k) as Quaternion
			var euler: Vector3 = q.get_euler()
			euler.y = 0.0
			anim.track_set_key_value(t, k, Quaternion.from_euler(euler).normalized())


func _slice_animation(src: Animation, start_t: float, end_t: float) -> Animation:
	var out := Animation.new()
	out.length = maxf(end_t - start_t, 0.05)
	out.loop_mode = Animation.LOOP_NONE
	for t in range(src.get_track_count()):
		var track_type: Animation.TrackType = src.track_get_type(t)
		if track_type != Animation.TYPE_POSITION_3D and track_type != Animation.TYPE_ROTATION_3D and track_type != Animation.TYPE_SCALE_3D:
			continue
		var new_t: int = out.add_track(track_type)
		out.track_set_path(new_t, src.track_get_path(t))
		out.track_set_interpolation_type(new_t, src.track_get_interpolation_type(t))
		var kc: int = src.track_get_key_count(t)
		var inserted: int = 0
		for k in range(kc):
			var kt: float = src.track_get_key_time(t, k)
			if kt >= start_t - 0.001 and kt <= end_t + 0.001:
				var rel_t: float = clampf(kt - start_t, 0.0, out.length)
				if track_type == Animation.TYPE_POSITION_3D:
					out.position_track_insert_key(new_t, rel_t, src.track_get_key_value(t, k) as Vector3)
				elif track_type == Animation.TYPE_ROTATION_3D:
					out.rotation_track_insert_key(new_t, rel_t, src.track_get_key_value(t, k) as Quaternion)
				elif track_type == Animation.TYPE_SCALE_3D:
					out.scale_track_insert_key(new_t, rel_t, src.track_get_key_value(t, k) as Vector3)
				inserted += 1
		if inserted == 0 and kc > 0:
			if track_type == Animation.TYPE_POSITION_3D:
				out.position_track_insert_key(new_t, 0.0, src.position_track_interpolate(t, start_t))
			elif track_type == Animation.TYPE_ROTATION_3D:
				out.rotation_track_insert_key(new_t, 0.0, src.rotation_track_interpolate(t, start_t))
			elif track_type == Animation.TYPE_SCALE_3D:
				out.scale_track_insert_key(new_t, 0.0, src.scale_track_interpolate(t, start_t))
	return out


func _plant_clip_feet(hero_root: Node, clip_name: StringName) -> void:
	if anim_player == null or not anim_player.has_animation(clip_name):
		return
	var skel: Skeleton3D = _find_skeleton(hero_root)
	if skel == null:
		return
	var lf: int = skel.find_bone("LeftFoot")
	var rf: int = skel.find_bone("RightFoot")
	var lt: int = skel.find_bone("LeftToes")
	var rt: int = skel.find_bone("RightToes")
	var hips_idx: int = skel.find_bone("Hips")
	if lf < 0 or rf < 0 or hips_idx < 0:
		return

	var anim: Animation = anim_player.get_animation(clip_name)
	var hips_track: int = -1
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) == Animation.TYPE_POSITION_3D and String(anim.track_get_path(t)).ends_with(":Hips"):
			hips_track = t
			break
	if hips_track < 0:
		return

	var kc: int = anim.track_get_key_count(hips_track)
	if kc <= 0:
		return

	# Use Idle standing toe/foot height as the true ground reference so boot soles
	# never sink beneath the path surface during landing.
	var use_toes: bool = lt >= 0 and rt >= 0
	var ref_clip: StringName = _resolved_clips.get("idle", clip_name) as StringName
	anim_player.play(ref_clip)
	anim_player.seek(0.0, true)
	anim_player.advance(0.0)
	var target_y: float = _lowest_foot_or_toe_y(skel, lf, rf, lt, rt, use_toes) + 0.005

	# Compute exact world-space vertical adjustment at each Hips keyframe
	anim_player.play(clip_name)
	var deltas: Array[float] = []
	for k in range(kc):
		var kt: float = anim.track_get_key_time(hips_track, k)
		anim_player.seek(kt, true)
		anim_player.advance(0.0)
		var min_y: float = _lowest_foot_or_toe_y(skel, lf, rf, lt, rt, use_toes)
		deltas.append(target_y - min_y)
	anim_player.stop()

	var mscale: float = maxf(skel.motion_scale, 0.001)
	for k in range(kc):
		var p: Vector3 = anim.track_get_key_value(hips_track, k) as Vector3
		anim.track_set_key_value(hips_track, k, Vector3(p.x, p.y + (deltas[k] / mscale), p.z))


func _lowest_foot_or_toe_y(skel: Skeleton3D, lf: int, rf: int, lt: int, rt: int, use_toes: bool) -> float:
	var best: float = minf(skel.get_bone_global_pose(lf).origin.y, skel.get_bone_global_pose(rf).origin.y)
	if use_toes:
		best = minf(best, minf(skel.get_bone_global_pose(lt).origin.y, skel.get_bone_global_pose(rt).origin.y))
	return best


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null


func _strip_horizontal_root_motion(anim: Animation) -> void:
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var path_str: String = String(anim.track_get_path(t))
		if not path_str.ends_with(":Hips"):
			continue
		var key_count: int = anim.track_get_key_count(t)
		if key_count <= 0:
			continue
		var base_pos: Vector3 = anim.track_get_key_value(t, 0) as Vector3
		var max_y: float = -1e+6
		for k in range(key_count):
			var pk: Vector3 = anim.track_get_key_value(t, k) as Vector3
			max_y = maxf(max_y, pk.y)
		# Rebase floating Mixamo clips (e.g., falling_to_roll / falling_to_landing)
		# whose baked Hips.y starts above standing height (~0.99m)
		var y_offset: float = 0.0
		if max_y > 1.25:
			y_offset = base_pos.y - 0.99
		for k in range(key_count):
			var p: Vector3 = anim.track_get_key_value(t, k) as Vector3
			anim.track_set_key_value(t, k, Vector3(base_pos.x, p.y - y_offset, base_pos.z))


func _resolve_clips() -> void:
	_resolved_clips.clear()
	var available := anim_player.get_animation_list()
	for key in CLIP_CANDIDATES.keys():
		for candidate in CLIP_CANDIDATES[key]:
			if available.has(candidate):
				_resolved_clips[key] = StringName(candidate)
				break


func _add_anim_state(sm: AnimationNodeStateMachine, state_name: StringName, clip_key: String, pos: Vector2) -> void:
	if not _resolved_clips.has(clip_key):
		return
	var node := AnimationNodeAnimation.new()
	node.animation = _resolved_clips[clip_key]
	sm.add_node(state_name, node, pos)


func _add_scaled_anim_state(sm: AnimationNodeStateMachine, state_name: StringName, clip_key: String, pos: Vector2) -> void:
	if not _resolved_clips.has(clip_key):
		return
	var bt := AnimationNodeBlendTree.new()
	var anim_node := AnimationNodeAnimation.new()
	anim_node.animation = _resolved_clips[clip_key]
	var ts_node := AnimationNodeTimeScale.new()
	bt.add_node(&"clip", anim_node, Vector2(-180.0, 0.0))
	bt.add_node(&"time_scale", ts_node, Vector2(40.0, 0.0))
	bt.connect_node(&"time_scale", 0, &"clip")
	bt.connect_node(&"output", 0, &"time_scale")
	sm.add_node(state_name, bt, pos)


func _build_animation_tree() -> void:
	var sm := AnimationNodeStateMachine.new()

	# Grounded BlendSpace1D: Idle -> Walk -> Run -> Sprint (phase-synced + speed-scaled)
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = sprint_speed_point
	bs.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED
	bs.sync = true

	var pts := [
		["idle", 0.0],
		["walk", walk_speed_point],
		["run", run_speed_point],
		["sprint", sprint_speed_point],
	]
	for entry in pts:
		var key: String = entry[0]
		var pos: float = entry[1]
		if _resolved_clips.has(key):
			var node := AnimationNodeAnimation.new()
			node.animation = _resolved_clips[key]
			bs.add_blend_point(node, pos, -1, StringName(key))

	var loco_bt := AnimationNodeBlendTree.new()
	var loco_ts := AnimationNodeTimeScale.new()
	loco_bt.add_node(&"loco_bs", bs, Vector2(-180.0, 0.0))
	loco_bt.add_node(&"time_scale", loco_ts, Vector2(60.0, 0.0))
	loco_bt.connect_node(&"time_scale", 0, &"loco_bs")
	loco_bt.connect_node(&"output", 0, &"time_scale")
	sm.add_node(&"Locomotion", loco_bt, Vector2(0.0, 0.0))

	_add_scaled_anim_state(sm, &"Jump", "jump", Vector2(200.0, -90.0))
	_add_anim_state(sm, &"Fall", "fall", Vector2(200.0, 0.0))
	_add_scaled_anim_state(sm, &"Land", "land", Vector2(200.0, 90.0))
	_add_scaled_anim_state(sm, &"LandRoll", "land_roll", Vector2(200.0, 180.0))
	_add_scaled_anim_state(sm, &"DodgeForward", "dodge_fwd", Vector2(-220.0, -80.0))
	_add_scaled_anim_state(sm, &"DodgeBackward", "dodge_back", Vector2(-220.0, -160.0))
	_add_scaled_anim_state(sm, &"DodgeLeft", "dodge_left", Vector2(-220.0, 0.0))
	_add_scaled_anim_state(sm, &"DodgeRight", "dodge_right", Vector2(-220.0, 80.0))
	# Combat states from Pro Sword and Shield Pack (retargeted Mixamo)
	_add_scaled_anim_state(sm, &"Light1", "light_1", Vector2(0.0, -220.0))
	_add_scaled_anim_state(sm, &"Light2", "light_2", Vector2(180.0, -220.0))
	_add_scaled_anim_state(sm, &"Light3", "light_3", Vector2(360.0, -220.0))
	_add_scaled_anim_state(sm, &"Heavy1", "heavy_1", Vector2(-180.0, -220.0))
	_add_scaled_anim_state(sm, &"Aerial1", "aerial_1", Vector2(360.0, -320.0))
	_add_scaled_anim_state(sm, &"Counter1", "counter_1", Vector2(-360.0, -220.0))
	_add_anim_state(sm, &"BlockStart", "block_start", Vector2(-420.0, -140.0))
	_add_anim_state(sm, &"BlockIdle", "block_idle", Vector2(-420.0, -60.0))
	_add_scaled_anim_state(sm, &"Hurt", "hurt", Vector2(-420.0, 40.0))
	_add_scaled_anim_state(sm, &"Death", "death", Vector2(-420.0, 120.0))
	_add_anim_state(sm, &"CombatIdle", "combat_idle", Vector2(-420.0, 200.0))
	_add_scaled_anim_state(sm, &"CastFast", "cast_fast", Vector2(0.0, -320.0))
	_add_scaled_anim_state(sm, &"CastHeavy", "cast_heavy", Vector2(180.0, -320.0))
	_add_scaled_anim_state(sm, &"PowerUp", "power_up", Vector2(-180.0, -320.0))
	# Previewable animation-only prototype states
	_add_anim_state(sm, &"CrouchIdle", "crouch_idle", Vector2(-220.0, 170.0))
	_add_anim_state(sm, &"CrouchWalk", "crouch_walk", Vector2(-220.0, 250.0))
	_add_anim_state(sm, &"ClimbIdle", "climb_idle", Vector2(420.0, -80.0))
	_add_anim_state(sm, &"ClimbUp", "climb_up", Vector2(420.0, 0.0))
	_add_anim_state(sm, &"ClimbDown", "climb_down", Vector2(580.0, 0.0))
	_add_anim_state(sm, &"LedgeHang", "ledge_hang", Vector2(580.0, -80.0))
	_add_scaled_anim_state(sm, &"Mantle", "climb_top", Vector2(420.0, -160.0))
	_add_scaled_anim_state(sm, &"Glide", "fall", Vector2(420.0, -240.0))
	_add_anim_state(sm, &"SwimIdle", "swim_idle", Vector2(420.0, 90.0))
	_add_anim_state(sm, &"SwimForward", "swim_fwd", Vector2(420.0, 170.0))
	_add_scaled_anim_state(sm, &"SwimDive", "swim_dive", Vector2(580.0, 170.0))
	_add_anim_state(sm, &"InteractCarry", "interact_carry", Vector2(580.0, 260.0))
	_add_scaled_anim_state(sm, &"InteractDrop", "interact_drop", Vector2(580.0, 340.0))
	_add_scaled_anim_state(sm, &"InteractThrow", "interact_throw", Vector2(420.0, 340.0))
	_add_anim_state(sm, &"InteractPush", "interact_push", Vector2(420.0, 260.0))
	_add_anim_state(sm, &"InteractPull", "interact_pull", Vector2(260.0, 260.0))
	_add_scaled_anim_state(sm, &"InteractSpin", "interact_spin", Vector2(260.0, 340.0))
	_add_scaled_anim_state(sm, &"SpecialPull", "special_pull", Vector2(580.0, -160.0))

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"Locomotion", start_tr)

	var states := sm.get_node_list()
	for from_s in states:
		if from_s == &"Start" or from_s == &"End":
			continue
		for to_s in states:
			if to_s == &"Start" or to_s == &"End" or from_s == to_s:
				continue
			var transition := AnimationNodeStateMachineTransition.new()
			if String(to_s).begins_with("Dodge"):
				transition.xfade_time = 0.08
			elif to_s == &"Jump":
				transition.xfade_time = 0.06
			elif to_s == &"Fall":
				transition.xfade_time = 0.12
			elif to_s == &"Land" or to_s == &"LandRoll":
				transition.xfade_time = 0.08
			elif to_s in [&"Light1", &"Light2", &"Light3", &"Heavy1", &"BlockStart", &"Hurt", &"Death", &"CastFast", &"CastHeavy", &"PowerUp"]:
				transition.xfade_time = 0.08
			elif to_s == &"BlockIdle":
				transition.xfade_time = 0.10
			elif to_s == &"Locomotion":
				transition.xfade_time = 0.14
			else:
				transition.xfade_time = 0.14
			sm.add_transition(from_s, to_s, transition)

	anim_tree = AnimationTree.new()
	anim_tree.name = "HeroAnimationTree"
	anim_tree.tree_root = sm
	add_child(anim_tree)
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)
	anim_tree.active = true
	_playback = anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if _playback != null:
		_playback.start(&"Locomotion")
	_current_sm_state = "Locomotion"


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null
