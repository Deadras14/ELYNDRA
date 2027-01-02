class_name QuestDefinition
extends Resource

## ELYNDRA Phase 8 — Data-Driven Quest Definition Resource

@export var quest_id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
@export var category: String = "Main" # Main, Side, Hidden, Dungeon, Shrine, WorldEvent, Collection
@export var quest_giver: String = "Elder Rowan"
@export var location_label: String = "The Verdant Reach"
@export var prerequisite_quest_ids: Array[String] = []
@export var is_hidden: bool = false
@export var auto_start: bool = false
@export var next_chain_quest_id: String = ""
@export var reward_exp: int = 50
@export var reward_item: Dictionary = {}
@export var branch_rewards: Dictionary = {} # choice_id -> {exp, item, consequence_flag}
@export var world_consequence_flag: String = ""
@export var objectives: Array[QuestObjectiveData] = []


func get_reward_summary() -> String:
	var parts: Array[String] = []
	if reward_exp > 0:
		parts.append("+%d EXP" % reward_exp)
	if not reward_item.is_empty():
		parts.append(str(reward_item.get("name", "Relic")))
	if not branch_rewards.is_empty():
		parts.append("Choice Reward")
	return " · ".join(parts) if not parts.is_empty() else "Exploration Progress"
