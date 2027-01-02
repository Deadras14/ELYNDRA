class_name PlayerController
extends CharacterBody3D

signal state_changed(new_state: String)
signal hero_changed(hero_name: String)
signal interaction_target_changed(prompt: String)
signal interacted(target: Node, message: String)

const HERO_MALE_PATH := "res://assets/characters/male/HERO_MALE_ANIMATED.glb"
const HERO_FEMALE_PATH := "res://assets/characters/female/HERO_FEMALE_ANIMATED.glb"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")
const DEFAULT_SPRING_LENGTH: float = 4.5
const DEFAULT_CAMERA_FOV: float = 56.0
const DEFAULT_PIVOT_Y: float = 1.62

# === CHARACTER & LOCOMOTION TUNING ===
@export var start_with_male: bool = true
@export var foot_ground_offset: float = 0.0
@export var walk_speed: float = 2.6
@export var run_speed: float = 5.4
@export var sprint_speed: float = 8.2
@export var crouch_speed: float = 2.1
@export var stand_capsule_height: float = 1.75
@export var crouch_capsule_height: float = 1.12
@export var ground_acceleration: float = 28.0
@export var ground_deceleration: float = 32.0
@export var turn_speed: float = 12.0

# === JUMP FEEL TUNING (Zelda BotW-style crisp arc) ===
@export var jump_velocity: float = 8.2
@export var rise_gravity: float = 22.0
@export var apex_gravity_mult: float = 0.75
@export var fall_gravity_mult: float = 1.55
@export var release_gravity_mult: float = 2.6
@export var air_acceleration: float = 10.0
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.14
@export var roll_land_fall_speed: float = -11.0
@export var roll_land_air_time: float = 0.45
@export var roll_land_speed: float = 8.5
@export var roll_land_duration: float = 0.32

# === DODGE FEEL TUNING ===
@export var dodge_duration: float = 0.34
@export var dodge_recovery: float = 0.08
@export var dodge_peak_speed: float = 15.0
@export var dodge_cooldown: float = 0.35
@export var dodge_anim_speed: float = 1.5

# === INTERNAL STATE ===
var _visual_root: Node3D
var _cam_ctrl: PlayerCameraController
var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera: Camera3D
var _cam_effect_fov_delta: float = 0.0
var _cam_effect_len_delta: float = 0.0
var _cam_effect_timer: float = 0.0
var _cam_effect_duration: float = 0.0
var _interact_area: Area3D

var _hero_model: Node3D
var _weapon_hand_attach: BoneAttachment3D
var _weapon_holster_attach: BoneAttachment3D
var _equipped_sword: DragonSword
var _weapon_drawn: bool = true
var _anim_controller: PlayerAnimationController
var _anim_events: PlayerAnimationEvents
var _combat: PlayerCombatController
var _abilities: PlayerAbilityController
var _traversal: PlayerTraversalController
var _interaction: PlayerInteractionController
var _stamina: StaminaComponent
var _aether_energy: AetherEnergyComponent
var _ancient_powers: AncientPowersController
var _lock_on: LockOnController
var _body_col: CollisionShape3D
var _body_capsule: CapsuleShape3D
var _is_crouching: bool = false
var _last_dodge_direction: String = "forward"

var _showing_male: bool = true
var _current_state: String = "idle"
var _yaw: float = 0.0
var _pitch: float = -0.24
var _smooth_yaw: float = 0.0
var _smooth_pitch: float = -0.24
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _jump_held: bool = false
var _land_timer: float = 0.0
var _air_time: float = 0.0
var _peak_fall_speed: float = 0.0
var _roll_land_timer: float = 0.0
var _roll_land_dir: Vector3 = Vector3.ZERO
var _was_on_floor: bool = true
var _spawn_settle_frames: int = 4

var _is_dodging_active: bool = false
var _dodge_t: float = 0.0
var _dodge_active_duration: float = 0.63
var _dodge_cooldown_timer: float = 0.0
var _dodge_dir_world: Vector3 = Vector3.ZERO
var _current_interactable: Node = null

