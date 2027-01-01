class_name PlayerController
extends CharacterBody3D

signal state_changed(new_state: String)
signal hero_changed(hero_name: String)
signal interaction_target_changed(prompt: String)
signal interacted(target: Node, message: String)

const HERO_MALE_PATH := "res://blender/characters/male/HERO_MALE.glb"
const HERO_FEMALE_PATH := "res://blender/characters/female/HERO_FEMALE.glb"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")

@export var walk_speed := 2.4
@export var run_speed := 5.2
@export var sprint_speed := 8.2
@export var acceleration := 14.0
@export var air_acceleration := 6.0
@export var turn_speed := 12.0
@export var jump_velocity := 6.4
@export var gravity_scale := 1.0
@export var mouse_sensitivity := 0.004
@export var touch_look_sensitivity := 0.006
@export var start_with_male := true

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _visual_root: Node3D
var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera: Camera3D
var _interact_area: Area3D

var _hero_model: Node3D
var _anim_player: AnimationPlayer
var _anim_tree: AnimationTree
var _anim_playback: AnimationNodeStateMachinePlayback

var _showing_male := true
var _current_state := "idle"
var _yaw := 0.0
var _pitch := -0.28
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _land_timer := 0.0
var _was_on_floor := true

# Mobile / touch input state
var _touch_move := Vector2.ZERO
var _touch_sprint := false
var _touch_jump_queued := false
var _touch_interact_queued := false
var _current_interactable: Node = null


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	_showing_male = start_with_male

	_setup_collision()
	_setup_camera_rig()
	_setup_interaction_detector()

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	set_character(_showing_male)


func _setup_collision() -> void:
	var col := CollisionShape3D.new()
	col.name = "BodyCollision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.75
	col.shape = capsule
	col.position = Vector3(0.0, 0.875, 0.0)
	add_child(col)


func _setup_camera_rig() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.name = "CameraPivot"
	_camera_pivot.position = Vector3(0.0, 1.45, 0.0)
	add_child(_camera_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.name = "SpringArm3D"
	_spring_arm.spring_length = 4.6
	_spring_arm.margin = 0.25
	_spring_arm.collision_mask = 1
	_spring_arm.add_excluded_object(get_rid())
	_camera_pivot.add_child(_spring_arm)

	_camera = Camera3D.new()
	_camera.name = "PlayerCamera"
	_camera.fov = 58.0
	_camera.current = true
	_spring_arm.add_child(_camera)

	_apply_camera_rotation()


func _setup_interaction_detector() -> void:
	_interact_area = Area3D.new()
	_interact_area.name = "InteractionDetector"
	_interact_area.collision_layer = 0
	_interact_area.collision_mask = 2
	_interact_area.monitoring = true
	_interact_area.monitorable = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.6
	shape.shape = sphere
	shape.position = Vector3(0.0, 1.0, 0.0)
	_interact_area.add_child(shape)
	_interact_area.area_entered.connect(_on_interact_area_changed)
	_interact_area.area_exited.connect(_on_interact_area_changed)
	add_child(_interact_area)


func set_character(is_male: bool) -> void:
	_showing_male = is_male
	if _anim_tree != null:
		_anim_tree.active = false
		_visual_root.remove_child(_anim_tree)
		_anim_tree.queue_free()
		_anim_tree = null
	if _anim_player != null:
		_visual_root.remove_child(_anim_player)
		_anim_player.queue_free()
		_anim_player = null
	if _hero_model != null:
		_visual_root.remove_child(_hero_model)
		_hero_model.queue_free()
		_hero_model = null
	_anim_playback = null

	var path := HERO_MALE_PATH if is_male else HERO_FEMALE_PATH
	var hero_name := "HERO_MALE" if is_male else "HERO_FEMALE"
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("PlayerController: failed to load %s" % path)
		return

	_hero_model = scene.instantiate() as Node3D
	_hero_model.name = hero_name
	_visual_root.add_child(_hero_model)
	ToonShaderApplier.apply_to_node(_hero_model)

	var skel := _find_skeleton(_hero_model)
	if skel != null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "AnimationPlayer"
		_visual_root.add_child(_anim_player)

		var rel_path := str(_anim_player.get_parent().get_path_to(skel))
		var lib := HeroAnimationBuilder.build_library_for_skeleton(skel, rel_path)
		_anim_player.add_animation_library("", lib)

		_anim_tree = HeroAnimationBuilder.create_state_machine_tree(_anim_player)
		_visual_root.add_child(_anim_tree)
		_anim_playback = _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
		if _anim_playback != null:
			_anim_playback.start(&"idle")
	else:
		push_warning("PlayerController: no Skeleton3D found on %s" % hero_name)

	hero_changed.emit(hero_name)


func toggle_character() -> void:
	set_character(not _showing_male)


func get_active_hero_name() -> String:
	return "HERO_MALE" if _showing_male else "HERO_FEMALE"


func get_current_state() -> String:
	return _current_state


func set_touch_move(move_vec: Vector2) -> void:
	_touch_move = move_vec.limit_length(1.0)


func add_touch_look(delta: Vector2) -> void:
	_yaw -= delta.x * touch_look_sensitivity
	_pitch = clamp(_pitch - delta.y * touch_look_sensitivity, -1.1, 0.45)
	_apply_camera_rotation()


func set_touch_sprint(active: bool) -> void:
	_touch_sprint = active


func trigger_jump() -> void:
	_touch_jump_queued = true


func trigger_interact() -> void:
	_touch_interact_queued = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch = clamp(_pitch - event.relative.y * mouse_sensitivity, -1.1, 0.45)
		_apply_camera_rotation()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_jump_buffer_timer = 0.14
		elif event.keycode == KEY_E:
			_perform_interact()
		elif event.keycode == KEY_TAB:
			toggle_character()


func _apply_camera_rotation() -> void:
	if _camera_pivot != null:
		_camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()

	if on_floor:
		_coyote_timer = 0.12
		if not _was_on_floor and velocity.y <= 0.0:
			_land_timer = 0.22
	else:
		_coyote_timer = max(_coyote_timer - delta, 0.0)

	if _touch_jump_queued:
		_jump_buffer_timer = 0.14
		_touch_jump_queued = false
	else:
		_jump_buffer_timer = max(_jump_buffer_timer - delta, 0.0)

	if _touch_interact_queued:
		_touch_interact_queued = false
		_perform_interact()

	if _land_timer > 0.0:
		_land_timer = max(_land_timer - delta, 0.0)

	# Gravity
	if not on_floor:
		velocity.y -= _gravity * gravity_scale * delta

	# Jump
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_land_timer = 0.0
		on_floor = false

	# Gather keyboard + touch movement vector
	var input_vec := _get_combined_move_input()
	var move_dir := _camera_relative_direction(input_vec)
	var is_sprinting := _touch_sprint or Input.is_key_pressed(KEY_SHIFT)
	var is_walking := Input.is_key_pressed(KEY_ALT) or (input_vec.length() > 0.05 and input_vec.length() < 0.55)

	var target_speed := 0.0
	if move_dir.length() > 0.01:
		if is_sprinting:
			target_speed = sprint_speed
		elif is_walking:
			target_speed = walk_speed
		else:
			target_speed = run_speed

	var accel := acceleration if on_floor else air_acceleration
	var target_vel := move_dir * target_speed
	velocity.x = move_toward(velocity.x, target_vel.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, accel * delta)

	# Rotate hero model toward movement direction
	if move_dir.length() > 0.05 and _visual_root != null:
		var target_yaw := atan2(move_dir.x, move_dir.z)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, turn_speed * delta)

	move_and_slide()
	_was_on_floor = is_on_floor()

	_update_locomotion_state(input_vec, is_sprinting, is_walking)
	_refresh_interactable()


