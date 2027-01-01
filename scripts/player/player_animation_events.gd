class_name PlayerAnimationEvents
extends Node

## Emits gameplay-friendly animation phase signals without relying on
## fragile GLB call-method tracks.

signal footstep_left
signal footstep_right
signal landed(impact_speed: float)
signal interact_contact

var _last_phase := 0.0
var _was_grounded := true
var _peak_fall_speed := 0.0


func reset() -> void:
	_last_phase = 0.0
	_was_grounded = true
	_peak_fall_speed = 0.0


func update_phase(state_name: String, normalized_time: float, is_grounded: bool, vertical_velocity: float) -> void:
	if not is_grounded:
		if vertical_velocity < 0.0:
			_peak_fall_speed = max(_peak_fall_speed, absf(vertical_velocity))
	else:
		if not _was_grounded:
			landed.emit(_peak_fall_speed)
			_peak_fall_speed = 0.0

		if state_name == "Locomotion" or state_name == "walk" or state_name == "run" or state_name == "sprint":
			var p := fposmod(normalized_time, 1.0)
			# Left step near phase 0.25, right step near phase 0.75
			if _crossed_threshold(_last_phase, p, 0.25):
				footstep_left.emit()
			elif _crossed_threshold(_last_phase, p, 0.75):
				footstep_right.emit()
			_last_phase = p

	_was_grounded = is_grounded


func trigger_interact_contact() -> void:
	interact_contact.emit()


static func _crossed_threshold(prev_p: float, curr_p: float, threshold: float) -> bool:
	if curr_p >= prev_p:
		return prev_p < threshold and curr_p >= threshold
	# Wrapped around 1.0 -> 0.0
	return prev_p < threshold or curr_p >= threshold
