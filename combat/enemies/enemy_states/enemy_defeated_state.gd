class_name EnemyDefeatedState
extends EnemyState


func _init() -> void:
	state_id = "defeated"
	name = "Defeated"


func enter() -> void:
	enemy.play_anim("ANIM_DEFEATED", 0.06)
	enemy.disable_for_defeat()
