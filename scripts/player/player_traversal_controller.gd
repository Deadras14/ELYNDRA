class_name PlayerTraversalController
extends Node

## ELYNDRA Phase 7 — Modular Traversal Controller
## Owns Climbing, Ledge Mantle, and Aetherwing Mantle Gliding as a focused child of PlayerController.
## Uses explicit "climbable_surface" group + Layer 6 (bit 32) so only designated surfaces are climbable.

signal traversal_mode_changed(new_mode: String)
signal context_availability_changed(can_climb: bool, can_glide: bool, active_mode: String)

const CLIMBABLE_GROUP := "climbable_surface"
const CLIMBABLE_LAYER_MASK: int = 32 # Physics Layer 6
const WORLD_LAYER_MASK: int = 1      # Physics Layer 1
const AETHERWING_SCENE_PATH := "res://scenes/equipment/AetherwingMantle.tscn"

enum Mode {
	NONE,
	CLIMBING,
	LEDGE_HANGING,
	MANTLING,
	SWIMMING,
	DIVING,
	GLIDING,
}

# === CLIMBING TUNING ===
@export var climb_speed: float = 2.65
@export var climb_probe_distance: float = 0.90
@export var wall_standoff: float = 0.42
@export var max_wall_normal_y: float = 0.35
@export var climb_reentry_cooldown: float = 0.38
@export var climb_jump_off_up: float = 5.4
@export var climb_jump_off_out: float = 4.2
@export var climb_stamina_drain_moving: float = 12.0
@export var climb_stamina_drain_hold: float = 3.0

# === LEDGE HANGING & MANTLE TUNING ===
@export var ledge_shimmy_speed: float = 1.80
@export var ledge_hang_y_offset: float = 1.48
@export var mantle_duration: float = 0.42
@export var mantle_forward_offset: float = 0.52
@export var mantle_headroom_height: float = 1.65

# === SWIMMING & DIVING TUNING ===
@export var swim_speed: float = 3.85
@export var dive_speed: float = 3.45
@export var swim_vertical_speed: float = 2.65
@export var swim_entry_depth: float = 0.85
@export var swim_exit_depth: float = 0.62
@export var swim_surface_offset: float = 1.15
@export var min_dive_water_depth: float = 1.65

# === AETHERWING GLIDING TUNING ===
@export var glide_fall_speed: float = -2.05
@export var glide_boost_fall_speed: float = -2.65
@export var glide_forward_speed: float = 6.2
@export var glide_boost_speed: float = 9.2
@export var glide_boost_stamina_drain: float = 18.0
@export var glide_steer_accel: float = 8.5
@export var glide_air_drag: float = 2.6
@export var glide_turn_speed: float = 5.5
@export var min_glide_height: float = 0.85
@export var max_glide_duration: float = 12.0

var _player: PlayerController
var _visual_root: Node3D
var _mode: Mode = Mode.NONE
var _wall_normal: Vector3 = Vector3.FORWARD
var _wall_collider: Object = null
var _climb_reentry_timer: float = 0.0
var _climb_move_speed: float = 0.0
var _climb_vertical_dir: float = 0.0
var _ledge_landing_pos: Vector3 = Vector3.ZERO

var _in_water_volume: bool = false
var _water_surface_y: float = -0.30
var _water_floor_y: float = -3.0
var _swim_up_held: bool = false
var _swim_down_held: bool = false
var _underwater_layer: CanvasLayer
var _underwater_tint: ColorRect
var _underwater_bubbles: GPUParticles3D

var _mantle_start: Vector3 = Vector3.ZERO
var _mantle_apex: Vector3 = Vector3.ZERO
var _mantle_end: Vector3 = Vector3.ZERO
var _mantle_t: float = 0.0

var _glide_timer: float = 0.0
var _glide_deploy_timer: float = 0.0
var _glide_bank: float = 0.0
var _glide_boosting: bool = false
var _glider_substate: String = "GLIDER_IDLE"
var _saved_weapon_drawn: bool = true
var _weapon_was_stowed: bool = false

var _glider_attach: BoneAttachment3D
var _glider: AetherwingMantle

var _last_can_climb: bool = false
var _last_can_glide: bool = false
var _last_mode_name: String = "none"


func setup(player: PlayerController, visual_root: Node3D) -> void:
	_player = player
	_visual_root = visual_root


func attach_glider_to_hero(hero_model: Node3D, is_male: bool) -> void:
	_glider_attach = null
	_glider = null
	if hero_model == null:
		return
	var skel: Skeleton3D = WeaponAttachmentHelper.find_skeleton(hero_model)
	if skel == null:
		return
	var bone_name: String = "UpperChest"
	if skel.find_bone(bone_name) < 0:
		bone_name = "Chest"
	if skel.find_bone(bone_name) < 0:
		bone_name = "Spine"
	if skel.find_bone(bone_name) < 0:
		return

	_glider_attach = BoneAttachment3D.new()
	_glider_attach.name = "AetherwingBackAttachment"
	_glider_attach.bone_name = bone_name
	skel.add_child(_glider_attach)

	var packed: PackedScene = load(AETHERWING_SCENE_PATH) as PackedScene
	if packed == null:
		push_warning("PlayerTraversalController: failed to load %s" % AETHERWING_SCENE_PATH)
		return
	_glider = packed.instantiate() as AetherwingMantle
	_glider.name = "EquippedAetherwingMantle"
	_glider.position = Vector3(0.0, 0.06, -0.16) if is_male else Vector3(0.0, 0.04, -0.14)
	_glider.rotation_degrees = Vector3(8.0, 0.0, 0.0)
	_glider_attach.add_child(_glider)
	_glider.set_deployed(_mode == Mode.GLIDING, true)


