class_name EnemyChaseState
extends EnemyState


func _init() -> void:
	state_id = "chase"
	name = "Chase"


func enter() -> void:
	enemy.set_engaged(true)
	enemy.play_anim("ANIM_CHASE")


func physics_update(delta: float) -> void:
	var target: Node3D = enemy.get_target()
	if target == null:
		enemy.set_engaged(false)
		machine.transition_to("idle")
		return
	var dist: float = enemy.distance_to_target()
	if dist > enemy.lose_aggro_range:
		enemy.set_engaged(false)
		machine.transition_to("patrol" if enemy.patrol_waypoints.size() > 0 else "idle")
		return
	if dist <= enemy.attack_range and enemy.has_line_of_sight_to_target() and enemy.is_attack_ready():
		machine.transition_to("telegraph")
		return
	enemy.steer_toward(target.global_position, enemy.chase_speed, delta)