# === MOBILE / TOUCH INPUT STATE ===
var _touch_move: Vector2 = Vector2.ZERO
var _touch_sprint: bool = false
var _sprint_burst_timer: float = 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(50.0)
	_showing_male = start_with_male

	_setup_collision()
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_setup_camera_rig()
	_setup_interaction_detector()

	_anim_events = PlayerAnimationEvents.new()
	_anim_events.name = "AnimationEvents"
	add_child(_anim_events)

	_anim_controller = PlayerAnimationController.new()
	_anim_controller.name = "AnimationController"
	_anim_controller.walk_speed_point = walk_speed
	_anim_controller.run_speed_point = run_speed
	_anim_controller.sprint_speed_point = sprint_speed
	add_child(_anim_controller)

	_combat = PlayerCombatController.new()
	_combat.name = "PlayerCombatController"
	add_child(_combat)
	_combat.setup(self, _visual_root)
	_combat.attack_started.connect(_on_combat_attack_started)
	_combat.block_changed.connect(_on_combat_block_changed)
	if _combat.health != null:
		_combat.health.damaged.connect(_on_combat_damaged)
		_combat.health.died.connect(_on_combat_died)

	_abilities = PlayerAbilityController.new()
	_abilities.name = "PlayerAbilityController"
	add_child(_abilities)
	_abilities.setup(self, _visual_root)

	_traversal = PlayerTraversalController.new()
	_traversal.name = "PlayerTraversalController"
	add_child(_traversal)
	_traversal.setup(self, _visual_root)

	_interaction = PlayerInteractionController.new()
	_interaction.name = "PlayerInteractionController"
	add_child(_interaction)
	_interaction.setup(self, _visual_root)
	_interaction.interaction_prompt_override.connect(func(p_txt: String) -> void:
		if not p_txt.is_empty():
			interaction_target_changed.emit(p_txt)
		else:
			_refresh_interactable()
	)

	_stamina = StaminaComponent.new()
	_stamina.name = "StaminaComponent"
	add_child(_stamina)

	_aether_energy = AetherEnergyComponent.new()
	_aether_energy.name = "AetherEnergyComponent"
	add_child(_aether_energy)

	_ancient_powers = AncientPowersController.new()
	_ancient_powers.name = "AncientPowersController"
	add_child(_ancient_powers)
	_ancient_powers.setup(self, _visual_root, _aether_energy)

	_lock_on = LockOnController.new()
	_lock_on.name = "LockOnController"
	add_child(_lock_on)
	_lock_on.setup(self)

	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		var prof: Dictionary = store.get_active_profile()
		if not prof.is_empty():
			_showing_male = bool(prof.get("is_male", start_with_male))
		if not store.equipment_changed.is_connected(_on_store_equipment_changed):
			store.equipment_changed.connect(_on_store_equipment_changed)

	set_character(_showing_male)
	_apply_store_stats()


func _on_combat_attack_started(attack_id: String, _combo_step: int) -> void:
	set_weapon_drawn(true)
	if _anim_controller == null:
		return
	var speed_scale: float = 1.65 if attack_id == "heavy_1" else 1.85
	var dur: float = 0.85 if attack_id == "heavy_1" else 0.48
	_anim_controller.trigger_combat_action(attack_id, dur, speed_scale)


func _on_combat_block_changed(blocking: bool) -> void:
	if blocking:
		set_weapon_drawn(true)
	if _anim_controller != null:
		_anim_controller.set_blocking(blocking)


func _on_combat_damaged(_info: DamageInfo) -> void:
	if _traversal != null and _traversal.is_active():
		_traversal.cancel_all(false)
	if _anim_controller != null and (_combat == null or not _combat.is_blocking()):
		_anim_controller.trigger_combat_action("hurt", 0.32, 1.5)


func _on_combat_died() -> void:
	if _traversal != null:
		_traversal.cancel_all(true)
	if _anim_controller != null:
		_anim_controller.trigger_combat_action("death", -1.0, 1.1)


func _setup_collision() -> void:
	_body_col = CollisionShape3D.new()
	_body_col.name = "BodyCollision"
	_body_capsule = CapsuleShape3D.new()
	_body_capsule.radius = 0.35
	_body_capsule.height = stand_capsule_height
	_body_col.shape = _body_capsule
	_body_col.position = Vector3(0.0, _body_capsule.height * 0.5, 0.0)
	add_child(_body_col)


func _setup_camera_rig() -> void:
	_cam_ctrl = PlayerCameraController.new()
	_cam_ctrl.name = "PlayerCameraController"
	add_child(_cam_ctrl)
	_cam_ctrl.setup(self, _visual_root)
	_camera_pivot = _cam_ctrl.get_pivot()
	_spring_arm = _cam_ctrl.get_spring_arm()
	_camera = _cam_ctrl.get_camera()
	_yaw = _cam_ctrl.yaw
	_pitch = _cam_ctrl.pitch
	_smooth_yaw = _cam_ctrl.smooth_yaw
	_smooth_pitch = _cam_ctrl.smooth_pitch


func initialize_world_camera(initial_yaw: float = 0.0, initial_pitch: float = PlayerCameraController.DEFAULT_PITCH) -> void:
	if _cam_ctrl != null:
		_cam_ctrl.set_visual_root(_visual_root)
		_cam_ctrl.reset_world_camera(initial_yaw, initial_pitch)
		_yaw = _cam_ctrl.yaw
		_pitch = _cam_ctrl.pitch
		_smooth_yaw = _cam_ctrl.smooth_yaw
		_smooth_pitch = _cam_ctrl.smooth_pitch


func get_camera_controller() -> PlayerCameraController:
	return _cam_ctrl


func get_camera_diagnostics() -> Dictionary:
	return _cam_ctrl.get_diagnostics() if _cam_ctrl != null else {}


func exclude_camera_collider(body_rid: RID) -> void:
	if _cam_ctrl != null:
		_cam_ctrl.exclude_collider(body_rid)
	elif _spring_arm != null and body_rid.is_valid():
		_spring_arm.add_excluded_object(body_rid)


func request_camera_effect(fov_delta: float, length_delta: float, duration: float) -> void:
	if _cam_ctrl != null:
		_cam_ctrl.request_effect(fov_delta, length_delta, duration)


func reset_camera_effects() -> void:
	if _cam_ctrl != null:
		_cam_ctrl.reset_effects()


func _setup_interaction_detector() -> void:
	_interact_area = Area3D.new()
	_interact_area.name = "InteractionDetector"
	_interact_area.collision_layer = 0
	_interact_area.collision_mask = 2
	_interact_area.monitoring = true
	_interact_area.monitorable = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.5
	shape.shape = sphere
	shape.position = Vector3(0.0, 1.0, 0.0)
	_interact_area.add_child(shape)
	_interact_area.area_entered.connect(_on_interact_area_changed)
	_interact_area.area_exited.connect(_on_interact_area_changed)
	add_child(_interact_area)


