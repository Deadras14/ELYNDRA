class_name EnemyBase
extends CharacterBody3D

signal state_changed(new_state: String)
signal engaged_changed(is_engaged: bool)
signal defeated(enemy: EnemyBase)
signal alert_level_changed(new_level: float)
signal sound_heard(world_pos: Vector3)

@export var enemy_name: String = "Forest Scout"
@export var profile: EnemyProfileData = null
@export var difficulty_tier: String = "Standard"
@export var model_path: String = "res://assets/enemies/forest_scout/FOREST_SCOUT.glb"
@export var max_health: float = 80.0
@export var detection_range: float = 11.0
@export var lose_aggro_range: float = 16.0
@export var vision_fov_degrees: float = 360.0
@export var proximity_sense_radius: float = 2.8
@export var hearing_radius: float = 10.0
@export var crouch_detection_mult: float = 0.55
@export var memory_duration: float = 5.5
@export var search_duration: float = 4.0
@export var block_chance: float = 0.0
@export var block_duration: float = 0.75
@export var block_cooldown: float = 4.5
@export var retreat_hp_ratio: float = 0.0
@export var retreat_duration: float = 2.4
@export var group_alert_radius: float = 12.0
@export var unique_id: String = ""
@export var camp_id: String = ""
@export var attack_range: float = 2.4
@export var preferred_attack_distance: float = 1.95
@export var attack_range_hysteresis: float = 0.45
@export var attack_facing_dot: float = 0.55
@export var telegraph_cancel_distance_mult: float = 1.65
@export var patrol_speed: float = 2.2
@export var chase_speed: float = 4.5
@export var turn_speed: float = 8.0
@export var detect_duration: float = 0.45
@export var telegraph_duration: float = 0.60
@export var attack_active_duration: float = 0.22
@export var recovery_duration: float = 0.85
@export var attack_cooldown: float = 1.15
@export var hurt_duration: float = 0.30
@export var hurt_cooldown: float = 0.65
@export var attack_damage: float = 14.0
@export var attack_knockback: float = 3.5
@export var patrol_waypoints: Array[Vector3] = []
@export var anim_map: Dictionary = {}
@export var strip_hips_root_motion: bool = false
@export var body_radius: float = 0.42
@export var body_height: float = 1.85
@export var model_scale: float = 1.0
@export var hitbox_size: Vector3 = Vector3(1.5, 1.4, 2.2)
@export var territory_radius: float = 18.0
@export var region_name: String = "Forest of Clearing"

const NON_LOOPING_ANIMS: Array[String] = ["ANIM_ALERT", "ANIM_TELEGRAPH", "ANIM_ATTACK", "ANIM_HURT", "ANIM_DEFEATED"]
const INTERRUPTIBLE_STATES: Array[String] = ["idle", "patrol", "investigate", "search", "retreat", "detect", "chase", "telegraph", "recovery"]

var health: HealthComponent
var hurtbox: HurtboxComponent
var hitbox: HitboxComponent
var state_machine: EnemyStateMachine
var nav_agent: NavigationAgent3D
var los_ray: RayCast3D

var _visual_root: Node3D
var _body_col: CollisionShape3D
var _anim_player: AnimationPlayer
var _target: Node3D = null
var _patrol_index: int = 0
var _attack_cooldown_timer: float = 0.0
var _hurt_cooldown_timer: float = 0.0
var _slow_timer: float = 0.0
var _move_speed_mult: float = 1.0
var _last_nav_target: Vector3 = Vector3(1e+6, 1e+6, 1e+6)
var _debug_root: Node3D = null
var _engaged: bool = false
var _is_defeated: bool = false
var _hit_flash_timer: float = 0.0
var _mesh_instances: Array[MeshInstance3D] = []
var _flash_material: StandardMaterial3D
var _gravity: float = 24.0
var home_position: Vector3 = Vector3.ZERO
var _ai_tier_accum: float = 0.0
var _returning_home: bool = false
var alert_level: float = 0.0
var last_known_player_pos: Vector3 = Vector3.ZERO
var has_investigation_target: bool = false
var _guard_timer: float = 0.0
var _guard_cooldown_timer: float = 0.0
var _retreat_triggered: bool = false
var _reward_granted: bool = false
var _base_max_health: float = 0.0
var _base_attack_damage: float = 0.0
var _base_detection_range: float = 0.0
var _base_attack_cooldown: float = 0.0