func is_active() -> bool:
	return _mode != Mode.NONE


func is_climbing() -> bool:
	return _mode == Mode.CLIMBING


func is_ledge_hanging() -> bool:
	return _mode == Mode.LEDGE_HANGING


func is_mantling() -> bool:
	return _mode == Mode.MANTLING


func is_swimming() -> bool:
	return _mode == Mode.SWIMMING


func is_diving() -> bool:
	return _mode == Mode.DIVING


func is_in_water() -> bool:
	return _mode == Mode.SWIMMING or _mode == Mode.DIVING


func is_gliding() -> bool:
	return _mode == Mode.GLIDING


func get_mode_name() -> String:
	match _mode:
		Mode.CLIMBING:
			return "climb"
		Mode.LEDGE_HANGING:
			return "ledge_hang"
		Mode.MANTLING:
			return "mantle"
		Mode.SWIMMING:
			return "swim"
		Mode.DIVING:
			return "dive"
		Mode.GLIDING:
			return "glide"
		_:
			return "none"


func get_climb_move_speed() -> float:
	return _climb_move_speed


func get_climb_vertical_dir() -> float:
	return _climb_vertical_dir


func get_glider_substate() -> String:
	return _glider_substate


func is_glide_boosting() -> bool:
	return _glide_boosting


func get_glide_time_remaining() -> float:
	return maxf(max_glide_duration - _glide_timer, 0.0)


func get_glider_node() -> AetherwingMantle:
	return _glider


func can_start_climb() -> bool:
	if _player == null or not _player.is_inside_tree() or _mode != Mode.NONE or _climb_reentry_timer > 0.0:
		return false
	if _is_player_dead() or not _has_climb_stamina():
		return false
	var hit: Dictionary = _probe_climbable_wall(_get_forward_dir())
	return not hit.is_empty()


func can_start_glide() -> bool:
	if _player == null or not _player.is_inside_tree() or _mode != Mode.NONE:
		return false
	if _is_player_dead() or _player.is_on_floor():
		return false
	if _player.velocity.y > 2.5:
		return false
	if _glide_timer >= max_glide_duration:
		return false
	return _get_ground_clearance() >= min_glide_height


func try_start_climb(prefer_dir: Vector3 = Vector3.ZERO) -> bool:
	if _player == null or _mode != Mode.NONE or _climb_reentry_timer > 0.0 or _is_player_dead():
		return false
	if not _has_climb_stamina():
		return false
	var dir: Vector3 = prefer_dir
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = _get_forward_dir()
	else:
		dir = dir.normalized()

	var hit: Dictionary = _probe_climbable_wall(dir)
	if hit.is_empty():
		return false
	_enter_climb(hit)
	return true


func try_grab_ledge(prefer_dir: Vector3 = Vector3.ZERO) -> bool:
	if _player == null or _is_player_dead() or not _has_climb_stamina():
		return false
	if _mode != Mode.NONE and _mode != Mode.CLIMBING:
		return false
	var dir: Vector3 = prefer_dir
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = -_wall_normal if _mode == Mode.CLIMBING else _get_forward_dir()
	else:
		dir = dir.normalized()
	var wall_hit: Dictionary = _probe_climbable_wall(dir)
	if wall_hit.is_empty():
		return false
	var ledge: Dictionary = _probe_ledge_mantle(dir)
	if ledge.is_empty():
		return false
	_enter_ledge_hang(wall_hit, ledge["landing"] as Vector3)
	return true


func climb_up_from_ledge() -> bool:
	if _mode != Mode.LEDGE_HANGING:
		return false
	var ledge: Dictionary = _probe_ledge_mantle(-_wall_normal)
	var target_landing: Vector3 = (ledge["landing"] as Vector3) if not ledge.is_empty() else _ledge_landing_pos
	_enter_mantle(target_landing)
	return true


func drop_from_ledge() -> void:
	if _mode != Mode.LEDGE_HANGING:
		return
	var away: Vector3 = _wall_normal
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else -_get_forward_dir()
	_set_mode(Mode.NONE)
	_climb_reentry_timer = climb_reentry_cooldown
	_climb_move_speed = 0.0
	_wall_collider = null
	_restore_weapon_after_traversal()
	if _player != null:
		_player.velocity = away * 1.4


func enter_water_volume(surface_y: float, floor_y: float = -3.0) -> void:
	_in_water_volume = true
	_water_surface_y = surface_y
	_water_floor_y = minf(floor_y, surface_y - 0.5)