func set_character(is_male: bool) -> void:
	_cancel_dodge(true)
	_showing_male = is_male
	if _anim_controller != null:
		_anim_controller.teardown()
	if _hero_model != null:
		_visual_root.remove_child(_hero_model)
		_hero_model.queue_free()
		_hero_model = null

	var path: String = HERO_MALE_PATH if is_male else HERO_FEMALE_PATH
	var hero_name: String = "HERO_MALE" if is_male else "HERO_FEMALE"
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("PlayerController: failed to load %s" % path)
		return

	_hero_model = scene.instantiate() as Node3D
	_hero_model.name = hero_name
	_hero_model.position = Vector3.ZERO
	_visual_root.add_child(_hero_model)
	var accent_tint: Color = Color.WHITE
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		var prof: Dictionary = store.get_active_profile()
		accent_tint = store.get_outfit_tint_color(str(prof.get("outfit_tint", "Classic")))
	ToonShaderApplier.apply_to_node(_hero_model, accent_tint)
	_ground_hero_model(_hero_model)
	_attach_hero_weapon()
	if _traversal != null:
		_traversal.attach_glider_to_hero(_hero_model, _showing_male)

	if _anim_controller != null:
		_anim_controller.setup(_hero_model, _anim_events)

	hero_changed.emit(hero_name)


func _attach_hero_weapon() -> void:
	_weapon_hand_attach = null
	_weapon_holster_attach = null
	_equipped_sword = null
	if _hero_model == null:
		return
	var res: Dictionary = WeaponAttachmentHelper.attach_dragon_sword(_hero_model, _showing_male, false)
	_weapon_hand_attach = res.get("hand_attachment") as BoneAttachment3D
	_weapon_holster_attach = res.get("holster_attachment") as BoneAttachment3D
	_equipped_sword = res.get("sword") as DragonSword
	set_weapon_drawn(_weapon_drawn)


func get_equipped_weapon() -> DragonSword:
	return _equipped_sword


func is_weapon_drawn() -> bool:
	return _weapon_drawn


func toggle_weapon_drawn() -> void:
	set_weapon_drawn(not _weapon_drawn)


func set_weapon_drawn(drawn: bool) -> void:
	_weapon_drawn = drawn
	if _equipped_sword == null or not is_instance_valid(_equipped_sword):
		return
	var target_parent: Node = _weapon_hand_attach if drawn else _weapon_holster_attach
	if target_parent != null and _equipped_sword.get_parent() != target_parent:
		if _equipped_sword.get_parent() != null:
			_equipped_sword.get_parent().remove_child(_equipped_sword)
		target_parent.add_child(_equipped_sword)
	if drawn:
		WeaponAttachmentHelper.apply_drawn_transform(_equipped_sword, _showing_male)
	else:
		WeaponAttachmentHelper.apply_holstered_transform(_equipped_sword, _showing_male)


func _ground_hero_model(model: Node3D) -> void:
	var min_y: float = _compute_min_mesh_y(model, Transform3D.IDENTITY)
	if is_finite(min_y):
		model.position.y = -min_y + foot_ground_offset
	else:
		model.position.y = foot_ground_offset


func _compute_min_mesh_y(node: Node, parent_xform: Transform3D) -> float:
	var current_xform: Transform3D = parent_xform
	if node is Node3D:
		current_xform = parent_xform * (node as Node3D).transform
	var best: float = 1e+64
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var aabb: AABB = mi.mesh.get_aabb()
			for ix in [0.0, 1.0]:
				for iy in [0.0, 1.0]:
					for iz in [0.0, 1.0]:
						var corner: Vector3 = aabb.position + Vector3(aabb.size.x * ix, aabb.size.y * iy, aabb.size.z * iz)
						best = minf(best, (current_xform * corner).y)
	for child in node.get_children():
		best = minf(best, _compute_min_mesh_y(child, current_xform))
	return best


func toggle_character() -> void:
	set_character(not _showing_male)


func _on_store_equipment_changed(_profile: Dictionary) -> void:
	_apply_store_stats()


func _apply_store_stats() -> void:
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store == null or _combat == null or _combat.health == null:
		return
	var stats: Dictionary = store.get_total_stats()
	var new_max: float = float(stats.get("hp", 100))
	if not is_equal_approx(_combat.health.max_health, new_max):
		var ratio: float = clampf(_combat.health.current_health / maxf(_combat.health.max_health, 1.0), 0.0, 1.0)
		_combat.health.max_health = new_max
		_combat.health.current_health = clampf(new_max * ratio, 1.0, new_max)
		_combat.health.health_changed.emit(_combat.health.current_health, _combat.health.max_health)


func get_active_hero_name() -> String:
	return "HERO_MALE" if _showing_male else "HERO_FEMALE"


func get_current_state() -> String:
	return _current_state


func get_animation_events() -> PlayerAnimationEvents:
	return _anim_events


func get_animation_controller() -> PlayerAnimationController:
	return _anim_controller


func get_combat_controller() -> PlayerCombatController:
	return _combat


func get_ability_controller() -> PlayerAbilityController:
	return _abilities


