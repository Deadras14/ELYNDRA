class_name WorldTimeManager
extends Node

## ELYNDRA Phase 9 — Authoritative In-Game Day/Night Clock & World Condition Bus
## Uses game-world time (never OS wall clock) to drive NPC daily routines, lighting mood,
## and reusable weather/emergency event hooks for future Phase 17 integration.

signal hour_changed(hour: int, day: int)
signal time_period_changed(period: String, hour: int)
signal weather_changed(weather_state: String)
signal emergency_state_changed(active: bool)

@export var start_hour: int = 8
@export var start_minute: int = 0
@export var game_minutes_per_real_sec: float = 1.0
@export var is_paused: bool = false

var current_day: int = 1
var current_hour: int = 8
var current_minute: int = 0
var weather_state: String = "clear" # clear, rain, storm
var emergency_active: bool = false

var _minute_accum: float = 0.0
var _last_period: String = "MORNING"
var _sun: DirectionalLight3D = null


func _ready() -> void:
	current_hour = clampi(start_hour, 0, 23)
	current_minute = clampi(start_minute, 0, 59)
	_last_period = get_time_period()


func bind_sun(sun_node: DirectionalLight3D) -> void:
	_sun = sun_node
	_apply_sun_mood()


func get_time_period() -> String:
	if current_hour >= 5 and current_hour < 7:
		return "EARLY_MORNING"
	if current_hour >= 7 and current_hour < 12:
		return "MORNING"
	if current_hour >= 12 and current_hour < 17:
		return "AFTERNOON"
	if current_hour >= 17 and current_hour < 20:
		return "EVENING"
	return "NIGHT"


func get_formatted_time() -> String:
	return "Day %d · %02d:%02d (%s)" % [current_day, current_hour, current_minute, get_time_period().replace("_", " ").capitalize()]


func set_time(hour: int, minute: int = 0) -> void:
	var prev_hour: int = current_hour
	current_hour = posmod(hour, 24)
	current_minute = clampi(minute, 0, 59)
	_minute_accum = 0.0
	_apply_sun_mood()
	if current_hour != prev_hour:
		hour_changed.emit(current_hour, current_day)
	var period: String = get_time_period()
	if period != _last_period:
		_last_period = period
		time_period_changed.emit(period, current_hour)


func advance_hours(hours: int) -> void:
	if hours <= 0:
		return
	var total_h: int = current_hour + hours
	current_day += int(total_h / 24)
	current_hour = posmod(total_h, 24)
	_apply_sun_mood()
	hour_changed.emit(current_hour, current_day)
	var period: String = get_time_period()
	if period != _last_period:
		_last_period = period
		time_period_changed.emit(period, current_hour)


func set_weather(state: String) -> void:
	var clean: String = state.to_lower()
	if not (clean in ["clear", "rain", "storm"]):
		clean = "clear"
	if clean != weather_state:
		weather_state = clean
		weather_changed.emit(weather_state)


func set_emergency_active(active: bool) -> void:
	if active != emergency_active:
		emergency_active = active
		emergency_state_changed.emit(emergency_active)


func _process(delta: float) -> void:
	if is_paused or game_minutes_per_real_sec <= 0.0:
		return
	_minute_accum += delta * game_minutes_per_real_sec
	if _minute_accum < 1.0:
		return
	var add_mins: int = int(floorf(_minute_accum))
	_minute_accum -= float(add_mins)
	current_minute += add_mins
	var hour_crossed: bool = false
	while current_minute >= 60:
		current_minute -= 60
		current_hour += 1
		hour_crossed = true
		if current_hour >= 24:
			current_hour = 0
			current_day += 1
	if hour_crossed:
		_apply_sun_mood()
		hour_changed.emit(current_hour, current_day)
		var period: String = get_time_period()
		if period != _last_period:
			_last_period = period
			time_period_changed.emit(period, current_hour)


func _apply_sun_mood() -> void:
	if _sun == null or not is_instance_valid(_sun):
		return
	match get_time_period():
		"EARLY_MORNING":
			_sun.light_energy = 0.88
		"MORNING", "AFTERNOON":
			_sun.light_energy = 1.12
		"EVENING":
			_sun.light_energy = 0.82
		"NIGHT":
			_sun.light_energy = 0.48
