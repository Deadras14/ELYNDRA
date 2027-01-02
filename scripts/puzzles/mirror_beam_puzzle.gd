class_name MirrorBeamPuzzle
extends Node3D

## ELYNDRA Phase 7 — Real Geometric Optical Energy Beam & Mirror Puzzle
## Traces actual beam segments from Emitter -> Rotatable Mirror Pedestals -> Receiver Crystal.
## Updates beam geometry only when a mirror rotates (zero unnecessary per-frame raycasts).

signal puzzle_solved(puzzle_id: String)
signal beam_updated(hit_receiver: bool, bounce_count: int)

@export var puzzle_id: String = "puzzle_sunbeam_mirror"
@export var max_beam_length: float = 16.0

var is_solved: bool = false
var _emitter_pos: Vector3 = Vector3(0.0, 1.15, 0.0)
var _emitter_dir: Vector3 = Vector3(1.0, 0.0, 0.0)
var _mirror_nodes: Array[Node3D] = []
var _mirror_angles_deg: Array[float] = []
var _receiver_pos: Vector3 = Vector3(5.0, 1.15, -5.0)
var _receiver_mat: StandardMaterial3D
var _beam_meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group("echo_detectable")
	_build_puzzle_geometry()
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("is_puzzle_solved") and bool(store.is_puzzle_solved(puzzle_id)):
		is_solved = true
		_mirror_angles_deg[0] = 225.0
		_apply_mirror_visual(0)
	recalculate_beam()


func _build_puzzle_geometry() -> void:
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color("#586168")
	stone_mat.roughness = 0.85

	# 1. Sunbeam Emitter Pedestal at local (0, 0, 0) aiming +X
	var emitter := MeshInstance3D.new()
	var em := CylinderMesh.new()
	em.top_radius = 0.35
	em.bottom_radius = 0.48
	em.height = 1.25
	emitter.mesh = em
	emitter.material_override = stone_mat
	emitter.position = Vector3(0.0, 0.625, 0.0)
	add_child(emitter)

	var orb := MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 0.24
	om.height = 0.48
	orb.mesh = om
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color("#ffe58f")
	omat.emission_enabled = true
	omat.emission = Color("#ffcf4d")
	omat.emission_energy_multiplier = 2.6
	orb.material_override = omat
	orb.position = _emitter_pos
	add_child(orb)

	# 2. Rotatable Mirror Pedestal at local (5.0, 0, 0)
	# Starts misaligned at 45 deg (reflects toward +Z); rotating twice (+45 each -> 135 deg) reflects +X -> -Z straight into Receiver!
	var m_root := Node3D.new()
	m_root.name = "SunbeamMirror_0"
	m_root.position = Vector3(5.0, 0.0, 0.0)
	add_child(m_root)

	var m_base := MeshInstance3D.new()
	m_base.mesh = em
	m_base.material_override = stone_mat
	m_base.position = Vector3(0.0, 0.625, 0.0)
	m_root.add_child(m_base)

	var m_frame := MeshInstance3D.new()
	m_frame.name = "MirrorPlate"
	var fm := BoxMesh.new()
	fm.size = Vector3(1.15, 1.05, 0.14)
	m_frame.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("#b8f0ff")
	fmat.metallic = 0.88
	fmat.roughness = 0.12
	m_frame.material_override = fmat
	m_frame.position = Vector3(0.0, 1.15, 0.0)
	m_root.add_child(m_frame)

	var interact_area := InteractableProp.new()
	interact_area.name = "MirrorInteract_0"
	interact_area.category = InteractableProp.Category.ROTATABLE
	interact_area.interact_priority = 3
	interact_area.prompt_text = "Rotate Sunbeam Mirror [E]"
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.1
	col.shape = sph
	interact_area.add_child(col)
	interact_area.activated.connect(func(_p: Node, _m: String) -> void: rotate_mirror(0, 45.0))
	m_root.add_child(interact_area)

	_mirror_nodes.append(m_frame)
	_mirror_angles_deg.append(135.0)
	_apply_mirror_visual(0)

	# 3. Beam Receiver Crystal at local (5.0, 0, -5.0)
	var rec := MeshInstance3D.new()
	var rm := PrismMesh.new()
	rm.size = Vector3(0.85, 1.55, 0.85)
	rec.mesh = rm
	_receiver_mat = StandardMaterial3D.new()
	_receiver_mat.albedo_color = Color("#6a7d8a")
	_receiver_mat.emission_enabled = true
	_receiver_mat.emission = Color("#3a4e5c")
	_receiver_mat.emission_energy_multiplier = 0.4
	rec.material_override = _receiver_mat
	rec.position = Vector3(_receiver_pos.x, 0.80, _receiver_pos.z)
	add_child(rec)


