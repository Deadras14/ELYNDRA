@tool
class_name ModSlashLiteVfx
extends Node3D
## Free Lite Sample: Modern 3D Anime 180° Slash (`mod slash`, Physical color, mid-air).
## Forward is -Z. Adapts to any swing angle (`tilt_deg`, `mirror_flip`, or `swing_transform()`).
##
##   var fx := preload("res://vfx/slash_hit_lite/scenes/ModSlashLiteVfx.tscn").instantiate()
##   fx.autoplay = false; fx.free_on_finish = true; fx.size = 1.75
##   attacker.add_child(fx); fx.position = Vector3(0, 1.05, 0)
##   fx.play()

signal finished

const SHADER_SLASH  := preload("../shaders/mod_slash_lite.gdshader")
const SHADER_RIBBON := preload("../shaders/mod_ribbon_lite.gdshader")
const SHADER_PRT    := preload("../shaders/mod_sakuga_prt_lite.gdshader")
const MESH_ARC      := preload("../meshes/slash_modern_arc_180.glb")
const MASK_MODERN   := preload("../textures/slash_modern_mask.png")
const FLOW_MODERN   := preload("../textures/slash_modern_flow.png")

const S0_CORE   := Color(1.00, 0.98, 0.90)
const S1_HEAD   := Color(1.00, 0.68, 0.22)
const S2_BODY   := Color(0.96, 0.40, 0.52)
const S3_FRINGE := Color(0.88, 0.22, 1.00)
const COL_SPARK := Color(1.00, 0.52, 0.16)
const WIPE_HEAD := 0.095

@export_group("Look")
@export_range(0.1, 4.0) var energy := 1.0:
	set(v): energy = v; _apply_colors()
@export var use_refraction := true:
	set(v): use_refraction = v; _apply_colors()
@export_range(0.0, 0.12) var refraction_strength := 0.036:
	set(v): refraction_strength = v; _apply_colors()

@export_group("Placement")
@export var mirror_flip := false
@export_range(-180.0, 180.0) var tilt_deg := 0.0
@export_range(-90.0, 90.0) var pitch_deg := 0.0
@export_range(-180.0, 180.0) var yaw_deg := 0.0

@export_group("Timing")
@export_range(0.01, 1000.0, 0.01, "or_greater") var size := 1.7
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

static var _shared_quad: QuadMesh
static var _shared_ribbon: ArrayMesh

var _pivot: Node3D
var _world_fx: Node3D
var _main_mi: MeshInstance3D
var _start_glint: MeshInstance3D
var _ribbons: Array[Dictionary] = []
var _filaments: Array[Dictionary] = []
var _twinkles: Array[Dictionary] = []
var _start_glint_pos := Vector3.ZERO
var _baked_pivot_pos := Vector3.INF
var _configured_once := false
var _seed_counter := 1337
var _t := -1.0
var _playing := false


static func swing_basis(center: Vector3, tip_start: Vector3, tip_apex: Vector3) -> Basis:
	var vs := (tip_start - center).normalized()
	var va := (tip_apex - center).normalized()
	if vs.length_squared() < 0.001 or va.length_squared() < 0.001:
		return Basis.IDENTITY
	var z_ax := -va
	var cr := vs.cross(va)
	var y_ax := cr.normalized() if cr.length_squared() > 0.0001 else Vector3.UP
	var x_ax := y_ax.cross(z_ax).normalized()
	return Basis(x_ax, y_ax, z_ax)


static func swing_transform(center: Vector3, tip_start: Vector3, tip_apex: Vector3) -> Transform3D:
	return Transform3D(swing_basis(center, tip_start, tip_apex), center)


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
	if _main_mi == null or not is_instance_valid(_main_mi):
		_build()
	_seed_counter += 193
	_sync_pivot()
	_configure_trajectories()
	_apply_colors()
	_t = 0.0
	_playing = true
	seek(0.0)


func stop() -> void:
	_playing = false
	_set_visible_all(false)


