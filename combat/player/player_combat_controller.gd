class_name PlayerCombatController
extends Node

signal combat_state_changed(state_name: String)
signal attack_started(attack_id: String, combo_step: int)
signal hit_landed(target_owner: Node, info: DamageInfo, actual_damage: float)
signal block_changed(blocking: bool)
signal parry_succeeded(attacker: Node)
signal perfect_dodge_triggered(attacker: Node)
signal weapon_style_changed(style: WeaponStyleData)

enum State { IDLE, STARTUP, ACTIVE, RECOVERY, BLOCKING, DODGING, CHARGING }

@export var max_health := 100.0
@export var block_damage_reduction := 0.70
@export var dodge_iframe_duration := 0.20
@export var parry_window_duration := 0.24
@export var perfect_dodge_window := 0.22
@export var counter_window_duration := 1.25
@export var min_charge_time := 0.35
@export var max_charge_time := 1.25

var health: HealthComponent
var hurtbox: HurtboxComponent
var hitbox: HitboxComponent
var weapon_style: WeaponStyleData = WeaponStyleData.get_preset("sword")

var _player: Node3D
var _visual_root: Node3D
var _state: State = State.IDLE
var _state_timer := 0.0
var _combo_step := 0
var _combo_queued := false
var _current_attack: AttackDefinition = null
var _light_combo: Array[AttackDefinition] = []
var _heavy_attack: AttackDefinition
var _aerial_attack: AttackDefinition
var _counter_attack: AttackDefinition
var _block_held := false
var _debug_boxes := false
var _parry_timer := 0.0
var _perfect_dodge_timer := 0.0
var _counter_window_timer := 0.0
var _charge_elapsed := 0.0
var _aerial_used_this_jump := false


func setup(player_body: Node3D, visual_root: Node3D) -> void:
	_player = player_body
	_visual_root = visual_root
	_ensure_input_actions()
	_define_attacks()
	_build_components()


func _ensure_input_actions() -> void:
	_add_key_action("combat_light_attack", [KEY_J], MOUSE_BUTTON_LEFT)
	_add_key_action("combat_heavy_attack", [KEY_K])
	_add_key_action("combat_block", [KEY_Q])
	_add_key_action("combat_dodge", [KEY_CTRL, KEY_C])


func _add_key_action(action_name: String, keys: Array[int], mouse_btn: int = -1) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		if not _action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)
	if mouse_btn >= 0:
		var mb := InputEventMouseButton.new()
		mb.button_index = mouse_btn as MouseButton
		if not _action_has_event(action_name, mb):
			InputMap.action_add_event(action_name, mb)


func _action_has_event(action_name: String, target: InputEvent) -> bool:
	for e in InputMap.action_get_events(action_name):
		if e.is_match(target):
			return true
	return false


func _define_attacks() -> void:
	var dm: float = weapon_style.damage_multiplier if weapon_style != null else 1.0
	var sm: float = maxf(weapon_style.speed_multiplier if weapon_style != null else 1.0, 0.5)
	_light_combo = [
		AttackDefinition.make("light_1", 12.0 * dm, 0.10 / sm, 0.14 / sm, 0.22 / sm, 0.18 / sm, 0.46 / sm, 2.2, "light"),
		AttackDefinition.make("light_2", 15.0 * dm, 0.11 / sm, 0.14 / sm, 0.24 / sm, 0.18 / sm, 0.48 / sm, 2.6, "light"),
		AttackDefinition.make("light_3", 22.0 * dm, 0.14 / sm, 0.18 / sm, 0.34 / sm, 0.0, 0.0, 4.5, "light_finisher"),
	]
	_heavy_attack = AttackDefinition.make("heavy_1", 34.0 * dm, 0.30 / sm, 0.20 / sm, 0.42 / sm, 0.0, 0.0, 6.2, "heavy")
	_aerial_attack = AttackDefinition.make("aerial_1", 24.0 * dm, 0.14 / sm, 0.20 / sm, 0.28 / sm, 0.0, 0.0, 4.0, "aerial")
	_counter_attack = AttackDefinition.make("counter_1", 38.0 * dm, 0.09 / sm, 0.18 / sm, 0.28 / sm, 0.0, 0.0, 6.8, "counter")


func set_weapon_style(style_id: String) -> WeaponStyleData:
	weapon_style = WeaponStyleData.get_preset(style_id)
	_define_attacks()
	if hurtbox != null:
		hurtbox.block_reduction = weapon_style.block_effectiveness
	weapon_style_changed.emit(weapon_style)
	return weapon_style


