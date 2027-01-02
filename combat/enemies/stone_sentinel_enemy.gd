class_name StoneSentinelEnemy
extends EnemyBase

## Stone Sentinel — Heavy ruin guardian using native StoneSentinel.scn (24 bones, fixed stone fists).
## Triggers KromaFX3D earth_rock_burst on melee slam impacts.

func _init() -> void:
	enemy_name = "Stone Sentinel"
	model_path = "res://assets/enemies/stone_sentinel/StoneSentinel.scn"
	max_health = 165.0
	detection_range = 10.5
	lose_aggro_range = 15.0
	territory_radius = 14.0
	region_name = "Ancient Ruins"
	attack_range = 3.0
	preferred_attack_distance = 2.4
	patrol_speed = 1.65
	chase_speed = 3.25
	attack_damage = 22.0
	attack_knockback = 5.5
	telegraph_duration = 0.80
	attack_cooldown = 1.55
	hurt_cooldown = 1.15
	model_scale = 1.15
	body_radius = 0.72
	body_height = 2.65
	hitbox_size = Vector3(2.3, 1.9, 2.8)
	strip_hips_root_motion = true
	anim_map = {
		"ANIM_IDLE": "A000_Idle",
		"ANIM_PATROL": "A030_Casual_Walk",
		"ANIM_CHASE": "A115_Quick_Walk",
		"ANIM_ALERT": "A002_Alert",
		"ANIM_TELEGRAPH": "A376_Punch_Pose",
		"ANIM_ATTACK": "A214_Punch_Forward_with_Both_Fists",
		"ANIM_HURT": "A178_Hit_Reaction",
		"ANIM_DEFEATED": "A031_Catching_Breath",
	}


func activate_melee_hitbox() -> void:
	super.activate_melee_hitbox()
	var parent_node: Node = get_parent()
	if parent_node != null:
		var fb: CombatFeedback = parent_node.get_node_or_null("CombatFeedback") as CombatFeedback
		if fb != null and fb.get_vfx_hub() != null and _visual_root != null:
			var impact_pos: Vector3 = global_position + _visual_root.global_basis.z.normalized() * 1.4
			fb.get_vfx_hub().spawn_kroma(ElyndraVFXHub.KROMA_ROCK_BURST, parent_node, impact_pos, 0.80)
