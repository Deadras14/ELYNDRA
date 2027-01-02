class_name NPCProfileData
extends Resource

## ELYNDRA Phase 9 — Reusable Resource Configuration for Intelligent Living NPCs

@export var npc_id: String = ""
@export var npc_name: String = ""
@export var occupation: String = "Villager" # Elder, Scout, Blacksmith, Merchant, Farmer, Guard, Traveler, Healer, Royal, Wizard
@export var npc_category: String = "Villager"
@export var personality: String = "FRIENDLY" # FRIENDLY, SHY, CURIOUS, GRUMPY, BRAVE, FEARFUL, MERCHANT
@export var cloak_color: Color = Color("#3a5a4e")
@export var model_path: String = ""
@export var model_scale: float = 1.0
@export var home_pos: Vector2 = Vector2(-5.0, 17.0)
@export var work_pos: Vector2 = Vector2(-5.0, 17.0)
@export var social_pos: Vector2 = Vector2(-4.0, 16.5)
@export var patrol_waypoints: Array[Vector2] = []
@export var business_open_hour: int = 8
@export var business_close_hour: int = 18
@export var walk_speed: float = 2.1
@export var schedule: Array[Dictionary] = [] # [{start: int, end: int, state: String, target: String}]
@export var shop_inventory: Array[Dictionary] = [] # [{id, name, price, description}]


static func make_profile(pid: String, pname: String, occ: String, pers: String, col: Color, home: Vector2, work: Vector2, social: Vector2, sched: Array[Dictionary], patrol: Array[Vector2] = [], open_h: int = 8, close_h: int = 18, mdl_path: String = "", cat: String = "", shop_items: Array[Dictionary] = []) -> NPCProfileData:
	var d := NPCProfileData.new()
	d.npc_id = pid
	d.npc_name = pname
	d.occupation = occ
	d.npc_category = cat if not cat.is_empty() else occ
	d.personality = pers
	d.cloak_color = col
	d.model_path = mdl_path
	d.home_pos = home
	d.work_pos = work
	d.social_pos = social
	d.schedule = sched
	d.patrol_waypoints = patrol
	d.business_open_hour = open_h
	d.business_close_hour = close_h
	d.shop_inventory = shop_items
	return d


func get_scheduled_entry(hour: int) -> Dictionary:
	for entry in schedule:
		var s: int = int(entry.get("start", 0))
		var e: int = int(entry.get("end", 24))
		if s < e:
			if hour >= s and hour < e:
				return entry
		else:
			# Wraps midnight (e.g. 20..6)
			if hour >= s or hour < e:
				return entry
	return {"state": "NPC_IDLE", "target": "home"}


func get_target_position(target_key: String) -> Vector2:
	match target_key:
		"work":
			return work_pos
		"social":
			return social_pos
		_:
			return home_pos
