class_name AbilityDefinition
extends Resource

enum CastMode { INSTANT, PROJECTILE, AREA, DEFENSIVE }

@export var ability_id: StringName = StringName("")
@export var display_name: String = ""
@export var short_label: String = ""
@export var description: String = ""
@export var element: StringName = StringName("arcane")
@export var cast_mode: CastMode = CastMode.INSTANT
@export var cooldown: float = 4.0
@export var damage: float = 0.0
@export var range_distance: float = 12.0
@export var radius: float = 0.0
@export var projectile_speed: float = 16.0
@export var projectile_lifetime: float = 1.5
@export var status_duration: float = 0.0
@export var status_strength: float = 0.0
@export var defense_reduction: float = 0.0
@export var active_duration: float = 0.0
@export var cast_startup: float = 0.12
@export var cast_recovery: float = 0.25
@export var cast_anim_key: String = ""
@export var effect_color: Color = Color(1.0, 0.72, 0.32)
@export var input_action: String = ""
@export var key_hint: String = ""


func is_valid() -> bool:
	if ability_id.is_empty():
		return false
	if cooldown < 0.0:
		return false
	if cast_mode == CastMode.PROJECTILE and (projectile_speed <= 0.0 or projectile_lifetime <= 0.0):
		return false
	if cast_mode == CastMode.AREA and radius <= 0.0:
		return false
	if cast_mode == CastMode.DEFENSIVE and (active_duration <= 0.0 or defense_reduction <= 0.0):
		return false
	return true


static func make_ember_bolt() -> AbilityDefinition:
	var d := AbilityDefinition.new()
	d.ability_id = &"ember_bolt"
	d.display_name = "Ember Bolt"
	d.short_label = "EMBER"
	d.description = "Launches a fast aimed fire projectile that deals fire damage on impact."
	d.element = &"fire"
	d.cast_mode = CastMode.PROJECTILE
	d.cooldown = 3.0
	d.damage = 22.0
	d.range_distance = 18.0
	d.projectile_speed = 18.0
	d.projectile_lifetime = 1.2
	d.cast_startup = 0.12
	d.cast_recovery = 0.22
	d.cast_anim_key = "cast_fast"
	d.effect_color = Color(1.0, 0.52, 0.16)
	d.input_action = "ability_ember_bolt"
	d.key_hint = "1"
	return d


static func make_frost_pulse() -> AbilityDefinition:
	var d := AbilityDefinition.new()
	d.ability_id = &"frost_pulse"
	d.display_name = "Frost Pulse"
	d.short_label = "FROST"
	d.description = "Unleashes a radial frost wave that damages and briefly slows nearby foes."
	d.element = &"frost"
	d.cast_mode = CastMode.AREA
	d.cooldown = 6.0
	d.damage = 16.0
	d.radius = 4.5
	d.status_duration = 3.0
	d.status_strength = 0.45
	d.cast_startup = 0.14
	d.cast_recovery = 0.26
	d.cast_anim_key = "power_up"
	d.effect_color = Color(0.46, 0.86, 1.0)
	d.input_action = "ability_frost_pulse"
	d.key_hint = "2"
	return d


static func make_aegis_ward() -> AbilityDefinition:
	var d := AbilityDefinition.new()
	d.ability_id = &"aegis_ward"
	d.display_name = "Aegis Ward"
	d.short_label = "AEGIS"
	d.description = "Conjures a brief runic barrier that reduces incoming damage by 55%."
	d.element = &"aegis"
	d.cast_mode = CastMode.DEFENSIVE
	d.cooldown = 10.0
	d.defense_reduction = 0.55
	d.active_duration = 4.0
	d.cast_startup = 0.12
	d.cast_recovery = 0.20
	d.cast_anim_key = "power_up"
	d.effect_color = Color(0.84, 0.78, 0.54)
	d.input_action = "ability_aegis_ward"
	d.key_hint = "3"
	return d
