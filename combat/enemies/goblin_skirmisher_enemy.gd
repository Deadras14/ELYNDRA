class_name GoblinSkirmisherEnemy
extends EnemyBase

## Goblin Skirmisher — Fast agile melee skirmisher using native GoblinSkirmisher.scn (24 bones, 110 clips).
## Strips authored Hips X/Z root motion so CharacterBody3D remains single movement authority.

func _init() -> void:
	enemy_name = "Goblin Skirmisher"
	model_path = "res://assets/enemies/goblin_skirmisher/GoblinSkirmisher.scn"
	max_health = 65.0
	detection_range = 12.0
	lose_aggro_range = 18.0
	attack_range = 2.1
	preferred_attack_distance = 1.65
	patrol_speed = 2.6
	chase_speed = 5.4
	attack_damage = 11.0
	attack_cooldown = 0.95
	telegraph_duration = 0.50
	body_radius = 0.36
	body_height = 1.38
	hitbox_size = Vector3(1.25, 1.15, 1.75)
	strip_hips_root_motion = true
	anim_map = {
		"ANIM_IDLE": "A000_Idle",
		"ANIM_PATROL": "A-02_Walking",
		"ANIM_CHASE": "A-01_Running",
		"ANIM_ALERT": "A002_Alert",
		"ANIM_TELEGRAPH": "A051_Shouting_Angrily",
		"ANIM_ATTACK": "A219_Right_hand_Sword_Slash",
		"ANIM_HURT": "A178_Hit_Reaction",
		"ANIM_DEFEATED": "A008_Dead",
	}
