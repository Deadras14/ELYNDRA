class_name EnemyRecoveryState
extends EnemyState

var _timer: float = 0.0


func _init() -> void:
	state_id = "recovery"
	name = "Recovery"


func enter() -> void:
	_timer = enemy.recovery_duration
	enemy.stop_horizontal()
	enemy.deactivate_melee_hitbox()
	enemy.play_anim("ANIM_IDLE", 0.16)


func physics_update(delta: float) -> void:
	enemy.stop_horizontal()
	_timer = maxf(_timer - delta, 0.0)
	if _timer <= 0.0:
		if enemy.distance_to_target() <= enemy.lose_aggro_range:
			machine.transition_to("chase")
		else:
			enemy.set_engaged(false)
			machine.transition_to("patrol" if enemy.patrol_waypoints.size() > 0 else "idle")
