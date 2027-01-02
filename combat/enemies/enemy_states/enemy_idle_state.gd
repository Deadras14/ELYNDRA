class_name EnemyIdleState
extends EnemyState

var _wait_timer: float = 0.0


func _init() -> void:
	state_id = "idle"
	name = "Idle"


func enter() -> void:
	_wait_timer = 1.6
	enemy.stop_horizontal()
	enemy.play_anim("ANIM_IDLE")


func physics_update(delta: float) -> void:
	enemy.stop_horizontal()
	if enemy.can_see_target(enemy.detection_range):
		machine.transition_to("detect")
		return
	if enemy.patrol_waypoints.size() > 0:
		_wait_timer = maxf(_wait_timer - delta, 0.0)
		if _wait_timer <= 0.0:
			machine.transition_to("patrol")
