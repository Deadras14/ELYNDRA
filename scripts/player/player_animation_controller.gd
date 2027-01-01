class_name PlayerAnimationController
extends Node

## Drives an AnimationTree (AnimationNodeStateMachine + BlendSpace1D) using the
## imported GLB AnimationPlayer clips from HERO_MALE_ANIMATED.glb / HERO_FEMALE_ANIMATED.glb.
## Gameplay movement stays owned by CharacterBody3D (no double root motion).

signal animation_state_changed(state_name: String)

const CLIP_CANDIDATES := {
	"idle": ["Idle", "ANIM_IDLE_RELAXED"],
	"walk": ["Walk", "ANIM_WALK_FORWARD"],
	"run": ["Run", "ANIM_RUN_FORWARD"],
	"sprint": ["Sprint", "ANIM_SPRINT_FORWARD"],
	"jump": ["Jump", "ANIM_JUMP_START"],
	"fall": ["Fall", "ANIM_FALL_LOOP"],
}

const LOOPING_KEYS := ["idle", "walk", "run", "sprint", "fall"]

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

	# Ensure looping clips actually loop inside Godot
	for key in LOOPING_KEYS:
		if _resolved_clips.has(key):
			var clip_name: StringName = _resolved_clips[key]
			var anim := anim_player.get_animation(clip_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR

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
	_current_sm_state = "Locomotion"


func update_locomotion(delta: float, horizontal_speed: float, vertical_velocity: float, is_on_floor: bool) -> void:
	if anim_tree == null or _playback == null:
		return

	_smoothed_speed = move_toward(_smoothed_speed, horizontal_speed, blend_damp_speed * delta)
	anim_tree.set("parameters/Locomotion/blend_position", _smoothed_speed)

	# State machine transitions with hysteresis thresholds to prevent oscillation
	var target_state := _current_sm_state
	if is_on_floor:
		target_state = "Locomotion"
	else:
		if _current_sm_state == "Locomotion":
			target_state = "Jump" if vertical_velocity > 0.6 else "Fall"
		elif _current_sm_state == "Jump" and vertical_velocity < -0.4:
			target_state = "Fall"
		elif _current_sm_state == "Fall" and vertical_velocity > 1.2:
			target_state = "Jump"

	if target_state != _current_sm_state:
		_current_sm_state = target_state
		_playback.travel(StringName(target_state))
		animation_state_changed.emit(target_state)

	# Advance normalized phase estimate for decoupled event hooks
	var cycle_duration := _estimate_cycle_duration(horizontal_speed)
	if cycle_duration > 0.01:
		_phase_clock = fposmod(_phase_clock + delta / cycle_duration, 1.0)
	if events != null:
		events.update_phase(_current_sm_state, _phase_clock, is_on_floor, vertical_velocity)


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

	if _resolved_clips.has("jump"):
		var jump_node := AnimationNodeAnimation.new()
		jump_node.animation = _resolved_clips["jump"]
		sm.add_node(&"Jump", jump_node, Vector2(220.0, -80.0))

	if _resolved_clips.has("fall"):
		var fall_node := AnimationNodeAnimation.new()
		fall_node.animation = _resolved_clips["fall"]
		sm.add_node(&"Fall", fall_node, Vector2(220.0, 80.0))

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
			tr.xfade_time = 0.14
			sm.add_transition(from_s, to_s, tr)

	anim_tree = AnimationTree.new()
	anim_tree.name = "HeroAnimationTree"
	anim_tree.tree_root = sm
	# Parent AnimationTree alongside hero model so relative path resolves cleanly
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
