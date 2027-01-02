class_name EnemyPatrolState
extends EnemyState


func _init() -> void:
	state_id = "patrol"
	name = "Patrol"


func enter() -> void:
	enemy.set_engaged(false)
	enemy.play_anim("ANIM_PATROL")


func physics_update(delta: float) -> void:
	if enemy.can_see_target(enemy.detection_range):
		machine.transition_to("detect")
		return
	if enemy.patrol_waypoints.is_empty():
		machine.transition_to("idle")
		return
	var wp: Vector3 = enemy.get_current_waypoint()
	var dist_xz: float = Vector2(wp.x - enemy.global_position.x, wp.z - enemy.global_position.z).length()
	if dist_xz <= 0.75:
		enemy.advance_waypoint()
		machine.transition_to("idle")
		return
	enemy.steer_toward(wp, enemy.patrol_speed, delta)
