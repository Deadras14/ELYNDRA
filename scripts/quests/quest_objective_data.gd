class_name QuestObjectiveData
extends Resource

## ELYNDRA Phase 8 — Reusable Quest Objective Definition

@export var objective_id: String = ""
@export var description: String = ""
@export var objective_type: String = "interact" # talk_npc, discover_landmark, collect_item, defeat_enemy, solve_puzzle, complete_shrine, complete_dungeon, activate_mechanism, escort_npc, dialogue_choice
@export var target_id: String = ""
@export var required_count: int = 1
@export var is_optional: bool = false
@export var target_location_id: String = ""


static func make_obj(oid: String, desc: String, otype: String, tid: String, req: int = 1, opt: bool = false, loc_id: String = "") -> QuestObjectiveData:
	var o := QuestObjectiveData.new()
	o.objective_id = oid
	o.description = desc
	o.objective_type = otype
	o.target_id = tid
	o.required_count = maxi(req, 1)
	o.is_optional = opt
	o.target_location_id = loc_id
	return o
