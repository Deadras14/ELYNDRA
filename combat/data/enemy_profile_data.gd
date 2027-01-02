class_name EnemyProfileData
extends Resource

## Reusable Phase 11 Enemy AI & Encounter Profile Resource.
## Configures perception, memory, tactical defense, retreat, group alerts, and difficulty tiers.

const TIER_STANDARD: String = "Standard"
const TIER_VETERAN: String = "Veteran"
const TIER_ELITE: String = "Elite"
const TIER_CHAMPION: String = "Champion"

@export var enemy_id: String = "forest_scout"
@export var category: String = "scout" # scout, skirmisher, guardian, creature, boss
@export var difficulty_tier: String = TIER_STANDARD
@export var aggression_level: float = 0.75 # 0.0 passive .. 1.0 relentless

# Perception
@export var vision_fov_degrees: float = 140.0
@export var proximity_sense_radius: float = 2.8
@export var hearing_radius: float = 10.0
@export var crouch_detection_mult: float = 0.55

# Memory & Investigation
@export var memory_duration: float = 5.5
@export var search_duration: float = 4.0
@export var search_radius: float = 4.0

# Tactical Defense & Retreat
@export var block_chance: float = 0.15
@export var block_duration: float = 0.75
@export var block_cooldown: float = 4.5
@export var retreat_hp_ratio: float = 0.0 # >0 enables tactical retreat below HP ratio
@export var retreat_duration: float = 2.4

# Group & Persistence
@export var group_alert_radius: float = 12.0
@export var is_unique: bool = false
@export var unique_id: String = ""
@export var respawn_seconds: float = 0.0
@export var reward_exp: int = 25
@export var reward_gold: int = 12


static func get_tier_multipliers(tier: String) -> Dictionary:
	match tier:
		TIER_VETERAN:
			return {
				"hp": 1.25,
				"damage": 1.15,
				"detection": 1.10,
				"cooldown": 0.92,
				"block_bonus": 0.08,
			}
		TIER_ELITE:
			return {
				"hp": 1.60,
				"damage": 1.30,
				"detection": 1.18,
				"cooldown": 0.85,
				"block_bonus": 0.15,
			}
		TIER_CHAMPION:
			return {
				"hp": 2.20,
				"damage": 1.50,
				"detection": 1.25,
				"cooldown": 0.78,
				"block_bonus": 0.25,
			}
		_:
			return {
				"hp": 1.0,
				"damage": 1.0,
				"detection": 1.0,
				"cooldown": 1.0,
				"block_bonus": 0.0,
			}


static func create_preset(preset_id: String, tier: String = TIER_STANDARD, unique_override: String = "") -> EnemyProfileData:
	var p := EnemyProfileData.new()
	p.enemy_id = preset_id
	p.difficulty_tier = tier
	if not unique_override.is_empty():
		p.is_unique = true
		p.unique_id = unique_override

	match preset_id:
		"goblin_skirmisher":
			p.category = "skirmisher"
			p.aggression_level = 0.85
			p.vision_fov_degrees = 145.0
			p.hearing_radius = 11.5
			p.crouch_detection_mult = 0.55
			p.memory_duration = 5.0
			p.search_duration = 3.6
			p.block_chance = 0.12
			p.retreat_hp_ratio = 0.24
			p.group_alert_radius = 13.5
			p.reward_exp = 24
			p.reward_gold = 14
		"stone_sentinel":
			p.category = "guardian"
			p.aggression_level = 0.65
			p.vision_fov_degrees = 120.0
			p.hearing_radius = 8.5
			p.crouch_detection_mult = 0.65
			p.memory_duration = 6.5
			p.search_duration = 4.5
			p.block_chance = 0.35
			p.block_duration = 1.05
			p.block_cooldown = 4.0
			p.retreat_hp_ratio = 0.0
			p.group_alert_radius = 10.0
			p.reward_exp = 55
			p.reward_gold = 30
		"blue_slime":
			p.category = "creature"
			p.aggression_level = 0.55
			p.vision_fov_degrees = 175.0
			p.hearing_radius = 7.5
			p.crouch_detection_mult = 0.60
			p.memory_duration = 3.5
			p.search_duration = 2.6
			p.block_chance = 0.0
			p.retreat_hp_ratio = 0.0
			p.group_alert_radius = 9.0
			p.reward_exp = 16
			p.reward_gold = 8
		_:
			# forest_scout default
			p.category = "scout"
			p.aggression_level = 0.78
			p.vision_fov_degrees = 140.0
			p.hearing_radius = 11.0
			p.crouch_detection_mult = 0.55
			p.memory_duration = 5.5
			p.search_duration = 4.0
			p.block_chance = 0.18
			p.retreat_hp_ratio = 0.20
			p.group_alert_radius = 12.5
			p.reward_exp = 30
			p.reward_gold = 16

	return p
