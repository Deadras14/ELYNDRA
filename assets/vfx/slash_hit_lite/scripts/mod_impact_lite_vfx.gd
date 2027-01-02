@tool
class_name ModImpactLiteVfx
extends Node3D
## Free Lite Sample: Modern 3D Anime Hit Impact (`mod hit`, Physical color).
## 4-point needle cross glint + cut slit + prism air-lens shockwave + cel sliver chips.
##
##   var fx := preload("res://vfx/slash_hit_lite/scenes/ModImpactLiteVfx.tscn").instantiate()
##   fx.autoplay = false; fx.free_on_finish = true; fx.size = 0.95; fx.hit_direction = swing_dir
##   get_tree().current_scene.add_child(fx); fx.global_position = hit_surface_pos
##   fx.play()

signal finished

const SHADER_PRT   := preload("../shaders/mod_particles_lite.gdshader")
const SHADER_SHOCK := preload("../shaders/mod_shockwave_lite.gdshader")

const S0_CORE   := Color(1.00, 0.98, 0.90)
const S1_HEAD   := Color(1.00, 0.68, 0.22)
const S2_BODY   := Color(0.96, 0.40, 0.52)
const S3_FRINGE := Color(0.88, 0.22, 1.00)
const FADE_FROM := 0.20

@export_group("Look")
@export_range(0.1, 4.0) var energy := 1.0:
	set(v): energy = v; _apply_colors()
@export var use_refraction := true:
	set(v): use_refraction = v; _apply_colors()
@export_range(0.0, 0.12) var refraction_strength := 0.036:
	set(v): refraction_strength = v; _apply_colors()

@export_group("Placement")
@export var hit_direction := Vector3.RIGHT
@export var randomize_rotation := true

@export_group("Timing")
@export_range(0.01, 1000.0, 0.01, "or_greater") var size := 0.95
@export_range(0.05, 5.0) var duration := 0.45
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

static var _shared_quad: QuadMesh

var _world_fx: Node3D
var _glint_mi: MeshInstance3D
var _slit_mi: MeshInstance3D
var _shock_mi: MeshInstance3D
var _chips: Array[Dictionary] = []
var _twinkles: Array[Dictionary] = []
var _origin := Vector3.ZERO
var _baked_pos := Vector3.INF
var _cut_dir := Vector3.RIGHT
var _glint_rot := -0.10
var _configured_once := false
var _seed_counter := 2411
var _t := -1.0
var _playing := false


func _ready() -> void:
	_build()
	_apply_colors()
	_set_visible_all(false)
	if autoplay and not Engine.is_editor_hint():
		_playing = true
		_t = 0.0
		call_deferred("_autoplay_start")


func _autoplay_start() -> void:
	if _playing and _t == 0.0 and not _configured_once:
		play()


func play() -> void:
	if _glint_mi == null or not is_instance_valid(_glint_mi):
		_build()
	_seed_counter += 157
	_configure_burst()
	_apply_colors()
	_t = 0.0
	_playing = true
	seek(0.0)


func stop() -> void:
	_playing = false
	_set_visible_all(false)


func total_time() -> float:
	return duration * (FADE_FROM + (1.0 - FADE_FROM) * fade_stretch)