func exit_water_volume() -> void:
	_in_water_volume = false
	_swim_up_held = false
	_swim_down_held = false
	if is_in_water():
		_exit_water()


func set_swim_up_held(active: bool) -> void:
	_swim_up_held = active


func set_swim_down_held(active: bool) -> void:
	_swim_down_held = active


func try_dive() -> bool:
	if _mode != Mode.SWIMMING or _player == null or _is_player_dead():
		return false
	if (_water_surface_y - _water_floor_y) < min_dive_water_depth:
		return false
	_set_mode(Mode.DIVING)
	_player.velocity.y = -swim_vertical_speed * 0.85
	_set_underwater_fx(true)
	return true


func try_surface() -> bool:
	if _mode != Mode.DIVING:
		return false
	_set_mode(Mode.SWIMMING)
	_set_underwater_fx(false)
	if _player != null:
		_player.velocity.y = maxf(_player.velocity.y, 1.2)
	return true


func detach_climb(jump_off: bool = false) -> void:
	if _mode != Mode.CLIMBING:
		return
	var away: Vector3 = _wall_normal
	away.y = 0.0
	if away.length() < 0.01:
		away = -_get_forward_dir()
	else:
		away = away.normalized()

	_set_mode(Mode.NONE)
	_climb_reentry_timer = climb_reentry_cooldown
	_climb_move_speed = 0.0
	_wall_collider = null
	_restore_weapon_after_traversal()
	if _player != null:
		if jump_off:
			_player.velocity = away * climb_jump_off_out + Vector3(0.0, climb_jump_off_up, 0.0)
			if _visual_root != null:
				_visual_root.rotation.y = atan2(away.x, away.z)
		else:
			_player.velocity = away * 1.4


func try_toggle_glide() -> bool:
	if _mode == Mode.GLIDING:
		stop_glide()
		return true
	if can_start_glide():
		_enter_glide()
		return true
	return false


func stop_glide(landed: bool = false) -> void:
	if _mode != Mode.GLIDING:
		return
	_glider_substate = "GLIDER_LANDING" if landed else "GLIDER_CLOSE"
	_glide_boosting = false
	_set_mode(Mode.NONE)
	if _glider != null and is_instance_valid(_glider):
		_glider.set_flight_state(0.0, false)
		_glider.set_deployed(false)
	_reset_visual_tilt()
	_restore_weapon_after_traversal()


func cancel_all(reset_cooldown: bool = false) -> void:
	var was_active: bool = _mode != Mode.NONE
	_mode = Mode.NONE
	_climb_move_speed = 0.0
	_wall_collider = null
	_mantle_t = 0.0
	_swim_up_held = false
	_swim_down_held = false
	_set_underwater_fx(false)
	if reset_cooldown:
		_climb_reentry_timer = 0.0
		_glide_timer = 0.0
		_in_water_volume = false
	if _glider != null and is_instance_valid(_glider):
		_glider.set_deployed(false, true)
	_reset_visual_tilt()
	_restore_weapon_after_traversal()
	if was_active:
		traversal_mode_changed.emit("none")
	_emit_context_if_changed()


func tick_passive(delta: float, input_vec: Vector2, move_dir: Vector3, on_floor: bool, is_dodging: bool) -> bool:
	## Runs when Mode == NONE. Returns true if traversal started this frame.
	if _climb_reentry_timer > 0.0:
		_climb_reentry_timer = maxf(_climb_reentry_timer - delta, 0.0)
	if on_floor:
		_glide_timer = 0.0

	if not _is_player_dead() and _in_water_volume and _player != null:
		if _player.global_position.y <= _water_surface_y - swim_entry_depth:
			_enter_swim()
			_emit_context_if_changed()
			return true

	if not is_dodging and not _is_player_dead() and _climb_reentry_timer <= 0.0 and _has_climb_stamina() and input_vec.length() > 0.35 and move_dir.length() > 0.1:
		var hit: Dictionary = _probe_climbable_wall(move_dir)
		if not hit.is_empty():
			var hit_normal: Vector3 = hit["normal"] as Vector3
			# Require deliberate push into the wall
			if move_dir.dot(-hit_normal) > 0.45:
				if not on_floor:
					var ledge: Dictionary = _probe_ledge_mantle(-hit_normal)
					if not ledge.is_empty():
						_enter_ledge_hang(hit, ledge["landing"] as Vector3)
						_emit_context_if_changed()
						return true
				_enter_climb(hit)
				_emit_context_if_changed()
				return true

	_emit_context_if_changed()
	return false


func tick_active(delta: float, input_vec: Vector2, camera_move_dir: Vector3) -> void:
	## Runs when Mode != NONE. Owns player velocity & movement cleanly for that frame.
	if _player == null or _is_player_dead():
		cancel_all(false)
		return

	# Clean water-entry transition from gliding or climbing
	if _in_water_volume and not is_in_water() and _player.global_position.y <= _water_surface_y - swim_entry_depth:
		if _mode == Mode.GLIDING:
			stop_glide(false)
		_enter_swim()
		_emit_context_if_changed()
		return

	match _mode:
		Mode.CLIMBING:
			_tick_climbing(delta, input_vec)
		Mode.LEDGE_HANGING:
			_tick_ledge_hanging(delta, input_vec)
		Mode.MANTLING:
			_tick_mantling(delta)
		Mode.SWIMMING:
			_tick_swimming(delta, input_vec, camera_move_dir)
		Mode.DIVING:
			_tick_diving(delta, input_vec, camera_move_dir)
		Mode.GLIDING:
			_tick_gliding(delta, input_vec, camera_move_dir)

	_emit_context_if_changed()


