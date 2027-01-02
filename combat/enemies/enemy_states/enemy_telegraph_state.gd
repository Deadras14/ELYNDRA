class_name EnemyTelegraphState
extends EnemyState

var _timer: float = 0.0


func _init() -> void:
	state_id = "telegraph"
	name = "Telegraph"


func enter() -> void:
	_timer = enemy.telegraph_duration
	enemy.stop_horizontal()
	enemy.deactivate_melee_hitbox()
	enemy.play_anim("ANIM_TELEGRAPH", 0.08)


func physics_update(delta: float) -> void:
	var target: Node3D = enemy.get_target()
	if target == null:
		enemy.stop_horizontal()
		machine.transition_to("patrol" if enemy.patrol_waypoints.size() > 0 else "idle")
		return
	var cancel_dist: float = enemy.attack_range * enemy.telegraph_cancel_distance_mult
	if enemy.distance_to_target() > cancel_dist:
		enemy.stop_horizontal()
		machine.transition_to("chase")
		return
	enemy.face_position(target.global_position, delta)
	enemy.stop_horizontal()
	_timer = maxf(_timer - delta, 0.0)
	if _timer <= 0.0:
		machine.transition_to("attack")