func get_traversal_controller() -> PlayerTraversalController:
	return _traversal


func get_interaction_controller() -> PlayerInteractionController:
	return _interaction


func get_stamina_component() -> StaminaComponent:
	return _stamina


func get_aether_energy_component() -> AetherEnergyComponent:
	return _aether_energy


func get_ancient_powers_controller() -> AncientPowersController:
	return _ancient_powers


func get_lock_on_controller() -> LockOnController:
	return _lock_on


func is_crouching() -> bool:
	return _is_crouching


func get_last_dodge_direction() -> String:
	return _last_dodge_direction


func toggle_crouch() -> bool:
	return set_crouching(not _is_crouching)


func set_crouching(active: bool) -> bool:
	if active == _is_crouching:
		return true
	if active:
		if not is_on_floor() or _is_dodging_active or (_traversal != null and _traversal.is_active()):
			return false
		_is_crouching = true
	else:
		if not _can_stand_up():
			return false
		_is_crouching = false
	_apply_crouch_capsule()
	if _anim_controller != null:
		_anim_controller.set_crouching(_is_crouching)
	return true


func _can_stand_up() -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var start: Vector3 = global_position + Vector3(0.0, crouch_capsule_height - 0.1, 0.0)
	var end: Vector3 = global_position + Vector3(0.0, stand_capsule_height + 0.05, 0.0)
	var q := PhysicsRayQueryParameters3D.create(start, end, 1)
	q.exclude = [get_rid()]
	return space.intersect_ray(q).is_empty()


func _apply_crouch_capsule() -> void:
	if _body_capsule == null or _body_col == null:
		return
	var target_h: float = crouch_capsule_height if _is_crouching else stand_capsule_height
	_body_capsule.height = target_h
	_body_col.position.y = target_h * 0.5


func set_touch_move(move_vec: Vector2) -> void:
	_touch_move = move_vec.limit_length(1.0)


func add_touch_look(delta: Vector2) -> void:
	if _cam_ctrl != null:
		_cam_ctrl.add_look_input(-delta.x * 0.004, -delta.y * 0.004)
		_yaw = _cam_ctrl.yaw
		_pitch = _cam_ctrl.pitch
	else:
		_yaw -= delta.x * 0.004
		_pitch = clampf(_pitch - delta.y * 0.004, -0.95, 0.65)
		_apply_camera_rotation()


func set_touch_sprint(active: bool) -> void:
	_touch_sprint = active
	if not active:
		_sprint_burst_timer = 0.0


func trigger_sprint_burst(duration: float = 0.28) -> void:
	if not is_on_floor() or _is_dodging_active:
		return
	if _get_combined_move_input().length() >= 0.05:
		return
	_sprint_burst_timer = maxf(duration, 0.05)


func trigger_jump() -> void:
	if _traversal != null:
		if _traversal.is_climbing():
			_traversal.detach_climb(true)
			return
		if _traversal.is_ledge_hanging():
			_traversal.climb_up_from_ledge()
			return
		if _traversal.is_diving():
			_traversal.set_swim_up_held(true)
			return
		if _traversal.is_swimming():
			return
		if _traversal.is_gliding():
			_traversal.stop_glide()
			return
		if not is_on_floor() and _traversal.can_start_glide():
			_traversal.try_toggle_glide()
			return
	_jump_buffer_timer = jump_buffer_time
	_jump_held = true


func release_jump() -> void:
	_jump_held = false
	if _traversal != null:
		_traversal.set_swim_up_held(false)


func trigger_climb_toggle() -> void:
	if _traversal == null:
		return
	if _traversal.is_climbing():
		_traversal.detach_climb(false)
	elif _traversal.is_ledge_hanging():
		_traversal.drop_from_ledge()
	else:
		_traversal.try_start_climb()


func trigger_glide_toggle() -> void:
	if _traversal == null:
		return
	_traversal.try_toggle_glide()


func trigger_interact() -> void:
	_perform_interact()


func trigger_dodge() -> void:
	# One fresh press starts one dodge. Inputs during active or cooldown are ignored.
	if _traversal != null and _traversal.is_active():
		if _traversal.is_climbing():
			_traversal.detach_climb(false)
		elif _traversal.is_gliding():
			_traversal.stop_glide()
		return
	if _is_dodging_active or _dodge_cooldown_timer > 0.0 or not is_on_floor():
		return
	if _stamina != null and not _stamina.can_consume(_stamina.dodge_cost):
		return
	if _is_crouching:
		set_crouching(false)
	var input_vec: Vector2 = _get_combined_move_input()
	var move_dir: Vector3 = _camera_relative_direction(input_vec)
	if move_dir.length() < 0.05:
		# Idle dodge moves along the character's current facing.
		move_dir = _visual_root.global_basis.z
		move_dir.y = 0.0
		move_dir = move_dir.normalized()

	# 4-way directional dodge relative to character facing (forward / backward / left / right)
	var local_move: Vector3 = _visual_root.global_basis.inverse() * move_dir
	local_move.y = 0.0
	var dodge_dir_label: String = "forward"
	if absf(local_move.x) > absf(local_move.z) + 0.05:
		dodge_dir_label = "left" if local_move.x < 0.0 else "right"
	elif local_move.z < -0.15:
		dodge_dir_label = "backward"
	_last_dodge_direction = dodge_dir_label

	if _stamina != null:
		_stamina.consume(_stamina.dodge_cost)

	_dodge_dir_world = move_dir.normalized()
	_is_dodging_active = true
	_dodge_t = 0.0
	_dodge_cooldown_timer = 0.0
	_sprint_burst_timer = 0.0

	# The forward clip is aligned with the travel direction; lateral clips keep
	# the current facing and translate sideways.
	if dodge_dir_label == "forward":
		_visual_root.rotation.y = atan2(_dodge_dir_world.x, _dodge_dir_world.z)

	# Fast, punchy combat dodge burst with short recovery window.
	_dodge_active_duration = maxf(dodge_duration, 0.05)

	if _combat != null:
		_combat.notify_dodge_started(_dodge_active_duration)
	if _anim_controller != null:
		_anim_controller.trigger_dodge(dodge_dir_label, _dodge_active_duration + dodge_recovery, dodge_anim_speed)
	_update_locomotion_state(input_vec, Input.is_key_pressed(KEY_SHIFT) or _touch_sprint, Input.is_key_pressed(KEY_ALT))


