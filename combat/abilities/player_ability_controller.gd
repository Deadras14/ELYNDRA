class_name PlayerAbilityController
extends Node

signal ability_cast_started(ability: AbilityDefinition)
signal ability_cooldown_updated(ability_id: StringName, remaining: float, duration: float)
signal ability_hit(ability_id: StringName, target: Node, actual_damage: float)
signal ward_state_changed(active: bool, remaining: float)
signal sfx_ability_cast(ability_id: StringName)

var _player: PlayerController
var _visual_root: Node3D
var _abilities: Array[AbilityDefinition] = []
var _ability_map: Dictionary = {}
var _cooldowns: Dictionary = {}

var _is_casting: bool = false
var _cast_timer: float = 0.0
var _cast_released: bool = false
var _active_cast: AbilityDefinition = null

var _ward_timer: float = 0.0
var _ward_effect: AegisWardEffect = null


func setup(player_node: PlayerController, visual_root: Node3D) -> void:
	_player = player_node
	_visual_root = visual_root
	_register_default_abilities()
	_ensure_input_actions()
	call_deferred("_prewarm_skill_vfx")


func _prewarm_skill_vfx() -> void:
	if DisplayServer.get_name() == "headless" or _player == null or not is_instance_valid(_player):
		return
	var host: Node = _player.get_parent()
	if host == null:
		return
	# Compile elemental GPU particle shaders at scene load (tiny & muted for 2 frames)
	for packed in [EmberBoltProjectile.FIREBALL_VFX_SCENE, FrostPulseEffect.ICE_IMPACT_VFX_SCENE]:
		if packed == null:
			continue
		var fx: Node3D = packed.instantiate() as Node3D
		if fx == null:
			continue
		fx.set("auto_free", false)
		fx.scale = Vector3.ONE * 0.001
		for c in fx.get_children():
			if c is AudioStreamPlayer3D:
				(c as AudioStreamPlayer3D).volume_db = -80.0
		host.add_child(fx)
		fx.global_position = _player.global_position + Vector3(0.0, -50.0, 0.0)
		var timer: SceneTreeTimer = get_tree().create_timer(0.10)
		timer.timeout.connect(func() -> void:
			if is_instance_valid(fx):
				fx.queue_free()
		)


func _register_default_abilities() -> void:
	_abilities = [
		AbilityDefinition.make_ember_bolt(),
		AbilityDefinition.make_frost_pulse(),
		AbilityDefinition.make_aegis_ward(),
	]
	_ability_map.clear()
	_cooldowns.clear()
	for def in _abilities:
		if def != null and def.is_valid():
			_ability_map[def.ability_id] = def
			_cooldowns[def.ability_id] = 0.0


func _ensure_input_actions() -> void:
	var bindings: Array = [
		["ability_ember_bolt", KEY_1],
		["ability_frost_pulse", KEY_2],
		["ability_aegis_ward", KEY_3],
	]
	for b in bindings:
		var action_name: String = String(b[0])
		var key_code: int = int(b[1])
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var ev := InputEventKey.new()
		ev.physical_keycode = key_code as Key
		var found: bool = false
		for existing in InputMap.action_get_events(action_name):
			if existing.is_match(ev):
				found = true
				break
		if not found:
			InputMap.action_add_event(action_name, ev)


func get_abilities() -> Array[AbilityDefinition]:
	return _abilities


func get_cooldown_remaining(ability_id: StringName) -> float:
	return maxf(float(_cooldowns.get(ability_id, 0.0)), 0.0)


func is_casting() -> bool:
	return _is_casting


func is_ward_active() -> bool:
	return _ward_timer > 0.0


