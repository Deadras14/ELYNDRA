class_name AncientGateInteractable
extends InteractableProp

signal gate_opened()

var door_left: Node3D = null
var door_right: Node3D = null
var blocker_shape: CollisionShape3D = null
var gate_light: OmniLight3D = null

var _unlocked: bool = false
var _is_opening: bool = false
var _is_open: bool = false


func _ready() -> void:
	super._ready()
	prompt_text = "Examine Ancient Gate"
	description = "Heavy carved stone doors sealed by the Forgotten Shrine."


func bind_gate_parts(left: Node3D, right: Node3D, blocker: CollisionShape3D, light: OmniLight3D = null) -> void:
	door_left = left
	door_right = right
	blocker_shape = blocker
	gate_light = light


func is_open() -> bool:
	return _is_open


func is_opening() -> bool:
	return _is_opening


func unlock_and_open() -> void:
	if _is_open or _is_opening:
		return
	_unlocked = true
	_is_opening = true
	set_deferred("monitorable", false)

	if gate_light != null and is_instance_valid(gate_light):
		var ltw: Tween = create_tween()
		ltw.tween_property(gate_light, "light_energy", 3.4, 0.5)

	var slide_dist: float = 1.68
	var open_dur: float = 1.25
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	if door_left != null and is_instance_valid(door_left):
		tw.tween_property(door_left, "position:x", door_left.position.x - slide_dist, open_dur).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	if door_right != null and is_instance_valid(door_right):
		tw.tween_property(door_right, "position:x", door_right.position.x + slide_dist, open_dur).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)

	var col_timer: SceneTreeTimer = get_tree().create_timer(0.45)
	col_timer.timeout.connect(_disable_blocker)
	tw.chain().tween_callback(_finish_open)


func _disable_blocker() -> void:
	if blocker_shape != null and is_instance_valid(blocker_shape):
		blocker_shape.set_deferred("disabled", true)


func _finish_open() -> void:
	_disable_blocker()
	_is_opening = false
	_is_open = true
	gate_opened.emit()


func get_interaction_prompt() -> String:
	if _is_open or _is_opening:
		return ""
	return "Open Ancient Gate" if _unlocked else "Examine Sealed Gate"


func interact(player: Node) -> String:
	if _is_open or _is_opening:
		return "The Ancient Gate stands open."
	if _unlocked:
		unlock_and_open()
		var open_msg: String = "The Ancient Gate rumbles open!"
		activated.emit(player, open_msg)
		return open_msg
	var locked_msg: String = "Sealed tight. Awaken the Shrine Seal nearby to open this gate."
	activated.emit(player, locked_msg)
	return locked_msg
