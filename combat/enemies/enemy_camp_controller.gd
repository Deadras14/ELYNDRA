class_name EnemyCampController
extends Node3D

## Phase 11 Enemy Camp & Group Coordinator.
## Manages a bounded enemy camp's roster, non-omniscient group alert propagation,
## camp completion state, persistent rewards, and QuestManager event integration.

signal camp_alerted(camp_id: String, alert_pos: Vector3)
signal camp_cleared(camp_id: String, camp_name: String)

@export var camp_id: String = "camp_sunleaf_raiders"
@export var camp_name: String = "Sunleaf Raider Camp"
@export var territory_radius: float = 16.0
@export var group_alert_radius: float = 14.0
@export var reward_exp: int = 60
@export var reward_gold: int = 35

var _members: Array[EnemyBase] = []
var _cleared: bool = false
var _alerted: bool = false


func _ready() -> void:
	add_to_group("enemy_camps")
	var store: Node = get_tree().root.get_node_or_null("CharacterStore")
	if store != null and store.has_method("is_camp_cleared"):
		_cleared = bool(store.call("is_camp_cleared", camp_id))


func is_cleared() -> bool:
	return _cleared


func is_alerted() -> bool:
	return _alerted


func register_enemy(enemy: EnemyBase) -> void:
	if enemy == null or _members.has(enemy):
		return
	_members.append(enemy)
	enemy.camp_id = camp_id
	enemy.territory_radius = maxf(enemy.territory_radius, territory_radius)
	enemy.group_alert_radius = maxf(enemy.group_alert_radius, group_alert_radius)
	if not enemy.engaged_changed.is_connected(_on_member_engaged_changed):
		enemy.engaged_changed.connect(_on_member_engaged_changed.bind(enemy))
	if not enemy.defeated.is_connected(_on_member_defeated):
		enemy.defeated.connect(_on_member_defeated)


func get_members() -> Array[EnemyBase]:
	var valid: Array[EnemyBase] = []
	for e in _members:
		if is_instance_valid(e):
			valid.append(e)
	return valid


func get_alive_count() -> int:
	var alive: int = 0
	for e in _members:
		if is_instance_valid(e) and not e.is_defeated():
			alive += 1
	return alive


func _on_member_engaged_changed(is_engaged: bool, source_enemy: EnemyBase) -> void:
	if not is_engaged or _cleared or source_enemy == null or not is_instance_valid(source_enemy):
		return
	var alert_pos: Vector3 = source_enemy.last_known_player_pos
	if alert_pos == Vector3.ZERO:
		alert_pos = source_enemy.global_position
	var newly_alerted: int = 0
	for ally in _members:
		if not is_instance_valid(ally) or ally == source_enemy or ally.is_defeated() or ally.is_engaged():
			continue
		if source_enemy.global_position.distance_to(ally.global_position) <= group_alert_radius:
			if ally.receive_group_alert(alert_pos, source_enemy):
				newly_alerted += 1
	if not _alerted or newly_alerted > 0:
		_alerted = true
		camp_alerted.emit(camp_id, alert_pos)


func _on_member_defeated(_enemy: EnemyBase) -> void:
	if _cleared:
		return
	if get_alive_count() > 0:
		return
	_cleared = true
	_alerted = false
	var store: Node = get_tree().root.get_node_or_null("CharacterStore") if is_inside_tree() else null
	var first_clear: bool = true
	if store != null and store.has_method("mark_camp_cleared"):
		first_clear = bool(store.call("mark_camp_cleared", camp_id))
	if first_clear and store != null and store.has_method("grant_rewards"):
		store.call("grant_rewards", reward_exp, reward_gold)
	var qm: Node = get_tree().root.get_node_or_null("QuestManager") if is_inside_tree() else null
	if qm != null and qm.has_method("notify_event"):
		qm.call("notify_event", "camp_cleared", camp_id, 1)
	camp_cleared.emit(camp_id, camp_name)


func get_camp_debug_info() -> Dictionary:
	return {
		"camp_id": camp_id,
		"camp_name": camp_name,
		"total_members": get_members().size(),
		"alive_count": get_alive_count(),
		"is_alerted": _alerted,
		"is_cleared": _cleared,
		"territory_radius": territory_radius,
		"group_alert_radius": group_alert_radius,
	}