func total_time() -> float:
	return maxf(duration * (WIPE_HEAD + (1.0 - WIPE_HEAD) * fade_stretch), 0.05)


func seek(t: float) -> void:
	if _main_mi == null or not is_instance_valid(_main_mi):
		_build()
	if t < 0.0:
		_set_visible_all(false)
		return
	_t = t
	_sync_pivot()
	if not _configured_once or (is_zero_approx(t) and is_inside_tree() and _pivot.global_position.distance_squared_to(_baked_pivot_pos) > 1e-6):
		_configure_trajectories()
		_apply_colors()

	var tt := t
	if step_fps > 0 and t > 0.0:
		tt = floor(t * step_fps) / float(step_fps)
	var x := tt / maxf(duration, 0.001)
	var u := x if x <= WIPE_HEAD else WIPE_HEAD + (x - WIPE_HEAD) / fade_stretch

	_main_mi.visible = u >= 0.0 and u < 1.0
	if _main_mi.visible:
		var m := _main_mi.material_override as ShaderMaterial
		m.set_shader_parameter("progress", clampf(u, 0.0, 1.0))
		m.set_shader_parameter("flip_dir", mirror_flip)
		m.set_shader_parameter("billboard_roll", deg_to_rad(tilt_deg))

	if _start_glint != null:
		var usg := tt / 0.080
		_start_glint.visible = usg >= 0.0 and usg < 1.0
		if _start_glint.visible:
			_start_glint.global_position = _start_glint_pos
			var eg := sin(PI * pow(usg, 0.6))
			var sg_sc := maxf(size * 0.45, 0.35)
			var mg := _start_glint.material_override as ShaderMaterial
			mg.set_shader_parameter("rot_rad", 0.14)
			mg.set_shader_parameter("quad_size", Vector2(0.85, 0.52) * sg_sc * eg)
			mg.set_shader_parameter("alpha_mul", eg)

	for rb: Dictionary in _ribbons:
		var nd: MeshInstance3D = rb["node"]
		var rt := tt - float(rb["delay"])
		var lf := float(rb["life"])
		nd.visible = rt >= 0.0 and rt < lf
		if nd.visible:
			var q := rt / lf
			var mr := nd.material_override as ShaderMaterial
			mr.set_shader_parameter("cur_t", rt)
			mr.set_shader_parameter("alpha_mul", sin(PI * pow(q, 0.62)))

	for fl: Dictionary in _filaments:
		var nd: MeshInstance3D = fl["node"]
		var ft := tt - float(fl["delay"])
		var lf := float(fl["life"])
		nd.visible = ft >= 0.0 and ft < lf
		if nd.visible:
			var q := ft / lf
			nd.global_position = (fl["p0"] as Vector3) + (fl["dir"] as Vector3) * (ft * 3.8 * maxf(size * 0.55, 0.05))
			var ef := sin(PI * pow(q, 0.55))
			var mf := nd.material_override as ShaderMaterial
			mf.set_shader_parameter("world_dir", fl["dir"])
			mf.set_shader_parameter("quad_size", Vector2(float(fl["len"]), float(fl["wid"]) * ef))
			mf.set_shader_parameter("alpha_mul", ef)

	for tw: Dictionary in _twinkles:
		var nd: MeshInstance3D = tw["node"]
		var twt := tt - float(tw["delay"])
		var lf := float(tw["life"])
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
			_seed_counter += 193
			_sync_pivot()
			_configure_trajectories()
			_t = 0.0
		else:
			_playing = false
			_set_visible_all(false)
			finished.emit()
			if free_on_finish and not Engine.is_editor_hint():
				queue_free()
			return
	seek(_t)