func _end_dodge() -> void:
	if not _is_dodging_active:
		return
	_is_dodging_active = false
	_dodge_t = 0.0
	_dodge_dir_world = Vector3.ZERO
	_dodge_cooldown_timer = dodge_cooldown
	if _combat != null:
		_combat.notify_dodge_ended()
	if _anim_controller != null:
		_anim_controller.cancel_dodge()


func _cancel_dodge(reset_cooldown: bool = false) -> void:
	_is_dodging_active = false
	_dodge_t = 0.0
	_dodge_dir_world = Vector3.ZERO
	if reset_cooldown:
		_dodge_cooldown_timer = 0.0
	if _combat != null:
		_combat.interrupt()
	if _abilities != null:
		_abilities.interrupt()
	if _traversal != null:
		_traversal.cancel_all(reset_cooldown)
	if _interaction != null:
		_interaction.cancel_all()
	if _ancient_powers != null:
		_ancient_powers.cancel_all()
	if _anim_controller != null:
		_anim_controller.cancel_dodge()
		_anim_controller.set_traversal_state("none")
	reset_camera_effects()
	if _current_state == "dodge":
		_current_state = "idle"
		state_changed.emit("idle")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_touch_move = Vector2.ZERO
		_touch_sprint = false
		_sprint_burst_timer = 0.0
		_cancel_dodge(true)