func _build_components() -> void:
	health = HealthComponent.new()
	health.name = "PlayerHealth"
	health.max_health = max_health
	_player.add_child(health)

	hurtbox = HurtboxComponent.new()
	hurtbox.name = "PlayerHurtbox"
	hurtbox.team = "player"
	hurtbox.owner_node = _player
	hurtbox.health_component = health
	hurtbox.block_reduction = block_damage_reduction
	var hb_col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.75
	hb_col.shape = cap
	hb_col.position = Vector3(0.0, 0.875, 0.0)
	hurtbox.add_child(hb_col)
	hurtbox.parried.connect(_on_hurtbox_parried)
	hurtbox.perfect_dodged.connect(_on_hurtbox_perfect_dodged)
	_player.add_child(hurtbox)

	hitbox = HitboxComponent.new()
	hitbox.name = "PlayerMeleeHitbox"
	hitbox.team = "player"
	hitbox.owner_node = _player
	var hit_col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.4, 1.8)
	hit_col.shape = box
	hit_col.position = Vector3(0.0, 0.95, 1.05)
	hitbox.add_child(hit_col)
	hitbox.target_hit.connect(_on_hitbox_target_hit)
	_visual_root.add_child(hitbox)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		set_block_held(false)


func _physics_process(delta: float) -> void:
	if _parry_timer > 0.0:
		_parry_timer = maxf(_parry_timer - delta, 0.0)
		if hurtbox != null:
			hurtbox.is_parrying = _parry_timer > 0.0
	if _perfect_dodge_timer > 0.0:
		_perfect_dodge_timer = maxf(_perfect_dodge_timer - delta, 0.0)
		if hurtbox != null:
			hurtbox.perfect_dodge_active = _perfect_dodge_timer > 0.0
	if _counter_window_timer > 0.0:
		_counter_window_timer = maxf(_counter_window_timer - delta, 0.0)

	if _state == State.CHARGING:
		_charge_elapsed = minf(_charge_elapsed + delta, max_charge_time)
		return

	if _current_attack == null:
		if _state == State.DODGING:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_set_state(State.IDLE)
		return

	_state_timer += delta
	var s_end := _current_attack.startup_time
	var a_end := s_end + _current_attack.active_time
	var t_end := _current_attack.total_duration()

	if _state == State.STARTUP and _state_timer >= s_end:
		_set_state(State.ACTIVE)
		var forward := _visual_root.global_basis.z.normalized()
		var info := DamageInfo.create(
			_current_attack.damage,
			_current_attack.attack_id,
			_player,
			_current_attack.category,
			forward * _current_attack.knockback_strength
		)
		hitbox.activate(info)
	elif _state == State.ACTIVE and _state_timer >= a_end:
		hitbox.deactivate()
		_set_state(State.RECOVERY)
	elif _state == State.RECOVERY and _state_timer >= t_end:
		var chain := _combo_queued and _combo_step < _light_combo.size() - 1 and _current_attack.category == "light"
		if chain:
			_start_attack(_light_combo[_combo_step + 1], _combo_step + 1)
		else:
			_end_attack()
			if _block_held:
				_enter_block()


func request_light_attack() -> bool:
	if _state == State.IDLE or _state == State.BLOCKING:
		if _state == State.BLOCKING:
			_exit_block()
		if _counter_window_timer > 0.0 and _counter_attack != null:
			_counter_window_timer = 0.0
			_start_attack(_counter_attack, 0)
			return true
		_start_attack(_light_combo[0], 0)
		return true
	if _current_attack != null and _current_attack.category == "light" and _combo_step < _light_combo.size() - 1:
		if _state_timer >= _current_attack.combo_window_start and _state_timer <= _current_attack.combo_window_end:
			_combo_queued = true
			return true
	return false


func request_aerial_attack() -> bool:
	if _aerial_used_this_jump or _aerial_attack == null:
		return false
	if _state != State.IDLE:
		return false
	_aerial_used_this_jump = true
	_start_attack(_aerial_attack, 0)
	return true


func notify_grounded() -> void:
	_aerial_used_this_jump = false


func begin_charge_attack() -> bool:
	if _state != State.IDLE:
		return false
	_charge_elapsed = 0.0
	_set_state(State.CHARGING)
	return true


func release_charge_attack() -> bool:
	if _state != State.CHARGING:
		return false
	var ratio: float = clampf((_charge_elapsed - min_charge_time) / maxf(max_charge_time - min_charge_time, 0.1), 0.0, 1.0)
	var scale_mult: float = lerpf(1.2, 2.0, ratio)
	var stam: StaminaComponent = _player.get_stamina_component() if (_player != null and _player.has_method("get_stamina_component")) else null
	if stam != null and weapon_style != null and not stam.consume(weapon_style.charge_stamina_cost):
		cancel_charge()
		return false
	var charged_def: AttackDefinition = AttackDefinition.make(
		"heavy_1",
		_heavy_attack.damage * scale_mult,
		_heavy_attack.startup_time * 0.85,
		_heavy_attack.active_time,
		_heavy_attack.recovery_time,
		0.0, 0.0,
		_heavy_attack.knockback_strength * scale_mult,
		"charged"
	)
	_charge_elapsed = 0.0
	_start_attack(charged_def, 0)
	return true