func _sync_pivot() -> void:
	if _pivot == null:
		return
	var rot_b := Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), deg_to_rad(tilt_deg)))
	if is_inside_tree():
		_pivot.global_basis = (global_basis.orthonormalized() * rot_b).scaled(Vector3.ONE * size)
		if _world_fx != null:
			_world_fx.global_transform = Transform3D.IDENTITY
	else:
		_pivot.rotation = Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), deg_to_rad(tilt_deg))
		_pivot.scale = Vector3.ONE * size


static func _ensure_shared_meshes() -> void:
	if _shared_quad == null:
		_shared_quad = QuadMesh.new()
		_shared_quad.size = Vector2(1.0, 1.0)
		_shared_quad.custom_aabb = AABB(Vector3(-16, -16, -16), Vector3(32, 32, 32))
	if _shared_ribbon == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs := 16
		for i in segs:
			var u0 := float(i) / float(segs)
			var u1 := float(i + 1) / float(segs)
			st.set_uv(Vector2(u0, 0.0)); st.add_vertex(Vector3(u0, -0.5, 0.0))
			st.set_uv(Vector2(u1, 0.0)); st.add_vertex(Vector3(u1, -0.5, 0.0))
			st.set_uv(Vector2(u0, 1.0)); st.add_vertex(Vector3(u0,  0.5, 0.0))
			st.set_uv(Vector2(u1, 0.0)); st.add_vertex(Vector3(u1, -0.5, 0.0))
			st.set_uv(Vector2(u1, 1.0)); st.add_vertex(Vector3(u1,  0.5, 0.0))
			st.set_uv(Vector2(u0, 1.0)); st.add_vertex(Vector3(u0,  0.5, 0.0))
		_shared_ribbon = st.commit()
		_shared_ribbon.custom_aabb = AABB(Vector3(-32, -32, -32), Vector3(64, 64, 64))


func _mesh_from(scene: PackedScene) -> Mesh:
	var n := scene.instantiate()
	var found: Mesh = null
	for c in n.find_children("*", "MeshInstance3D", true, false):
		found = (c as MeshInstance3D).mesh
		break
	n.free()
	return found


