class_name EnemySearchState
extends EnemyState

## Scans the area around an investigation point before calmly returning to territory/patrol.

var _timer: float = 0.0
var _sweep_phase: float = 0.0


func _init() -> void:
	state_id = "search"
	name = "Search"


func enter() -> void:
	_timer = maxf(enemy.search_duration, 1.5)
	_sweep_phase = 0.0
	enemy.set_engaged(false)
	enemy.stop_horizontal()
	enemy.play_anim("ANIM_IDLE", 0.12)


func physics_update(delta: float) -> void:
	enemy.stop_horizontal()
	if enemy.can_see_target(enemy.detection_range):
		machine.transition_to("detect")
		return

	_sweep_phase += delta * 1.8
	enemy.sweep_look_direction(sin(_sweep_phase) * 0.9, delta)

	_timer = maxf(_timer - delta, 0.0)
	if _timer <= 0.0:
		enemy.clear_investigation_memory()
		machine.transition_to("patrol" if enemy.patrol_waypoints.size() > 0 else "idle")