func _ready() -> void:
	home_position = global_position
	_base_max_health = max_health
	_base_attack_damage = attack_damage
	_base_detection_range = detection_range
	_base_attack_cooldown = attack_cooldown
	collision_layer = 1
	collision_mask = 1
	add_to_group("enemies")

	_build_body_collision()
	_build_visual_model()
	_build_combat_components()
	_build_navigation_and_los()
	_build_state_machine()
	if profile != null:
		apply_profile(profile)

	_flash_material = StandardMaterial3D.new()
	_flash_material.albedo_color = Color(1.0, 0.92, 0.80)
	_flash_material.emission_enabled = true
	_flash_material.emission = Color(1.0, 0.85, 0.65)
	_flash_material.emission_energy_multiplier = 1.4
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _build_body_collision() -> void:
	_body_col = CollisionShape3D.new()
	_body_col.name = "BodyCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = body_radius
	cap.height = body_height
	_body_col.shape = cap
	_body_col.position = Vector3(0.0, body_height * 0.5, 0.0)
	add_child(_body_col)


func _build_visual_model() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	if model_path.is_empty():
		return
	var scene: PackedScene = load(model_path) as PackedScene
	if scene == null:
		push_error("EnemyBase: failed to load model %s" % model_path)
		return
	var inst: Node3D = scene.instantiate() as Node3D
	inst.name = "Model"
	if not is_equal_approx(model_scale, 1.0):
		inst.scale = Vector3.ONE * model_scale
	_visual_root.add_child(inst)
	_apply_toon_materials(inst)

	_anim_player = _find_animation_player(inst)
	if _anim_player != null:
		var non_loop_resolved: Dictionary = {}
		for k in NON_LOOPING_ANIMS:
			non_loop_resolved[k] = true
			if anim_map.has(k):
				non_loop_resolved[String(anim_map[k])] = true
		for anim_name in _anim_player.get_animation_list():
			var anim: Animation = _anim_player.get_animation(anim_name)
			if anim != null:
				if strip_hips_root_motion:
					_strip_enemy_hips_xz(anim)
				anim.loop_mode = Animation.LOOP_NONE if non_loop_resolved.has(String(anim_name)) else Animation.LOOP_LINEAR


func _apply_toon_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		_mesh_instances.append(mi)
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var src: Material = mi.get_active_material(i)
				if src is StandardMaterial3D:
					var dup: StandardMaterial3D = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					dup.specular_mode = BaseMaterial3D.SPECULAR_TOON
					mi.set_surface_override_material(i, dup)
	for child in node.get_children():
		_apply_toon_materials(child)


func _build_combat_components() -> void:
	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_health = max_health
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)

	hurtbox = HurtboxComponent.new()
	hurtbox.name = "HurtboxComponent"
	hurtbox.team = "enemy"
	hurtbox.owner_node = self
	hurtbox.health_component = health
	var hb_col := CollisionShape3D.new()
	var hb_cap := CapsuleShape3D.new()
	hb_cap.radius = body_radius + 0.08
	hb_cap.height = body_height + 0.05
	hb_col.shape = hb_cap
	hb_col.position = Vector3(0.0, (body_height + 0.05) * 0.5, 0.0)
	hurtbox.add_child(hb_col)
	add_child(hurtbox)

	hitbox = HitboxComponent.new()
	hitbox.name = "HitboxComponent"
	hitbox.team = "enemy"
	hitbox.owner_node = self
	var hit_col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = hitbox_size
	hit_col.shape = box
	hit_col.position = Vector3(0.0, 1.0, 1.25)
	hitbox.add_child(hit_col)
	_visual_root.add_child(hitbox)


func _build_navigation_and_los() -> void:
	nav_agent = NavigationAgent3D.new()
	nav_agent.name = "NavigationAgent3D"
	nav_agent.path_desired_distance = 0.6
	nav_agent.target_desired_distance = 0.8
	add_child(nav_agent)

	los_ray = RayCast3D.new()
	los_ray.name = "LOSRayCast"
	los_ray.position = Vector3(0.0, 1.35, 0.0)
	los_ray.collision_mask = 1
	los_ray.exclude_parent = true
	los_ray.enabled = true
	add_child(los_ray)


