class_name StaminaComponent
extends Node

## ELYNDRA — Reusable Stamina Component
## Shared by Sprint, Directional Dodge, and future Climbing / Gliding / Swimming stamina hooks.

signal stamina_changed(current: float, maximum: float)
signal stamina_exhausted()
signal stamina_recovered()

@export var max_stamina: float = 100.0
@export var sprint_drain_per_sec: float = 22.0
@export var dodge_cost: float = 20.0
@export var regen_per_sec: float = 28.0
@export var regen_delay: float = 0.70
@export var exhausted_recovery_threshold: float = 18.0

var current_stamina: float = 100.0
var is_exhausted: bool = false
var _regen_delay_timer: float = 0.0
var _consumed_this_frame: bool = false


func _ready() -> void:
	max_stamina = maxf(max_stamina, 1.0)
	current_stamina = max_stamina
	is_exhausted = false
	stamina_changed.emit(current_stamina, max_stamina)


func reset_full() -> void:
	max_stamina = maxf(max_stamina, 1.0)
	current_stamina = max_stamina
	is_exhausted = false
	_regen_delay_timer = 0.0
	_consumed_this_frame = false
	stamina_changed.emit(current_stamina, max_stamina)


func get_ratio() -> float:
	return clampf(current_stamina / maxf(max_stamina, 1.0), 0.0, 1.0)


func can_consume(amount: float) -> bool:
	if is_exhausted:
		return false
	return current_stamina >= maxf(amount, 0.0)


func has_sprint_stamina() -> bool:
	return not is_exhausted and current_stamina > 0.5


func consume(amount: float) -> bool:
	var cost: float = maxf(amount, 0.0)
	if not can_consume(cost):
		return false
	current_stamina = maxf(current_stamina - cost, 0.0)
	_regen_delay_timer = regen_delay
	_consumed_this_frame = true
	if current_stamina <= 0.01 and not is_exhausted:
		is_exhausted = true
		stamina_exhausted.emit()
	stamina_changed.emit(current_stamina, max_stamina)
	return true


func drain_continuous(rate_per_sec: float, delta: float) -> bool:
	if is_exhausted or current_stamina <= 0.0:
		return false
	var drain: float = maxf(rate_per_sec, 0.0) * maxf(delta, 0.0)
	current_stamina = maxf(current_stamina - drain, 0.0)
	_regen_delay_timer = regen_delay
	_consumed_this_frame = true
	if current_stamina <= 0.01:
		current_stamina = 0.0
		if not is_exhausted:
			is_exhausted = true
			stamina_exhausted.emit()
	stamina_changed.emit(current_stamina, max_stamina)
	return not is_exhausted


func _physics_process(delta: float) -> void:
	if _consumed_this_frame:
		_consumed_this_frame = false
		return
	if _regen_delay_timer > 0.0:
		_regen_delay_timer = maxf(_regen_delay_timer - delta, 0.0)
		return
	if current_stamina < max_stamina:
		current_stamina = minf(current_stamina + regen_per_sec * delta, max_stamina)
		if is_exhausted and current_stamina >= exhausted_recovery_threshold:
			is_exhausted = false
			stamina_recovered.emit()
		stamina_changed.emit(current_stamina, max_stamina)
