class_name EnemyDetectState
extends EnemyState

var _timer: float = 0.0


func _init() -> void:
	state_id = "detect"
	name = "Detect"


func enter() -> void:
	_timer = enemy.detect_duration
	enemy.set_engaged(true)
	enemy.stop_horizontal()
	enemy.play_anim("ANIM_ALERT", 0.06)


func physics_update(delta: float) -> void:
	var target: Node3D = enemy.get_target()
	if target != null:
		enemy.face_position(target.global_position, delta)
	enemy.stop_horizontal()
	_timer = maxf(_timer - delta, 0.0)
	if _timer <= 0.0:
		if target != null and enemy.distance_to_target() <= enemy.lose_aggro_range:
			machine.transition_to("chase")
		else:
			enemy.set_engaged(false)
			machine.transition_to("patrol" if enemy.patrol_waypoints.size() > 0 else "idle")