func _enter_climb(hit: Dictionary) -> void:
	var hit_pos: Vector3 = hit["position"] as Vector3
	var hit_normal: Vector3 = (hit["normal"] as Vector3).normalized()
	_wall_normal = Vector3(hit_normal.x, 0.0, hit_normal.z).normalized()
	if _wall_normal.length() < 0.01:
		_wall_normal = -_get_forward_dir()
	_wall_collider = hit.get("collider", null)
	_climb_move_speed = 0.0
	_stow_weapon_for_traversal()
	if _glider != null and is_instance_valid(_glider):
		_glider.set_deployed(false)
	_reset_visual_tilt()
	if _player != null:
		_player.velocity = Vector3.ZERO
		var snap_xz: Vector3 = hit_pos + _wall_normal * wall_standoff
		_player.global_position.x = snap_xz.x
		_player.global_position.z = snap_xz.z
	if _visual_root != null:
		var face_dir: Vector3 = -_wall_normal
		_visual_root.rotation.y = atan2(face_dir.x, face_dir.z)
	_set_mode(Mode.CLIMBING)


func _tick_climbing(delta: float, input_vec: Vector2) -> void:
	var wall_hit: Dictionary = _probe_climbable_wall(-_wall_normal)
	if wall_hit.is_empty():
		# Check if we reached a valid top ledge while climbing upward
		if input_vec.y < -0.1:
			var ledge: Dictionary = _probe_ledge_mantle(-_wall_normal)
			if not ledge.is_empty():
				_enter_mantle(ledge["landing"] as Vector3)
				return
		detach_climb(false)
		return

	var hit_pos: Vector3 = wall_hit["position"] as Vector3
	var hit_normal: Vector3 = (wall_hit["normal"] as Vector3).normalized()
	var horiz_normal := Vector3(hit_normal.x, 0.0, hit_normal.z)
	if horiz_normal.length() > 0.05:
		_wall_normal = _wall_normal.lerp(horiz_normal.normalized(), clampf(12.0 * delta, 0.0, 1.0)).normalized()

	# Check top-edge mantle trigger while pushing upward
	if input_vec.y < -0.25:
		var head_hit: Dictionary = _raycast_climbable(
			_player.global_position + Vector3(0.0, 1.65, 0.0),
			-_wall_normal * (climb_probe_distance + 0.15)
		)
		if head_hit.is_empty():
			var ledge: Dictionary = _probe_ledge_mantle(-_wall_normal)
			if not ledge.is_empty():
				_enter_mantle(ledge["landing"] as Vector3)
				return

	var wall_right: Vector3 = Vector3.UP.cross(_wall_normal).normalized()
	var climb_up_input: float = -input_vec.y
	var climb_right_input: float = input_vec.x
	var move_2d := Vector2(climb_right_input, climb_up_input)
	if move_2d.length() > 1.0:
		move_2d = move_2d.normalized()

	# Stamina consumption while climbing; release safely when exhausted
	var stamina: StaminaComponent = _get_stamina()
	if stamina != null:
		var drain_rate: float = climb_stamina_drain_moving if move_2d.length() > 0.1 else climb_stamina_drain_hold
		if not stamina.drain_continuous(drain_rate, delta):
			detach_climb(false)
			return

	# Gentle standoff correction toward wall surface so player never drifts or clips
	var target_xz: Vector3 = hit_pos + _wall_normal * wall_standoff
	var to_wall := Vector3(target_xz.x - _player.global_position.x, 0.0, target_xz.z - _player.global_position.z)
	var wall_vel: Vector3 = (wall_right * move_2d.x + Vector3.UP * move_2d.y) * climb_speed
	_player.velocity = wall_vel + to_wall * 6.0
	_climb_move_speed = wall_vel.length()
	_climb_vertical_dir = move_2d.y

	if _visual_root != null:
		var face_dir: Vector3 = -_wall_normal
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, atan2(face_dir.x, face_dir.z), clampf(14.0 * delta, 0.0, 1.0))

	_player.move_and_slide()

	# Grounded exit when climbing downward onto a floor
	if _player.is_on_floor() and climb_up_input < -0.2:
		detach_climb(false)