func seek(t: float) -> void:
	if _glint_mi == null or not is_instance_valid(_glint_mi):
		_build()
	if t < 0.0:
		_set_visible_all(false)
		return
	_t = t
	if _world_fx != null and is_inside_tree():
		_world_fx.global_transform = Transform3D.IDENTITY
	if not _configured_once or (is_zero_approx(t) and is_inside_tree() and global_position.distance_squared_to(_baked_pos) > 1e-6):
		_configure_burst()
		_apply_colors()

	var tt := t
	if step_fps > 0 and t > 0.0:
		tt = floor(t * step_fps) / float(step_fps)
	var time_scale_f := duration / 0.45
	var sc := maxf(size, 0.01)

	var glint_dur := 0.10 * time_scale_f
	var uhg := tt / maxf(glint_dur, 0.01)
	_glint_mi.visible = uhg >= 0.0 and uhg < 1.0
	if _glint_mi.visible:
		_glint_mi.global_position = _origin
		var eh := sin(PI * pow(uhg, 0.48))
		var mg := _glint_mi.material_override as ShaderMaterial
		mg.set_shader_parameter("rot_rad", _glint_rot)
		mg.set_shader_parameter("quad_size", Vector2(1.48, 0.85) * (1.25 * sc) * (0.55 + 0.55 * eh))
		mg.set_shader_parameter("alpha_mul", eh)

	var slit_dur := 0.12 * time_scale_f
	var ucs := tt / maxf(slit_dur, 0.01)
	_slit_mi.visible = ucs >= 0.0 and ucs < 1.0
	if _slit_mi.visible:
		_slit_mi.global_position = _origin
		var ecs := sin(PI * pow(ucs, 0.40))
		var slen := 1.72 * sc
		var swid := 0.038 * sc
		var ms := _slit_mi.material_override as ShaderMaterial
		ms.set_shader_parameter("world_dir", _cut_dir)
		ms.set_shader_parameter("quad_size", Vector2(slen * (0.65 + 0.35 * smoothstep(0.0, 0.25, ucs)), swid * ecs))
		ms.set_shader_parameter("alpha_mul", ecs)

	var shk_dur := 0.18 * time_scale_f * fade_stretch
	var ushk := tt / maxf(shk_dur, 0.01)
	_shock_mi.visible = ushk >= 0.0 and ushk < 1.0
	if _shock_mi.visible:
		_shock_mi.global_position = _origin
		var msh := _shock_mi.material_override as ShaderMaterial
		msh.set_shader_parameter("radius_world", 1.22 * sc)
		msh.set_shader_parameter("progress", clampf(ushk, 0.0, 1.0))

	for ch: Dictionary in _chips:
		var nd: MeshInstance3D = ch["node"]
		var ct := tt - float(ch["delay"])
		var lf := float(ch["life"]) * time_scale_f * lerpf(1.0, fade_stretch, 0.5)
		nd.visible = ct >= 0.0 and ct < lf
		if nd.visible:
			var q := ct / lf
			var drag := (1.0 - exp(-9.5 * ct)) / 9.5
			nd.global_position = (ch["p0"] as Vector3) + (ch["vel"] as Vector3) * drag + Vector3(0, -3.5 * sc * ct * ct * 0.5, 0)
			var snap_sc := smoothstep(0.0, 0.12, q) * (1.0 - pow(q, 2.4))
			var mc := nd.material_override as ShaderMaterial
			mc.set_shader_parameter("world_dir", (ch["vel"] as Vector3).normalized())
			mc.set_shader_parameter("quad_size", Vector2(float(ch["len"]) * (0.45 + 0.65 * snap_sc), float(ch["wid"]) * snap_sc))
			mc.set_shader_parameter("alpha_mul", 1.0 - smoothstep(0.82, 1.0, q))
			mc.set_shader_parameter("life_q", q)

	for tw: Dictionary in _twinkles:
		var nd: MeshInstance3D = tw["node"]
		var twt := tt - float(tw["delay"])
		var lf := float(tw["life"]) * time_scale_f
		nd.visible = twt >= 0.0 and twt < lf
		if nd.visible:
			var q := twt / lf
			nd.global_position = tw["p0"]
			var et := sin(PI * pow(q, 0.5))
			var mt := nd.material_override as ShaderMaterial
			mt.set_shader_parameter("rot_rad", float(tw["rot0"]) + twt * float(tw["rot_spd"]))
			mt.set_shader_parameter("quad_size", Vector2.ONE * float(tw["sz"]) * et)
			mt.set_shader_parameter("alpha_mul", et)


func _process(delta: float) -> void:
	if not _playing:
		return
	_t += delta
	if _t >= total_time():
		if loop:
			_seed_counter += 157
			_configure_burst()
			_t = 0.0
		else:
			_playing = false
			_set_visible_all(false)
			finished.emit()
			if free_on_finish and not Engine.is_editor_hint():
				queue_free()
			return
	seek(_t)


static func _ensure_quad() -> void:
	if _shared_quad == null:
		_shared_quad = QuadMesh.new()
		_shared_quad.size = Vector2(1.0, 1.0)
		_shared_quad.custom_aabb = AABB(Vector3(-16, -16, -16), Vector3(32, 32, 32))


