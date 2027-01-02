class_name ResonanceArrayPuzzle
extends Node

## Puzzle One Controller: The Resonance Array.
## Activates nodes in ascending rune-ring order [1, 2, 3]; wrong order gives clear amber feedback & safe reset.

signal progress_updated(step_count: int, total_steps: int)
signal wrong_sequence(fail_count: int, hint_text: String)
signal puzzle_solved()

@export var expected_order: Array[int] = [1, 2, 3]

var _nodes: Array[ResonanceNodeInteractable] = []
var _entered: Array[int] = []
var _solved: bool = false
var _resetting: bool = false
var _fail_count: int = 0


func register_node(node: ResonanceNodeInteractable) -> void:
	if node == null or _nodes.has(node):
		return
	_nodes.append(node)
	if not node.node_triggered.is_connected(_on_node_triggered):
		node.node_triggered.connect(_on_node_triggered)


func is_solved() -> bool:
	return _solved


func get_fail_count() -> int:
	return _fail_count


func restore_solved() -> void:
	_solved = true
	_resetting = false
	_entered = expected_order.duplicate()
	for n in _nodes:
		if n != null and is_instance_valid(n):
			n.set_node_state(ResonanceNodeInteractable.NodeState.SOLVED)


func reset_puzzle() -> void:
	if _solved:
		return
	_resetting = false
	_entered.clear()
	for n in _nodes:
		if n != null and is_instance_valid(n):
			n.set_node_state(ResonanceNodeInteractable.NodeState.DORMANT)
	progress_updated.emit(0, expected_order.size())


func _on_node_triggered(node: ResonanceNodeInteractable) -> void:
	if _solved or _resetting:
		return
	var next_idx: int = _entered.size()
	if next_idx >= expected_order.size():
		return

	if node.node_index == expected_order[next_idx]:
		_entered.append(node.node_index)
		node.set_node_state(ResonanceNodeInteractable.NodeState.ACTIVE)
		progress_updated.emit(_entered.size(), expected_order.size())
		if _entered.size() == expected_order.size():
			_solved = true
			for n in _nodes:
				if n != null and is_instance_valid(n):
					n.set_node_state(ResonanceNodeInteractable.NodeState.SOLVED)
			puzzle_solved.emit()
	else:
		_fail_count += 1
		_resetting = true
		for n in _nodes:
			if n != null and is_instance_valid(n):
				n.set_node_state(ResonanceNodeInteractable.NodeState.ERROR)
		var hint: String = ""
		if _fail_count >= 2:
			hint = "Hint: Count the golden bands on each pylon — activate I, then II, then III."
		else:
			hint = "Dissonant resonance! The array resets."
		wrong_sequence.emit(_fail_count, hint)
		if is_inside_tree() and get_tree() != null:
			var t: SceneTreeTimer = get_tree().create_timer(0.65)
			t.timeout.connect(func() -> void:
				if is_instance_valid(self) and not _solved:
					reset_puzzle()
			)
		else:
			reset_puzzle()