func _make_prt_node(kind: int, prio: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _shared_quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = SHADER_PRT
	m.render_priority = prio
	m.set_shader_parameter("p_kind", kind)
	mi.material_override = m
	mi.visible = false
	_world_fx.add_child(mi)
	return mi


func _make_ribbon_node(prio: int = 5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _shared_ribbon
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = SHADER_RIBBON
	m.render_priority = prio
	mi.material_override = m
	mi.visible = false
	_world_fx.add_child(mi)
	return mi


func _build() -> void:
	_ensure_shared_meshes()
	for c in get_children():
		if c.has_meta("_umod_lite"):
			c.free()
	_ribbons.clear()
	_filaments.clear()
	_twinkles.clear()
	_configured_once = false

	_pivot = Node3D.new()
	_pivot.name = "_pivot"
	_pivot.set_meta("_umod_lite", true)
	add_child(_pivot)

	_world_fx = Node3D.new()
	_world_fx.name = "_world_fx"
	_world_fx.top_level = true
	_world_fx.set_meta("_umod_lite", true)
	add_child(_world_fx)

	_main_mi = MeshInstance3D.new()
	_main_mi.mesh = _mesh_from(MESH_ARC)
	_main_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = SHADER_SLASH
	sm.render_priority = 2
	sm.set_shader_parameter("mask_tex", MASK_MODERN)
	sm.set_shader_parameter("flow_tex", FLOW_MODERN)
	sm.set_shader_parameter("across_mode", 0)
	sm.set_shader_parameter("wipe_head", WIPE_HEAD)
	sm.set_shader_parameter("wipe_tail", 0.12)
	sm.set_shader_parameter("tail_end", 0.24)
	sm.set_shader_parameter("min_span", 0.76)
	sm.set_shader_parameter("follow_spin", 0.07)
	sm.set_shader_parameter("start_scale", 0.95)
	sm.set_shader_parameter("end_scale", 1.03)
	sm.set_shader_parameter("expand_axes", Vector3(1, 0, 1))
	sm.set_shader_parameter("heavy_mode", false)
	_main_mi.material_override = sm
	_main_mi.visible = false
	_pivot.add_child(_main_mi)

	_start_glint = _make_prt_node(0, 5)
	for _i in 6:
		_ribbons.append({"node": _make_ribbon_node(5), "delay": 0.0, "life": 0.25})
	for _i in 6:
		_filaments.append({"node": _make_prt_node(4, 5), "p0": Vector3.ZERO, "dir": Vector3.FORWARD, "delay": 0.0, "life": 0.15, "len": 1.2, "wid": 0.02})
	for _i in 3:
		_twinkles.append({"node": _make_prt_node(2, 6), "p0": Vector3.ZERO, "delay": 0.04, "life": 0.14, "sz": 0.18, "rot0": 0.0, "rot_spd": 1.5})


func _sample_local_edge(u: float) -> Array[Vector3]:
	var flip_s := -1.0 if mirror_flip else 1.0
	var ang := deg_to_rad(-6.0 + 192.0 * u)
	var r_out := 0.86 + 0.18 * sin(PI * pow(clampf(u, 0.0, 1.0), 0.86))
	var lp := Vector3(cos(ang) * r_out * 0.96 * flip_s, 0.0, -sin(ang) * r_out * 1.10)
	var lt := Vector3(-sin(ang) * 0.96 * flip_s, 0.0, -cos(ang) * 1.10).normalized()
	return [lp, lt]


func _configure_trajectories() -> void:
	if _pivot == null or not is_inside_tree():
		return
	_configured_once = true
	var center := _pivot.global_position
	_baked_pivot_pos = center
	var basis := _pivot.global_basis.orthonormalized()
	var reach := maxf(size, 0.01)
	var sc_fac := maxf(reach / 1.85, 0.01)
	var aabb_sc := Vector3.ONE * maxf(sc_fac, 1.0)

	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_counter

	_start_glint_pos = center + basis * (_sample_local_edge(0.02)[0] * reach)
	if _start_glint != null:
		_start_glint.scale = aabb_sc

	var n_wake := _ribbons.size()
	for i in n_wake:
		var rb: Dictionary = _ribbons[i]
		var u := lerpf(0.28, 0.94, (float(i) + rng.randf_range(0.1, 0.8)) / float(max(n_wake, 1)))
		var edge := _sample_local_edge(u)
		var wp := center + basis * (edge[0] * reach)
		var wt := (basis * edge[1] + Vector3(rng.randf_range(-0.10, 0.10), rng.randf_range(-0.18, 0.12), rng.randf_range(-0.10, 0.10))).normalized()
		rb["delay"] = u * 0.036
		rb["life"] = rng.randf_range(0.20, 0.34)
		var rb_node := rb["node"] as MeshInstance3D
		rb_node.global_position = wp
		rb_node.scale = aabb_sc
		var mr := rb_node.material_override as ShaderMaterial
		mr.set_shader_parameter("p0", wp)
		mr.set_shader_parameter("v0", wt * rng.randf_range(7.5, 13.5) * sc_fac)
		mr.set_shader_parameter("trail_span", rng.randf_range(0.06, 0.11))
		mr.set_shader_parameter("ribbon_width", rng.randf_range(0.011, 0.019) * sc_fac)
		mr.set_shader_parameter("grav", 7.5 * sc_fac)
		mr.set_shader_parameter("drag_k", 3.4)
		mr.set_shader_parameter("use_floor", false)
		mr.set_shader_parameter("floor_y", -1e9)

	var n_fil := _filaments.size()
	for k in n_fil:
		var fl: Dictionary = _filaments[k]
		var u := lerpf(0.20, 0.92, (float(k) + 0.4) / float(max(n_fil, 1)))
		var edge := _sample_local_edge(u)
		var lp := edge[0] * rng.randf_range(0.88, 1.08) + Vector3(0, rng.randf_range(-0.08, 0.08), 0)
		fl["p0"] = center + basis * (lp * reach)
		fl["dir"] = (basis * edge[1]).normalized()
		fl["delay"] = u * 0.032 + rng.randf_range(0.0, 0.02)
		fl["life"] = rng.randf_range(0.11, 0.20)
		fl["len"] = rng.randf_range(0.95, 1.75) * sc_fac
		fl["wid"] = rng.randf_range(0.016, 0.030) * sc_fac
		(fl["node"] as MeshInstance3D).scale = aabb_sc

	for k in _twinkles.size():
		var tw: Dictionary = _twinkles[k]
		var u := rng.randf_range(0.45, 0.92)
		var edge := _sample_local_edge(u)
		var lp := edge[0] * rng.randf_range(0.92, 1.05) + Vector3(0, rng.randf_range(-0.05, 0.08), 0)
		tw["p0"] = center + basis * (lp * reach)
		tw["delay"] = 0.03 + rng.randf_range(0.0, 0.09)
		tw["life"] = rng.randf_range(0.10, 0.18)
		tw["sz"] = rng.randf_range(0.15, 0.25) * sc_fac
		tw["rot0"] = rng.randf_range(0.0, PI * 0.5)
		tw["rot_spd"] = rng.randf_range(-3.0, 3.0)
		(tw["node"] as MeshInstance3D).scale = aabb_sc


func _apply_colors() -> void:
	if _main_mi == null or not is_instance_valid(_main_mi):
		return
	var m := _main_mi.material_override as ShaderMaterial
	m.set_shader_parameter("stop0_core", S0_CORE)
	m.set_shader_parameter("stop1_head", S1_HEAD)
	m.set_shader_parameter("stop2_body", S2_BODY)
	m.set_shader_parameter("stop3_fringe", S3_FRINGE)
	m.set_shader_parameter("hdr_power", 5.4 * energy)
	m.set_shader_parameter("body_opacity", 0.84)
	m.set_shader_parameter("use_refraction", use_refraction)
	m.set_shader_parameter("refract_strength", refraction_strength)

	if _start_glint != null:
		var mg := _start_glint.material_override as ShaderMaterial
		mg.set_shader_parameter("col_core", S0_CORE)
		mg.set_shader_parameter("col_mid", S2_BODY)
		mg.set_shader_parameter("col_tail", S3_FRINGE)
		mg.set_shader_parameter("hdr_energy", 5.0 * energy)

	for rb: Dictionary in _ribbons:
		var mr := (rb["node"] as MeshInstance3D).material_override as ShaderMaterial
		mr.set_shader_parameter("col_head", S0_CORE)
		mr.set_shader_parameter("col_tail", COL_SPARK)
		mr.set_shader_parameter("hdr_energy", 3.4 * energy)

	for fl: Dictionary in _filaments:
		var mf := (fl["node"] as MeshInstance3D).material_override as ShaderMaterial
		mf.set_shader_parameter("col_core", S0_CORE)
		mf.set_shader_parameter("col_mid", S1_HEAD)
		mf.set_shader_parameter("col_tail", S3_FRINGE)
		mf.set_shader_parameter("hdr_energy", 6.4 * energy)

	for tw: Dictionary in _twinkles:
		var mt := (tw["node"] as MeshInstance3D).material_override as ShaderMaterial
		mt.set_shader_parameter("col_core", S0_CORE)
		mt.set_shader_parameter("col_mid", S2_BODY)
		mt.set_shader_parameter("col_tail", S3_FRINGE)
		mt.set_shader_parameter("hdr_energy", 7.2 * energy)


func _set_visible_all(v: bool) -> void:
	if _main_mi != null:
		_main_mi.visible = v
	if _start_glint != null:
		_start_glint.visible = v
	for arr in [_ribbons, _filaments, _twinkles]:
		for item: Dictionary in arr:
			var nd := item.get("node") as MeshInstance3D
			if nd != null:
				nd.visible = v
