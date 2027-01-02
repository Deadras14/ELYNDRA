class_name AegisWardEffect
extends Node3D

const SHIELD_SHADER: Shader = preload("res://shaders/stylized/elyndra_aegis_shield.gdshader")

static var _shared_dome: SphereMesh = null
static var _shared_ring: TorusMesh = null
static var _shared_ground_ring: TorusMesh = null

var _dome_mat: ShaderMaterial = null
var _ring_a: MeshInstance3D
var _ring_b: MeshInstance3D
var _ground_ring: MeshInstance3D
var _ring_mat_a: StandardMaterial3D
var _ring_mat_b: StandardMaterial3D
var _ground_mat: StandardMaterial3D


static func _ensure_shared_meshes() -> void:
	if _shared_dome == null:
		_shared_dome = SphereMesh.new()
		_shared_dome.radius = 1.12
		_shared_dome.height = 2.15
		_shared_dome.radial_segments = 32
		_shared_dome.rings = 18
	if _shared_ring == null:
		_shared_ring = TorusMesh.new()
		_shared_ring.inner_radius = 1.13
		_shared_ring.outer_radius = 1.165
		_shared_ring.rings = 40
		_shared_ring.ring_segments = 6
	if _shared_ground_ring == null:
		_shared_ground_ring = TorusMesh.new()
		_shared_ground_ring.inner_radius = 1.02
		_shared_ground_ring.outer_radius = 1.14
		_shared_ground_ring.rings = 40
		_shared_ground_ring.ring_segments = 6


func _ready() -> void:
	_ensure_shared_meshes()
	position = Vector3(0.0, 0.96, 0.0)

	# Modern Fresnel hexagonal energy dome
	var dome := MeshInstance3D.new()
	dome.name = "AegisDome"
	dome.mesh = _shared_dome
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome_mat = ShaderMaterial.new()
	_dome_mat.shader = SHIELD_SHADER
	_dome_mat.set_shader_parameter("reveal_progress", 0.0)
	_dome_mat.set_shader_parameter("hit_flash", 0.0)
	dome.material_override = _dome_mat
	add_child(dome)

	# Two thin orbiting golden/cyan runic halo rings
	_ring_mat_a = _make_glow_mat(Color(0.98, 0.86, 0.50, 0.72), 1.8)
	_ring_a = MeshInstance3D.new()
	_ring_a.mesh = _shared_ring
	_ring_a.material_override = _ring_mat_a
	_ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_a.rotation_degrees = Vector3(20.0, 0.0, 14.0)
	add_child(_ring_a)

	_ring_mat_b = _make_glow_mat(Color(0.45, 0.84, 1.0, 0.58), 1.6)
	_ring_b = MeshInstance3D.new()
	_ring_b.mesh = _shared_ring
	_ring_b.material_override = _ring_mat_b
	_ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_b.scale = Vector3.ONE * 0.94
	_ring_b.rotation_degrees = Vector3(-24.0, 48.0, -16.0)
	add_child(_ring_b)

	# Crisp ground rune circle anchored at player's feet
	_ground_mat = _make_glow_mat(Color(0.60, 0.88, 1.0, 0.55), 1.5)
	_ground_ring = MeshInstance3D.new()
	_ground_ring.mesh = _shared_ground_ring
	_ground_ring.material_override = _ground_mat
	_ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_ring.position = Vector3(0.0, -0.90, 0.0)
	_ground_ring.scale = Vector3(1.0, 0.18, 1.0)
	add_child(_ground_ring)

	# Smooth bottom-to-top energy formation sweep
	var tw: Tween = create_tween()
	tw.tween_method(_set_reveal, 0.0, 1.0, 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _make_glow_mat(col: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _set_reveal(v: float) -> void:
	if _dome_mat != null:
		_dome_mat.set_shader_parameter("reveal_progress", v)


func _set_hit_flash(v: float) -> void:
	if _dome_mat != null:
		_dome_mat.set_shader_parameter("hit_flash", v)


func pulse_hit_ripple() -> void:
	if _dome_mat == null:
		return
	_set_hit_flash(1.0)
	var tw: Tween = create_tween()
	tw.tween_method(_set_hit_flash, 1.0, 0.0, 0.26).set_ease(Tween.EASE_OUT)


func fade_and_free() -> void:
	var tw: Tween = create_tween()
	tw.tween_method(_set_reveal, 1.0, 0.0, 0.24).set_ease(Tween.EASE_IN)
	if _ring_mat_a != null:
		tw.parallel().tween_property(_ring_mat_a, "albedo_color:a", 0.0, 0.22)
	if _ring_mat_b != null:
		tw.parallel().tween_property(_ring_mat_b, "albedo_color:a", 0.0, 0.22)
	if _ground_mat != null:
		tw.parallel().tween_property(_ground_mat, "albedo_color:a", 0.0, 0.22)
	tw.finished.connect(queue_free)


func _process(delta: float) -> void:
	if _ring_a != null:
		_ring_a.rotate_y(delta * 1.45)
	if _ring_b != null:
		_ring_b.rotate_y(-delta * 1.15)
	if _ground_ring != null:
		_ground_ring.rotate_y(delta * 0.65)