func _build_state_machine() -> void:
	state_machine = EnemyStateMachine.new()
	state_machine.name = "StateMachine"
	add_child(state_machine)

	var states: Array[EnemyState] = [
		EnemyIdleState.new(),
		EnemyPatrolState.new(),
		EnemyInvestigateState.new(),
		EnemySearchState.new(),
		EnemyRetreatState.new(),
		EnemyDetectState.new(),
		EnemyChaseState.new(),
		EnemyTelegraphState.new(),
		EnemyAttackState.new(),
		EnemyRecoveryState.new(),
		EnemyHurtState.new(),
		EnemyDefeatedState.new(),
	]
	for st in states:
		state_machine.add_child(st)

	state_machine.state_changed.connect(_on_state_machine_changed)
	var initial: String = "patrol" if patrol_waypoints.size() > 0 else "idle"
	state_machine.setup(self, initial)


func set_target(player_node: Node3D) -> void:
	_target = player_node


func get_target() -> Node3D:
	if _target != null and is_instance_valid(_target):
		return _target
	var players: Array = get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is Node3D:
		_target = players[0] as Node3D
		return _target
	return null


func _physics_process(delta: float) -> void:
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(_hit_flash_timer - delta, 0.0)
		if _hit_flash_timer <= 0.0:
			_set_flash_active(false)

	if _is_defeated:
		return

	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(_attack_cooldown_timer - delta, 0.0)
	if _hurt_cooldown_timer > 0.0:
		_hurt_cooldown_timer = maxf(_hurt_cooldown_timer - delta, 0.0)
	if _guard_cooldown_timer > 0.0:
		_guard_cooldown_timer = maxf(_guard_cooldown_timer - delta, 0.0)
	if _guard_timer > 0.0:
		_guard_timer = maxf(_guard_timer - delta, 0.0)
		if _guard_timer <= 0.0 and hurtbox != null:
			hurtbox.is_blocking = false
	if _slow_timer > 0.0:
		_slow_timer = maxf(_slow_timer - delta, 0.0)
		if _slow_timer <= 0.0:
			_move_speed_mult = 1.0

	if not is_on_floor():
		velocity.y -= _gravity * delta

	if state_machine != null:
		# Distance-tiered AI update for mobile CPU optimization (full rate near player, throttled far away)
		var dist_to_player: float = distance_to_target()
		if dist_to_player > 42.0 and not _engaged and not has_investigation_target:
			_ai_tier_accum += delta
			if _ai_tier_accum < 0.25:
				return
			delta = _ai_tier_accum
			_ai_tier_accum = 0.0
		elif dist_to_player > 24.0 and not _engaged and not has_investigation_target:
			_ai_tier_accum += delta
			if _ai_tier_accum < 0.10:
				return
			delta = _ai_tier_accum
			_ai_tier_accum = 0.0
		else:
			_ai_tier_accum = 0.0

		# Territory leash: return home cleanly if chased outside assigned region boundary
		if _engaged and not _is_defeated and global_position.distance_to(home_position) > territory_radius:
			_returning_home = true
			set_engaged(false)
			CombatSlotManager.release_slot(get_instance_id())
			state_machine.transition_to("patrol")
		elif _returning_home:
			if global_position.distance_to(home_position) <= 2.5:
				_returning_home = false
			else:
				steer_toward(home_position, patrol_speed * 1.15, delta)
				play_anim("ANIM_PATROL", 0.12)
				return

		state_machine.physics_step(delta)

	move_and_slide()


func play_anim(clip_name: String, blend: float = 0.14) -> void:
	if _anim_player == null:
		return
	var resolved_clip: String = String(anim_map.get(clip_name, clip_name))
	if _anim_player.has_animation(StringName(resolved_clip)):
		if _anim_player.current_animation != resolved_clip:
			_anim_player.play(StringName(resolved_clip), blend)
	elif _anim_player.has_animation(StringName(clip_name)):
		if _anim_player.current_animation != clip_name:
			_anim_player.play(StringName(clip_name), blend)


func distance_to_target() -> float:
	var t: Node3D = get_target()
	if t == null:
		return 1e+6
	return global_position.distance_to(t.global_position)


func has_line_of_sight_to_target() -> bool:
	var t: Node3D = get_target()
	if t == null or los_ray == null:
		return false
	var target_pos: Vector3 = t.global_position + Vector3(0.0, 1.1, 0.0)
	var origin: Vector3 = los_ray.global_position
	los_ray.target_position = los_ray.to_local(target_pos)
	los_ray.force_raycast_update()
	if not los_ray.is_colliding():
		return true
	var collider: Object = los_ray.get_collider()
	if collider == t:
		return true
	if collider is Node and (collider as Node).is_ancestor_of(t):
		return true
	if origin.distance_to(los_ray.get_collision_point()) >= origin.distance_to(target_pos) - 0.35:
		return true
	return false


