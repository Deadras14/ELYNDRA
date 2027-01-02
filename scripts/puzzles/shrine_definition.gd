class_name ShrineDefinition
extends Resource

## ELYNDRA Phase 7 — Reusable Resource Configuration for Ancient Shrines

@export var shrine_id: String = ""
@export var shrine_name: String = ""
@export var category: String = "Resonance Sanctum"
@export var region_id: String = "verdant_wilds"
@export_multiline var description: String = ""
@export var reward_item_id: String = ""
@export var reward_item_name: String = ""
@export var reward_exp: int = 50


static func make_shrine(sid: String, sname: String, scat: String, sreg: String, sdesc: String, rid: String, rname: String, rexp: int = 50) -> ShrineDefinition:
	var d := ShrineDefinition.new()
	d.shrine_id = sid
	d.shrine_name = sname
	d.category = scat
	d.region_id = sreg
	d.description = sdesc
	d.reward_item_id = rid
	d.reward_item_name = rname
	d.reward_exp = rexp
	return d
