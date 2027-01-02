class_name EnemyRetreatState
extends EnemyState

## Tactical retreat state triggered when low-HP skirmisher/scout profiles disengage briefly.

var _timer: float = 0.0


func _init() -> void:
	state_id = "retreat"
	name = "Retreat"


func enter() -> void:
	_timer = maxf(enemy.retreat_duration, 1.6)
	enemy.deactivate_melee_hitbox()
	enemy.play_anim("ANIM_CHASE", 0.10)


func physics_update(delta: float) -> void:
	_timer = maxf(_timer - delta, 0.0)
	var retreat_goal: Vector3 = enemy.get_retreat_goal()
	var dist_to_goal: float = Vector2(retreat_goal.x - enemy.global_position.x, retreat_goal.z - enemy.global_position.z).length()

	if _timer <= 0.0 or dist_to_goal <= 1.5:
		enemy.stop_horizontal()
		enemy.set_engaged(false)
		machine.transition_to("patrol" if enemy.patrol_waypoints.size() > 0 else "idle")
		return

	enemy.steer_toward(retreat_goal, enemy.chase_speed * 0.92, delta)