func can_see_target(range_limit: float) -> bool:
	var t: Node3D = get_target()
	if t == null:
		return false
	var dist: float = global_position.distance_to(t.global_position)
	var effective_range: float = range_limit
	if t.has_method("is_crouching") and bool(t.call("is_crouching")):
		effective_range = maxf(range_limit * crouch_detection_mult, proximity_sense_radius)
	if dist > effective_range:
		return false
	if dist > proximity_sense_radius and vision_fov_degrees < 359.0:
		var half_cos: float = cos(deg_to_rad(vision_fov_degrees * 0.5))
		if not is_facing_target(half_cos):
			return false
	return has_line_of_sight_to_target()


func apply_profile(p: EnemyProfileData) -> void:
	if p == null:
		return
	profile = p
	difficulty_tier = p.difficulty_tier
	var mults: Dictionary = EnemyProfileData.get_tier_multipliers(difficulty_tier)
	var base_hp: float = _base_max_health if _base_max_health > 0.0 else max_health
	var base_dmg: float = _base_attack_damage if _base_attack_damage > 0.0 else attack_damage
	var base_det: float = _base_detection_range if _base_detection_range > 0.0 else detection_range
	var base_cd: float = _base_attack_cooldown if _base_attack_cooldown > 0.0 else attack_cooldown

	max_health = roundf(base_hp * float(mults.get("hp", 1.0)))
	attack_damage = roundf(base_dmg * float(mults.get("damage", 1.0)))
	detection_range = base_det * float(mults.get("detection", 1.0))
	lose_aggro_range = maxf(lose_aggro_range, detection_range + 5.0)
	attack_cooldown = maxf(base_cd * float(mults.get("cooldown", 1.0)), 0.45)

	vision_fov_degrees = p.vision_fov_degrees
	proximity_sense_radius = p.proximity_sense_radius
	hearing_radius = p.hearing_radius
	crouch_detection_mult = p.crouch_detection_mult
	memory_duration = p.memory_duration
	search_duration = p.search_duration
	block_chance = clampf(p.block_chance + float(mults.get("block_bonus", 0.0)), 0.0, 0.75)
	block_duration = p.block_duration
	block_cooldown = p.block_cooldown
	retreat_hp_ratio = p.retreat_hp_ratio
	retreat_duration = p.retreat_duration
	group_alert_radius = p.group_alert_radius
	if p.is_unique and not p.unique_id.is_empty():
		unique_id = p.unique_id

	if health != null and not _is_defeated:
		health.max_health = max_health
		health.reset()


func set_alert_level(level: float) -> void:
	var clamped: float = clampf(level, 0.0, 1.0)
	if not is_equal_approx(alert_level, clamped):
		alert_level = clamped
		alert_level_changed.emit(alert_level)


func notify_sound_disturbance(world_pos: Vector3, sound_radius: float = 8.0) -> bool:
	if _is_defeated or _engaged:
		return false
	var eff_radius: float = maxf(hearing_radius, sound_radius)
	if global_position.distance_to(world_pos) > eff_radius:
		return false
	last_known_player_pos = world_pos
	has_investigation_target = true
	set_alert_level(maxf(alert_level, 0.6))
	sound_heard.emit(world_pos)
	if state_machine != null and not state_machine.is_locked():
		var cur: String = state_machine.get_current_state_name()
		if cur == "idle" or cur == "patrol" or cur == "search":
			state_machine.transition_to("investigate")
	return true


static func broadcast_sound_disturbance(tree: SceneTree, world_pos: Vector3, sound_radius: float = 10.0) -> int:
	if tree == null:
		return 0
	var alerted: int = 0
	for n in tree.get_nodes_in_group("enemies"):
		if n is EnemyBase and (n as EnemyBase).notify_sound_disturbance(world_pos, sound_radius):
			alerted += 1
	return alerted