func _get_combined_move_input() -> Vector2:
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb.x += 1.0
	if kb.length() > 0.01:
		return kb.normalized()
	return _touch_move


func _camera_relative_direction(input_vec: Vector2) -> Vector3:
	if input_vec.length() < 0.01:
		return Vector3.ZERO
	var cam_basis := Basis(Vector3.UP, _yaw)
	var right := cam_basis.x
	var back := cam_basis.z
	var dir := (right * input_vec.x) + (back * input_vec.y)
	dir.y = 0.0
	return dir.normalized()


func _update_locomotion_state(input_vec: Vector2, is_sprinting: bool, is_walking: bool) -> void:
	var next_state := "idle"
	if not is_on_floor():
		next_state = "jump" if velocity.y > 0.5 else "fall"
	elif _land_timer > 0.0:
		next_state = "land"
	elif input_vec.length() > 0.05:
		if is_sprinting:
			next_state = "sprint"
		elif is_walking:
			next_state = "walk"
		else:
			next_state = "run"

	if next_state != _current_state:
		_current_state = next_state
		if _anim_playback != null:
			_anim_playback.travel(StringName(next_state))
		state_changed.emit(next_state)


func _on_interact_area_changed(_area: Area3D) -> void:
	_refresh_interactable()


func _refresh_interactable() -> void:
	var closest: Node = null
	var closest_dist := INF
	for area in _interact_area.get_overlapping_areas():
		if area.is_in_group("interactable"):
			var d := global_position.distance_to(area.global_position)
			if d < closest_dist:
				closest_dist = d
				closest = area
	if closest != _current_interactable:
		_current_interactable = closest
		var prompt := ""
		if _current_interactable != null and _current_interactable.has_method("get_interaction_prompt"):
			prompt = str(_current_interactable.get_interaction_prompt())
		interaction_target_changed.emit(prompt)


func _perform_interact() -> void:
	if _current_interactable == null:
		return
	var msg := ""
	if _current_interactable.has_method("interact"):
		msg = str(_current_interactable.interact(self))
	interacted.emit(_current_interactable, msg)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null