func _exit_tree() -> void:
	_touch_move = Vector2.ZERO
	_touch_sprint = false
	_sprint_burst_timer = 0.0
	_cancel_dodge(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		if _cam_ctrl != null:
			_cam_ctrl.add_look_input(-event.relative.x * 0.004, -event.relative.y * 0.004)
			_yaw = _cam_ctrl.yaw
			_pitch = _cam_ctrl.pitch
		else:
			_yaw -= event.relative.x * 0.004
			_pitch = clampf(_pitch - event.relative.y * 0.004, -0.95, 0.65)
			_apply_camera_rotation()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _combat != null and (_traversal == null or not _traversal.is_active()):
			if Input.is_key_pressed(KEY_SHIFT):
				_combat.request_heavy_attack()
			else:
				_combat.request_light_attack()
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode == KEY_SPACE:
				trigger_jump()
			elif event.keycode == KEY_F:
				trigger_climb_toggle()
			elif event.keycode == KEY_CTRL:
				if _traversal != null and _traversal.is_swimming():
					_traversal.try_dive()
				elif _traversal != null and _traversal.is_diving():
					_traversal.set_swim_down_held(true)
				elif _traversal != null and _traversal.is_ledge_hanging():
					_traversal.drop_from_ledge()
				else:
					toggle_crouch()
			elif event.keycode == KEY_C:
				trigger_dodge()
			elif event.keycode == KEY_J and _combat != null and (_traversal == null or not _traversal.is_active()):
				if is_on_floor():
					_combat.request_light_attack()
				else:
					_combat.request_aerial_attack()
			elif event.keycode == KEY_K and _combat != null and (_traversal == null or not _traversal.is_active()):
				_combat.request_heavy_attack()
			elif event.keycode == KEY_L and _combat != null and (_traversal == null or not _traversal.is_active()):
				_combat.begin_charge_attack()
			elif event.keycode == KEY_Q and _combat != null and (_traversal == null or not _traversal.is_active()):
				_combat.request_parry()
				_combat.set_block_held(true)
			elif event.keycode == KEY_TAB and _lock_on != null:
				_lock_on.toggle_lock_on()
			elif event.keycode == KEY_N and _lock_on != null and _lock_on.is_locked_on():
				_lock_on.switch_target()
			elif event.keycode == KEY_E:
				_perform_interact()
			elif event.keycode == KEY_G and _interaction != null and _interaction.is_carrying():
				_interaction.throw_carried()
			elif event.keycode == KEY_R:
				if _ancient_powers != null and _ancient_powers.is_ether_grip_active():
					_ancient_powers.rotate_gripped_target(1.0)
				elif _interaction != null:
					var near_prop: PhysicsPropBody = _current_interactable.get_meta("physics_prop", null) as PhysicsPropBody if (_current_interactable != null and _current_interactable.has_meta("physics_prop")) else null
					_interaction.rotate_active_or_nearby(near_prop)
			elif event.keycode == KEY_V and _ancient_powers != null:
				_ancient_powers.cycle_selected_power()
			elif event.keycode == KEY_T and _ancient_powers != null:
				_ancient_powers.activate_selected_power()
			elif event.keycode == KEY_Z and _ancient_powers != null:
				_ancient_powers.cancel_all()
			elif event.keycode == KEY_X and (_traversal == null or not _traversal.is_active()):
				toggle_weapon_drawn()
		elif not event.pressed:
			if event.keycode == KEY_Q and _combat != null:
				_combat.set_block_held(false)
			elif event.keycode == KEY_L and _combat != null:
				_combat.release_charge_attack()
			elif event.keycode == KEY_SPACE:
				release_jump()
			elif event.keycode == KEY_CTRL and _traversal != null:
				_traversal.set_swim_down_held(false)


func _apply_camera_rotation() -> void:
	if _camera_pivot != null:
		_camera_pivot.rotation = Vector3(_smooth_pitch, _smooth_yaw, 0.0)


func _physics_process(delta: float) -> void:
	if _lock_on != null and _lock_on.is_locked_on():
		var lt: EnemyBase = _lock_on.get_target()
		if lt != null:
			var to_t: Vector3 = lt.global_position - global_position
			to_t.y = 0.0
			if to_t.length() > 0.25:
				var desired_cam_yaw: float = atan2(-to_t.x, -to_t.z)
				_yaw = lerp_angle(_yaw, desired_cam_yaw, clampf(delta * 7.5, 0.0, 1.0))
				if _cam_ctrl != null:
					_cam_ctrl.yaw = _yaw
				if _visual_root != null and (_combat == null or not _combat.is_movement_restricted()):
					_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, atan2(to_t.x, to_t.z), clampf(delta * 10.0, 0.0, 1.0))
	if _cam_ctrl != null:
		_cam_ctrl.update_camera(delta, _is_crouching, _traversal)
		_smooth_yaw = _cam_ctrl.smooth_yaw
		_smooth_pitch = _cam_ctrl.smooth_pitch
	else:
		var cam_t: float = clampf(16.0 * delta, 0.0, 1.0)
		_smooth_yaw = lerp_angle(_smooth_yaw, _yaw, cam_t)
		_smooth_pitch = lerpf(_smooth_pitch, _pitch, cam_t)
		_apply_camera_rotation()
		_update_traversal_camera_framing(delta)
	var on_floor: bool = is_on_floor()
	var input_vec: Vector2 = _get_combined_move_input()
	var is_sprinting: bool = Input.is_key_pressed(KEY_SHIFT) or _touch_sprint
	var is_walking: bool = Input.is_key_pressed(KEY_ALT)

	# --- ACTIVE TRAVERSAL (CLIMB / MANTLE / GLIDE) ---
	if _traversal != null:
		if not _traversal.is_active():
			var passive_dir: Vector3 = _camera_relative_direction(input_vec)
			_traversal.tick_passive(delta, input_vec, passive_dir, on_floor, _is_dodging_active)
		if _traversal.is_active():
			if _interaction != null and _interaction.is_busy():
				_interaction.cancel_all()
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			_air_time = 0.0
			_peak_fall_speed = 0.0
			_traversal.tick_active(delta, input_vec, _camera_relative_direction(input_vec))
			if _anim_controller != null:
				_anim_controller.set_traversal_state(_traversal.get_mode_name(), _traversal.get_climb_move_speed(), _traversal.get_climb_vertical_dir())
				_anim_controller.update_locomotion(delta, Vector2(velocity.x, velocity.z).length(), velocity.y, false)
			_was_on_floor = is_on_floor()
			_update_locomotion_state(input_vec, is_sprinting, is_walking)
			return
		elif _anim_controller != null:
			_anim_controller.set_traversal_state("none")

	if _spawn_settle_frames > 0:
		_spawn_settle_frames -= 1
		on_floor = true
		_was_on_floor = true
		velocity.y = minf(velocity.y, 0.0)
		_air_time = 0.0
		_peak_fall_speed = 0.0

	if on_floor:
		_coyote_timer = coyote_time
		if _combat != null:
			_combat.notify_grounded()
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		_air_time += delta
		_peak_fall_speed = minf(_peak_fall_speed, velocity.y)

	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)
	if _land_timer > 0.0:
		_land_timer = maxf(_land_timer - delta, 0.0)
	if _roll_land_timer > 0.0:
		_roll_land_timer = maxf(_roll_land_timer - delta, 0.0)
	if _sprint_burst_timer > 0.0:
		_sprint_burst_timer = maxf(_sprint_burst_timer - delta, 0.0)
		if input_vec.length() > 0.05 or not on_floor:
			_sprint_burst_timer = 0.0
	if not _is_dodging_active and _dodge_cooldown_timer > 0.0:
		_dodge_cooldown_timer = maxf(_dodge_cooldown_timer - delta, 0.0)

	# --- JUMP EXECUTION ---
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not _is_dodging_active:
		if _is_crouching and not set_crouching(false):
			_jump_buffer_timer = 0.0
		else:
			velocity.y = jump_velocity
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			_land_timer = 0.0
			_roll_land_timer = 0.0
			_sprint_burst_timer = 0.0
			_air_time = 0.0
			_peak_fall_speed = 0.0

	# --- DODGE / ROLL-LAND / NORMAL LOCOMOTION ---
	var fall_grav: float = rise_gravity * fall_gravity_mult
	if _is_dodging_active:
		_dodge_t += delta
		var t: float = clampf(_dodge_t / maxf(_dodge_active_duration, 0.01), 0.0, 1.0)
		var speed_mult: float = 1.0
		if t > 0.70:
			var tail: float = clampf((t - 0.70) / 0.30, 0.0, 1.0)
			speed_mult = (1.0 - tail) * (1.0 - tail)
		var dodge_speed: float = dodge_peak_speed * speed_mult
		velocity.x = _dodge_dir_world.x * dodge_speed
		velocity.z = _dodge_dir_world.z * dodge_speed
		if not on_floor:
			velocity.y -= fall_grav * delta
		if t >= 1.0:
			_end_dodge()
	elif _roll_land_timer > 0.0:
		velocity.x = _roll_land_dir.x * roll_land_speed
		velocity.z = _roll_land_dir.z * roll_land_speed
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, atan2(_roll_land_dir.x, _roll_land_dir.z), turn_speed * delta)
	else:
		var move_dir: Vector3 = _camera_relative_direction(input_vec)
		var target_speed: float = 0.0
		var actual_sprinting: bool = false
		if move_dir.length() > 0.01:
			if _is_crouching:
				target_speed = crouch_speed
			elif is_sprinting and (_stamina == null or _stamina.has_sprint_stamina()):
				if on_floor and _stamina != null:
					actual_sprinting = _stamina.drain_continuous(_stamina.sprint_drain_per_sec, delta)
				else:
					actual_sprinting = true
				target_speed = sprint_speed if actual_sprinting else run_speed
			elif is_walking:
				target_speed = walk_speed
			else:
				target_speed = run_speed
			if _interaction != null and _interaction.is_busy():
				target_speed *= _interaction.get_speed_multiplier()

			if _combat != null:
				if _combat.is_movement_restricted():
					target_speed *= 0.25
				elif _combat.is_blocking():
					target_speed *= 0.45

			var target_yaw: float = atan2(move_dir.x, move_dir.z)
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, turn_speed * delta)
		elif _sprint_burst_timer > 0.0 and on_floor:
			var burst_dir: Vector3 = _visual_root.global_basis.z
			burst_dir.y = 0.0
			if burst_dir.length() > 0.001:
				move_dir = burst_dir.normalized()
				target_speed = sprint_speed
				if _combat != null:
					if _combat.is_movement_restricted():
						target_speed *= 0.25
					elif _combat.is_blocking():
						target_speed *= 0.45

		var target_vel_x: float = move_dir.x * target_speed
		var target_vel_z: float = move_dir.z * target_speed
		var rate: float = ground_acceleration if target_speed > 0.0 else ground_deceleration
		if not on_floor:
			rate = air_acceleration

		velocity.x = move_toward(velocity.x, target_vel_x, rate * delta)
		velocity.z = move_toward(velocity.z, target_vel_z, rate * delta)

		if not on_floor:
			var grav_mult: float = 1.0
			if absf(velocity.y) < 1.5:
				grav_mult = apex_gravity_mult
			elif velocity.y < 0.0:
				grav_mult = fall_gravity_mult
			elif not _jump_held:
				grav_mult = release_gravity_mult
			velocity.y -= rise_gravity * grav_mult * delta

	move_and_slide()
	var grounded_now: bool = is_on_floor()
	if _spawn_settle_frames > 0:
		_was_on_floor = true
	else:
		if grounded_now and not _was_on_floor:
			var do_roll: bool = (_peak_fall_speed < roll_land_fall_speed) or (_air_time > roll_land_air_time and is_sprinting and input_vec.length() > 0.25)
			if do_roll:
				_roll_land_timer = roll_land_duration
				var roll_dir: Vector3 = _camera_relative_direction(input_vec)
				if roll_dir.length() > 0.05:
					_roll_land_dir = roll_dir.normalized()
				else:
					_roll_land_dir = _visual_root.global_basis.z.normalized()
				_land_timer = roll_land_duration
				if _anim_controller != null:
					_anim_controller.notify_land(true)
			else:
				_land_timer = 0.22
				if _anim_controller != null:
					_anim_controller.notify_land(false)
			_air_time = 0.0
			_peak_fall_speed = 0.0
		_was_on_floor = grounded_now

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if _interaction != null:
		var imode: String = _interaction.tick_interaction(delta, _camera_relative_direction(input_vec))
		if _anim_controller != null:
			_anim_controller.set_interaction_state(imode)
	if _anim_controller != null:
		_anim_controller.update_locomotion(delta, horiz_speed, velocity.y, true if _spawn_settle_frames > 0 else grounded_now)

	_update_locomotion_state(input_vec, is_sprinting, is_walking)
	if _interact_area != null and _interact_area.get_overlapping_areas().size() > 1:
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
	var right: Vector3 = cam_basis.x
	var back: Vector3 = cam_basis.z
	var dir: Vector3 = (right * input_vec.x) + (back * input_vec.y)
	dir.y = 0.0
	return dir.normalized()