func receive_group_alert(alert_pos: Vector3, source_enemy: EnemyBase = null) -> bool:
	if _is_defeated or source_enemy == self or _engaged:
		return false
	last_known_player_pos = alert_pos
	has_investigation_target = true
	set_alert_level(maxf(alert_level, 0.85))
	if state_machine != null and not state_machine.is_locked():
		if can_see_target(lose_aggro_range):
			state_machine.transition_to("detect")
		else:
			var cur: String = state_machine.get_current_state_name()
			if cur == "idle" or cur == "patrol" or cur == "search":
				state_machine.transition_to("investigate")
	return true


func broadcast_group_alert(alert_pos: Vector3) -> int:
	if group_alert_radius <= 0.0 or not is_inside_tree():
		return 0
	var count: int = 0
	for n in get_tree().get_nodes_in_group("enemies"):
		if not (n is EnemyBase) or n == self:
			continue
		var ally: EnemyBase = n as EnemyBase
		if ally.is_defeated() or ally.is_engaged():
			continue
		if not camp_id.is_empty() and not ally.camp_id.is_empty() and ally.camp_id != camp_id:
			continue
		if global_position.distance_to(ally.global_position) <= group_alert_radius:
			if ally.receive_group_alert(alert_pos, self):
				count += 1
	return count


func get_investigation_point() -> Vector3:
	return last_known_player_pos if has_investigation_target else home_position


func clear_investigation_memory() -> void:
	has_investigation_target = false
	set_alert_level(0.0)


func sweep_look_direction(yaw_offset_rad: float, delta: float) -> void:
	if _visual_root == null:
		return
	_visual_root.rotation.y += yaw_offset_rad * delta


func get_retreat_goal() -> Vector3:
	var t: Node3D = get_target()
	if t == null:
		return home_position
	var away: Vector3 = global_position - t.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		return home_position
	var candidate: Vector3 = global_position + away.normalized() * 7.0
	if candidate.distance_to(home_position) > territory_radius:
		return home_position
	return candidate


func trigger_guard(duration: float = -1.0) -> void:
	if _is_defeated or hurtbox == null:
		return
	_guard_timer = duration if duration > 0.0 else block_duration
	_guard_cooldown_timer = block_cooldown
	hurtbox.is_blocking = true


func is_guarding() -> bool:
	return _guard_timer > 0.0 and hurtbox != null and hurtbox.is_blocking


func get_ai_debug_info() -> Dictionary:
	var t: Node3D = get_target()
	return {
		"enemy_id": profile.enemy_id if profile != null else name,
		"enemy_name": enemy_name,
		"difficulty_tier": difficulty_tier,
		"state": get_current_state_name(),
		"engaged": _engaged,
		"alert_level": alert_level,
		"has_los": has_line_of_sight_to_target(),
		"last_known_pos": last_known_player_pos,
		"attack_cooldown": _attack_cooldown_timer,
		"is_guarding": is_guarding(),
		"camp_id": camp_id,
		"unique_id": unique_id,
		"territory_radius": territory_radius,
		"distance_to_target": distance_to_target() if t != null else -1.0,
	}


func is_facing_target(min_dot: float = -1.0) -> bool:
	var t: Node3D = get_target()
	if t == null or _visual_root == null:
		return false
	var to_t: Vector3 = t.global_position - global_position
	to_t.y = 0.0
	if to_t.length_squared() < 0.0001:
		return true
	var forward: Vector3 = _visual_root.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return true
	var threshold: float = attack_facing_dot if min_dot < -0.99 else min_dot
	return forward.normalized().dot(to_t.normalized()) >= threshold


func face_position(world_pos: Vector3, delta: float) -> void:
	var to_target: Vector3 = world_pos - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.0001:
		return
	var target_yaw: float = atan2(to_target.x, to_target.z)
	_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, turn_speed * delta)


