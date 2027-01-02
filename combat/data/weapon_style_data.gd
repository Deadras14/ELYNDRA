class_name WeaponStyleData
extends Resource

## ELYNDRA Phase 10 — Reusable Resource Configuration for Weapon Combat Styles
## Drives damage, speed, stamina cost, block effectiveness, and parry window from equipped weapon category.

@export var style_id: String = "sword"
@export var display_name: String = "Sword"
@export var damage_multiplier: float = 1.0
@export var speed_multiplier: float = 1.0
@export var block_effectiveness: float = 0.72
@export var parry_window: float = 0.24
@export var heavy_stamina_cost: float = 14.0
@export var charge_stamina_cost: float = 18.0
@export var can_block: bool = true


static func make_style(sid: String, dname: String, dmg_m: float, spd_m: float, blk_eff: float, p_win: float, h_stam: float, c_stam: float, allow_blk: bool = true) -> WeaponStyleData:
	var w := WeaponStyleData.new()
	w.style_id = sid
	w.display_name = dname
	w.damage_multiplier = dmg_m
	w.speed_multiplier = spd_m
	w.block_effectiveness = blk_eff
	w.parry_window = p_win
	w.heavy_stamina_cost = h_stam
	w.charge_stamina_cost = c_stam
	w.can_block = allow_blk
	return w


static func get_preset(style_id: String) -> WeaponStyleData:
	match style_id.to_lower():
		"greatsword":
			return make_style("greatsword", "Greatsword", 1.38, 0.80, 0.80, 0.22, 20.0, 24.0, true)
		"dual_blades":
			return make_style("dual_blades", "Dual Blades", 0.84, 1.24, 0.45, 0.28, 10.0, 14.0, true)
		"spear":
			return make_style("spear", "Spear", 1.12, 0.96, 0.60, 0.24, 14.0, 18.0, true)
		"bow":
			return make_style("bow", "Bow", 0.95, 1.05, 0.0, 0.0, 10.0, 14.0, false)
		"magic_staff":
			return make_style("magic_staff", "Arcane Staff", 1.05, 0.95, 0.50, 0.20, 12.0, 16.0, true)
		_:
			return make_style("sword", "Sword", 1.0, 1.0, 0.72, 0.24, 14.0, 18.0, true)
