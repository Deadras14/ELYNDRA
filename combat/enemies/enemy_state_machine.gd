class_name EnemyStateMachine
extends Node

signal state_changed(old_state: String, new_state: String)

var _states: Dictionary = {}
var _current: EnemyState = null
var _enemy: EnemyBase = null
var _locked: bool = false


func setup(enemy_owner: EnemyBase, initial_state: String) -> void:
	_enemy = enemy_owner
	_states.clear()
	for child in get_children():
		if child is EnemyState:
			var st: EnemyState = child as EnemyState
			st.enemy = _enemy
			st.machine = self
			if st.state_id.is_empty():
				st.state_id = st.name
			_states[st.state_id] = st
	transition_to(initial_state)


func transition_to(target_id: String, force: bool = false) -> bool:
	if _locked and not force:
		return false
	if not _states.has(target_id):
		push_warning("EnemyStateMachine: unknown state '%s'" % target_id)
		return false
	var next_state: EnemyState = _states[target_id] as EnemyState
	if _current == next_state and not force:
		return false
	var old_id: String = _current.state_id if _current != null else ""
	if _current != null:
		_current.exit()
	_current = next_state
	_current.enter()
	state_changed.emit(old_id, target_id)
	return true


func lock() -> void:
	_locked = true


func is_locked() -> bool:
	return _locked


func get_current_state_name() -> String:
	return _current.state_id if _current != null else ""


func physics_step(delta: float) -> void:
	if _current != null:
		_current.physics_update(delta)
