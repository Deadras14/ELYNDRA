class_name PlayerInteractionController
extends Node

## ELYNDRA Phase 5 — Modular Physics Interaction Controller (Child of PlayerController)
## Owns Carrying, Dropping, Throwing, Pushing/Pulling, and Rotating PhysicsPropBody instances
## using the retargeted Mixamo interaction animations without duplicating PlayerController.

signal carry_state_changed(prop: PhysicsPropBody)
signal push_state_changed(prop: PhysicsPropBody)
signal interaction_prompt_override(prompt_text: String)

@export var base_throw_impulse: float = 11.5
@export var throw_upward_boost: float = 4.2
@export var carry_speed_multiplier: float = 0.78
@export var push_pull_speed: float = 2.15

var _player: PlayerController
var _visual_root: Node3D
var _carried_prop: PhysicsPropBody = null
var _pushed_prop: PhysicsPropBody = null
var _push_offset: Vector3 = Vector3.ZERO
var _action_anim_timer: float = 0.0


func setup(player: PlayerController, visual_root: Node3D) -> void:
	_player = player
	_visual_root = visual_root


func is_carrying() -> bool:
	return _carried_prop != null and is_instance_valid(_carried_prop)


func is_pushing_pulling() -> bool:
	return _pushed_prop != null and is_instance_valid(_pushed_prop)


func is_busy() -> bool:
	return is_carrying() or is_pushing_pulling()


func get_carried_prop() -> PhysicsPropBody:
	return _carried_prop


func get_pushed_prop() -> PhysicsPropBody:
	return _pushed_prop


func get_speed_multiplier() -> float:
	if is_pushing_pulling():
		var resist: float = maxf(_pushed_prop.push_resistance, 0.5)
		return clampf(0.48 / resist, 0.28, 0.65)
	if is_carrying():
		var w_factor: float = clampf(1.0 - (_carried_prop.mass_kg - 10.0) * 0.01, 0.58, 0.92)
		return carry_speed_multiplier * w_factor
	return 1.0


func try_interact_with_prop(prop: PhysicsPropBody) -> String:
	if prop == null or not is_instance_valid(prop) or prop.is_broken:
		return ""
	if is_carrying():
		drop_carried()
		return "Dropped %s" % prop.display_name
	if is_pushing_pulling():
		stop_push_pull()
		return "Released %s" % prop.display_name

	if prop.can_pickup:
		return pick_up(prop)
	if prop.can_push_pull:
		return start_push_pull(prop)
	if prop.can_rotate:
		var deg: float = prop.rotate_step(1.0)
		_play_one_shot_anim("interact_spin", 0.45)
		return "Rotated %s to %.0f deg" % [prop.display_name, deg]
	return ""


func pick_up(prop: PhysicsPropBody) -> String:
	if prop == null or not prop.can_pickup or is_carrying():
		return ""
	if is_pushing_pulling():
		stop_push_pull()
	_carried_prop = prop
	_carried_prop.begin_carry()
	_update_carried_transform()
	carry_state_changed.emit(_carried_prop)
	interaction_prompt_override.emit("[E] Drop %s  |  [G] Throw  |  [R] Rotate" % prop.display_name)
	return "Picked up %s" % prop.display_name


func drop_carried() -> bool:
	if not is_carrying():
		return false
	var prop: PhysicsPropBody = _carried_prop
	_carried_prop = null
	var drop_pos: Vector3 = _compute_safe_release_pos(prop)
	prop.end_carry(drop_pos, Vector3.ZERO)
	_play_one_shot_anim("interact_drop", 0.40)
	carry_state_changed.emit(null)
	interaction_prompt_override.emit("")
	return true


func throw_carried() -> bool:
	if not is_carrying():
		return false
	var prop: PhysicsPropBody = _carried_prop
	_carried_prop = null
	var fwd: Vector3 = _get_facing_dir()
	var release_pos: Vector3 = _compute_safe_release_pos(prop) + Vector3(0.0, 0.25, 0.0)
	var weight_scale: float = clampf(14.0 / maxf(prop.mass_kg * prop.throw_resistance, 4.0), 0.42, 1.55)
	var velocity_vec: Vector3 = fwd * (base_throw_impulse * weight_scale) + Vector3(0.0, throw_upward_boost * clampf(weight_scale, 0.65, 1.25), 0.0)
	prop.end_carry(release_pos, velocity_vec * prop.mass)
	_play_one_shot_anim("interact_throw", 0.42)
	carry_state_changed.emit(null)
	interaction_prompt_override.emit("")
	return true


