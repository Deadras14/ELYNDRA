class_name AetherEnergyComponent
extends Node

## ELYNDRA Phase 6 — Reusable Aether Energy (MP) Resource Component
## Authoritative energy pool for Ancient Powers & combat spells, bound directly to CombatHUD._player_mp_bar.

signal energy_changed(current: float, maximum: float)
signal energy_insufficient(required: float, current: float)

@export var max_energy: float = 100.0
@export var regen_per_sec: float = 11.0
@export var regen_delay: float = 0.85

var current_energy: float = 100.0
var _regen_delay_timer: float = 0.0
var _consumed_this_frame: bool = false


func _ready() -> void:
	max_energy = maxf(max_energy, 1.0)
	current_energy = max_energy
	energy_changed.emit(current_energy, max_energy)


func reset_full() -> void:
	current_energy = max_energy
	_regen_delay_timer = 0.0
	_consumed_this_frame = false
	energy_changed.emit(current_energy, max_energy)


func get_ratio() -> float:
	return clampf(current_energy / maxf(max_energy, 1.0), 0.0, 1.0)


func can_consume(amount: float) -> bool:
	return current_energy >= maxf(amount, 0.0)


func consume(amount: float) -> bool:
	var cost: float = maxf(amount, 0.0)
	if current_energy < cost:
		energy_insufficient.emit(cost, current_energy)
		return false
	current_energy = maxf(current_energy - cost, 0.0)
	_regen_delay_timer = regen_delay
	_consumed_this_frame = true
	energy_changed.emit(current_energy, max_energy)
	return true


func restore(amount: float) -> void:
	if amount <= 0.0:
		return
	current_energy = minf(current_energy + amount, max_energy)
	energy_changed.emit(current_energy, max_energy)


func _physics_process(delta: float) -> void:
	if _consumed_this_frame:
		_consumed_this_frame = false
		return
	if _regen_delay_timer > 0.0:
		_regen_delay_timer = maxf(_regen_delay_timer - delta, 0.0)
		return
	if current_energy < max_energy:
		current_energy = minf(current_energy + regen_per_sec * delta, max_energy)
		energy_changed.emit(current_energy, max_energy)