func steer_toward(world_pos: Vector3, speed: float, delta: float) -> void:
	var goal_pos: Vector3 = world_pos
	# Use radial combat slot positioning when pursuing the active player target so enemies never stack
	var t: Node3D = get_target()
	if _engaged and t != null and world_pos.distance_squared_to(t.global_position) < 0.5:
		goal_pos = CombatSlotManager.get_combat_position(self, t, preferred_attack_distance)

	var desired_dir: Vector3 = Vector3.ZERO
	var use_nav: bool = false
	if nav_agent != null:
		var map_rid: RID = nav_agent.get_navigation_map()
		if map_rid.is_valid() and NavigationServer3D.map_get_iteration_id(map_rid) > 0:
			if _last_nav_target.distance_squared_to(goal_pos) > 0.25:
				_last_nav_target = goal_pos
				nav_agent.target_position = goal_pos
			if not nav_agent.is_navigation_finished():
				var next_pt: Vector3 = nav_agent.get_next_path_position()
				desired_dir = next_pt - global_position
				desired_dir.y = 0.0
				use_nav = desired_dir.length_squared() > 0.01

	if not use_nav:
		desired_dir = goal_pos - global_position
		desired_dir.y = 0.0

	if desired_dir.length_squared() > 0.01:
		desired_dir = desired_dir.normalized()
		var eff_speed: float = speed * _move_speed_mult
		velocity.x = desired_dir.x * eff_speed
		velocity.z = desired_dir.z * eff_speed
		face_position(global_position + desired_dir, delta)
	else:
		stop_horizontal()


func stop_horizontal() -> void:
	velocity.x = move_toward(velocity.x, 0.0, 24.0 * get_physics_process_delta_time())
	velocity.z = move_toward(velocity.z, 0.0, 24.0 * get_physics_process_delta_time())


func get_current_waypoint() -> Vector3:
	if patrol_waypoints.is_empty():
		return global_position
	return patrol_waypoints[_patrol_index % patrol_waypoints.size()]


func advance_waypoint() -> void:
	if patrol_waypoints.is_empty():
		return
	_patrol_index = (_patrol_index + 1) % patrol_waypoints.size()


func start_attack_cooldown() -> void:
	_attack_cooldown_timer = attack_cooldown


func is_attack_ready() -> bool:
	return _attack_cooldown_timer <= 0.0


func activate_melee_hitbox() -> void:
	if hitbox == null:
		return
	var forward: Vector3 = _visual_root.global_basis.z.normalized()
	var info: DamageInfo = DamageInfo.create(
		attack_damage,
		StringName("forest_scout_strike"),
		self,
		StringName("melee"),
		forward * attack_knockback
	)
	hitbox.activate(info)


func deactivate_melee_hitbox() -> void:
	if hitbox != null:
		hitbox.deactivate()


func set_engaged(flag: bool) -> void:
	if _engaged == flag:
		return
	_engaged = flag
	if _engaged:
		set_alert_level(1.0)
		var t: Node3D = get_target()
		if t != null:
			last_known_player_pos = t.global_position
			has_investigation_target = true
			broadcast_group_alert(last_known_player_pos)
	engaged_changed.emit(_engaged)


func is_engaged() -> bool:
	return _engaged


func is_defeated() -> bool:
	return _is_defeated


func get_current_state_name() -> String:
	return state_machine.get_current_state_name() if state_machine != null else ""


func set_debug_visible(enabled: bool) -> void:
	if hurtbox != null:
		hurtbox.set_debug_visible(enabled)
	if hitbox != null:
		hitbox.set_debug_visible(enabled)
	if enabled and _debug_root == null:
		_build_debug_visuals()
	if _debug_root != null:
		_debug_root.visible = enabled


func apply_slow(speed_mult: float, duration: float) -> void:
	if _is_defeated or duration <= 0.0:
		return
	_move_speed_mult = clampf(speed_mult, 0.2, 1.0)
	_slow_timer = maxf(_slow_timer, duration)


func get_move_speed_multiplier() -> float:
	return _move_speed_mult


func is_hurt_on_cooldown() -> bool:
	return _hurt_cooldown_timer > 0.0


func _build_debug_visuals() -> void:
	_debug_root = Node3D.new()
	_debug_root.name = "DebugRanges"
	add_child(_debug_root)
	_debug_root.add_child(_make_debug_ring("DetectionRing", detection_range, Color(1.0, 0.88, 0.20, 0.55)))
	_debug_root.add_child(_make_debug_ring("LoseAggroRing", lose_aggro_range, Color(1.0, 0.50, 0.15, 0.40)))
	_debug_root.add_child(_make_debug_ring("AttackRing", attack_range, Color(0.95, 0.20, 0.20, 0.65)))
	if _visual_root != null:
		var arrow := MeshInstance3D.new()
		arrow.name = "FacingArrow"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.10, 0.06, 1.1)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.15, 0.90, 1.0, 0.80)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.material = mat
		arrow.mesh = bm
		arrow.position = Vector3(0.0, 0.15, 0.85)
		_visual_root.add_child(arrow)
		arrow.set_meta("debug_only", true)


