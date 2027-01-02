@tool
class_name ImpactLiteVfx
extends Node3D
## Basic 3D Hit Impact sample: Directional Hit Star + 3D Shockwave Ring (Physical color).
##
##   var fx := preload("res://vfx/slash_hit_lite/scenes/ImpactLiteVfx.tscn").instantiate()
##   fx.autoplay = false; fx.free_on_finish = true; fx.size = 0.9
##   get_tree().current_scene.add_child(fx); fx.global_position = hit_pos
##   fx.play()

signal finished

const SHADER := preload("../shaders/impact_lite.gdshader")
const MESH_RING := preload("../meshes/impact_shockwave_ring.glb")
const STAR_TEX := preload("../textures/vfx_hit_star_4x4.png")
const NOISE := preload("../textures/vfx_erosion_noise.png")
const FADE_FROM := 0.20

@export_group("Look")
@export_range(0.0, 8.0) var energy := 1.0:
	set(v):
		energy = v
		_apply_energy()

@export_group("Layers")
@export var use_star := true
@export var use_ring := true
## true = shockwave lying on the floor, false = shockwave facing the camera (for chest-height hits)
@export var ring_on_floor := false
## World direction of the swing. The star stretches along this axis on screen (Zero = random)
@export var hit_direction := Vector3.ZERO

@export_group("Timing")
@export_range(0.01, 1000.0, 0.01, "or_greater") var size := 0.9
@export_range(0.05, 5.0) var duration := 0.48
@export_range(1.0, 6.0) var fade_stretch := 1.0
@export_range(0, 60) var step_fps := 0
@export var autoplay := true
@export var free_on_finish := false
@export var loop := false

@export_group("Editor")
@export var preview_in_editor := false:
	set(v):
		preview_in_editor = false
		if v and is_inside_tree():
			play()

var _pivot: Node3D
var _ring: MeshInstance3D
var _star: MeshInstance3D
var _ring_mat: ShaderMaterial
var _star_mat: ShaderMaterial
var _t := -1.0
var _star_roll := 0.0
var _playing := false


func _ready() -> void:
	_build()
	_set_vis(false)
	if autoplay and not Engine.is_editor_hint():
		play()


func play() -> void:
	if _pivot == null:
		_build()
	_star_roll = randf() * TAU
	_t = 0.0
	_playing = true
	seek(0.0)


func stop() -> void:
	_playing = false
	_set_vis(false)


func seek(t: float) -> void:
	if _pivot == null:
		_build()
	var tt := t
	if step_fps > 0 and t > 0.0:
		tt = floor(t * step_fps) / float(step_fps)
	var u := tt / maxf(duration, 0.001)
	if u > FADE_FROM:
		u = FADE_FROM + (u - FADE_FROM) / fade_stretch
	_pivot.scale = Vector3.ONE * size / _inherited_scale()

	var p_ring := (u - 0.04) / 0.96
	_ring.visible = t >= 0.0 and use_ring and p_ring >= 0.0 and p_ring < 1.0
	if _ring.visible:
		_ring_mat.set_shader_parameter("progress", p_ring)
		_ring_mat.set_shader_parameter("billboard", not ring_on_floor)

	var p_star := u / 0.60
	_star.visible = t >= 0.0 and use_star and p_star >= 0.0 and p_star < 1.0
	if _star.visible:
		_star_mat.set_shader_parameter("progress", p_star)
		_star_mat.set_shader_parameter("roll", _screen_angle(hit_direction, _star_roll))


func total_time() -> float:
	return duration * (FADE_FROM + (1.0 - FADE_FROM) * fade_stretch)


func _process(delta: float) -> void:
	if not _playing:
		return
	_t += delta
	if _t >= total_time():
		if loop:
			_t = 0.0
		else:
			_playing = false
			_set_vis(false)
			finished.emit()
			if free_on_finish and not Engine.is_editor_hint():
				queue_free()
			return
	seek(_t)


func _screen_angle(dir: Vector3, fallback: float) -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if dir.length_squared() < 1e-8 or cam == null:
		return fallback
	var v := cam.global_basis.inverse() * dir
	if Vector2(v.x, v.y).length_squared() < 1e-8:
		return fallback
	return atan2(v.y, v.x)


func _inherited_scale() -> float:
	if not is_inside_tree():
		return 1.0
	var s := global_basis.get_scale()
	return maxf((absf(s.x) + absf(s.y) + absf(s.z)) / 3.0, 1e-4)


func _build() -> void:
	for c in get_children():
		if c.has_meta("_imlite"):
			c.free()
	_pivot = Node3D.new()
	_pivot.name = "_pivot"
	_pivot.set_meta("_imlite", true)
	add_child(_pivot)

	var inst := MESH_RING.instantiate()
	var rmesh: Mesh = null
	for c in inst.find_children("*", "MeshInstance3D", true, false):
		rmesh = (c as MeshInstance3D).mesh
		break
	inst.free()

	_ring = MeshInstance3D.new()
	_ring.name = "ring"
	_ring.mesh = rmesh
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = SHADER
	_ring_mat.render_priority = 0
	_ring_mat.set_shader_parameter("is_star", false)
	_ring_mat.set_shader_parameter("noise_tex", NOISE)
	_ring.material_override = _ring_mat
	_pivot.add_child(_ring)

	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	_star = MeshInstance3D.new()
	_star.name = "star"
	_star.mesh = plane
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star_mat = ShaderMaterial.new()
	_star_mat.shader = SHADER
	_star_mat.render_priority = 6
	_star_mat.set_shader_parameter("is_star", true)
	_star_mat.set_shader_parameter("star_tex", STAR_TEX)
	_star.material_override = _star_mat
	_pivot.add_child(_star)
	_apply_energy()


func _apply_energy() -> void:
	if _ring_mat:
		_ring_mat.set_shader_parameter("emission_energy", energy)
	if _star_mat:
		_star_mat.set_shader_parameter("emission_energy", energy)


func _set_vis(v: bool) -> void:
	if _ring:
		_ring.visible = v
	if _star:
		_star.visible = v
