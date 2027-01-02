@tool
class_name VfxBossEffect
extends Node3D
## Base of every VFXKit effect: timeline clock, style, colours, signals. Subclasses fill _build() and _apply(t).

signal charge_started
signal impact
## Impact with a strength (1.0 = main hit) for camera shake etc.; impact_time holds its effect time (s).
signal impact_triggered(intensity: float)
signal afterglow_started
signal finished

const NOISE_PATH := "res://addons/vfxkit_boss/core/textures/noise_rgba.png"
const TIME_EPS := 0.02   # stepped-time tolerance (fraction of a step) against delta rounding
const AABB_FX := AABB(Vector3(-6, -1, -6), Vector3(12, 10, 12))

@export var autoplay := true
@export var loop := false
@export var size := 1.0:
	set(v):
		size = v
		scale = Vector3.ONE * v
@export var time_scale := 1.0
@export var color_main := Color(0.28, 0.6, 1.0):
	set(v):
		color_main = v
		_push_colors()
@export var color_sub := Color(0.22, 0.14, 0.8):
	set(v):
		color_sub = v
		_push_colors()
@export var color_hot := Color(0.86, 0.94, 1.0):
	set(v):
		color_hot = v
		_push_colors()
@export var style: VfxBossStyle:
	set(v):
		_unhook_style()
		style = v
		_hook_style()
@export var use_light := false
## Editor scrub (seconds, -1 = off).
@export_range(-1.0, 4.0, 0.01) var preview_time := -1.0:
	set(v):
		preview_time = v
		if is_inside_tree() and v >= 0.0:
			scrub(v)

var duration := 1.6
var t_impact := 0.45
var t_after := 0.67
var footprint := 0.0   # ground half size (m) for camera checks, 0 = unknown
var impact_time := 0.0   # effect time (s) of the last impact_triggered, for time-based listeners
var _t := 0.0
var _playing := false
var _mats: Array[ShaderMaterial] = []
var _hooked: VfxBossStyle
var _editor_style: VfxBossStyle
var _sent := 0
var _built := false
var _cut_at := -1.0   # effect time of stop(true), -1 = not stopped

const BUILT_MARK := &"vfx_built"
var _built_by := 0
## A piece the effect makes itself. Marked, so that a copy made with duplicate() drops the pieces that came along and builds its own.
static func _attach(to: Node, piece: Node) -> void:
	if to is VfxBossEffect:
		piece.set_meta(BUILT_MARK, true)
		to.add_child(piece, false, Node.INTERNAL_MODE_BACK)
	else:
		to.add_child(piece)

func _ready() -> void:
	scale = Vector3.ONE * size
	if _built_by == get_instance_id():   # a second _ready() of the same node (request_ready): the pieces are there
		_hook_style()
		_push_colors()
		return
	_built_by = get_instance_id()
	for c in get_children(true):
		if c.has_meta(BUILT_MARK):
			c.free()
	_build()
	_built = true
	_hook_style()
	_push_colors()
	if autoplay and not Engine.is_editor_hint():
		play()
	else:
		scrub(maxf(preview_time, 0.0))

func play(skip_charge := false) -> void:
	_t = t_impact if skip_charge else 0.0
	_sent = 1 if skip_charge else 0
	_cut_at = -1.0
	_playing = true
	visible = true
	if not skip_charge:
		_sent = 1
		charge_started.emit()
	_apply(_eff_t())

## fade = true: skip to the fade-out (or let a running fade finish), no more hits, no loop restart, finished at the end.
## fade = false: hide at once, finished is not sent.
func stop(fade := true) -> void:
	if fade and _playing:
		_cut()
		_t = maxf(_t, t_after)
		return
	_playing = false
	visible = false

## stop(true) bookkeeping: the main hit counts as sent, hits timed after this moment are dropped, loop does not restart.
func _cut() -> void:
	if _cut_at < 0.0:
		_cut_at = _t
	_sent = maxi(_sent, 2)

