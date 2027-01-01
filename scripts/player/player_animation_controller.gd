class_name PlayerAnimationController
extends Node

## Drives an AnimationTree (AnimationNodeStateMachine + BlendSpace1D) using the
## imported GLB AnimationPlayer clips from HERO_MALE_ANIMATED.glb / HERO_FEMALE_ANIMATED.glb.
## Gameplay movement stays owned by CharacterBody3D (no double root motion).
## Climb and Swim are previewable animation-only prototype states.

signal animation_state_changed(state_name: String)

const CLIP_CANDIDATES := {
	"idle": ["Idle", "ANIM_IDLE_RELAXED"],
	"walk": ["Walk", "ANIM_WALK_FORWARD"],
	"run": ["Run", "ANIM_RUN_FORWARD"],
	"sprint": ["Sprint", "ANIM_SPRINT_FORWARD"],
	"jump": ["Jump", "ANIM_JUMP_START"],
	"fall": ["Fall", "ANIM_FALL_LOOP"],
	"land": ["ANIM_LAND_SOFT", "Land"],
	"dodge_fwd": ["ANIM_DODGE_FORWARD"],
	"dodge_left": ["ANIM_DODGE_LEFT"],
	"dodge_right": ["ANIM_DODGE_RIGHT"],
	"climb_idle": ["ANIM_CLIMB_IDLE"],
	"climb_up": ["ANIM_CLIMB_UP"],
	"swim_idle": ["ANIM_SWIM_IDLE"],
	"swim_fwd": ["ANIM_SWIM_FORWARD"],
}

const LOOPING_KEYS := ["idle", "walk", "run", "sprint", "fall", "climb_idle", "climb_up", "swim_idle", "swim_fwd"]

@export var walk_speed_point := 2.4
@export var run_speed_point := 5.2
@export var sprint_speed_point := 8.2
@export var blend_damp_speed := 10.0

var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var events: PlayerAnimationEvents

var _playback: AnimationNodeStateMachinePlayback
var _resolved_clips: Dictionary = {}
var _current_sm_state := "Locomotion"
var _smoothed_speed := 0.0
var _phase_clock := 0.0
var _was_grounded := true
var _land_timer := 0.0
var _dodge_timer := 0.0
var _prototype_state := ""


func setup(hero_root: Node, events_node: PlayerAnimationEvents = null) -> bool:
	teardown()
	events = events_node
	if events != null:
		events.reset()

	anim_player = _find_animation_player(hero_root)
	if anim_player == null:
		push_warning("PlayerAnimationController: no AnimationPlayer found under %s" % hero_root.name)
		return false

	_resolve_clips()
	if not _resolved_clips.has("idle"):
		push_warning("PlayerAnimationController: missing idle clip on %s" % hero_root.name)
		return false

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
	_land_timer = 0.0
	_dodge_timer = 0.0
	_prototype_state = ""
	_current_sm_state = "Locomotion"


func trigger_dodge(direction: String = "forward") -> bool:
	var target := "DodgeForward"
	var clip_key := "dodge_fwd"
	if direction == "left" and _resolved_clips.has("dodge_left"):
		target = "DodgeLeft"
		clip_key = "dodge_left"
	elif direction == "right" and _resolved_clips.has("dodge_right"):
		target = "DodgeRight"
		clip_key = "dodge_right"
	elif not _resolved_clips.has("dodge_fwd"):
		return false

	_prototype_state = ""
	var dur := 0.55
	var anim := anim_player.get_animation(_resolved_clips[clip_key]) if anim_player != null else null
	if anim != null:
		dur = maxf(anim.length, 0.3)
	_dodge_timer = dur
	_travel(target)
	return true


## Animation-only prototype preview states: "ClimbIdle", "ClimbUp", "SwimIdle", "SwimForward", or "" to clear.
func set_prototype_state(state_name: String) -> void:
	_prototype_state = state_name
	if not state_name.is_empty():
		_travel(state_name)


func is_dodging() -> bool:
	return _dodge_timer > 0.0


func update_locomotion(delta: float, horizontal_speed: float, vertical_velocity: float, is_on_floor: bool) -> void:
	if anim_tree == null or _playback == null:
		return

	_smoothed_speed = move_toward(_smoothed_speed, horizontal_speed, blend_damp_speed * delta)
	anim_tree.set("parameters/Locomotion/blend_position", _smoothed_speed)

	if _dodge_timer > 0.0:
		_dodge_timer = maxf(_dodge_timer - delta, 0.0)
	if _land_timer > 0.0:
		_land_timer = maxf(_land_timer - delta, 0.0)

	# Auto Fall -> Land -> Grounded transition on floor contact
	if is_on_floor and not _was_grounded and _resolved_clips.has("land") and _dodge_timer <= 0.0:
		var land_anim := anim_player.get_animation(_resolved_clips["land"])
		_land_timer = land_anim.length if land_anim != null else 0.40
		_travel("Land")

	_was_grounded = is_on_floor

	var target_state := _current_sm_state
	if not _prototype_state.is_empty():
		target_state = _prototype_state
	elif _dodge_timer > 0.0:
		target_state = _current_sm_state
	elif is_on_floor:
		if _land_timer > 0.0:
			target_state = "Land"
		else:
			target_state = "Locomotion"
	else:
		if _current_sm_state == "Locomotion" or _current_sm_state == "Land":
			target_state = "Jump" if vertical_velocity > 0.6 else "Fall"
		elif _current_sm_state == "Jump" and vertical_velocity < -0.4:
			target_state = "Fall"
		elif _current_sm_state == "Fall" and vertical_velocity > 1.2:
			target_state = "Jump"

	if target_state != _current_sm_state:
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


func _build_animation_tree() -> void:
	var sm := AnimationNodeStateMachine.new()

	# Grounded BlendSpace1D: Idle -> Walk -> Run -> Sprint
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = sprint_speed_point
	bs.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED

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

	sm.add_node(&"Locomotion", bs, Vector2(0.0, 0.0))

	_add_anim_state(sm, &"Jump", "jump", Vector2(200.0, -90.0))
	_add_anim_state(sm, &"Fall", "fall", Vector2(200.0, 0.0))
	_add_anim_state(sm, &"Land", "land", Vector2(200.0, 90.0))
	_add_anim_state(sm, &"DodgeForward", "dodge_fwd", Vector2(-220.0, -80.0))
	_add_anim_state(sm, &"DodgeLeft", "dodge_left", Vector2(-220.0, 0.0))
	_add_anim_state(sm, &"DodgeRight", "dodge_right", Vector2(-220.0, 80.0))
	# Previewable animation-only prototype states
	_add_anim_state(sm, &"ClimbIdle", "climb_idle", Vector2(420.0, -80.0))
	_add_anim_state(sm, &"ClimbUp", "climb_up", Vector2(420.0, 0.0))
	_add_anim_state(sm, &"SwimIdle", "swim_idle", Vector2(420.0, 90.0))
	_add_anim_state(sm, &"SwimForward", "swim_fwd", Vector2(420.0, 170.0))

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
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = 0.08 if String(to_s).begins_with("Dodge") else 0.14
			sm.add_transition(from_s, to_s, tr)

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