func _enter_ledge_hang(hit: Dictionary, landing_pos: Vector3) -> void:
	var hit_pos: Vector3 = hit["position"] as Vector3
	var hit_normal: Vector3 = (hit["normal"] as Vector3).normalized()
	_wall_normal = Vector3(hit_normal.x, 0.0, hit_normal.z).normalized()
	if _wall_normal.length() < 0.01:
		_wall_normal = -_get_forward_dir()
	_wall_collider = hit.get("collider", null)
	_ledge_landing_pos = landing_pos
	_climb_move_speed = 0.0
	_climb_vertical_dir = 0.0
	_stow_weapon_for_traversal()
	if _glider != null and is_instance_valid(_glider):
		_glider.set_deployed(false)
	_reset_visual_tilt()
	if _player != null:
		_player.velocity = Vector3.ZERO
		var snap_xz: Vector3 = hit_pos + _wall_normal * wall_standoff
		_player.global_position = Vector3(snap_xz.x, landing_pos.y - ledge_hang_y_offset, snap_xz.z)
	if _visual_root != null:
		var face_dir: Vector3 = -_wall_normal
		_visual_root.rotation.y = atan2(face_dir.x, face_dir.z)
	_set_mode(Mode.LEDGE_HANGING)


func _tick_ledge_hanging(delta: float, input_vec: Vector2) -> void:
	var stamina: StaminaComponent = _get_stamina()
	if stamina != null:
		var rate: float = (climb_stamina_drain_moving * 0.70) if absf(input_vec.x) > 0.15 else (climb_stamina_drain_hold * 0.80)
		if not stamina.drain_continuous(rate, delta):
			drop_from_ledge()
			return

	# Push up to mantle onto ledge
	if input_vec.y < -0.35:
		climb_up_from_ledge()
		return

	# Push down to transition into climbing down (or drop if no wall below)
	if input_vec.y > 0.55:
		var lower_hit: Dictionary = _probe_climbable_wall(-_wall_normal)
		if not lower_hit.is_empty():
			_enter_climb(lower_hit)
		else:
			drop_from_ledge()
		return

	# Sideways shimmy along the ledge
	var wall_right: Vector3 = Vector3.UP.cross(_wall_normal).normalized()
	var shimmy_vel: Vector3 = wall_right * (input_vec.x * ledge_shimmy_speed)
	_climb_move_speed = shimmy_vel.length()
	_climb_vertical_dir = 0.0
	if _visual_root != null:
		var face_dir: Vector3 = -_wall_normal
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, atan2(face_dir.x, face_dir.z), clampf(14.0 * delta, 0.0, 1.0))

	if absf(input_vec.x) > 0.1:
		var next_wall: Dictionary = _probe_climbable_wall(-_wall_normal)
		if not next_wall.is_empty():
			var hit_pos: Vector3 = next_wall["position"] as Vector3
			var target_xz: Vector3 = hit_pos + _wall_normal * wall_standoff
			var to_wall := Vector3(target_xz.x - _player.global_position.x, 0.0, target_xz.z - _player.global_position.z)
			_player.velocity = shimmy_vel + to_wall * 6.0
			_player.move_and_slide()
			var updated_ledge: Dictionary = _probe_ledge_mantle(-_wall_normal)
			if not updated_ledge.is_empty():
				_ledge_landing_pos = updated_ledge["landing"] as Vector3
		else:
			_player.velocity = Vector3.ZERO
	else:
		_player.velocity = Vector3.ZERO


func _enter_swim() -> void:
	_stow_weapon_for_traversal()
	if _glider != null and is_instance_valid(_glider):
		_glider.set_deployed(false)
	_reset_visual_tilt()
	_set_underwater_fx(false)
	_glide_timer = 0.0
	_climb_move_speed = 0.0
	_climb_vertical_dir = 0.0
	if _player != null:
		_player.velocity.y = clampf(_player.velocity.y, -2.0, 1.5)
	_set_mode(Mode.SWIMMING)


func _exit_water() -> void:
	_swim_up_held = false
	_swim_down_held = false
	_set_underwater_fx(false)
	_climb_move_speed = 0.0
	_climb_vertical_dir = 0.0
	_reset_visual_tilt()
	_set_mode(Mode.NONE)
	_restore_weapon_after_traversal()


func _tick_swimming(delta: float, input_vec: Vector2, camera_move_dir: Vector3) -> void:
	if not _in_water_volume:
		_exit_water()
		return

	var move_vel := Vector3.ZERO
	if camera_move_dir.length() > 0.05:
		var dir: Vector3 = camera_move_dir.normalized()
		move_vel = dir * swim_speed
		if _visual_root != null:
			var target_yaw: float = atan2(dir.x, dir.z)
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, clampf(7.5 * delta, 0.0, 1.0))

	_player.velocity.x = move_toward(_player.velocity.x, move_vel.x, 12.0 * delta)
	_player.velocity.z = move_toward(_player.velocity.z, move_vel.z, 12.0 * delta)

	# Buoyancy toward water surface
	var target_y: float = maxf(_water_surface_y - swim_surface_offset, _water_floor_y + 0.15)
	var dy: float = target_y - _player.global_position.y
	_player.velocity.y = clampf(dy * 5.0, -3.0, 3.0)
	_climb_move_speed = Vector2(_player.velocity.x, _player.velocity.z).length()
	_climb_vertical_dir = 0.0

	_player.move_and_slide()

	# Smooth shore exit when reaching shallow ground
	if _player.is_on_floor() and _player.global_position.y > _water_surface_y - swim_exit_depth:
		_exit_water()


