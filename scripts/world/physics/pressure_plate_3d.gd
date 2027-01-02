class_name PressurePlate3D
extends Area3D

## ELYNDRA Phase 5 — Reusable Weight-Threshold Ancient Pressure Plate
## Detects PlayerController and PhysicsPropBody weights, depresses visually,
## and emits activated_changed(is_active) to linked doors/bridges/mechanisms.

signal activated_changed(is_active: bool)

@export var plate_id: String = ""
@export var required_weight_kg: float = 60.0
@export var player_weight_kg: float = 65.0
@export var latch_on_activate: bool = false

var is_active: bool = false
var current_weight_kg: float = 0.0
var _tracked_bodies: Array[Node3D] = []
var _pad_mesh: MeshInstance3D
var _rim_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("pressure_plate")
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	_build_visual()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _build_visual() -> void:
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.85, 0.14, 1.85)
	base.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#4a4f52")
	bmat.roughness = 0.88
	base.material_override = bmat
	base.position = Vector3(0.0, 0.07, 0.0)
	add_child(base)

	_pad_mesh = MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.42, 0.12, 1.42)
	_pad_mesh.mesh = pm
	_rim_mat = StandardMaterial3D.new()
	_rim_mat.albedo_color = Color("#6a7378")
	_rim_mat.emission_enabled = true
	_rim_mat.emission = Color("#3a6a66")
	_rim_mat.emission_energy_multiplier = 0.45
	_rim_mat.roughness = 0.62
	_pad_mesh.material_override = _rim_mat
	_pad_mesh.position = Vector3(0.0, 0.18, 0.0)
	add_child(_pad_mesh)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.65, 0.85, 1.65)
	col.shape = box
	col.position = Vector3(0.0, 0.45, 0.0)
	add_child(col)


func _on_body_entered(body: Node3D) -> void:
	if _get_body_weight(body) <= 0.0:
		return
	if not _tracked_bodies.has(body):
		_tracked_bodies.append(body)
	recalculate_weight()


func _on_body_exited(body: Node3D) -> void:
	if _tracked_bodies.has(body):
		_tracked_bodies.erase(body)
	recalculate_weight()


func recalculate_weight() -> void:
	var total: float = 0.0
	var cleaned: Array[Node3D] = []
	for b in _tracked_bodies:
		if b != null and is_instance_valid(b):
			if b is PhysicsPropBody and (b as PhysicsPropBody).is_carried:
				continue
			cleaned.append(b)
			total += _get_body_weight(b)
	_tracked_bodies = cleaned
	current_weight_kg = total

	var next_active: bool = is_active if (latch_on_activate and is_active) else (total >= required_weight_kg)
	if next_active != is_active:
		is_active = next_active
		_update_visual()
		activated_changed.emit(is_active)


func _get_body_weight(body: Node3D) -> float:
	if body is PhysicsPropBody:
		return (body as PhysicsPropBody).get_weight_kg()
	if body is PlayerController:
		return player_weight_kg
	return 0.0


func _update_visual() -> void:
	if _pad_mesh != null:
		_pad_mesh.position.y = 0.11 if is_active else 0.18
	if _rim_mat != null:
		_rim_mat.emission = Color("#46ece0") if is_active else Color("#3a6a66")
		_rim_mat.emission_energy_multiplier = 2.0 if is_active else 0.45