func cancel_charge() -> void:
	if _state == State.CHARGING:
		_charge_elapsed = 0.0
		_set_state(State.IDLE)


func get_charge_ratio() -> float:
	if _state != State.CHARGING:
		return 0.0
	return clampf(_charge_elapsed / maxf(max_charge_time, 0.1), 0.0, 1.0)


func is_counter_ready() -> bool:
	return _counter_window_timer > 0.0


func request_parry() -> bool:
	if _state != State.IDLE and _state != State.BLOCKING:
		return false
	if weapon_style != null and not weapon_style.can_block:
		return false
	_parry_timer = weapon_style.parry_window if weapon_style != null else parry_window_duration
	if hurtbox != null:
		hurtbox.is_parrying = true
	return true


func _on_hurtbox_parried(info: DamageInfo) -> void:
	_parry_timer = 0.0
	if hurtbox != null:
		hurtbox.is_parrying = false
	_counter_window_timer = counter_window_duration
	parry_succeeded.emit(info.source)


func _on_hurtbox_perfect_dodged(info: DamageInfo) -> void:
	_perfect_dodge_timer = 0.0
	if hurtbox != null:
		hurtbox.perfect_dodge_active = false
	_counter_window_timer = counter_window_duration
	var stam: StaminaComponent = _player.get_stamina_component() if (_player != null and _player.has_method("get_stamina_component")) else null
	if stam != null:
		stam.current_stamina = minf(stam.current_stamina + 15.0, stam.max_stamina)
		stam.stamina_changed.emit(stam.current_stamina, stam.max_stamina)
	perfect_dodge_triggered.emit(info.source)


func request_heavy_attack() -> bool:
	if _state == State.IDLE or _state == State.BLOCKING:
		if _state == State.BLOCKING:
			_exit_block()
		_start_attack(_heavy_attack, 0)
		return true
	return false


func set_block_held(held: bool) -> void:
	_block_held = held
	if held:
		if _state == State.IDLE:
			_enter_block()
	else:
		if _state == State.BLOCKING:
			_exit_block()


func notify_dodge_started(duration: float) -> void:
	if _state == State.CHARGING:
		cancel_charge()
	if _current_attack != null:
		_end_attack()
	if _state == State.BLOCKING:
		_exit_block()
	if health != null:
		health.set_invulnerable_for(dodge_iframe_duration)
	_perfect_dodge_timer = perfect_dodge_window
	if hurtbox != null:
		hurtbox.perfect_dodge_active = true
	_state_timer = duration
	_set_state(State.DODGING)


func notify_dodge_ended() -> void:
	if _state == State.DODGING:
		_state_timer = 0.0
		_set_state(State.IDLE)


func interrupt() -> void:
	if _state == State.CHARGING:
		cancel_charge()
	if _current_attack != null:
		_end_attack()
	if _state == State.BLOCKING:
		_exit_block()
	if _state == State.DODGING:
		_state_timer = 0.0
		if health != null:
			health.is_invulnerable = false
		_set_state(State.IDLE)
	_parry_timer = 0.0
	_perfect_dodge_timer = 0.0
	if hurtbox != null:
		hurtbox.is_parrying = false
		hurtbox.perfect_dodge_active = false


func is_movement_restricted() -> bool:
	return _state == State.STARTUP or _state == State.ACTIVE or _state == State.RECOVERY or _state == State.CHARGING


func is_blocking() -> bool:
	return _state == State.BLOCKING


func get_state_name() -> String:
	return State.keys()[_state]


func set_debug_visible(enabled: bool) -> void:
	_debug_boxes = enabled
	if hurtbox != null:
		hurtbox.set_debug_visible(enabled)
	if hitbox != null:
		hitbox.set_debug_visible(enabled)


func _start_attack(def: AttackDefinition, step_idx: int) -> void:
	_current_attack = def
	_combo_step = step_idx
	_combo_queued = false
	_state_timer = 0.0
	_set_state(State.STARTUP)
	attack_started.emit(def.attack_id, step_idx)


func _end_attack() -> void:
	if hitbox != null:
		hitbox.deactivate()
	_current_attack = null
	_combo_queued = false
	_combo_step = 0
	_state_timer = 0.0
	_set_state(State.IDLE)


func _enter_block() -> void:
	if hurtbox != null:
		hurtbox.is_blocking = true
	_set_state(State.BLOCKING)
	block_changed.emit(true)


func _exit_block() -> void:
	if hurtbox != null:
		hurtbox.is_blocking = false
	_set_state(State.IDLE)
	block_changed.emit(false)


func _set_state(next: State) -> void:
	if _state == next:
		return
	_state = next
	combat_state_changed.emit(State.keys()[_state])


func _on_hitbox_target_hit(target_hb: HurtboxComponent, info: DamageInfo, actual_damage: float) -> void:
	hit_landed.emit(target_hb.owner_node, info, actual_damage)
