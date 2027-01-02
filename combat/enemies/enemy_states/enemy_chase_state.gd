class_name EnemyChaseState
extends EnemyState

var _holding_spacing: bool = false
var _los_lost_timer: float = 0.0


func _init() -> void:
	state_id = "chase"
	name = "Chase"


func enter() -> void:
	_holding_spacing = false
	_los_lost_timer = 0.0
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
	var has_los: bool = enemy.has_line_of_sight_to_target()
	if has_los:
		_los_lost_timer = 0.0
		enemy.last_known_player_pos = target.global_position
		enemy.has_investigation_target = true
	else:
		_los_lost_timer += delta
		if _los_lost_timer >= 1.5 and enemy.memory_duration > 0.0:
			enemy.set_engaged(false)
			machine.transition_to("investigate")
			return
	if dist <= enemy.attack_range and has_los and enemy.is_attack_ready():
		if enemy.is_facing_target():
			machine.transition_to("telegraph")
			return
		enemy.stop_horizontal()
		enemy.face_position(target.global_position, delta)
		return

	# Hysteresis band prevents jitter and keeps the Scout from overlapping the player capsule
	var stop_dist: float = enemy.preferred_attack_distance
	var resume_dist: float = stop_dist + enemy.attack_range_hysteresis
	if _holding_spacing:
		if dist > resume_dist:
			_holding_spacing = false
			enemy.play_anim("ANIM_CHASE")
	else:
		if dist <= stop_dist:
			_holding_spacing = true
			enemy.play_anim("ANIM_IDLE")

	if _holding_spacing:
		enemy.stop_horizontal()
		enemy.face_position(target.global_position, delta)
	else:
		enemy.steer_toward(target.global_position, enemy.chase_speed, delta)
