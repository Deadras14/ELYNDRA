@tool
class_name SlashLiteVfx
extends Node3D
## 180-degree 3D horizontal slash sample (Physical color). Forward is -Z.
##
##   var fx := preload("res://vfx/slash_hit_lite/scenes/SlashLiteVfx.tscn").instantiate()
##   fx.autoplay = false; fx.free_on_finish = true; fx.size = 1.6
##   attacker.add_child(fx); fx.position = Vector3(0, 1.0, 0)
##   fx.play()

signal finished

const SHADER := preload("../shaders/slash_lite.gdshader")
const MESH_SCENE := preload("../meshes/slash_arc_180.glb")
const ARC_MASK := preload("../textures/slash_arc_mask.png")
const NOISE := preload("../textures/slash_erosion_noise.png")
const FADE_FROM := 0.28

@export_group("Look")
@export_range(0.0, 8.0) var energy := 1.0:
	set(v):
		energy = v
		if _mat:
			_mat.set_shader_parameter("emission_energy", energy)

@export_group("Placement")
@export var mirror_flip := false
@export_range(-180.0, 180.0) var tilt_deg := 0.0
@export_range(-90.0, 90.0) var pitch_deg := 0.0
@export_range(-180.0, 180.0) var yaw_deg := 0.0

@export_group("Timing")
@export_range(0.01, 1000.0, 0.01, "or_greater") var size := 1.5
@export_range(0.05, 5.0) var duration := 0.42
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
var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _t := -1.0
var _playing := false


func _ready() -> void:
	_build()
	_mi.visible = false
	if autoplay and not Engine.is_editor_hint():
		play()


func play() -> void:
	if _mi == null:
		_build()
	_t = 0.0
	_playing = true
	seek(0.0)


func stop() -> void:
	_playing = false
	if _mi:
		_mi.visible = false


func seek(t: float) -> void:
	if _mi == null:
		_build()
	var tt := t
	if step_fps > 0 and t > 0.0:
		tt = floor(t * step_fps) / float(step_fps)
	var x := tt / maxf(duration, 0.001)
	var u := x if x <= FADE_FROM else FADE_FROM + (x - FADE_FROM) / fade_stretch
	_pivot.scale = Vector3.ONE * size / _inherited_scale()
	_pivot.basis = Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), deg_to_rad(tilt_deg))).scaled(_pivot.scale)
	_mi.visible = t >= 0.0 and u >= 0.0 and u < 1.0
	if _mi.visible:
		_mat.set_shader_parameter("progress", clampf(u, 0.0, 1.0))
		_mat.set_shader_parameter("flip_dir", mirror_flip)
		_mat.set_shader_parameter("emission_energy", energy)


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
			_mi.visible = false
			finished.emit()
			if free_on_finish and not Engine.is_editor_hint():
				queue_free()
			return
	seek(_t)


func _inherited_scale() -> float:
	if not is_inside_tree():
		return 1.0
	var s := global_basis.get_scale()
	return maxf((absf(s.x) + absf(s.y) + absf(s.z)) / 3.0, 1e-4)


func _build() -> void:
	for c in get_children():
		if c.has_meta("_sllite"):
			c.free()
	_pivot = Node3D.new()
	_pivot.name = "_pivot"
	_pivot.set_meta("_sllite", true)
	add_child(_pivot)
	var inst := MESH_SCENE.instantiate()
	var found: Mesh = null
	for c in inst.find_children("*", "MeshInstance3D", true, false):
		found = (c as MeshInstance3D).mesh
		break
	inst.free()
	_mi = MeshInstance3D.new()
	_mi.name = "slash"
	_mi.mesh = found
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = 1
	_mat.set_shader_parameter("mask_tex", ARC_MASK)
	_mat.set_shader_parameter("noise_tex", NOISE)
	_mat.set_shader_parameter("emission_energy", energy)
	_mi.material_override = _mat
	_pivot.add_child(_mi)
