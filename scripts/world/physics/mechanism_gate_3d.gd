class_name MechanismGate3D
extends AnimatableBody3D

## ELYNDRA Phase 5 — Reusable Mechanism-Controlled Stone Gate / Door
## Supports multi-input signal requirements (e.g. pressure plate + lever),
## smooth sliding animation, safe collision disabling, and optional latched persistence.

signal gate_state_changed(gate_id: String, is_open: bool)

@export var gate_id: String = ""
@export var gate_size: Vector3 = Vector3(3.4, 3.2, 0.55)
@export var open_offset: Vector3 = Vector3(0.0, 3.1, 0.0)
@export var required_inputs: int = 1
@export var latch_open: bool = true
@export var persist_state: bool = true

var is_open: bool = false
var _input_states: Dictionary = {}
var _closed_pos: Vector3 = Vector3.ZERO
var _mesh: MeshInstance3D
var _col: CollisionShape3D
var _rune_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("mechanism_gate")
	collision_layer = 1
	collision_mask = 0
	_closed_pos = position
	_build_visual()
	var store: Node = get_node_or_null("/root/CharacterStore")
	if persist_state and store != null and not gate_id.is_empty() and store.has_method("get_mechanism_state"):
		if bool(store.get_mechanism_state(gate_id)):
			_set_open(true, true)


func _build_visual() -> void:
	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = gate_size
	_mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#545b5e")
	mat.roughness = 0.86
	_mesh.material_override = mat
	_mesh.position = Vector3(0.0, gate_size.y * 0.5, 0.0)
	add_child(_mesh)

	var rune := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(gate_size.x * 0.55, 0.24, gate_size.z + 0.06)
	rune.mesh = rm
	_rune_mat = StandardMaterial3D.new()
	_rune_mat.albedo_color = Color("#c8a86b")
	_rune_mat.emission_enabled = true
	_rune_mat.emission = Color("#a87b32")
	_rune_mat.emission_energy_multiplier = 0.8
	rune.material_override = _rune_mat
	rune.position = Vector3(0.0, gate_size.y * 0.5, 0.0)
	add_child(rune)

	_col = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = gate_size
	_col.shape = bs
	_col.position = Vector3(0.0, gate_size.y * 0.5, 0.0)
	add_child(_col)


func set_input_signal(source_id: String, active: bool) -> void:
	_input_states[source_id] = active
	var active_count: int = 0
	for v in _input_states.values():
		if bool(v):
			active_count += 1
	var should_open: bool = is_open if (latch_open and is_open) else (active_count >= required_inputs)
	if should_open != is_open:
		_set_open(should_open, false)
		var store: Node = get_node_or_null("/root/CharacterStore")
		if persist_state and store != null and not gate_id.is_empty() and store.has_method("set_mechanism_state"):
			store.set_mechanism_state(gate_id, is_open)
		gate_state_changed.emit(gate_id, is_open)


func _set_open(open_val: bool, instant: bool) -> void:
	is_open = open_val
	if _col != null:
		_col.set_deferred("disabled", is_open)
	if _rune_mat != null:
		_rune_mat.emission = Color("#46ece0") if is_open else Color("#a87b32")
		_rune_mat.emission_energy_multiplier = 2.0 if is_open else 0.8
	var target_pos: Vector3 = _closed_pos + open_offset if is_open else _closed_pos
	if instant or not is_inside_tree():
		position = target_pos
	else:
		var tw: Tween = create_tween()
		tw.tween_property(self, "position", target_pos, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
