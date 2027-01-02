class_name AttackDefinition
extends Resource

var attack_id: StringName = StringName("")
var damage: float = 0.0
var startup_time: float = 0.0
var active_time: float = 0.0
var recovery_time: float = 0.0
var combo_window_start: float = 0.0
var combo_window_end: float = 0.0
var knockback_strength: float = 2.5
var category: String = "light"

func total_duration() -> float:
	return startup_time + active_time + recovery_time

static func make(p_attack_id: StringName, p_damage: float, p_startup: float, p_active: float, p_recovery: float, p_combo_start: float = 0.0, p_combo_end: float = 0.0, p_knockback: float = 2.5, p_category: String = "light") -> AttackDefinition:
	var def := AttackDefinition.new()
	def.attack_id = p_attack_id
	def.damage = p_damage
	def.startup_time = p_startup
	def.active_time = p_active
	def.recovery_time = p_recovery
	def.combo_window_start = p_combo_start
	def.combo_window_end = p_combo_end
	def.knockback_strength = p_knockback
	def.category = p_category
	return def