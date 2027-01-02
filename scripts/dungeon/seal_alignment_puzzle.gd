class_name SealAlignmentPuzzle
extends Node

## Puzzle Two Controller: The Seal Alignment.
## Unlocks the Heart Chamber Gate when all registered rotating stone conduit dials align.

signal progress_changed(aligned_count: int, total_count: int)
signal puzzle_solved()

var _dials: Array[SealDialInteractable] = []
var _solved: bool = false


func register_dial(dial: SealDialInteractable) -> void:
	if dial == null or _dials.has(dial):
		return
	_dials.append(dial)
	if not dial.dial_rotated.is_connected(_on_dial_rotated):
		dial.dial_rotated.connect(_on_dial_rotated)


func is_solved() -> bool:
	return _solved


func get_aligned_count() -> int:
	var c: int = 0
	for d in _dials:
		if d != null and is_instance_valid(d) and d.is_aligned():
			c += 1
	return c


func restore_solved() -> void:
	_solved = true
	for d in _dials:
		if d != null and is_instance_valid(d):
			d.set_solved_locked()


func reset_puzzle() -> void:
	if _solved:
		return
	for d in _dials:
		if d != null and is_instance_valid(d):
			d.reset_dial()
	progress_changed.emit(get_aligned_count(), _dials.size())


func _on_dial_rotated(_dial: SealDialInteractable, _step: int, _aligned: bool) -> void:
	if _solved:
		return
	var aligned_now: int = get_aligned_count()
	progress_changed.emit(aligned_now, _dials.size())
	if _dials.size() > 0 and aligned_now == _dials.size():
		_solved = true
		for d in _dials:
			if d != null and is_instance_valid(d):
				d.set_solved_locked()
		puzzle_solved.emit()