func rotate_mirror(index: int, step_deg: float = 45.0) -> float:
	if index < 0 or index >= _mirror_angles_deg.size():
		return 0.0
	_mirror_angles_deg[index] = fposmod(_mirror_angles_deg[index] + step_deg, 360.0)
	_apply_mirror_visual(index)
	recalculate_beam()
	return _mirror_angles_deg[index]


func reset_puzzle() -> void:
	is_solved = false
	for i in range(_mirror_angles_deg.size()):
		_mirror_angles_deg[i] = 135.0
		_apply_mirror_visual(i)
	recalculate_beam()


func _apply_mirror_visual(index: int) -> void:
	if index >= 0 and index < _mirror_nodes.size():
		_mirror_nodes[index].rotation_degrees.y = _mirror_angles_deg[index]


func recalculate_beam() -> void:
	for b in _beam_meshes:
		if b != null and is_instance_valid(b):
			b.queue_free()
	_beam_meshes.clear()

	# Trace segment 1: Emitter -> Mirror 0 at (5, 1.15, 0)
	var m0_pos := Vector3(5.0, 1.15, 0.0)
	_spawn_beam_segment(_emitter_pos, m0_pos)

	# Compute true geometric reflection off Mirror 0 normal
	var ang_rad: float = deg_to_rad(_mirror_angles_deg[0])
	var normal := Vector3(sin(ang_rad), 0.0, cos(ang_rad)).normalized()
	if normal.dot(_emitter_dir) > 0.0:
		normal = -normal
	var refl: Vector3 = (_emitter_dir - 2.0 * _emitter_dir.dot(normal) * normal).normalized()

	var to_rec: Vector3 = (_receiver_pos - m0_pos)
	var rec_dist: float = to_rec.length()
	var hit_rec: bool = refl.dot(to_rec.normalized()) > 0.96

	var seg2_end: Vector3 = _receiver_pos if hit_rec else (m0_pos + refl * 6.5)
	_spawn_beam_segment(m0_pos, seg2_end)

	if _receiver_mat != null:
		_receiver_mat.albedo_color = Color("#ffe58f") if hit_rec else Color("#6a7d8a")
		_receiver_mat.emission = Color("#ffd54f") if hit_rec else Color("#3a4e5c")
		_receiver_mat.emission_energy_multiplier = 2.8 if hit_rec else 0.4

	beam_updated.emit(hit_rec, 1)
	if hit_rec and not is_solved:
		is_solved = true
		var store: Node = get_node_or_null("/root/CharacterStore")
		if store != null and store.has_method("mark_puzzle_solved"):
			store.mark_puzzle_solved(puzzle_id)
		puzzle_solved.emit(puzzle_id)


func _spawn_beam_segment(a: Vector3, b: Vector3) -> void:
	var dist: float = maxf(a.distance_to(b), 0.05)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.06
	cyl.height = dist
	beam.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#ffe58f")
	mat.emission_enabled = true
	mat.emission = Color("#ffd54f")
	mat.emission_energy_multiplier = 2.8
	beam.material_override = mat
	beam.position = (a + b) * 0.5
	var dir: Vector3 = (b - a).normalized()
	beam.basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
	add_child(beam)
	_beam_meshes.append(beam)
