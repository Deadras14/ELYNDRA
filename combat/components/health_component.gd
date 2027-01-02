class_name HealthComponent
extends Node

@export var max_health: float = 100.0

signal health_changed(current: float, maximum: float)
signal damaged(info: DamageInfo)
signal died()

var current_health: float = 100.0
var is_dead: bool = false
var is_invulnerable: bool = false

var _invuln_timer: float = 0.0

func _ready() -> void:
	current_health = clampf(max_health, 1.0, max_health)
	is_dead = false
	is_invulnerable = false
	health_changed.emit(current_health, max_health)

func reset() -> void:
	max_health = maxf(max_health, 1.0)
	current_health = max_health
	is_dead = false
	is_invulnerable = false
	_invuln_timer = 0.0
	health_changed.emit(current_health, max_health)


func reset_full() -> void:
	reset()

func apply_damage(info: DamageInfo) -> bool:
	if info == null:
		return false
	if is_dead or is_invulnerable:
		return false
	if info.amount <= 0.0:
		return false

	var actual: float = maxf(0.0, info.amount)
	current_health = maxf(current_health - actual, 0.0)
	current_health = minf(current_health, max_health)
	health_changed.emit(current_health, max_health)
	damaged.emit(info)

	if current_health <= 0.0 and not is_dead:
		is_dead = true
		died.emit()

	return true

func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	var actual: float = maxf(0.0, amount)
	current_health = minf(current_health + actual, max_health)
	health_changed.emit(current_health, max_health)

func set_invulnerable(duration: float) -> void:
	is_invulnerable = true
	_invuln_timer = duration

func set_invulnerable_for(duration: float) -> void:
	set_invulnerable(duration)

func _process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
		if _invuln_timer == 0.0:
			is_invulnerable = false