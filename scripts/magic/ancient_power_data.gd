class_name AncientPowerData
extends Resource

## ELYNDRA Phase 6 — Reusable Resource Configuration for Ancient Powers

@export var power_id: String = ""
@export var display_name: String = ""
@export var category: String = ""
@export_multiline var description: String = ""
@export var energy_cost: float = 15.0
@export var cooldown: float = 3.0
@export var max_range: float = 12.0
@export var duration: float = 5.0
@export var accent_color: Color = Color("#46ece0")
@export var anim_key: String = "cast_fast"
@export var max_level: int = 3


static func make_power(pid: String, pname: String, pcat: String, pdesc: String, pcost: float, pcd: float, prange: float, pdur: float, pcol: Color, panim: String) -> AncientPowerData:
	var d := AncientPowerData.new()
	d.power_id = pid
	d.display_name = pname
	d.category = pcat
	d.description = pdesc
	d.energy_cost = pcost
	d.cooldown = pcd
	d.max_range = prange
	d.duration = pdur
	d.accent_color = pcol
	d.anim_key = panim
	return d


func get_scaled_cost(level: int) -> float:
	var lvl: int = clampi(level, 1, max_level)
	return maxf(energy_cost * (1.0 - float(lvl - 1) * 0.12), 4.0)


func get_scaled_range(level: int) -> float:
	var lvl: int = clampi(level, 1, max_level)
	return max_range * (1.0 + float(lvl - 1) * 0.18)


func get_scaled_duration(level: int) -> float:
	var lvl: int = clampi(level, 1, max_level)
	return duration * (1.0 + float(lvl - 1) * 0.25)