func get_ward_remaining() -> float:
	return maxf(_ward_timer, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("ability_ember_bolt"):
			try_cast(&"ember_bolt")
		elif event.is_action_pressed("ability_frost_pulse"):
			try_cast(&"frost_pulse")
		elif event.is_action_pressed("ability_aegis_ward"):
			try_cast(&"aegis_ward")


func _physics_process(delta: float) -> void:
	for id in _cooldowns.keys():
		var rem: float = float(_cooldowns[id])
		if rem > 0.0:
			var next_rem: float = maxf(rem - delta, 0.0)
			_cooldowns[id] = next_rem
			var def: AbilityDefinition = _ability_map.get(id) as AbilityDefinition
			ability_cooldown_updated.emit(id, next_rem, def.cooldown if def != null else 1.0)

	if _ward_timer > 0.0:
		_ward_timer = maxf(_ward_timer - delta, 0.0)
		if _ward_timer <= 0.0:
			_clear_ward()

	if _is_casting and _active_cast != null:
		_cast_timer += delta
		if not _cast_released and _cast_timer >= _active_cast.cast_startup:
			_cast_released = true
			_execute_ability(_active_cast)
		if _cast_timer >= _active_cast.cast_startup + _active_cast.cast_recovery:
			_finish_cast()


func try_cast(ability_id: StringName) -> bool:
	if _player == null or _visual_root == null:
		return false
	if not _ability_map.has(ability_id):
		return false
	var def: AbilityDefinition = _ability_map[ability_id] as AbilityDefinition
	if def == null or not def.is_valid():
		return false
	if _is_casting:
		return false
	if get_cooldown_remaining(ability_id) > 0.0:
		return false

	var combat: PlayerCombatController = _player.get_combat_controller()
	if combat != null and combat.health != null and combat.health.is_dead:
		return false
	if combat != null and combat.is_movement_restricted():
		return false

	_is_casting = true
	_cast_released = false
	_cast_timer = 0.0
	_active_cast = def
	_cooldowns[ability_id] = maxf(def.cooldown, 0.0)
	ability_cooldown_updated.emit(ability_id, def.cooldown, def.cooldown)
	ability_cast_started.emit(def)
	sfx_ability_cast.emit(ability_id)

	var anim_ctrl: PlayerAnimationController = _player.get_animation_controller()
	if anim_ctrl != null and not def.cast_anim_key.is_empty():
		anim_ctrl.trigger_combat_action(def.cast_anim_key, def.cast_startup + def.cast_recovery, 1.9)
	return true


func _execute_ability(def: AbilityDefinition) -> void:
	match def.cast_mode:
		AbilityDefinition.CastMode.PROJECTILE:
			_fire_ember_bolt(def)
		AbilityDefinition.CastMode.AREA:
			_trigger_frost_pulse(def)
		AbilityDefinition.CastMode.DEFENSIVE:
			_activate_aegis_ward(def)


func _fire_ember_bolt(def: AbilityDefinition) -> void:
	var scene_root: Node = _player.get_parent()
	if scene_root == null:
		return
	var forward: Vector3 = _visual_root.global_basis.z.normalized()
	var origin: Vector3 = _player.global_position + Vector3(0.0, 1.25, 0.0) + forward * 0.85

	var bolt := EmberBoltProjectile.new()
	bolt.name = "EmberBolt"
	scene_root.add_child(bolt)
	bolt.launch(origin, forward, _player, def.damage, def.projectile_speed, def.range_distance, def.projectile_lifetime)
	bolt.impacted.connect(func(hit_target: Node, _pos: Vector3, actual: float) -> void:
		if actual > 0.0:
			ability_hit.emit(def.ability_id, hit_target, actual)
	)


func _trigger_frost_pulse(def: AbilityDefinition) -> void:
	var scene_root: Node = _player.get_parent()
	if scene_root != null:
		var fx := FrostPulseEffect.new()
		fx.name = "FrostPulseFX"
		scene_root.add_child(fx)
		fx.play(_player.global_position, def.radius)
		var fb: CombatFeedback = scene_root.get_node_or_null("CombatFeedback") as CombatFeedback
		if fb != null and fb.get_vfx_hub() != null:
			fb.get_vfx_hub().spawn_kroma(ElyndraVFXHub.KROMA_ICE_SPIKE, scene_root, _player.global_position, 0.95, Color(0.55, 0.92, 1.0))
			fb.get_vfx_hub().spawn_arcflux_emp(scene_root, _player.global_position, def.radius * 0.85)

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var hit_ids: Dictionary = {}
	for node in tree.get_nodes_in_group("enemies"):
		if not (node is Node3D):
			continue
		var target_3d: Node3D = node as Node3D
		if target_3d.global_position.distance_to(_player.global_position) > def.radius:
			continue
		var tid: int = target_3d.get_instance_id()
		if hit_ids.has(tid):
			continue
		hit_ids[tid] = true
		var hb: HurtboxComponent = target_3d.get_node_or_null("HurtboxComponent") as HurtboxComponent
		if hb != null and hb.team != "player":
			var dir: Vector3 = (target_3d.global_position - _player.global_position).normalized()
			var info: DamageInfo = DamageInfo.create(def.damage, def.ability_id, _player, &"frost", dir * 2.5)
			var actual: float = hb.receive_hit(info)
			if actual > 0.0:
				ability_hit.emit(def.ability_id, target_3d, actual)
				if target_3d is EnemyBase and def.status_duration > 0.0:
					(target_3d as EnemyBase).apply_slow(1.0 - clampf(def.status_strength, 0.0, 0.7), def.status_duration)

	# O(1) group lookup for TrainingDummy (avoids expensive recursive tree search)
	for dn in tree.get_nodes_in_group("training_dummies"):
		if dn is TrainingDummy:
			var d3: TrainingDummy = dn as TrainingDummy
			if d3.global_position.distance_to(_player.global_position) <= def.radius and d3.hurtbox != null:
				var dinfo: DamageInfo = DamageInfo.create(def.damage, def.ability_id, _player, &"frost", Vector3.ZERO)
				var dactual: float = d3.hurtbox.receive_hit(dinfo)
				if dactual > 0.0:
					ability_hit.emit(def.ability_id, d3, dactual)


func _activate_aegis_ward(def: AbilityDefinition) -> void:
	_ward_timer = def.active_duration
	var combat: PlayerCombatController = _player.get_combat_controller()
	if combat != null and combat.hurtbox != null:
		combat.hurtbox.external_damage_reduction = clampf(def.defense_reduction, 0.0, 0.90)
	if combat != null and combat.health != null and not combat.health.damaged.is_connected(_on_player_damaged_during_ward):
		combat.health.damaged.connect(_on_player_damaged_during_ward)
	if _ward_effect == null or not is_instance_valid(_ward_effect):
		_ward_effect = AegisWardEffect.new()
		_ward_effect.name = "AegisWardFX"
		_player.add_child(_ward_effect)
	var scene_root: Node = _player.get_parent()
	if scene_root != null:
		var fb: CombatFeedback = scene_root.get_node_or_null("CombatFeedback") as CombatFeedback
		if fb != null and fb.get_vfx_hub() != null:
			fb.get_vfx_hub().spawn_glyphlux_circle(ElyndraVFXHub.GLYPHLUX_WARD, scene_root, _player.global_position, 1.35, 1.6)
			fb.get_vfx_hub().spawn_kroma(ElyndraVFXHub.KROMA_HEALING_WAVE, scene_root, _player.global_position, 0.85, Color(0.32, 0.92, 0.80))
	ward_state_changed.emit(true, _ward_timer)


func _on_player_damaged_during_ward(_info: DamageInfo) -> void:
	if _ward_timer > 0.0 and _ward_effect != null and is_instance_valid(_ward_effect):
		_ward_effect.pulse_hit_ripple()


func _clear_ward() -> void:
	_ward_timer = 0.0
	if _player != null and is_instance_valid(_player):
		var combat: PlayerCombatController = _player.get_combat_controller()
		if combat != null and combat.hurtbox != null:
			combat.hurtbox.external_damage_reduction = 0.0
	if _ward_effect != null and is_instance_valid(_ward_effect):
		_ward_effect.fade_and_free()
		_ward_effect = null
	ward_state_changed.emit(false, 0.0)


func _finish_cast() -> void:
	_is_casting = false
	_cast_released = false
	_cast_timer = 0.0
	_active_cast = null


func interrupt() -> void:
	if _is_casting:
		_finish_cast()


func _exit_tree() -> void:
	_clear_ward()
	_finish_cast()