func _update_traversal_camera_framing(delta: float) -> void:
	if _spring_arm == null or _camera_pivot == null:
		return
	var target_len: float = DEFAULT_SPRING_LENGTH
	var target_y: float = 1.15 if _is_crouching else DEFAULT_PIVOT_Y
	if _traversal != null:
		if _traversal.is_climbing() or _traversal.is_mantling():
			target_len = 4.3
			target_y = 1.66
		elif _traversal.is_ledge_hanging():
			target_len = 4.2
			target_y = 1.62
		elif _traversal.is_swimming():
			target_len = 4.6
			target_y = 1.48
		elif _traversal.is_diving():
			target_len = 4.2
			target_y = 1.25
		elif _traversal.is_gliding():
			target_len = 5.6
			target_y = 1.72

	var eff_weight: float = 0.0
	if _cam_effect_timer > 0.0:
		_cam_effect_timer = maxf(_cam_effect_timer - delta, 0.0)
		var norm: float = clampf(_cam_effect_timer / maxf(_cam_effect_duration, 0.05), 0.0, 1.0)
		eff_weight = sin(norm * PI)
		if _cam_effect_timer <= 0.0:
			_cam_effect_fov_delta = 0.0
			_cam_effect_len_delta = 0.0

	var desired_len: float = target_len + (_cam_effect_len_delta * eff_weight)
	var desired_fov: float = DEFAULT_CAMERA_FOV + (_cam_effect_fov_delta * eff_weight)
	var t: float = clampf(12.0 * delta, 0.0, 1.0)
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, desired_len, t)
	_camera_pivot.position.y = lerpf(_camera_pivot.position.y, target_y, t)
	if _camera != null:
		_camera.fov = lerpf(_camera.fov, desired_fov, t)
		if _cam_effect_timer <= 0.0 and absf(_camera.fov - DEFAULT_CAMERA_FOV) < 0.08:
			_camera.fov = DEFAULT_CAMERA_FOV


