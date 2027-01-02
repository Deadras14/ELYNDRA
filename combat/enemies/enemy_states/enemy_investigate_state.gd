class_name EnemyInvestigateState
extends EnemyState

## Moves to last known player / sound disturbance position, watching for threats.
## Transitions to "detect" if target is spotted, or "search" on arrival / timeout.

var _timeout: float = 0.0


func _init() -> void:
	state_id = "investigate"
	name = "Investigate"


func enter() -> void:
	_timeout = maxf(enemy.memory_duration, 1.0)
	enemy.set_engaged(false)
	enemy.play_anim("ANIM_PATROL", 0.10)


func physics_update(delta: float) -> void:
	if enemy.can_see_target(enemy.detection_range):
		machine.transition_to("detect")
		return

	_timeout = maxf(_timeout - delta, 0.0)
	var goal: Vector3 = enemy.get_investigation_point()
	var dist_xz: float = Vector2(goal.x - enemy.global_position.x, goal.z - enemy.global_position.z).length()

	if dist_xz <= 1.15 or _timeout <= 0.0:
		enemy.stop_horizontal()
		machine.transition_to("search")
		return

	enemy.steer_toward(goal, enemy.patrol_speed * 1.15, delta)
