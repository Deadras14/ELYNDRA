class_name RoyalGuardController
extends Node

## Phase 5 Dedicated Royal Guard Security Controller.
## Keeps Royal Guards patrolling castle entrances, throne room, and corridors,
## protecting the Queen and reacting to hostile enemies while strictly staying
## within the assigned Castle Security Perimeter.

signal guard_state_changed(guard_id: String, new_state: String)

const STATE_IDLE: String = "ROYAL_GUARD_IDLE"
const STATE_PATROL: String = "ROYAL_GUARD_PATROL"
const STATE_ALERT: String = "ROYAL_GUARD_ALERT"
const STATE_COMBAT: String = "ROYAL_GUARD_COMBAT"
const STATE_INTERACT: String = "ROYAL_GUARD_INTERACT"

var guard_npc: QuestNPC = null
var castle_center_xz: Vector2 = Vector2(2.0, 32.5)
var security_radius: float = 14.5
var threat_detect_radius: float = 11.0
var guard_state: String = STATE_PATROL
var _alert_timer: float = 0.0


func setup(npc: QuestNPC, center_xz: Vector2, sec_radius: float = 14.5) -> void:
	guard_npc = npc
	castle_center_xz = center_xz
	security_radius = sec_radius
	if guard_npc != null:
		guard_npc.residence_locked = true
		guard_npc.wander_radius = 0.0
	_set_guard_state(STATE_PATROL)


func _process(delta: float) -> void:
	if guard_npc == null or not is_instance_valid(guard_npc) or not is_inside_tree():
		return

	# Enforce castle security perimeter (Royal Guards never abandon the castle)
	var g_xz := Vector2(guard_npc.global_position.x, guard_npc.global_position.z)
	if g_xz.distance_to(castle_center_xz) > security_radius:
		guard_npc._move_target_xz = guard_npc.profile.home_pos if guard_npc.profile != null else castle_center_xz
		guard_npc._has_move_target = true
		guard_npc._set_state("NPC_RETURNING_HOME")
		_set_guard_state(STATE_PATROL)
		return

	# Scan for hostile enemies threatening the Royal Castle or Queen
	var nearest_enemy: Node3D = _find_nearby_hostile()
	if nearest_enemy != null:
		var dist: float = guard_npc.global_position.distance_to(nearest_enemy.global_position)
		if dist <= 4.2:
			_set_guard_state(STATE_COMBAT)
		else:
			_set_guard_state(STATE_ALERT)
		_alert_timer = 3.0
		var to_e := Vector2(nearest_enemy.global_position.x - guard_npc.global_position.x, nearest_enemy.global_position.z - guard_npc.global_position.z)
		if to_e.length() > 0.1:
			guard_npc.rotation.y = lerp_angle(guard_npc.rotation.y, atan2(to_e.x, to_e.y), clampf(delta * 8.0, 0.0, 1.0))
	elif _alert_timer > 0.0:
		_alert_timer = maxf(_alert_timer - delta, 0.0)
		if _alert_timer <= 0.0:
			_set_guard_state(STATE_PATROL)
	elif guard_npc.behavior_state == "NPC_TALKING":
		_set_guard_state(STATE_INTERACT)
	elif guard_npc.get_horizontal_speed() > 0.12:
		_set_guard_state(STATE_PATROL)
	else:
		_set_guard_state(STATE_IDLE)


func _find_nearby_hostile() -> Node3D:
	var best: Node3D = null
	var best_d: float = threat_detect_radius
	for n in get_tree().get_nodes_in_group("enemies"):
		if not (n is Node3D):
			continue
		if n.has_method("is_defeated") and bool(n.call("is_defeated")):
			continue
		var en: Node3D = n as Node3D
		var d: float = guard_npc.global_position.distance_to(en.global_position)
		if d < best_d:
			best_d = d
			best = en
	return best


func _set_guard_state(next_st: String) -> void:
	if guard_state != next_st:
		guard_state = next_st
		guard_state_changed.emit(guard_npc.npc_id if guard_npc != null else "", guard_state)
