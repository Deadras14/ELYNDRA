class_name SealDialInteractable
extends InteractableProp

## Puzzle Two mechanism: Rotating carved stone conduit dial.
## Controlled 90-degree increments (0..3) with smooth rotation & luminous beam feedback.

signal dial_rotated(dial: SealDialInteractable, step: int, is_aligned: bool)

@export var dial_label: String = "West Dial"
@export var target_step: int = 0
@export var initial_step: int = 1

var current_step: int = 1
var locked_solved: bool = false

var _turret: Node3D = null
var _beam_mesh: MeshInstance3D = null
var _beam_mat: StandardMaterial3D = null
var _rot_tween: Tween = null


func _ready() -> void:
	super._ready()
	current_step = posmod(initial_step, 4)
	prompt_text = "Rotate %s" % dial_label


func bind_visuals(turret_node: Node3D, beam_mesh: MeshInstance3D) -> void:
	_turret = turret_node
	_beam_mesh = beam_mesh
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.emission_enabled = true
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if _beam_mesh != null:
		_beam_mesh.material_override = _beam_mat
	_apply_step_visual(true)


func is_aligned() -> bool:
	return current_step == posmod(target_step, 4)


func set_solved_locked() -> void:
	current_step = posmod(target_step, 4)
	locked_solved = true
	_apply_step_visual(true)


func reset_dial() -> void:
	if locked_solved:
		return
	current_step = posmod(initial_step, 4)
	_apply_step_visual(true)


func get_interaction_prompt() -> String:
	if locked_solved:
		return "%s (Locked in Alignment)" % dial_label
	var tag: String = "Aligned" if is_aligned() else "Rotate"
	return "%s (%s)" % [dial_label, tag]


func interact(player: Node) -> String:
	if locked_solved:
		return "%s is locked in harmonic alignment." % dial_label
	current_step = (current_step + 1) % 4
	_apply_step_visual(false)
	var aligned: bool = is_aligned()
	dial_rotated.emit(self, current_step, aligned)
	var msg: String = "%s aligned with the Seal!" % dial_label if aligned else "Rotated %s." % dial_label
	activated.emit(player, msg)
	return msg


func _apply_step_visual(immediate: bool) -> void:
	var target_yaw: float = deg_to_rad(float(current_step) * 90.0)
	if _turret != null and is_instance_valid(_turret):
		if immediate or not is_inside_tree():
			_turret.rotation.y = target_yaw
		else:
			if _rot_tween != null and _rot_tween.is_valid():
				_rot_tween.kill()
			_rot_tween = create_tween()
			_rot_tween.tween_property(_turret, "rotation:y", target_yaw, 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	if _beam_mat != null:
		var col: Color = Color(0.32, 0.98, 0.78, 0.85) if is_aligned() else Color(0.38, 0.66, 0.82, 0.45)
		_beam_mat.albedo_color = col
		_beam_mat.emission = col
		_beam_mat.emission_energy_multiplier = 2.4 if is_aligned() else 0.9
