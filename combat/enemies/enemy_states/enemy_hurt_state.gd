class_name EnemyHurtState
extends EnemyState

var _timer: float = 0.0


func _init() -> void:
	state_id = "hurt"
	name = "Hurt"


func enter() -> void:
	_timer = enemy.hurt_duration
	enemy.deactivate_melee_hitbox()
	enemy.stop_horizontal()
	enemy.play_anim("ANIM_HURT", 0.04)


func physics_update(delta: float) -> void:
	enemy.stop_horizontal()
	_timer = maxf(_timer - delta, 0.0)
	if _timer <= 0.0:
		if enemy.get_target() != null and enemy.distance_to_target() <= enemy.lose_aggro_range:
			machine.transition_to("chase")
		else:
			enemy.set_engaged(false)
			machine.transition_to("patrol" if enemy.patrol_waypoints.size() > 0 else "idle")