func _tick_diving(delta: float, input_vec: Vector2, camera_move_dir: Vector3) -> void:
	if not _in_water_volume:
		_exit_water()
		return

	var move_vel := Vector3.ZERO
	if camera_move_dir.length() > 0.05:
		var dir: Vector3 = camera_move_dir.normalized()
		move_vel = dir * dive_speed
		if _visual_root != null:
			var target_yaw: float = atan2(dir.x, dir.z)
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, clampf(6.5 * delta, 0.0, 1.0))

	var vy_target: float = 0.0
	if _swim_up_held or Input.is_key_pressed(KEY_SPACE):
		vy_target = swim_vertical_speed
	elif _swim_down_held or Input.is_key_pressed(KEY_CTRL):
		vy_target = -swim_vertical_speed

	_player.velocity.x = move_toward(_player.velocity.x, move_vel.x, 10.0 * delta)
	_player.velocity.z = move_toward(_player.velocity.z, move_vel.z, 10.0 * delta)
	_player.velocity.y = move_toward(_player.velocity.y, vy_target, 10.0 * delta)

	# Prevent seabed trapping
	var min_y: float = _water_floor_y + 0.25
	if _player.global_position.y <= min_y and _player.velocity.y < 0.0:
		_player.velocity.y = 0.0
		_player.global_position.y = min_y

	_climb_move_speed = _player.velocity.length()
	_climb_vertical_dir = clampf(_player.velocity.y / maxf(swim_vertical_speed, 0.1), -1.0, 1.0)
	_player.move_and_slide()

	# Surface cleanly when rising back to water surface
	if _player.global_position.y >= _water_surface_y - swim_surface_offset + 0.05 and _player.velocity.y >= 0.0:
		try_surface()


func _enter_mantle(landing_pos: Vector3) -> void:
	_mantle_start = _player.global_position
	_mantle_end = landing_pos
	_mantle_apex = Vector3(
		lerpf(_mantle_start.x, _mantle_end.x, 0.35),
		maxf(_mantle_start.y, _mantle_end.y) + 0.35,
		lerpf(_mantle_start.z, _mantle_end.z, 0.35)
	)
	_mantle_t = 0.0
	_climb_move_speed = 0.0
	_player.velocity = Vector3.ZERO
	_set_mode(Mode.MANTLING)


func _tick_mantling(delta: float) -> void:
	_mantle_t += delta / maxf(mantle_duration, 0.1)
	var u: float = clampf(_mantle_t, 0.0, 1.0)
	var eased: float = smoothstep(0.0, 1.0, u)
	# Quadratic Bezier arc over the ledge lip
	var a: Vector3 = _mantle_start.lerp(_mantle_apex, eased)
	var b: Vector3 = _mantle_apex.lerp(_mantle_end, eased)
	var next_pos: Vector3 = a.lerp(b, eased)
	_player.global_position = next_pos
	_player.velocity = Vector3.ZERO

	if u >= 1.0:
		_player.global_position = _mantle_end
		_player.velocity = Vector3(0.0, -0.5, 0.0)
		_set_mode(Mode.NONE)
		_climb_reentry_timer = climb_reentry_cooldown
		_restore_weapon_after_traversal()


func _enter_glide() -> void:
	_stow_weapon_for_traversal()
	_glide_bank = 0.0
	_glide_boosting = false
	_glide_deploy_timer = 0.22
	_glider_substate = "GLIDER_DEPLOY"
	if _glider != null and is_instance_valid(_glider):
		_glider.set_deployed(true)
	if _player != null:
		_player.velocity.y = maxf(_player.velocity.y, glide_fall_speed)
	_set_mode(Mode.GLIDING)