func _update_locomotion_state(input_vec: Vector2, is_sprinting: bool, is_walking: bool) -> void:
	var next_state: String = "idle"
	if _traversal != null and _traversal.is_active():
		next_state = _traversal.get_mode_name()
	elif _is_dodging_active:
		next_state = "dodge"
	elif not is_on_floor():
		next_state = "jump" if velocity.y > 0.5 else "fall"
	elif _land_timer > 0.0:
		next_state = "land"
	elif _sprint_burst_timer > 0.0:
		next_state = "sprint"
	elif _is_crouching:
		next_state = "crouch_walk" if input_vec.length() > 0.05 else "crouch_idle"
	elif input_vec.length() > 0.05:
		if is_sprinting and (_stamina == null or _stamina.has_sprint_stamina()):
			next_state = "sprint"
		elif is_walking:
			next_state = "walk"
		else:
			next_state = "run"

	if next_state != _current_state:
		_current_state = next_state
		state_changed.emit(next_state)


func _on_interact_area_changed(_area: Area3D) -> void:
	_refresh_interactable()


func _refresh_interactable() -> void:
	if _interaction != null and _interaction.is_busy():
		return
	var best: Node = null
	var best_score: float = -1e+12
	for area in _interact_area.get_overlapping_areas():
		if not area.is_in_group("interactable"):
			continue
		var d: float = global_position.distance_to(area.global_position)
		var prio: float = 0.0
		if area is InteractableProp:
			var ip: InteractableProp = area as InteractableProp
			if d > ip.interaction_range + 1.2:
				continue
			if ip.require_line_of_sight and not _has_line_of_sight(ip):
				continue
			prio = float(ip.interact_priority) * 1.5
		var score: float = prio - d
		if score > best_score:
			best_score = score
			best = area
	if best != _current_interactable:
		_current_interactable = best
		var prompt: String = ""
		if _current_interactable != null and _current_interactable.has_method("get_interaction_prompt"):
			prompt = str(_current_interactable.get_interaction_prompt())
		interaction_target_changed.emit(prompt)


func _has_line_of_sight(target: Node3D) -> bool:
	if get_world_3d() == null:
		return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = global_position + Vector3(0.0, 1.15, 0.0)
	var dest: Vector3 = target.global_position + Vector3(0.0, 0.45, 0.0)
	var q := PhysicsRayQueryParameters3D.create(origin, dest, 1)
	var excl: Array[RID] = [get_rid()]
	if target.has_meta("physics_prop"):
		var pp: PhysicsPropBody = target.get_meta("physics_prop") as PhysicsPropBody
		if pp != null:
			excl.append(pp.get_rid())
	q.exclude = excl
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return true
	var collider: Object = hit.get("collider", null)
	if collider is Node:
		var cnode: Node = collider as Node
		if cnode == target or cnode.is_ancestor_of(target) or target.is_ancestor_of(cnode):
			return true
	return false


func _perform_interact() -> void:
	if _interaction != null and _interaction.is_busy():
		if _interaction.is_carrying():
			_interaction.drop_carried()
			interacted.emit(null, "Dropped object")
		elif _interaction.is_pushing_pulling():
			_interaction.stop_push_pull()
			interacted.emit(null, "Released object")
		return
	if _current_interactable == null:
		return
	if _anim_events != null:
		_anim_events.trigger_interact_contact()
	var msg: String = ""
	if _current_interactable.has_meta("physics_prop") and _interaction != null:
		var pp: PhysicsPropBody = _current_interactable.get_meta("physics_prop") as PhysicsPropBody
		if pp != null:
			msg = _interaction.try_interact_with_prop(pp)
			interacted.emit(pp, msg)
			return
	if _current_interactable.has_method("interact"):
		msg = str(_current_interactable.interact(self))
	interacted.emit(_current_interactable, msg)