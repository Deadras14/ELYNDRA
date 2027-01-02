class_name PlayerCombatController
extends Node

signal combat_state_changed(state_name: String)
signal attack_started(attack_id: String, combo_step: int)
signal hit_landed(target_owner: Node, info: DamageInfo, actual_damage: float)
signal block_changed(blocking: bool)

enum State { IDLE, STARTUP, ACTIVE, RECOVERY, BLOCKING, DODGING }

@export var max_health := 100.0
@export var block_damage_reduction := 0.70
@export var dodge_iframe_duration := 0.20

var health: HealthComponent
var hurtbox: HurtboxComponent
var hitbox: HitboxComponent

var _player: Node3D
var _visual_root: Node3D
var _state: State = State.IDLE
var _state_timer := 0.0
var _combo_step := 0
var _combo_queued := false
var _current_attack: AttackDefinition = null
var _light_combo: Array[AttackDefinition] = []
var _heavy_attack: AttackDefinition
var _block_held := false
var _debug_boxes := false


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
	_light_combo = [
		AttackDefinition.make("light_1", 12.0, 0.10, 0.14, 0.22, 0.18, 0.46, 2.2, "light"),
		AttackDefinition.make("light_2", 15.0, 0.11, 0.14, 0.24, 0.18, 0.48, 2.6, "light"),
		AttackDefinition.make("light_3", 22.0, 0.14, 0.18, 0.34, 0.0, 0.0, 4.5, "light_finisher"),
	]
	_heavy_attack = AttackDefinition.make("heavy_1", 34.0, 0.30, 0.20, 0.42, 0.0, 0.0, 6.2, "heavy")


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
		_start_attack(_light_combo[0], 0)
		return true
	if _current_attack != null and _current_attack.category == "light" and _combo_step < _light_combo.size() - 1:
		if _state_timer >= _current_attack.combo_window_start and _state_timer <= _current_attack.combo_window_end:
			_combo_queued = true
			return true
	return false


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
	if _current_attack != null:
		_end_attack()
	if _state == State.BLOCKING:
		_exit_block()
	if health != null:
		health.set_invulnerable_for(dodge_iframe_duration)
	_state_timer = duration
	_set_state(State.DODGING)


func notify_dodge_ended() -> void:
	if _state == State.DODGING:
		_state_timer = 0.0
		_set_state(State.IDLE)


func interrupt() -> void:
	if _current_attack != null:
		_end_attack()
	if _state == State.BLOCKING:
		_exit_block()
	if _state == State.DODGING:
		_state_timer = 0.0
		if health != null:
			health.is_invulnerable = false
		_set_state(State.IDLE)


func is_movement_restricted() -> bool:
	return _state == State.STARTUP or _state == State.ACTIVE or _state == State.RECOVERY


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