func scrub(t: float) -> void:
	_t = t
	_apply(_eff_t())

func is_playing() -> bool:
	return _playing

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _playing:
		return
	_apply(_eff_t())
	_t = _advance(_t, delta * time_scale)
	if _sent < 2 and _t >= t_impact:
		_sent = 2
		impact.emit()
		trigger_impact(1.0, t_impact)
	if _sent < 3 and _t >= t_after:
		_sent = 3
		afterglow_started.emit()
	if _t >= duration:
		if loop and _cut_at < 0.0:
			play()
		else:
			_playing = false
			_apply(duration)
			finished.emit()

## Send impact_triggered(intensity). at = effect time of the hit (s), -1 = now. Subclasses call this for extra hits.
func trigger_impact(intensity := 1.0, at := -1.0) -> void:
	if _cut_at >= 0.0 and at > _cut_at:
		return   # after stop(true): a timed hit that had not landed yet is dropped
	impact_time = _t if at < 0.0 else at
	impact_triggered.emit(intensity)

func _eff_t() -> float:
	var fps := _style().time_fps()
	return floorf(_t * fps + TIME_EPS) / fps if fps > 0.0 and _steps_timeline() else _t

## Stepped time locked to anchor (s): steps land on anchor + k x step (step <= 0 = the style fps; no fps = t unchanged), never < 0.
func _step_from(t: float, anchor: float, step := -1.0) -> float:
	if step <= 0.0:
		var fps := _style().time_fps()
		if fps <= 0.0:
			return t
		step = 1.0 / fps
	return maxf(0.0, anchor + floorf((t - anchor) / step + TIME_EPS) * step)

# ---- for subclasses ----
## The clock after dt more seconds (dt already holds time_scale). Subclasses may bend it.
func _advance(t: float, dt: float) -> float:
	return t + dt

## false = the whole timeline runs on the elapsed clock even when the style steps time; the effect steps chosen parts itself.
func _steps_timeline() -> bool:
	return true

func _build() -> void:
	pass

func _apply(_time: float) -> void:
	pass

func _mat(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.resource_local_to_scene = true
	var tex := load(NOISE_PATH) as Texture2D
	if tex:
		m.set_shader_parameter(&"u_noise", tex)
	_mats.append(m)
	return m

func _layer(mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB_FX
	_attach(self, mi)
	return mi

func _particles(mm: MultiMesh, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB_FX
	_attach(self, mi)
	return mi

func _set_all(param: StringName, value: Variant) -> void:
	for m in _mats:
		m.set_shader_parameter(param, value)

func _style() -> VfxBossStyle:
	if style != null:
		return style
	if Engine.is_editor_hint():
		if _editor_style == null:
			_editor_style = VfxBossStyle.make(VfxBossStyle.Preset.MODERN)
		return _editor_style
	return VFXBoss.active_style

func _hook_style() -> void:
	if not _built:
		return
	var s := _style()
	if _hooked != s and _hooked != null and _hooked.changed.is_connected(_apply_style):
		_hooked.changed.disconnect(_apply_style)
	_hooked = s
	if not s.changed.is_connected(_apply_style):
		s.changed.connect(_apply_style)
	_apply_style()

func _unhook_style() -> void:
	if _hooked != null and _hooked.changed.is_connected(_apply_style):
		_hooked.changed.disconnect(_apply_style)

func _apply_style() -> void:
	var s := _style()
	_set_all(&"u_style_a", s.style_a)
	_set_all(&"u_style_b", s.style_b)

func _push_colors() -> void:
	_set_all(&"color_main", Vector3(color_main.r, color_main.g, color_main.b))
	_set_all(&"color_sub", Vector3(color_sub.r, color_sub.g, color_sub.b))
	_set_all(&"color_hot", Vector3(color_hot.r, color_hot.g, color_hot.b))

static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

static func _hash(n: float) -> float:
	var v := sin(n * 12.9898 + 4.1414) * 43758.5453
	return v - floorf(v)
