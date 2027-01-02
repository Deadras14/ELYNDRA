class_name PlayerCameraController
extends Node

## ELYNDRA — Third-Person Follow Camera Controller.
## Manages CameraPivot, SphereShape3D-backed SpringArm3D collision, smooth orbit/pitch,
## traversal/combat framing, world-entry reset, and controlled close-up visibility fade.

const DEFAULT_DISTANCE: float = 4.5
const DEFAULT_PIVOT_HEIGHT: float = 1.62
const CROUCH_PIVOT_HEIGHT: float = 1.18
const DEFAULT_PITCH: float = -0.22
const MIN_PITCH: float = -0.95
const MAX_PITCH: float = 0.65
const DEFAULT_FOV: float = 56.0
const CAMERA_NEAR: float = 0.12
const CAMERA_FAR: float = 280.0
const COLLISION_SPHERE_RADIUS: float = 0.24
const COLLISION_MARGIN: float = 0.20
const FADE_START_DIST: float = 1.15
const FADE_FULL_DIST: float = 0.65

var _player: CharacterBody3D = null
var _visual_root: Node3D = null
var _pivot: Node3D = null
var _spring_arm: SpringArm3D = null
var _camera: Camera3D = null

var yaw: float = 0.0
var pitch: float = DEFAULT_PITCH
var smooth_yaw: float = 0.0
var smooth_pitch: float = DEFAULT_PITCH

var _effect_fov_delta: float = 0.0
var _effect_len_delta: float = 0.0
var _effect_timer: float = 0.0
var _effect_duration: float = 0.0
var _current_char_transparency: float = 0.0


func setup(player: CharacterBody3D, visual_root: Node3D) -> void:
	_player = player
	_visual_root = visual_root

	# Build or reuse canonical CameraPivot/SpringArm3D/PlayerCamera hierarchy on player
	_pivot = _player.get_node_or_null("CameraPivot") as Node3D
	if _pivot == null:
		_pivot = Node3D.new()
		_pivot.name = "CameraPivot"
		_player.add_child(_pivot)
	_pivot.position = Vector3(0.0, DEFAULT_PIVOT_HEIGHT, 0.0)

	_spring_arm = _pivot.get_node_or_null("SpringArm3D") as SpringArm3D
	if _spring_arm == null:
		_spring_arm = SpringArm3D.new()
		_spring_arm.name = "SpringArm3D"
		_pivot.add_child(_spring_arm)

	var sphere := SphereShape3D.new()
	sphere.radius = COLLISION_SPHERE_RADIUS
	_spring_arm.shape = sphere
	_spring_arm.spring_length = DEFAULT_DISTANCE
	_spring_arm.margin = COLLISION_MARGIN
	_spring_arm.collision_mask = 1
	_spring_arm.add_excluded_object(_player.get_rid())

	_camera = _spring_arm.get_node_or_null("PlayerCamera") as Camera3D
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "PlayerCamera"
		_spring_arm.add_child(_camera)

	_camera.fov = DEFAULT_FOV
	_camera.near = CAMERA_NEAR
	_camera.far = CAMERA_FAR
	_camera.position = Vector3(0.0, 0.0, DEFAULT_DISTANCE)
	_camera.current = true

	reset_world_camera(0.0, DEFAULT_PITCH)


func set_visual_root(visual_root: Node3D) -> void:
	_visual_root = visual_root


func get_camera() -> Camera3D:
	return _camera


func get_pivot() -> Node3D:
	return _pivot


func get_spring_arm() -> SpringArm3D:
	return _spring_arm


func exclude_collider(body_rid: RID) -> void:
	if _spring_arm != null and body_rid.is_valid():
		_spring_arm.add_excluded_object(body_rid)


func add_look_input(delta_yaw: float, delta_pitch: float) -> void:
	yaw += delta_yaw
	pitch = clampf(pitch + delta_pitch, MIN_PITCH, MAX_PITCH)


func request_effect(fov_delta: float, length_delta: float, duration: float) -> void:
	_effect_fov_delta = clampf(fov_delta, -4.0, 8.0)
	_effect_len_delta = clampf(length_delta, -0.5, 1.8)
	_effect_duration = maxf(duration, 0.05)
	_effect_timer = _effect_duration


func reset_effects() -> void:
	_effect_fov_delta = 0.0
	_effect_len_delta = 0.0
	_effect_timer = 0.0
	_effect_duration = 0.0
	if _camera != null:
		_camera.fov = DEFAULT_FOV
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
	if _spring_arm != null:
		_spring_arm.spring_length = DEFAULT_DISTANCE