func _make_debug_ring(ring_name: String, radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = ring_name
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(radius - 0.04, 0.05)
	torus.outer_radius = radius + 0.04
	torus.rings = 32
	torus.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	torus.material = mat
	mi.mesh = torus
	mi.position = Vector3(0.0, 0.06, 0.0)
	return mi


func disable_for_defeat() -> void:
	if _is_defeated:
		return
	_is_defeated = true
	_hit_flash_timer = 0.0
	_guard_timer = 0.0
	_slow_timer = 0.0
	_move_speed_mult = 1.0
	_set_flash_active(false)
	deactivate_melee_hitbox()
	velocity = Vector3.ZERO
	if hurtbox != null:
		hurtbox.is_blocking = false
		hurtbox.set_deferred("monitorable", false)
		hurtbox.set_deferred("monitoring", false)
	if _body_col != null:
		_body_col.set_deferred("disabled", true)
	set_engaged(false)
	set_alert_level(0.0)
	CombatSlotManager.release_slot(get_instance_id())
	if not _reward_granted:
		_reward_granted = true
		var store: Node = get_tree().root.get_node_or_null("CharacterStore") if is_inside_tree() else null
		if store != null and not unique_id.is_empty() and store.has_method("mark_unique_enemy_defeated"):
			store.call("mark_unique_enemy_defeated", unique_id)
		var qm: Node = get_tree().root.get_node_or_null("QuestManager") if is_inside_tree() else null
		if qm != null and qm.has_method("notify_event"):
			qm.call("notify_event", "defeat", enemy_name, 1)
	defeated.emit(self)


func _exit_tree() -> void:
	CombatSlotManager.release_slot(get_instance_id())
	_slow_timer = 0.0
	_move_speed_mult = 1.0
	_set_flash_active(false)


func _on_damaged(_info: DamageInfo) -> void:
	if _is_defeated or (health != null and health.is_dead):
		return
	var t: Node3D = get_target()
	if t != null:
		last_known_player_pos = t.global_position
		has_investigation_target = true
	set_engaged(true)
	_hit_flash_timer = 0.12
	_set_flash_active(true)
	if state_machine == null or state_machine.is_locked():
		return
	var cur_state: String = state_machine.get_current_state_name()
	var hp_ratio: float = (health.current_health / maxf(health.max_health, 1.0)) if health != null else 1.0
	if retreat_hp_ratio > 0.0 and not _retreat_triggered and health != null and hp_ratio <= retreat_hp_ratio:
		_retreat_triggered = true
		state_machine.transition_to("retreat")
		return
	if not is_guarding() and _guard_cooldown_timer <= 0.0 and block_chance > 0.0 and randf() < block_chance:
		trigger_guard(block_duration)
	# Explicit stagger & hyper-armor policy:
	# - Interruptible: idle, patrol, investigate, search, retreat, detect, chase, telegraph, recovery
	# - Hyper-armor (no cancel): active attack frames
	# - Bounded cooldown prevents stun-lock from rapid hits
	if _hurt_cooldown_timer <= 0.0 and INTERRUPTIBLE_STATES.has(cur_state):
		_hurt_cooldown_timer = hurt_cooldown
		state_machine.transition_to("hurt")


func _on_died() -> void:
	if _is_defeated:
		return
	if state_machine != null:
		state_machine.transition_to("defeated", true)
		state_machine.lock()


func _set_flash_active(active: bool) -> void:
	for mi in _mesh_instances:
		mi.material_overlay = _flash_material if active else null


func _on_state_machine_changed(_old_id: String, new_id: String) -> void:
	state_changed.emit(new_id)


func _strip_enemy_hips_xz(anim: Animation) -> void:
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var pstr: String = String(anim.track_get_path(t))
		if not pstr.ends_with(":Hips") and not pstr.ends_with(":mixamorig:Hips") and not pstr.ends_with(":mixamorig_Hips"):
			continue
		var kc: int = anim.track_get_key_count(t)
		if kc <= 0:
			continue
		var base: Vector3 = anim.track_get_key_value(t, 0) as Vector3
		for k in range(kc):
			var v: Vector3 = anim.track_get_key_value(t, k) as Vector3
			anim.track_set_key_value(t, k, Vector3(base.x, v.y, base.z))


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f: AnimationPlayer = _find_animation_player(c)
		if f != null:
			return f
	return null
