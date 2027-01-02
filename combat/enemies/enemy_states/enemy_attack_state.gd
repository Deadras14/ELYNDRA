class_name EnemyAttackState
extends EnemyState

var _timer: float = 0.0


func _init() -> void:
	state_id = "attack"
	name = "Attack"


func enter() -> void:
	_timer = enemy.attack_active_duration
	enemy.stop_horizontal()
	enemy.play_anim("ANIM_ATTACK", 0.05)
	if enemy.has_line_of_sight_to_target():
		enemy.activate_melee_hitbox()


func exit() -> void:
	enemy.deactivate_melee_hitbox()


func physics_update(delta: float) -> void:
	enemy.stop_horizontal()
	_timer = maxf(_timer - delta, 0.0)
	if _timer <= 0.0:
		enemy.deactivate_melee_hitbox()
		enemy.start_attack_cooldown()
		machine.transition_to("recovery")