func reset_world_camera(initial_yaw: float = 0.0, initial_pitch: float = DEFAULT_PITCH) -> void:
	## Deterministic world-entry camera reset: clears smoothing offsets, resets pivot,
	## restores full follow distance behind the player, restores character visibility,
	## and activates the single authoritative gameplay Camera3D.
	yaw = initial_yaw
	pitch = clampf(initial_pitch, MIN_PITCH, MAX_PITCH)
	smooth_yaw = yaw
	smooth_pitch = pitch
	reset_effects()

	if _pivot != null:
		_pivot.position = Vector3(0.0, DEFAULT_PIVOT_HEIGHT, 0.0)
		_pivot.rotation = Vector3(smooth_pitch, smooth_yaw, 0.0)
	if _spring_arm != null:
		_spring_arm.spring_length = DEFAULT_DISTANCE
		if _player != null:
			_spring_arm.add_excluded_object(_player.get_rid())
	if _camera != null:
		_camera.position = Vector3(0.0, 0.0, DEFAULT_DISTANCE)
		_camera.rotation = Vector3.ZERO
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
		_camera.fov = DEFAULT_FOV
		_camera.make_current()

	_apply_character_transparency(0.0)


func update_camera(delta: float, is_crouching: bool, traversal: PlayerTraversalController) -> void:
	if _pivot == null or _spring_arm == null or _camera == null:
		return

	var cam_t: float = clampf(16.0 * delta, 0.0, 1.0)
	smooth_yaw = lerp_angle(smooth_yaw, yaw, cam_t)
	smooth_pitch = lerpf(smooth_pitch, pitch, cam_t)
	_pivot.rotation = Vector3(smooth_pitch, smooth_yaw, 0.0)

	var target_len: float = DEFAULT_DISTANCE
	var target_y: float = CROUCH_PIVOT_HEIGHT if is_crouching else DEFAULT_PIVOT_HEIGHT
	if traversal != null:
		if traversal.is_climbing() or traversal.is_mantling():
			target_len = 4.2
			target_y = 1.72
		elif traversal.is_ledge_hanging():
			target_len = 4.1
			target_y = 1.68
		elif traversal.is_swimming():
			target_len = 4.6
			target_y = 1.56
		elif traversal.is_diving():
			target_len = 4.2
			target_y = 1.32
		elif traversal.is_gliding():
			target_len = 5.4
			target_y = 1.78

	var eff_weight: float = 0.0
	if _effect_timer > 0.0:
		_effect_timer = maxf(_effect_timer - delta, 0.0)
		var norm: float = clampf(_effect_timer / maxf(_effect_duration, 0.05), 0.0, 1.0)
		eff_weight = sin(norm * PI)
		if _effect_timer <= 0.0:
			_effect_fov_delta = 0.0
			_effect_len_delta = 0.0

	var desired_len: float = target_len + (_effect_len_delta * eff_weight)
	var desired_fov: float = DEFAULT_FOV + (_effect_fov_delta * eff_weight)
	var frame_t: float = clampf(12.0 * delta, 0.0, 1.0)
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, desired_len, frame_t)
	_pivot.position.y = lerpf(_pivot.position.y, target_y, frame_t)

	_camera.fov = lerpf(_camera.fov, desired_fov, frame_t)
	if _effect_timer <= 0.0 and absf(_camera.fov - DEFAULT_FOV) < 0.08:
		_camera.fov = DEFAULT_FOV

	# Controlled close-up character visibility fade only if backed tightly into a wall
	var actual_dist: float = _camera.global_position.distance_to(_pivot.global_position)
	var target_fade: float = 0.0
	if actual_dist < FADE_START_DIST:
		target_fade = clampf((FADE_START_DIST - actual_dist) / maxf(FADE_START_DIST - FADE_FULL_DIST, 0.05), 0.0, 0.85)
	if absf(target_fade - _current_char_transparency) > 0.01:
		_apply_character_transparency(lerpf(_current_char_transparency, target_fade, clampf(18.0 * delta, 0.0, 1.0)))


func get_diagnostics() -> Dictionary:
	var actual_dist: float = 0.0
	if _camera != null and _pivot != null and _camera.is_inside_tree() and _pivot.is_inside_tree():
		actual_dist = _camera.global_position.distance_to(_pivot.global_position)
	return {
		"actual_distance": actual_dist,
		"spring_length": _spring_arm.spring_length if _spring_arm != null else 0.0,
		"hit_length": _spring_arm.get_hit_length() if _spring_arm != null else 0.0,
		"pivot_y": _pivot.position.y if _pivot != null else 0.0,
		"is_current": _camera.current if _camera != null else false,
		"is_clipping_player": actual_dist < 1.2,
		"character_transparency": _current_char_transparency,
	}


func _apply_character_transparency(alpha_fade: float) -> void:
	_current_char_transparency = clampf(alpha_fade, 0.0, 0.85)
	if _visual_root == null or not is_instance_valid(_visual_root):
		return
	var stack: Array[Node] = [_visual_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).transparency = _current_char_transparency
		for c in n.get_children():
			stack.append(c)
