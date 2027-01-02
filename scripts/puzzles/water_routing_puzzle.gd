class_name WaterRoutingPuzzle
extends Node3D

## ELYNDRA Phase 7 — Reusable Environmental Water Routing & Hydraulic Sluice Puzzle
## Rotating the Sluice Valve opens the channel, visually raises the ancient reservoir water level,
## and emits reservoir_filled(puzzle_id) with persistent completion state.

signal reservoir_filled(puzzle_id: String)

@export var puzzle_id: String = "puzzle_brook_sluice"

var is_solved: bool = false
var _valve_open: bool = false
var _wheel_mesh: MeshInstance3D
var _channel_water: MeshInstance3D
var _reservoir_water: MeshInstance3D


func _ready() -> void:
	add_to_group("echo_detectable")
	_build_hydraulic_structure()
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("is_puzzle_solved") and bool(store.is_puzzle_solved(puzzle_id)):
		is_solved = true
		_valve_open = true
		_apply_water_visuals(true)


func _build_hydraulic_structure() -> void:
	var stone_mat := StandardMaterial3D.new()
	var stone_tex: Texture2D = load("res://assets/models/ruins/mossback_ruins/textures/MR_Stone_Albedo.png") as Texture2D
	if stone_tex != null:
		stone_mat.albedo_texture = stone_tex
		stone_mat.uv1_triplanar = true
		stone_mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	stone_mat.albedo_color = Color("#889496")
	stone_mat.roughness = 0.86

	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.22, 0.78, 0.82, 0.76)
	water_mat.emission_enabled = true
	water_mat.emission = Color("#34b8c4")
	water_mat.emission_energy_multiplier = 0.65
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.18

	# Stone aqueduct channel + reservoir basin
	var trough := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(4.6, 0.45, 1.3)
	trough.mesh = tm
	trough.material_override = stone_mat
	trough.position = Vector3(0.0, 0.225, 0.0)
	add_child(trough)

	_channel_water = MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(4.2, 0.18, 0.88)
	_channel_water.mesh = cm
	_channel_water.material_override = water_mat
	_channel_water.position = Vector3(0.0, 0.44, 0.0)
	_channel_water.visible = false
	add_child(_channel_water)

	var basin := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.65
	bm.bottom_radius = 1.80
	bm.height = 0.75
	basin.mesh = bm
	basin.material_override = stone_mat
	basin.position = Vector3(3.1, 0.375, 0.0)
	add_child(basin)

	_reservoir_water = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 1.38
	rm.bottom_radius = 1.38
	rm.height = 0.14
	_reservoir_water.mesh = rm
	_reservoir_water.material_override = water_mat
	_reservoir_water.position = Vector3(3.1, 0.18, 0.0)
	add_child(_reservoir_water)

	# Interactive Sluice Valve Wheel at (-2.4, 0, 0)
	var valve_area := InteractableProp.new()
	valve_area.name = "SluiceValveInteract"
	valve_area.category = InteractableProp.Category.MECHANISM
	valve_area.interact_priority = 3
	valve_area.prompt_text = "Turn Sluice Valve [E]"
	valve_area.position = Vector3(-2.4, 0.0, 0.0)
	add_child(valve_area)

	_wheel_mesh = MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = 0.28
	wm.outer_radius = 0.42
	_wheel_mesh.mesh = wm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#c8a86b")
	bmat.metallic = 0.75
	bmat.roughness = 0.35
	_wheel_mesh.material_override = bmat
	_wheel_mesh.position = Vector3(0.0, 0.95, 0.0)
	_wheel_mesh.rotation_degrees.x = 90.0
	valve_area.add_child(_wheel_mesh)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.1
	col.shape = sph
	valve_area.add_child(col)
	valve_area.activated.connect(func(_p: Node, _m: String) -> void: activate_sluice())


func activate_sluice() -> bool:
	if is_solved:
		return false
	_valve_open = true
	is_solved = true
	_apply_water_visuals(false)
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("mark_puzzle_solved"):
		store.mark_puzzle_solved(puzzle_id)
	reservoir_filled.emit(puzzle_id)
	return true


func _apply_water_visuals(instant: bool) -> void:
	if _channel_water != null:
		_channel_water.visible = _valve_open
	if _wheel_mesh != null:
		if instant or not is_inside_tree():
			_wheel_mesh.rotation_degrees.z = 180.0
		else:
			var tw: Tween = create_tween()
			tw.tween_property(_wheel_mesh, "rotation_degrees:z", 180.0, 0.65)
	if _reservoir_water != null:
		var target_y: float = 0.74 if _valve_open else 0.18
		if instant or not is_inside_tree():
			_reservoir_water.position.y = target_y
		else:
			var tw2: Tween = create_tween()
			tw2.tween_property(_reservoir_water, "position:y", target_y, 0.85).set_trans(Tween.TRANS_SINE)