func _tick_gliding(delta: float, input_vec: Vector2, camera_move_dir: Vector3) -> void:
	_glide_timer += delta
	if _glide_deploy_timer > 0.0:
		_glide_deploy_timer = maxf(_glide_deploy_timer - delta, 0.0)
	if _glide_timer >= max_glide_duration:
		stop_glide(false)
		return

	var wants_boost: bool = Input.is_key_pressed(KEY_SHIFT) or (_player != null and _player._touch_sprint)
	var stamina: StaminaComponent = _get_stamina()
	if wants_boost and (stamina == null or stamina.drain_continuous(glide_boost_stamina_drain, delta)):
		_glide_boosting = true
	else:
		_glide_boosting = false
	var forward: Vector3 = _get_forward_dir()
	var desired_dir: Vector3 = forward
	var yaw_diff: float = 0.0
	if camera_move_dir.length() > 0.05:
		desired_dir = camera_move_dir.normalized()
		var target_yaw: float = atan2(desired_dir.x, desired_dir.z)
		if _visual_root != null:
			yaw_diff = wrapf(target_yaw - _visual_root.rotation.y, -PI, PI)
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, clampf(glide_turn_speed * delta, 0.0, 1.0))
			_glide_bank = lerpf(_glide_bank, clampf(-yaw_diff * 0.45, -0.34, 0.34), clampf(8.0 * delta, 0.0, 1.0))
	else:
		_glide_bank = lerpf(_glide_bank, 0.0, clampf(8.0 * delta, 0.0, 1.0))

	if _glide_deploy_timer > 0.0:
		_glider_substate = "GLIDER_DEPLOY"
	elif _glide_bank > 0.10:
		_glider_substate = "GLIDER_TURN_LEFT"
	elif _glide_bank < -0.10:
		_glider_substate = "GLIDER_TURN_RIGHT"
	elif _glide_boosting:
		_glider_substate = "GLIDER_DESCEND"
	else:
		_glider_substate = "GLIDER_GLIDING"

	if _visual_root != null:
		_visual_root.rotation.z = _glide_bank
		var target_pitch: float = 0.24 if _glide_boosting else 0.13
		_visual_root.rotation.x = lerpf(_visual_root.rotation.x, target_pitch, clampf(8.0 * delta, 0.0, 1.0))
	if _glider != null and is_instance_valid(_glider):
		_glider.set_flight_state(_glide_bank, _glide_boosting)

	var base_spd: float = glide_boost_speed if _glide_boosting else glide_forward_speed
	var speed_mult: float = 1.0 if input_vec.length() > 0.05 else 0.72
	var target_vx: float = desired_dir.x * base_spd * speed_mult
	var target_vz: float = desired_dir.z * base_spd * speed_mult
	var accel: float = glide_steer_accel if input_vec.length() > 0.05 else glide_air_drag
	_player.velocity.x = move_toward(_player.velocity.x, target_vx, accel * delta)
	_player.velocity.z = move_toward(_player.velocity.z, target_vz, accel * delta)
	# Strictly controlled descent — never gains altitude
	var target_vy: float = glide_boost_fall_speed if _glide_boosting else glide_fall_speed
	_player.velocity.y = move_toward(_player.velocity.y, target_vy, 16.0 * delta)
	_player.velocity.y = minf(_player.velocity.y, -0.25)

	_player.move_and_slide()

	if _player.is_on_floor():
		stop_glide(true)


func _probe_climbable_wall(dir: Vector3) -> Dictionary:
	if _player == null or _player.get_world_3d() == null:
		return {}
	var flat_dir := Vector3(dir.x, 0.0, dir.z)
	if flat_dir.length() < 0.01:
		return {}
	flat_dir = flat_dir.normalized()

	var chest_origin: Vector3 = _player.global_position + Vector3(0.0, 1.05, 0.0)
	var hit: Dictionary = _raycast_climbable(chest_origin, flat_dir * climb_probe_distance)
	if hit.is_empty():
		var waist_origin: Vector3 = _player.global_position + Vector3(0.0, 0.65, 0.0)
		hit = _raycast_climbable(waist_origin, flat_dir * climb_probe_distance)
	return hit


func _raycast_climbable(origin: Vector3, motion: Vector3) -> Dictionary:
	if _player == null or _player.get_world_3d() == null:
		return {}
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + motion, CLIMBABLE_LAYER_MASK)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return {}
	var collider: Object = hit.get("collider", null)
	if not (collider is Node) or not (collider as Node).is_in_group(CLIMBABLE_GROUP):
		return {}
	var n: Vector3 = (hit["normal"] as Vector3).normalized()
	if absf(n.y) > max_wall_normal_y:
		return {}
	return hit


func _probe_ledge_mantle(into_wall_dir: Vector3) -> Dictionary:
	if _player == null or _player.get_world_3d() == null:
		return {}
	var flat_dir := Vector3(into_wall_dir.x, 0.0, into_wall_dir.z).normalized()
	if flat_dir.length() < 0.01:
		return {}
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var probe_top: Vector3 = _player.global_position + Vector3(0.0, 2.25, 0.0) + flat_dir * (wall_standoff + mantle_forward_offset)
	var probe_bot: Vector3 = probe_top - Vector3(0.0, 1.55, 0.0)
	var down_q := PhysicsRayQueryParameters3D.create(probe_top, probe_bot, WORLD_LAYER_MASK | CLIMBABLE_LAYER_MASK)
	down_q.exclude = [_player.get_rid()]
	var down_hit: Dictionary = space.intersect_ray(down_q)
	if down_hit.is_empty():
		return {}
	var floor_normal: Vector3 = (down_hit["normal"] as Vector3).normalized()
	if floor_normal.y < 0.72:
		return {}

	var landing: Vector3 = (down_hit["position"] as Vector3) + Vector3(0.0, 0.06, 0.0)
	# Headroom & overhang clearance check
	var clear_start: Vector3 = landing + Vector3(0.0, 0.20, 0.0)
	var clear_end: Vector3 = landing + Vector3(0.0, mantle_headroom_height, 0.0)
	var clear_q := PhysicsRayQueryParameters3D.create(clear_start, clear_end, WORLD_LAYER_MASK | CLIMBABLE_LAYER_MASK)
	clear_q.exclude = [_player.get_rid()]
	if not space.intersect_ray(clear_q).is_empty():
		return {}

	# Ensure the climb-up path above player's head isn't blocked by an overhang
	var up_q := PhysicsRayQueryParameters3D.create(
		_player.global_position + Vector3(0.0, 1.55, 0.0),
		_player.global_position + Vector3(0.0, 2.35, 0.0),
		WORLD_LAYER_MASK | CLIMBABLE_LAYER_MASK
	)
	up_q.exclude = [_player.get_rid()]
	if not space.intersect_ray(up_q).is_empty():
		return {}

	return {"landing": landing}