func rotate_active_or_nearby(nearby_prop: PhysicsPropBody = null) -> bool:
	var target: PhysicsPropBody = _carried_prop if is_carrying() else (_pushed_prop if is_pushing_pulling() else nearby_prop)
	if target == null or not is_instance_valid(target) or not target.can_rotate:
		return false
	target.rotate_step(1.0)
	if not is_carrying():
		_play_one_shot_anim("interact_spin", 0.40)
	return true


func start_push_pull(prop: PhysicsPropBody) -> String:
	if prop == null or not prop.can_push_pull or is_pushing_pulling():
		return ""
	if is_carrying():
		drop_carried()
	_pushed_prop = prop
	_pushed_prop.begin_push_pull()
	_push_offset = _pushed_prop.global_position - _player.global_position
	_push_offset.y = 0.0
	if _push_offset.length() < 0.75:
		_push_offset = _get_facing_dir() * 1.15
	push_state_changed.emit(_pushed_prop)
	interaction_prompt_override.emit("Move [W/S] Push/Pull %s  |  [E] Release" % prop.display_name)
	return "Grabbed %s" % prop.display_name


func stop_push_pull() -> void:
	if not is_pushing_pulling():
		return
	var prop: PhysicsPropBody = _pushed_prop
	_pushed_prop = null
	prop.end_push_pull()
	push_state_changed.emit(null)
	interaction_prompt_override.emit("")


func cancel_all() -> void:
	if is_carrying():
		drop_carried()
	if is_pushing_pulling():
		stop_push_pull()
	_action_anim_timer = 0.0


func tick_interaction(delta: float, move_dir: Vector3) -> String:
	if _action_anim_timer > 0.0:
		_action_anim_timer = maxf(_action_anim_timer - delta, 0.0)

	if is_carrying():
		_update_carried_transform()
		return "carry"

	if is_pushing_pulling():
		var to_obj: Vector3 = _pushed_prop.global_position - _player.global_position
		to_obj.y = 0.0
		if to_obj.length() > 2.8:
			stop_push_pull()
			return ""
		if _visual_root != null and to_obj.length() > 0.05:
			var face: Vector3 = to_obj.normalized()
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, atan2(face.x, face.z), clampf(12.0 * delta, 0.0, 1.0))
		if move_dir.length() > 0.1:
			var axis: Vector3 = to_obj.normalized()
			var along: float = move_dir.dot(axis)
			var resist: float = maxf(_pushed_prop.push_resistance * (_pushed_prop.mass_kg / 40.0), 0.7)
			var spd: float = clampf(push_pull_speed / resist, 0.85, push_pull_speed)
			var vel_horiz: Vector3 = axis * (along * spd)
			_pushed_prop.linear_velocity.x = vel_horiz.x
			_pushed_prop.linear_velocity.z = vel_horiz.z
			return "push" if along >= 0.0 else "pull"
		else:
			_pushed_prop.linear_velocity.x = move_toward(_pushed_prop.linear_velocity.x, 0.0, 14.0 * delta)
			_pushed_prop.linear_velocity.z = move_toward(_pushed_prop.linear_velocity.z, 0.0, 14.0 * delta)
			return "push"

	return ""


func _update_carried_transform() -> void:
	if not is_carrying() or _player == null:
		return
	var fwd: Vector3 = _get_facing_dir()
	var right: Vector3 = Vector3.UP.cross(fwd).normalized()
	var off: Vector3 = _carried_prop.carry_offset
	var target_pos: Vector3 = _player.global_position + right * off.x + Vector3(0.0, off.y, 0.0) + fwd * off.z
	_carried_prop.global_position = target_pos
	_carried_prop.rotation.y = atan2(fwd.x, fwd.z)


func _compute_safe_release_pos(prop: PhysicsPropBody) -> Vector3:
	if _player == null:
		return prop.global_position
	var fwd: Vector3 = _get_facing_dir()
	var origin: Vector3 = _player.global_position + Vector3(0.0, 0.85, 0.0)
	var desired: Vector3 = origin + fwd * maxf(prop.carry_offset.z + 0.25, 1.05)
	if _player.get_world_3d() != null:
		var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(origin, desired, 1)
		q.exclude = [_player.get_rid(), prop.get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			return (hit["position"] as Vector3) - fwd * 0.45
	return Vector3(desired.x, _player.global_position.y + 0.55, desired.z)


func _get_facing_dir() -> Vector3:
	if _visual_root != null and _visual_root.is_inside_tree():
		var fwd: Vector3 = _visual_root.global_basis.z
		fwd.y = 0.0
		if fwd.length() > 0.01:
			return fwd.normalized()
	return Vector3.FORWARD


func _play_one_shot_anim(clip_key: String, duration: float) -> void:
	_action_anim_timer = duration
	if _player != null and _player.get_animation_controller() != null:
		_player.get_animation_controller().trigger_interaction_action(clip_key, duration)