func _make_prt_node(kind: int, prio: int, seed_v: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _shared_quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = SHADER_PRT
	m.render_priority = prio
	m.set_shader_parameter("p_kind", kind)
	m.set_shader_parameter("shape_seed", seed_v)
	mi.material_override = m
	mi.visible = false
	_world_fx.add_child(mi)
	return mi


func _build() -> void:
	_ensure_quad()
	for c in get_children():
		if c.has_meta("_umod_imp_lite"):
			c.free()
	_chips.clear()
	_twinkles.clear()
	_configured_once = false

	_world_fx = Node3D.new()
	_world_fx.name = "_world_fx"
	_world_fx.top_level = true
	_world_fx.set_meta("_umod_imp_lite", true)
	add_child(_world_fx)

	_glint_mi = _make_prt_node(0, 6)
	_slit_mi = _make_prt_node(4, 6)

	_shock_mi = MeshInstance3D.new()
	_shock_mi.mesh = _shared_quad
	_shock_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = SHADER_SHOCK
	sm.render_priority = 1
	_shock_mi.material_override = sm
	_shock_mi.visible = false
	_world_fx.add_child(_shock_mi)

	for i in 12:
		_chips.append({"node": _make_prt_node(1, 6, fposmod(float(i) * 0.317 + 0.11, 1.0)), "p0": Vector3.ZERO, "vel": Vector3.RIGHT, "delay": 0.0, "life": 0.20, "len": 0.20, "wid": 0.028})
	for i in 2:
		_twinkles.append({"node": _make_prt_node(2, 6, fposmod(float(i) * 0.519, 1.0)), "p0": Vector3.ZERO, "delay": 0.02, "life": 0.14, "sz": 0.18, "rot0": 0.0, "rot_spd": 2.0})


func _configure_burst() -> void:
	if _world_fx == null or not is_inside_tree():
		return
	_configured_once = true
	_world_fx.global_transform = Transform3D.IDENTITY
	_origin = global_position
	_baked_pos = _origin
	var sc := maxf(size, 0.01)
	var aabb_sc := Vector3.ONE * maxf(sc, 1.0)
	_glint_mi.scale = aabb_sc
	_slit_mi.scale = aabb_sc
	_shock_mi.scale = aabb_sc

	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_counter

	if hit_direction.length_squared() > 1e-6:
		_cut_dir = hit_direction.normalized()
	else:
		var ra := rng.randf_range(-0.85, 0.85) if randomize_rotation else 0.35
		_cut_dir = Vector3(cos(ra), sin(ra), 0.0).normalized()
	_glint_rot = rng.randf_range(-0.18, 0.18) if randomize_rotation else -0.10

	for ch: Dictionary in _chips:
		var spread := Vector3(rng.randf_range(-0.65, 0.65), rng.randf_range(-0.38, 0.68), rng.randf_range(-0.65, 0.65))
		var cdir := (_cut_dir * rng.randf_range(0.65, 1.45) + spread).normalized()
		ch["p0"] = _origin + spread * (0.06 * sc)
		ch["vel"] = cdir * rng.randf_range(9.0, 17.5) * sc
		ch["delay"] = rng.randf_range(0.0, 0.028)
		ch["life"] = rng.randf_range(0.15, 0.27)
		ch["len"] = rng.randf_range(0.13, 0.25) * sc
		ch["wid"] = rng.randf_range(0.020, 0.036) * sc
		(ch["node"] as MeshInstance3D).scale = aabb_sc

	for tw: Dictionary in _twinkles:
		var off := Vector3(rng.randf_range(-0.32, 0.32), rng.randf_range(-0.26, 0.32), rng.randf_range(-0.22, 0.22)) * sc
		tw["p0"] = _origin + off
		tw["delay"] = 0.018 + rng.randf_range(0.0, 0.07)
		tw["life"] = rng.randf_range(0.10, 0.18)
		tw["sz"] = rng.randf_range(0.14, 0.24) * sc
		tw["rot0"] = rng.randf_range(0.0, PI * 0.5)
		tw["rot_spd"] = rng.randf_range(-3.0, 3.0)
		(tw["node"] as MeshInstance3D).scale = aabb_sc


func _apply_colors() -> void:
	if _glint_mi == null or not is_instance_valid(_glint_mi):
		return
	var mg := _glint_mi.material_override as ShaderMaterial
	mg.set_shader_parameter("col_core", S0_CORE)
	mg.set_shader_parameter("col_mid", S2_BODY)
	mg.set_shader_parameter("col_tail", S3_FRINGE)
	mg.set_shader_parameter("hdr_energy", 6.0 * energy)

	var ms := _slit_mi.material_override as ShaderMaterial
	ms.set_shader_parameter("col_core", S0_CORE)
	ms.set_shader_parameter("col_mid", S1_HEAD)
	ms.set_shader_parameter("col_tail", S3_FRINGE)
	ms.set_shader_parameter("hdr_energy", 7.2 * energy)

	var msh := _shock_mi.material_override as ShaderMaterial
	msh.set_shader_parameter("ring_tint", S1_HEAD)
	msh.set_shader_parameter("use_refraction", use_refraction)
	msh.set_shader_parameter("strength", refraction_strength)

	for ch: Dictionary in _chips:
		var mc := (ch["node"] as MeshInstance3D).material_override as ShaderMaterial
		mc.set_shader_parameter("col_core", S0_CORE)
		mc.set_shader_parameter("col_mid", S2_BODY)
		mc.set_shader_parameter("col_tail", S3_FRINGE)
		mc.set_shader_parameter("hdr_energy", 3.2 * energy)

	for tw: Dictionary in _twinkles:
		var mt := (tw["node"] as MeshInstance3D).material_override as ShaderMaterial
		mt.set_shader_parameter("col_core", S0_CORE)
		mt.set_shader_parameter("col_mid", S2_BODY)
		mt.set_shader_parameter("col_tail", S3_FRINGE)
		mt.set_shader_parameter("hdr_energy", 7.2 * energy)


func _set_visible_all(v: bool) -> void:
	if _glint_mi != null:
		_glint_mi.visible = v
	if _slit_mi != null:
		_slit_mi.visible = v
	if _shock_mi != null:
		_shock_mi.visible = v
	for arr in [_chips, _twinkles]:
		for item: Dictionary in arr:
			var nd := item.get("node") as MeshInstance3D
			if nd != null:
				nd.visible = v