func _get_ground_clearance() -> float:
	if _player == null or _player.get_world_3d() == null:
		return 0.0
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var start: Vector3 = _player.global_position + Vector3(0.0, 0.15, 0.0)
	var end: Vector3 = start - Vector3(0.0, 25.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(start, end, WORLD_LAYER_MASK | CLIMBABLE_LAYER_MASK)
	q.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return 25.0
	return maxf(_player.global_position.y - (hit["position"] as Vector3).y, 0.0)


func _get_forward_dir() -> Vector3:
	if _visual_root != null and _visual_root.is_inside_tree():
		var fwd: Vector3 = _visual_root.global_basis.z
		fwd.y = 0.0
		if fwd.length() > 0.01:
			return fwd.normalized()
	return Vector3.FORWARD


func _get_stamina() -> StaminaComponent:
	if _player == null:
		return null
	return _player.get_stamina_component()


func _has_climb_stamina() -> bool:
	var stamina: StaminaComponent = _get_stamina()
	if stamina == null:
		return true
	return not stamina.is_exhausted and stamina.current_stamina > 2.0


func _set_underwater_fx(active: bool) -> void:
	if active:
		if _underwater_layer == null and is_inside_tree():
			_underwater_layer = CanvasLayer.new()
			_underwater_layer.name = "UnderwaterFXLayer"
			_underwater_layer.layer = 5
			add_child(_underwater_layer)
			_underwater_tint = ColorRect.new()
			_underwater_tint.name = "UnderwaterTint"
			_underwater_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_underwater_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_underwater_tint.color = Color(0.06, 0.34, 0.44, 0.24)
			_underwater_layer.add_child(_underwater_tint)
		if _underwater_tint != null:
			_underwater_tint.visible = true
		if _underwater_bubbles == null and _player != null and _player.is_inside_tree():
			_underwater_bubbles = GPUParticles3D.new()
			_underwater_bubbles.name = "UnderwaterBubbles"
			_underwater_bubbles.amount = 14
			_underwater_bubbles.lifetime = 1.15
			_underwater_bubbles.position = Vector3(0.0, 1.35, 0.0)
			var proc := ParticleProcessMaterial.new()
			proc.direction = Vector3(0.0, 1.0, 0.0)
			proc.spread = 22.0
			proc.initial_velocity_min = 0.65
			proc.initial_velocity_max = 1.35
			proc.gravity = Vector3(0.0, 0.45, 0.0)
			proc.scale_min = 0.03
			proc.scale_max = 0.07
			_underwater_bubbles.process_material = proc
			var sphere := SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			sphere.radial_segments = 6
			sphere.rings = 4
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.75, 0.95, 1.0, 0.65)
			bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sphere.material = bmat
			_underwater_bubbles.draw_pass_1 = sphere
			_player.add_child(_underwater_bubbles)
		if _underwater_bubbles != null and is_instance_valid(_underwater_bubbles):
			_underwater_bubbles.emitting = true
	else:
		if _underwater_tint != null and is_instance_valid(_underwater_tint):
			_underwater_tint.visible = false
		if _underwater_bubbles != null and is_instance_valid(_underwater_bubbles):
			_underwater_bubbles.emitting = false


func _is_player_dead() -> bool:
	if _player == null:
		return true
	var combat: PlayerCombatController = _player.get_combat_controller()
	return combat != null and combat.health != null and combat.health.is_dead


func _stow_weapon_for_traversal() -> void:
	if _player == null or _weapon_was_stowed:
		return
	_saved_weapon_drawn = _player.is_weapon_drawn()
	_weapon_was_stowed = true
	if _saved_weapon_drawn:
		_player.set_weapon_drawn(false)


func _restore_weapon_after_traversal() -> void:
	if _player == null or not _weapon_was_stowed:
		return
	_weapon_was_stowed = false
	_player.set_weapon_drawn(_saved_weapon_drawn)


func _reset_visual_tilt() -> void:
	if _visual_root != null:
		_visual_root.rotation.x = 0.0
		_visual_root.rotation.z = 0.0
	_glide_bank = 0.0


func _set_mode(next_mode: Mode) -> void:
	if _mode == next_mode:
		return
	_mode = next_mode
	traversal_mode_changed.emit(get_mode_name())


func _emit_context_if_changed() -> void:
	if not is_inside_tree() or _player == null or not _player.is_inside_tree():
		return
	var c_climb: bool = can_start_climb()
	var c_glide: bool = can_start_glide()
	var m_name: String = get_mode_name()
	if c_climb != _last_can_climb or c_glide != _last_can_glide or m_name != _last_mode_name:
		_last_can_climb = c_climb
		_last_can_glide = c_glide
		_last_mode_name = m_name
		context_availability_changed.emit(c_climb, c_glide, m_name)
