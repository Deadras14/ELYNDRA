@tool
extends VfxBossAttack
## Guillotine Crown — six outer strikes, closing cage, central executioner (hit / finished_strike / sfx_cue, contains_point).

signal hit(index: int, pos: Vector3)
signal finished_strike

@export var ring_radius := 5.30:
	set(value):
		ring_radius = maxf(value, 0.8)
		_attack_changed()

## World direction toward the key light the sword shader shades with (independent of scene lights).
@export var key_light_dir := Vector3(-0.483, 0.825, -0.296)
## Measuring switch: only the round contact shadows stay visible.
var debug_blob_only := false
## Measuring switch: only the hexagonal collapse slabs stay visible.
var debug_slab_only := false
## Measuring switch: temporarily re-enable legacy shockwave rings for detector sanity check.
var debug_force_rings := false

const MODEL := preload("res://addons/vfxkit_boss/effects/guillotine_crown/meshes/guillotine.glb")
const SWORD_SH := preload("res://addons/vfxkit_boss/effects/guillotine_crown/shaders/m_guillotine_sword_modern.gdshader")
const TELE_SH := preload("res://addons/vfxkit_boss/effects/guillotine_crown/shaders/m_guillotine_telegraph_modern.gdshader")
const CRACK_SH := preload("res://addons/vfxkit_boss/effects/guillotine_crown/shaders/m_guillotine_crack_modern.gdshader")
const SHOCK_SH := preload("res://addons/vfxkit_boss/effects/guillotine_crown/shaders/m_guillotine_shock_modern.gdshader")
const DUST_SH := preload("res://addons/vfxkit_boss/effects/guillotine_crown/shaders/m_guillotine_dust_modern.gdshader")
const BITS_SH := preload("res://addons/vfxkit_boss/effects/guillotine_crown/shaders/m_guillotine_bits_modern.gdshader")
const BLOB_SH := preload("res://addons/vfxkit_boss/effects/guillotine_crown/shaders/m_guillotine_blob_modern.gdshader")
const SLAB_SH := preload("res://addons/vfxkit_boss/effects/guillotine_crown/shaders/m_guillotine_slab_modern.gdshader")

# ---- Timeline constants (30 fps, total 3.967 s = F119) ----
const TOTAL_DURATION := 119.0 / 30.0
const EXEC_SHIFT_F := 23.0
const OUTER_COUNT := 6
const OUTER_WIDTH_MUL := 1.3
const OUTER_LEN := 5.0
const EXEC_LEN := 9.0
const OUTER_BLADE := 3.50 # tip to lower guard
const RING_BASE_DEG := 40.0
const RING_SPIN_DEG := 7.0
const T_AIM_START := 0.36
const T_AIM_END := 0.66

const T_EXEC_APPEAR_START := 35.0 / 30.0
const T_EXEC_LIFT_START := 75.0 / 30.0
const T_EXEC_HIT := 83.0 / 30.0
const T_BLAST := 86.0 / 30.0
const CUES := [
	[35.0 / 30.0, &"exec_appear"],
	[47.0 / 30.0, &"cage_close"],
	[75.0 / 30.0, &"exec_lift"],
	[T_EXEC_HIT, &"exec_hit"],
	[T_BLAST, &"collapse"],
	[94.0 / 30.0, &"dissolve"],
]
const EXEC_FLOAT_Y := 2.39
const EXEC_PEAK_Y := 3.00                  # Highest peak keeping pommel >= 16 px below top edge on F46..F60
const EXEC_MAX_DEPTH_M := 0.35
const EXEC_YAW_DEG := -58.0                # Wide face (+Z) squarely toward main camera (azimuth 58 deg)

# Star-like opposite-side drop order: 1(front-R) -> 4(back-L) -> 0(far-R) -> 3(far-L) -> 5(back-R) -> 2(front-L)
const DROP_ORDER := [1, 4, 0, 3, 5, 2]
const SECTOR_ORDER := [1, 4, 0, 3, 5, 2]
const SLABS_PER_SECTOR := 4
const SLAB_COUNT := OUTER_COUNT * SLABS_PER_SECTOR
const CAGE_DUST_PER_SWORD := 3
# Exact 30 fps hit beat (F26..F46, intervals 3-5-3-6-3F: tak-tak - tak-tak - tak-tak)
const ORDER_HIT_T := [26.0 / 30.0, 29.0 / 30.0, 34.0 / 30.0, 37.0 / 30.0, 43.0 / 30.0, 46.0 / 30.0]

# Indexed in ring order (0..5 at 60 deg steps). Contact pose precedes damage beat by one frame.
const OUTER_SPEC := [
	{"order":2, "float_y":3.45, "face":40.0, "hover_tilt":13.0, "lift_m":0.90, "lift_f":3, "fall":2, "exposed":0.72,
	 "tilt_rad":19.0, "tilt_tan":7.0, "twist":73.0, "wob_deg":2.1, "wob_f":5, "crack_f":3.5, "react_f":2.6, "jolt_tilt":1.95},
	{"order":0, "float_y":1.95, "face":0.0, "hover_tilt":2.0, "lift_m":0.85, "lift_f":2, "fall":2, "exposed":0.62,
	 "tilt_rad":6.0, "tilt_tan":1.0, "twist":-39.0, "wob_deg":1.8, "wob_f":5, "crack_f":2.5, "react_f":0.8, "jolt_tilt":1.85},
	{"order":5, "float_y":3.70, "face":-10.0, "hover_tilt":9.0, "lift_m":1.10, "lift_f":4, "fall":3, "exposed":0.66,
	 "tilt_rad":6.0, "tilt_tan":-2.0, "twist":27.0, "wob_deg":3.2, "wob_f":8, "crack_f":3.0, "react_f":0.0, "jolt_tilt":2.20},
	{"order":3, "float_y":2.60, "face":30.0, "hover_tilt":0.0, "lift_m":1.00, "lift_f":3, "fall":3, "exposed":0.70,
	 "tilt_rad":18.0, "tilt_tan":-5.0, "twist":81.0, "wob_deg":2.6, "wob_f":7, "crack_f":3.0, "react_f":1.6, "jolt_tilt":1.80},
	{"order":1, "float_y":3.10, "face":-35.0, "hover_tilt":15.0, "lift_m":1.05, "lift_f":4, "fall":3, "exposed":0.62,
	 "tilt_rad":10.0, "tilt_tan":10.0, "twist":-33.0, "wob_deg":3.6, "wob_f":9, "crack_f":2.5, "react_f":2.1, "jolt_tilt":2.10},
	{"order":4, "float_y":2.25, "face":60.0, "hover_tilt":5.0, "lift_m":0.95, "lift_f":4, "fall":3, "exposed":0.64,
	 "tilt_rad":12.0, "tilt_tan":-14.0, "twist":11.0, "wob_deg":2.8, "wob_f":7, "crack_f":3.5, "react_f":1.2, "jolt_tilt":2.00},
]

# Per-sword deterministic variation so 6 outer impacts do not read as copies
const OUTER_SPARK_COUNTS := [8, 6, 9, 7, 8, 6]   # sum = 44 (6..9 per sword)
const OUTER_CHIP_COUNTS := [4, 5, 3, 5, 4, 3]    # sum = 24 (3..5 per sword)
const OUTER_DUST_COUNTS := [6, 5, 6, 5, 6, 6]    # sum = 34
const OUTER_MOTE_COUNTS := [8, 7, 9, 8, 6, 10]   # sum = 48 (6..10 per sword)

const EXEC_DEBRIS_COUNT := 36                     # 28..40 chunks (6 large + 30 medium/small)
const EXEC_DUST_COUNT := 24
const EXEC_SPARK_COUNT := 24
const EXEC_MOTE_COUNT := 26                       # 20..30 motes

# Stage 8: pre-execution pulse train (launch frame, travel frames); arrivals at 60,65,69,72,74,76
const PULSE_START_F := [57.0, 62.0, 66.0, 69.0, 72.5, 74.5]
const PULSE_DUR_F := [3.0, 3.0, 3.0, 3.0, 1.5, 1.5]
const PULSE_ARRIVE_F := [60.0, 65.0, 69.0, 72.0, 74.0, 76.0]
# Stage 8: 6 big chunks - apex height (m), size, spin rate (rad/s), local spin axis (x=radial, y=up, z=tangent)
const BIG_APEX_M := [0.28, 0.64, 0.33, 0.54, 0.30, 0.60]
const BIG_SIZE_M := [0.34, 0.24, 0.38, 0.20, 0.30, 0.40]
const BIG_SPIN := [16.5, 7.6, 14.0, 8.6, 15.0, 8.6]
const CHARGE_DISC_GAIN := 0.75
const CHARGE_DISC_F := [60.0, 65.0, 68.0, 71.0, 73.0, 75.0]
const CHARGE_LIGHT_GAIN := 1.8
const DEB_LAUNCH_SPREAD_F := 3.0
const BOUNCE_CHIPS := [9, 21, 30]
const BIG_AXIS := [Vector3(0.15, 0.20, 1.0), Vector3(1.0, 0.35, 0.10), Vector3(0.10, 1.0, 0.45), Vector3(0.70, -0.45, 0.55), Vector3(-0.45, 0.60, -0.70), Vector3(0.60, 0.65, -0.40)]

const BIG_AABB := AABB(Vector3(-18, -4, -24), Vector3(36, 26, 36))

var _outer_swords: Array[MeshInstance3D] = []
var _outer_mats: Array[ShaderMaterial] = []
var _exec_sword: MeshInstance3D
var _exec_mat: ShaderMaterial

var _tele_rings: Array[MeshInstance3D] = []
var _tele_mats: Array[ShaderMaterial] = []
var _tele_center: MeshInstance3D
var _tele_center_mat: ShaderMaterial

var _boundary: MeshInstance3D
var _scar: MeshInstance3D
var _slab_pit: MeshInstance3D
var _cracks: Array[MeshInstance3D] = []
var _crack_mats: Array[ShaderMaterial] = []
var _edge_cracks: Array[MeshInstance3D] = []
var _edge_crack_mats: Array[ShaderMaterial] = []
var _slab_mm: MultiMeshInstance3D
var _slab_mat: ShaderMaterial

# ---- Stage 3 impact / finish layers (9 draw calls + 1 shadowless OmniLight3D) ----
var _flash_disc: MeshInstance3D
var _flash_disc_mat: ShaderMaterial
var _flash_pillar: MeshInstance3D
var _flash_pillar_mat: ShaderMaterial
var _exec_ring: MeshInstance3D
var _exec_ring_mat: ShaderMaterial
var _outer_rings_mm: MultiMeshInstance3D
var _dust_exec_mm: MultiMeshInstance3D
var _dust_outer_mm: MultiMeshInstance3D
var _debris_mm: MultiMeshInstance3D
var _sparks_mm: MultiMeshInstance3D
var _motes_mm: MultiMeshInstance3D
var _impact_light: OmniLight3D
var _blob_mm: MultiMeshInstance3D   # round contact shadows: 6 outer + executioner

var _next_hit := 0
var _next_cue := 0
var _exec_wob_deg := 0.0
var _outer_wob_deg: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _outer_jolt_deg: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _logged_slab_f70 := false
var _last_deb_log_f := -1

func play(skip_charge := false) -> void:
	_next_hit = OUTER_COUNT if skip_charge else 0
	_next_cue = 0
	_logged_slab_f70 = false
	_last_deb_log_f = -1
	super.play(skip_charge)

## Same as get_strike_time().
func get_exec_hit_time() -> float:
	return get_strike_time()

func _hit_shapes() -> Array:
	return [shape_disc(target_pos, ring_radius, T_EXEC_HIT)]

func _safe_point(from_local: Vector3) -> Vector3:
	var out := Vector3(from_local.x - target_pos.x, 0.0, from_local.z - target_pos.z)
	if out.length_squared() < 0.000001:
		out = Vector3.RIGHT
	var edge := target_pos + out.normalized() * (ring_radius + player_radius / _unit())
	return Vector3(edge.x, from_local.y, edge.z)

## The cage is closed and the executioner waits above it.
func _hold_range() -> Vector2:
	return Vector2(1.57, 2.50)

func _strike_at() -> float:
	return T_EXEC_HIT

func _danger_at() -> float:
	return T_EXEC_APPEAR_START

func _steps_timeline() -> bool:
	return false

func _build() -> void:
	duration = TOTAL_DURATION
	t_impact = T_EXEC_HIT
	t_after = T_BLAST
	footprint = ring_radius + 1.5

	var inst := MODEL.instantiate()
	var gs_mesh: Mesh = null
	var ex_mesh: Mesh = null
	for child in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.name == "Greatsword":
			gs_mesh = mi.mesh
		elif mi.name == "ExecutionerSword":
			ex_mesh = mi.mesh
	inst.queue_free()

	for i in OUTER_COUNT:
		var mat := _make_mat(SWORD_SH)
		mat.set_shader_parameter(&"sword_half_w", 0.76)
		mat.set_shader_parameter(&"seed", float(i) * 1.73 + 0.41)
		var mi := _make_layer(gs_mesh, mat)
		_outer_swords.append(mi)
		_outer_mats.append(mat)

	_exec_mat = _make_mat(SWORD_SH)
	_exec_mat.set_shader_parameter(&"sword_half_w", 1.55)
	_exec_mat.set_shader_parameter(&"seed", 9.37)
	_exec_sword = _make_layer(ex_mesh, _exec_mat)

	var quad := PlaneMesh.new()
	quad.size = Vector2(1.0, 1.0)
	for i in OUTER_COUNT:
		var tmat := _make_mat(TELE_SH)
		tmat.render_priority = 1
		tmat.set_shader_parameter(&"is_center", 0.0)
		tmat.set_shader_parameter(&"ring_width", 0.085)
		var tmi := _make_layer(quad, tmat)
		_tele_rings.append(tmi)
		_tele_mats.append(tmat)

	_tele_center_mat = _make_mat(TELE_SH)
	_tele_center_mat.render_priority = 1
	_tele_center_mat.set_shader_parameter(&"is_center", 1.0)
	_tele_center_mat.set_shader_parameter(&"ring_width", 0.06)
	_tele_center = _make_layer(quad, _tele_center_mat)

	var boundary_mat := _make_mat(TELE_SH)
	boundary_mat.set_shader_parameter(&"boundary", true)
	_boundary = _make_layer(quad, boundary_mat)
	var scar_mat := _make_mat(CRACK_SH)
	scar_mat.set_shader_parameter(&"contact", true)
	scar_mat.render_priority = 3
	_scar = _make_layer(quad, scar_mat)

	var pit_mat := _make_mat(CRACK_SH)
	pit_mat.set_shader_parameter(&"hex_pit", true)
	pit_mat.render_priority = 1
	_slab_pit = _make_layer(quad, pit_mat)

	var strip := _make_crack_strip_mesh()
	for i in OUTER_COUNT:
		var cmat := _make_mat(CRACK_SH)
		cmat.render_priority = 2
		cmat.set_shader_parameter(&"seed", float(i) * 2.17 + 0.53)
		cmat.set_shader_parameter(&"brightness", 1.0)
		var cmi := _make_layer(strip, cmat)
		_cracks.append(cmi)
		_crack_mats.append(cmat)

	for i in OUTER_COUNT:
		var emat := _make_mat(CRACK_SH)
		emat.render_priority = 2
		emat.set_shader_parameter(&"from_both_ends", true)
		emat.set_shader_parameter(&"brightness", 0.7)
		emat.set_shader_parameter(&"seed", float(i) * 3.41 + 11.7)
		var emi := _make_layer(strip, emat)
		_edge_cracks.append(emi)
		_edge_crack_mats.append(emat)

	_slab_mat = _make_mat(SLAB_SH)
	_slab_mat.render_priority = 0
	_slab_mm = _make_mm_layer(_make_slab_mesh(), _slab_mat, SLAB_COUNT)

	# ---- Stage 3 impact & finish layers ----
	_flash_disc_mat = _make_mat(SHOCK_SH)
	_flash_disc_mat.render_priority = 6
	_flash_disc_mat.set_shader_parameter(&"mode", 0)
	_flash_disc = _make_layer(quad, _flash_disc_mat)

	_flash_pillar_mat = _make_mat(SHOCK_SH)
	_flash_pillar_mat.render_priority = 7
	_flash_pillar_mat.set_shader_parameter(&"mode", 1)
	_flash_pillar = _make_layer(_make_pillar_mesh(), _flash_pillar_mat)

	_exec_ring_mat = _make_mat(SHOCK_SH)
	_exec_ring_mat.render_priority = 5
	_exec_ring_mat.set_shader_parameter(&"mode", 2)
	_exec_ring = _make_layer(quad, _exec_ring_mat)

	var outer_ring_mat := _make_mat(SHOCK_SH)
	outer_ring_mat.render_priority = 5
	outer_ring_mat.set_shader_parameter(&"mode", 3)
	_outer_rings_mm = _make_mm_layer(quad, outer_ring_mat, OUTER_COUNT)

	var bquad := QuadMesh.new()
	bquad.size = Vector2(1.0, 1.0)

	var dust_exec_mat := _make_mat(DUST_SH)
	dust_exec_mat.render_priority = 4
	_dust_exec_mm = _make_mm_layer(bquad, dust_exec_mat, EXEC_DUST_COUNT)

	var dust_outer_mat := _make_mat(DUST_SH)
	dust_outer_mat.render_priority = 4
	var outer_dust_total := 0
	for c in OUTER_DUST_COUNTS:
		outer_dust_total += c
	_dust_outer_mm = _make_mm_layer(bquad, dust_outer_mat, outer_dust_total + OUTER_COUNT * CAGE_DUST_PER_SWORD)

	var debris_mat := _make_mat(BITS_SH)
	debris_mat.render_priority = 5
	debris_mat.set_shader_parameter(&"mode", 0)
	var outer_chip_total := 0
	for c in OUTER_CHIP_COUNTS:
		outer_chip_total += c
	_debris_mm = _make_mm_layer(_make_rock_mesh(), debris_mat, EXEC_DEBRIS_COUNT + outer_chip_total)

	var sparks_mat := _make_mat(BITS_SH)
	sparks_mat.render_priority = 8
	sparks_mat.set_shader_parameter(&"mode", 1)
	var outer_spark_total := 0
	for c in OUTER_SPARK_COUNTS:
		outer_spark_total += c
	_sparks_mm = _make_mm_layer(bquad, sparks_mat, outer_spark_total + EXEC_SPARK_COUNT)

	var motes_mat := _make_mat(BITS_SH)
	motes_mat.render_priority = 7
	motes_mat.set_shader_parameter(&"mode", 2)
	var outer_mote_total := 0
	for c in OUTER_MOTE_COUNTS:
		outer_mote_total += c
	_motes_mm = _make_mm_layer(bquad, motes_mat, outer_mote_total + EXEC_MOTE_COUNT)

	var blob_mat := _make_mat(BLOB_SH)
	blob_mat.render_priority = -1
	_blob_mm = _make_mm_layer(quad, blob_mat, OUTER_COUNT + 1)

	_impact_light = OmniLight3D.new()
	_impact_light.shadow_enabled = false
	_impact_light.light_color = Color(0.62, 0.26, 1.0)
	_impact_light.omni_attenuation = 0.45
	_impact_light.light_energy = 0.0
	_impact_light.visible = false
	VfxBossEffect._attach(self, _impact_light)

	finished.connect(func(): visible = false)

func _make_mat(sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	if sh == SWORD_SH:
		m.set_shader_parameter(&"relief_map", preload("res://addons/vfxkit_boss/effects/guillotine_crown/textures/steel_n.png"))
		m.set_shader_parameter(&"steel_map", preload("res://addons/vfxkit_boss/effects/guillotine_crown/textures/steel_surface.png"))
		m.set_shader_parameter(&"rune_map", preload("res://addons/vfxkit_boss/effects/guillotine_crown/textures/rune.png"))
	m.resource_local_to_scene = true
	_mats.append(m)
	return m

func _make_layer(mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = BIG_AABB
	mi.visible = false
	VfxBossEffect._attach(self, mi)
	return mi

func _make_mm_layer(mesh: Mesh, mat: ShaderMaterial, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.instance_count = count
	mm.mesh = mesh
	var zero_xf := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -100.0, 0.0))
	for i in count:
		mm.set_instance_transform(i, zero_xf)
		mm.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, 0.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = BIG_AABB
	mi.visible = false
	VfxBossEffect._attach(self, mi)
	return mi

func _make_crack_strip_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var segs := 28
	for k in segs + 1:
		var u := float(k) / float(segs)
		st.set_uv(Vector2(u, 0.0))
		st.add_vertex(Vector3(u, 0.0, -0.5))
		st.set_uv(Vector2(u, 1.0))
		st.add_vertex(Vector3(u, 0.0, 0.5))
	return st.commit()

func _make_pillar_mesh() -> ArrayMesh:
	# Open-ended tapered low cylinder (height 1.18 m <= 1.2 m)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 20
	var r_bot := 0.86
	var r_top := 0.42
	var h := 1.18
	for k in segs:
		var u0 := float(k) / float(segs)
		var u1 := float(k + 1) / float(segs)
		var a0 := u0 * TAU
		var a1 := u1 * TAU
		var n0 := Vector3(cos(a0), 0.15, sin(a0)).normalized()
		var n1 := Vector3(cos(a1), 0.15, sin(a1)).normalized()
		var b0 := Vector3(cos(a0) * r_bot, 0.0, sin(a0) * r_bot)
		var b1 := Vector3(cos(a1) * r_bot, 0.0, sin(a1) * r_bot)
		var t0 := Vector3(cos(a0) * r_top, h, sin(a0) * r_top)
		var t1 := Vector3(cos(a1) * r_top, h, sin(a1) * r_top)
		st.set_normal(n0); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(b0)
		st.set_normal(n1); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
		st.set_normal(n1); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(t1)
		st.set_normal(n0); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(b0)
		st.set_normal(n1); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(t1)
		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(t0)
	return st.commit()

func _make_rock_mesh() -> ArrayMesh:
	# Angular faceted stone chunk normalized to ~1.0 m diameter (flat per-face normals)
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var raw_v := [
		Vector3(-1, phi, 0), Vector3(1, phi, 0), Vector3(-1, -phi, 0), Vector3(1, -phi, 0),
		Vector3(0, -1, phi), Vector3(0, 1, phi), Vector3(0, -1, -phi), Vector3(0, 1, -phi),
		Vector3(phi, 0, -1), Vector3(phi, 0, 1), Vector3(-phi, 0, -1), Vector3(-phi, 0, 1),
	]
	var verts: Array[Vector3] = []
	for k in raw_v.size():
		var v: Vector3 = raw_v[k].normalized()
		# Deterministic angular cragginess per vertex
		var s := 0.36 + 0.20 * _hash(float(k) * 3.17 + 1.1)
		v.x *= s * 1.12
		v.y *= s * 0.78
		v.z *= s * 0.96
		verts.append(v)
	const FACES := [
		[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],
		[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],
		[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],
		[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1],
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in FACES:
		var a := verts[tri[0]]
		var b := verts[tri[1]]
		var c := verts[tri[2]]
		var n := (b - a).cross(c - a).normalized()
		# Ensure outward normal (convex around origin)
		if n.dot((a + b + c) / 3.0) < 0.0:
			n = -n
			var tmp := b
			b = c
			c = tmp
		st.set_normal(n); st.add_vertex(a)
		st.set_normal(n); st.add_vertex(b)
		st.set_normal(n); st.add_vertex(c)
	return st.commit()

func _make_slab_mesh() -> ArrayMesh:
	# Irregular angular fractured stone slab (~1.0 m XZ, height 1.0 m from y=-0.5 to +0.5)
	const RING := [
		Vector2(0.50, 0.08),
		Vector2(0.28, 0.45),
		Vector2(-0.18, 0.47),
		Vector2(-0.49, 0.14),
		Vector2(-0.41, -0.34),
		Vector2(0.06, -0.47),
		Vector2(0.44, -0.30),
	]
	var n := RING.size()
	var top_in: Array[Vector3] = []
	var top_out: Array[Vector3] = []
	var bot: Array[Vector3] = []
	for k in n:
		var p: Vector2 = RING[k]
		top_in.append(Vector3(p.x * 0.88, 0.50, p.y * 0.88))
		top_out.append(Vector3(p.x, 0.34, p.y))
		bot.append(Vector3(p.x * 1.02, -0.50, p.y * 1.02))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var emit_tri := func(a: Vector3, b: Vector3, c: Vector3):
		var fn := (c - a).cross(b - a).normalized()
		if fn.dot((a + b + c) / 3.0) < 0.0:
			fn = -fn
			var tmp := b
			b = c
			c = tmp
		st.set_normal(fn); st.add_vertex(a)
		st.set_normal(fn); st.add_vertex(b)
		st.set_normal(fn); st.add_vertex(c)
	var top_c := Vector3(0.0, 0.50, 0.0)
	var bot_c := Vector3(0.0, -0.50, 0.0)
	for k in n:
		var kn := (k + 1) % n
		emit_tri.call(top_c, top_in[kn], top_in[k])
		emit_tri.call(top_in[k], top_in[kn], top_out[kn])
		emit_tri.call(top_in[k], top_out[kn], top_out[k])
		emit_tri.call(top_out[k], top_out[kn], bot[kn])
		emit_tri.call(top_out[k], bot[kn], bot[k])
		emit_tri.call(bot_c, bot[k], bot[kn])
	return st.commit()

func _push_colors() -> void:
	pass

func _ring_spin(t: float) -> float:
	var eased := smoothstep(T_AIM_START, T_AIM_END, t)
	return deg_to_rad(RING_BASE_DEG + RING_SPIN_DEG * eased)

func _sword_azimuth(i: int, spin_rad: float) -> float:
	return spin_rad + deg_to_rad(float(i) * 60.0)

func _sword_ground_pos(i: int, spin_rad: float) -> Vector3:
	var ang := _sword_azimuth(i, spin_rad)
	return target_pos + Vector3(cos(ang) * ring_radius, 0.0, sin(ang) * ring_radius)

func _sword_land_pos(i: int) -> Vector3:
	return _sword_ground_pos(i, _ring_spin(T_AIM_END))

func _ring_basis(radial: Vector3) -> Basis:
	var r := Vector3(radial.x, 0.0, radial.z).normalized()
	var tang := Vector3.UP.cross(r).normalized()
	return Basis(tang, Vector3.UP, r)

func _ringdown(age: float, span: float) -> float:
	if age < 1.0:
		return smoothstep(0.0, 1.0, age)
	var reverse := roundf(span * 0.55)
	if age < reverse:
		return lerpf(1.0, -0.4, smoothstep(1.0, reverse, age))
	return -0.4 * (1.0 - smoothstep(reverse, span, age))

# Lateral recoil starts after the last penetration frame and settles at F69.
func _exec_wobble_deg(frames: float) -> float:
	if frames <= 0.0 or frames >= 7.0:
		return 0.0
	var k := frames - 1.0 # 0 at f63, 1 at f64, 2 at f65, 3 at f66, 4 at f67, 5 at f68, 6 at f69
	const KEYS := [2.80, 1.35, -1.35, -0.80, 0.68, 0.22, 0.0]
	var idx := int(floor(k))
	if idx < 0:
		return KEYS[0] * frames
	if idx >= KEYS.size() - 1:
		return 0.0
	var frac := k - float(idx)
	return lerpf(KEYS[idx], KEYS[idx + 1], frac)

func _outer_closed_tilt_rad(spec: Dictionary, f: float) -> float:
	var base_tilt := deg_to_rad(float(spec.tilt_rad))
	var target_in := -deg_to_rad(9.0 + 0.35 * float(spec.tilt_rad))
	var c0 := 47.0 + float(spec.order)
	if f <= c0:
		return base_tilt
	var cu := clampf((f - c0) / 4.0, 0.0, 1.0)
	var ce := cu * cu * (3.0 - 2.0 * cu)
	var tilt := lerpf(base_tilt, target_in, ce)
	var ov_in := smoothstep(c0 + 2.6, c0 + 4.0, f)
	var ov_out := 1.0 - smoothstep(c0 + 4.0, c0 + 5.0, f)
	tilt -= deg_to_rad(2.0) * ov_in * ov_out
	return tilt

func _outer_planted_xf(i: int) -> Transform3D:
	var spec: Dictionary = OUTER_SPEC[i]
	var pos := _sword_land_pos(i)
	var radial := (pos - target_pos).normalized()
	var base := _ring_basis(radial)
	var tilt := -deg_to_rad(9.0 + 0.35 * float(spec.tilt_rad))
	var sweep := deg_to_rad(float(spec.tilt_tan))
	var twist := deg_to_rad(float(spec.twist) + float(spec.face))
	var depth := OUTER_BLADE * (1.0 - float(spec.exposed)) + (0.30 + 0.06 * float(i % 3))
	var b := base * Basis(Vector3.RIGHT, tilt) * Basis(Vector3.FORWARD, sweep)
	var tip := pos - b.y * depth
	b = b * Basis(Vector3.UP, twist)
	return Transform3D(b, tip)

func _update_outer_sword(i: int, t: float, spin: float) -> void:
	var spec: Dictionary = OUTER_SPEC[i]
	var order: int = spec.order
	var f := t * 30.0
	var fe := f - EXEC_SHIFT_F
	var hit_f := float(ORDER_HIT_T[order]) * 30.0
	var contact := hit_f - 1.0
	var start := contact - float(spec.fall)
	var age := f - contact
	var summon := f - roundf(i * 1.2)
	var reveal := clampf(pow(maxf(summon, 0.0) / 6.0, 1.06), 0.0, 1.0)
	# Clear both blade shoulders on the second frame of the sweep.
	reveal += 0.075 * maxf(0.0, 1.0 - absf(summon - 2.0))
	var dissolve := clampf((fe - 71.0 - order * 0.8) / 9.0, 0.0, 1.0)
	var mi := _outer_swords[i]
	var mat := _outer_mats[i]
	_outer_wob_deg[i] = 0.0
	_outer_jolt_deg[i] = 0.0
	mi.visible = reveal > 0.0001 and dissolve < 0.9999
	if not mi.visible:
		_set_blob(i, Vector3.ZERO, 0.0, 0.0)
		return
	var depth := OUTER_BLADE * (1.0 - float(spec.exposed))
	var extra_depth := 0.30 + 0.06 * float(i % 3)
	mat.set_shader_parameter(&"reveal", reveal)
	mat.set_shader_parameter(&"dissolve_raw", dissolve)
	# Sweep slightly past ground depth so jagged edge exits smoothly underground before invisible
	mat.set_shader_parameter(&"dissolve", dissolve * (1.0 - (depth + extra_depth) / OUTER_LEN + 0.044))

	var pos := _sword_ground_pos(i, spin)
	var radial := (pos - target_pos).normalized()
	var base := _ring_basis(radial)
	var tilt := deg_to_rad(float(spec.tilt_rad))
	var sweep := deg_to_rad(float(spec.tilt_tan))
	var twist := deg_to_rad(float(spec.twist) + float(spec.face))
	var aim := smoothstep(T_AIM_START, T_AIM_END, t)
	var flash := 0.0
	var entry := 0.0
	var height := 0.0
	var tremor_deg := 0.0
	if age < 0.0:
		var lift := float(spec.lift_f)
		var f_lift_start := start - lift
		# 4-E: <= 0.5 deg tremor only during the 2F immediately before lift
		if f >= f_lift_start - 2.0 and f < f_lift_start:
			var tu := (f - (f_lift_start - 2.0)) / 2.0
			tremor_deg = 0.45 * sin(tu * PI * 3.0) * sin(tu * PI)
		var rise := smoothstep(f_lift_start, start, f)
		var hover := 0.12 * sin(t * 5.0 + i * 1.3) * (1.0 - aim)
		var fall := pow(clampf((f - start) / float(spec.fall), 0.0, 1.0), 1.50 + 0.30 * float(spec.fall))
		height = (float(spec.float_y) + hover + rise * float(spec.lift_m)) * (1.0 - fall)
		tilt += deg_to_rad(float(spec.hover_tilt)) * (1.0 - aim)
		sweep *= 0.70 + 0.30 * fall
	else:
		tilt = _outer_closed_tilt_rad(spec, f)
		entry = depth * smoothstep(0.0, 1.0, age)
		_outer_wob_deg[i] = float(spec.wob_deg) * _ringdown(age - 1.0, spec.wob_f)
		var j_age := fe - 63.0 - float(spec.react_f) * 0.5
		if j_age >= -0.0001:
			_outer_jolt_deg[i] = float(spec.jolt_tilt) * pow(1.0 - clampf(j_age / 7.2, 0.0, 1.0), 2.1)
			entry += extra_depth * smoothstep(0.0, 2.0, j_age)
		flash = exp(-0.8 * maxf(f - hit_f, 0.0)) if f >= hit_f - 0.001 else 0.0
	var b := base * Basis(Vector3.RIGHT, tilt) * Basis(Vector3.FORWARD, sweep + deg_to_rad(tremor_deg))
	var lateral := Vector3(0.52992, 0.0, 0.84805) * (1.0 if i in [0, 1, 5] else -1.0)
	b = Basis(b.y.cross(lateral).normalized(), deg_to_rad(_outer_wob_deg[i])) * b
	# Initial recoil pivots on the surface. The final shock rotates around the buried tip.
	var tip := pos + Vector3.UP * height - b.y * entry
	b = Basis(base.x, deg_to_rad(_outer_jolt_deg[i])) * b * Basis(Vector3.UP, twist)
	b = b * Basis.from_scale(Vector3(OUTER_WIDTH_MUL, 1.0, 1.0 + (OUTER_WIDTH_MUL - 1.0) * 0.5))
	mi.transform = Transform3D(b, tip)
	var bk := clampf(height / 4.3, 0.0, 1.0)
	_set_blob(i, pos, lerpf(0.42, 1.05, bk), lerpf(0.58, 0.16, bk) * minf(reveal, 1.0) * (1.0 - dissolve))

	# ---- Outer sword rune choreography (4-E, 4-B, 4-A) ----
	# F9..F21: ignite in DROP_ORDER every 2F: dim 0.25 -> 3F flash 2.7 -> hold 1.85
	var f_ign := 9.0 + float(order) * 2.0
	var rune_mult := 0.25
	if f >= f_ign:
		var iu := f - f_ign
		if iu < 3.0:
			var peak := sin(clampf(iu / 1.1, 0.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.8, 3.0, iu))
			var base_r := lerpf(0.25, 1.85, smoothstep(0.0, 1.0, iu))
			rune_mult = lerpf(base_r, 2.75, peak)
		else:
			rune_mult = 1.85
	# 4-B: Outer landing rune flash 3.0x on H..H+4
	if f >= hit_f - 0.001 and f < hit_f + 4.5:
		var hu := clampf((f - hit_f) / 4.0, 0.0, 1.0)
		rune_mult = maxf(rune_mult, lerpf(3.15, 1.85, pow(hu, 0.72)))
	# Stage 8: each pulse launch flares the outer runes, handing energy down the crack toward the executioner
	if f >= 56.999 and f < 78.0:
		for pi in PULSE_START_F.size():
			var g_age := f - float(PULSE_START_F[pi])
			if g_age >= -0.001 and g_age < 3.0:
				var give := exp(-1.15 * maxf(g_age, 0.0))
				rune_mult = maxf(rune_mult, lerpf(1.85, lerpf(2.55, 3.05, float(pi) / 5.0), give))
	# 4-E: Brief contrast dip on fe 58..59 (0.60x) right before exec slam
	if fe >= 57.0 and fe < 60.0:
		var dip := smoothstep(57.0, 58.0, fe) * (1.0 - smoothstep(59.6, 60.0, fe))
		rune_mult = lerpf(rune_mult, 0.58, dip)
	# 4-A: fe 61..66 exec shockwave surge (2.6x, extra pulse when shock ring reaches outer swords)
	if fe >= 60.0 and fe < 67.5:
		var sw_in := smoothstep(60.0, 61.0, fe)
		var sw_out := 1.0 - smoothstep(64.5, 67.0, fe)
		var ring_pass := exp(-pow((fe - 65.0) / 1.35, 2.0)) * 0.45
		rune_mult = maxf(rune_mult, lerpf(1.85, 2.65, clampf(sw_in * sw_out + ring_pass, 0.0, 1.0)))

	mat.set_shader_parameter(&"impact_flash", flash)
	mat.set_shader_parameter(&"rune_mult", rune_mult)
	mat.set_shader_parameter(&"rune_fill", 1.0)
	mat.set_shader_parameter(&"blade_edge_flash", 0.35 * flash)

func _exec_plunge_tip_y(f: float) -> float:
	if f < 55.0:
		var u := clampf((f - 52.0) / 3.0, 0.0, 1.0)
		return lerpf(EXEC_FLOAT_Y, EXEC_PEAK_Y, sin(u * PI * 0.5))
	if f <= 56.0:
		return EXEC_PEAK_Y
	if f < 60.0:
		const HEIGHTS := [1.0, 0.92, 0.77, 0.50, 0.0]
		var i := floori(f) - 56
		return EXEC_PEAK_Y * lerpf(HEIGHTS[i], HEIGHTS[i + 1], f - floorf(f))
	var push := clampf((f - 60.0) * 0.5, 0.0, 1.0)
	return -EXEC_MAX_DEPTH_M * push * (1.5 - 0.5 * push)

func _update_executioner(t: float) -> void:
	var f := t * 30.0
	var fe := f - EXEC_SHIFT_F
	_exec_sword.visible = t >= T_EXEC_APPEAR_START - 0.0001 and fe < 91.9999
	_exec_wob_deg = 0.0
	if not _exec_sword.visible:
		_set_blob(OUTER_COUNT, Vector3.ZERO, 0.0, 0.0)
		return
	var reveal := clampf((f - 35.0) / 12.0, 0.0, 1.0)
	var edge := 1.0 - smoothstep(46.0, 47.0, f)
	var dissolve := clampf((fe - 83.0) / 9.0, 0.0, 1.0)
	_exec_wob_deg = _exec_wobble_deg(fe - 62.0)
	var b := Basis(Vector3.UP, deg_to_rad(EXEC_YAW_DEG)) * Basis(Vector3.FORWARD, deg_to_rad(_exec_wob_deg))
	var tip_y := _exec_plunge_tip_y(fe)
	_exec_sword.transform = Transform3D(b, target_pos + Vector3.UP * tip_y)
	_exec_mat.set_shader_parameter(&"reveal", reveal)
	_exec_mat.set_shader_parameter(&"reveal_edge", edge)
	_exec_mat.set_shader_parameter(&"dissolve_raw", dissolve)
	_exec_mat.set_shader_parameter(&"dissolve", dissolve * (1.0 - EXEC_MAX_DEPTH_M / EXEC_LEN + 0.044))
	var blob_r := 1.0
	var blob_a := 0.70
	if f < 75.0:
		var u_wait := clampf((f - 35.0) / 40.0, 0.0, 1.0)
		blob_r = lerpf(2.4, 1.7, u_wait)
		blob_a = lerpf(0.34, 0.50, u_wait)
	elif fe < 56.0:
		var lift_u := clampf((tip_y - EXEC_FLOAT_Y) / maxf(EXEC_PEAK_Y - EXEC_FLOAT_Y, 0.01), 0.0, 1.0)
		blob_r = lerpf(1.7, 2.0, lift_u)
		blob_a = lerpf(0.50, 0.44, lift_u)
	elif fe < 60.0:
		var drop_u := 1.0 - clampf(maxf(tip_y, 0.0) / EXEC_PEAK_Y, 0.0, 1.0)
		blob_r = lerpf(2.0, 1.0, drop_u)
		blob_a = lerpf(0.44, 0.70, drop_u)
	var blob_scale := clampf(ring_radius / 5.30, 0.52, 1.0)
	var rev_blob := minf(reveal * 3.0, 1.0)
	_set_blob(OUTER_COUNT, target_pos, blob_r * blob_scale, blob_a * rev_blob * (1.0 - dissolve))

	# 4-E & 4-A: bottom-to-top charge fe 52..59 (1.5x -> 3.0x), slam flash fe 60..65 (4.5x within 3F)
	var rune_fill := 1.0
	var rune_mult := 1.75
	var blade_flash := 0.0
	var imp_flash := 0.0
	if f < 57.0:
		rune_fill = 0.08
		rune_mult = 1.50
	elif fe < 60.0:
		var s1 := smoothstep(60.0, 62.0, f)
		var s2 := smoothstep(65.0, 67.0, f)
		var s3 := smoothstep(69.0, 71.0, f)
		var s4 := smoothstep(72.0, 74.0, f)
		var s5 := smoothstep(75.0, 77.0, f)
		rune_fill = 0.08 + 0.46 * s1 + 0.08 * (s2 + s3 + s4 + s5) + 0.14 * smoothstep(77.0, 82.0, f)
		rune_mult = lerpf(1.50, 2.40, clampf((f - 57.0) / 18.0, 0.0, 1.0)) if f < 75.0 \
			else lerpf(2.40, 3.00, clampf((f - 75.0) / 7.0, 0.0, 1.0))
	elif fe < 65.5:
		var iu := clampf((fe - 60.0) / 5.0, 0.0, 1.0)
		var peak_3f := exp(-0.68 * (fe - 60.0))
		rune_mult = lerpf(1.80, 4.55, peak_3f)
		blade_flash = pow(1.0 - iu, 1.65)
		imp_flash = peak_3f
	else:
		rune_mult = 1.80

	# Stage 8: inner glow fills in steps at each pulse arrival, swelling through the hush (monotonic F57..F82)
	var inner := 0.0
	if f >= 57.0:
		var fc := minf(f, 82.0)
		inner = 0.04 * smoothstep(57.0, 60.0, fc)
		for ai in PULSE_ARRIVE_F.size():
			var a_f: float = PULSE_ARRIVE_F[ai]
			inner += lerpf(0.04, 0.075, float(ai) / 5.0) * smoothstep(a_f - 1.0, a_f + 0.25, fc)
		inner += 0.13 * smoothstep(77.0, 82.0, fc)
		if fe >= 60.0:
			inner *= exp(-0.6 * (fe - 60.0))
	_exec_mat.set_shader_parameter(&"inner_glow", inner)
	_exec_mat.set_shader_parameter(&"impact_flash", imp_flash * 0.55)
	_exec_mat.set_shader_parameter(&"rune_mult", rune_mult)
	_exec_mat.set_shader_parameter(&"rune_fill", rune_fill)
	_exec_mat.set_shader_parameter(&"blade_edge_flash", blade_flash)

func _update_telegraphs(t: float) -> void:
	if not show_telegraph or t >= TOTAL_DURATION - 0.0001:
		for m in _tele_rings:
			m.visible = false
		_tele_center.visible = false
		_boundary.visible = false
		return

	var f := t * 30.0
	var fe := f - EXEC_SHIFT_F
	_boundary.visible = f > 4.001 and fe < 61.999
	if _boundary.visible:
		var diameter := (ring_radius + 0.30) * 2.0 / 0.86
		_boundary.transform = Transform3D(Basis.from_scale(Vector3(diameter, 1.0, diameter)), target_pos + Vector3.UP * 0.018)
		var line := _boundary.material_override as ShaderMaterial
		line.set_shader_parameter(&"ring_width", 0.052 / diameter)
		var danger_k := smoothstep(35.0, 41.0, f)
		line.set_shader_parameter(&"pulse", danger_k)
		line.set_shader_parameter(&"opacity", lerpf(0.46, 0.72, danger_k) * smoothstep(4.0, 8.0, f) * (1.0 - smoothstep(59.0, 62.0, fe)))

	for i in OUTER_COUNT:
		var spec: Dictionary = OUTER_SPEC[i]
		var order: int = spec["order"]
		var t_hit: float = ORDER_HIT_T[order]
		var lift_dur := float(spec["lift_f"]) / 30.0
		var t_rev_start := roundf(i * 1.2) / 30.0
		var t_lift_start := t_hit - (1.0 + float(spec.fall)) / 30.0 - lift_dur

		var rmi := _tele_rings[i]
		var rmat := _tele_mats[i]
		var fade_in := smoothstep(t_rev_start, t_rev_start + 0.14, t)
		var fade_out := 1.0 - smoothstep(t_hit + 0.02, t_hit + 0.16, t)
		var op := fade_in * fade_out * 0.90
		if op <= 0.005:
			rmi.visible = false
			continue
		rmi.visible = true
		var gpos := _sword_land_pos(i)
		var warn := smoothstep(t_lift_start, t_hit, t)
		var sz := 1.40
		rmi.transform = Transform3D(Basis.from_scale(Vector3(sz, 1.0, sz)), Vector3(gpos.x, 0.024, gpos.z))
		rmat.set_shader_parameter(&"opacity", op)
		rmat.set_shader_parameter(&"pulse", warn)

	var c_in := smoothstep(0.12, 0.40, t)
	var c_out := 1.0 - smoothstep(T_EXEC_HIT, T_EXEC_HIT + 2.0 / 30.0, t)
	var c_op := c_in * c_out * lerpf(0.45, 0.90, smoothstep(T_EXEC_APPEAR_START, T_EXEC_LIFT_START, t))
	if c_op <= 0.005:
		_tele_center.visible = false
	else:
		_tele_center.visible = true
		var c_pulse := smoothstep(T_EXEC_LIFT_START, T_EXEC_HIT, t)
		var c_sz := clampf(ring_radius * 0.72, 1.8, 3.2)
		_tele_center.transform = Transform3D(Basis(Vector3.UP, -_ring_spin(T_AIM_END)) * Basis.from_scale(Vector3(c_sz, 1.0, c_sz)), Vector3(target_pos.x, 0.022, target_pos.z))
		_tele_center_mat.set_shader_parameter(&"opacity", c_op)
		_tele_center_mat.set_shader_parameter(&"pulse", c_pulse)

func _update_cracks(t: float) -> void:
	var f := 30.0 * t
	var fe := f - EXEC_SHIFT_F
	# Six-way traveling shock head: center (front=0) -> outer sword (front=1) across fe 60..63, then exits
	var surge := smoothstep(59.8, 60.4, fe)
	var front := -1.0
	if fe >= 59.999:
		front = (fe - 60.0) / 3.0 if fe <= 63.0 else 1.0 + (fe - 63.0) * 0.45
	var cool := clampf((fe - 63.0) / 25.0, 0.0, 1.0)
	var front_gain := 1.0
	var pulse_env := 0.0
	if fe < 59.999:
		for pi in range(PULSE_START_F.size() - 1, -1, -1):
			var p0: float = PULSE_START_F[pi]
			var pd: float = PULSE_DUR_F[pi]
			if f >= p0 - 0.001 and f <= p0 + pd + 1.001:
				front = 1.0 - clampf((f - p0) / pd, 0.0, 1.0)
				front_gain = lerpf(0.62, 1.20, float(pi) / 5.0) * (1.0 - smoothstep(p0 + pd, p0 + pd + 1.0, f))
				break
		for ai in PULSE_ARRIVE_F.size():
			var da: float = f - float(PULSE_ARRIVE_F[ai])
			var amp_a := lerpf(0.45, 0.80, float(ai) / 5.0)
			pulse_env += amp_a * (exp(-pow(da / 0.85, 2.0)) if da <= 0.0 else exp(-1.35 * da))
	var chg := smoothstep(57.0, 75.0, f) if fe < 59.999 else 0.0
	var hush := smoothstep(78.0, 79.1, f) if fe < 59.999 else 0.0
	var rad_bright := lerpf(1.0, 1.25, chg) * lerpf(1.0, 0.50, hush) * (1.0 + pulse_env)
	var edge_bright := 0.7 * lerpf(1.0, 1.357, chg) * lerpf(1.0, 0.55, hush) * (1.0 + 0.25 * pulse_env)

	_scar.visible = fe >= 59.999 and fe < 91.999
	if _scar.visible:
		_scar.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(EXEC_YAW_DEG)) * Basis.from_scale(Vector3(3.4, 1.0, 2.1)), target_pos + Vector3.UP * 0.036)
		var mat := _scar.material_override as ShaderMaterial
		mat.set_shader_parameter(&"surge", surge)
		mat.set_shader_parameter(&"cool", clampf((fe - 63.0) / 29.0, 0.0, 1.0))
		mat.set_shader_parameter(&"opacity", 1.0 - smoothstep(76.0, 92.0, fe))

	# Dark hexagonal underlay beneath collapsing slabs (fe 60.5..93.2)
	_slab_pit.visible = fe >= 60.499 and fe < 93.2
	if _slab_pit.visible:
		var pit_in := smoothstep(60.2, 62.6, fe)
		var pit_out := 1.0 - smoothstep(82.0, 93.0, fe)
		var pit_sz := ring_radius * 2.0
		_slab_pit.transform = Transform3D(Basis(Vector3.UP, -_ring_spin(T_AIM_END)) * Basis.from_scale(Vector3(pit_sz, 1.0, pit_sz)), target_pos + Vector3.UP * 0.020)
		var pmat := _slab_pit.material_override as ShaderMaterial
		pmat.set_shader_parameter(&"cool", cool)
		pmat.set_shader_parameter(&"opacity", pit_in * pit_out)

	for i in OUTER_COUNT:
		var spec: Dictionary = OUTER_SPEC[i]
		var order: int = spec["order"]
		var t_hit: float = ORDER_HIT_T[order]
		var crack_dur := float(spec["crack_f"]) / 30.0
		var cmi := _cracks[i]
		var cmat := _crack_mats[i]

		if t < t_hit - 0.03334 or fe >= 87.999:
			cmi.visible = false
			continue
		cmi.visible = true

		# Start strictly at the exact outer sword ground-entry point (ZERO detached ends!)
		var gpos := _sword_land_pos(i)
		var to_center := target_pos - gpos
		to_center.y = 0.0
		var dist := maxf(to_center.length(), 0.1)
		var dir_x := to_center / dist
		var dir_z := Vector3.UP.cross(dir_x).normalized()

		var prog := clampf((t - t_hit + 0.043) / crack_dur, 0.0, 1.0)
		var op := 1.0 - smoothstep(73.0, 88.0, fe)
		var strip_w := 1.85
		var start_p := gpos - dir_x * 0.08
		var span_len := dist + 0.08
		cmi.transform = Transform3D(Basis(dir_x * span_len, Vector3.UP, dir_z * strip_w), Vector3(start_p.x, 0.032, start_p.z))
		cmat.set_shader_parameter(&"progress", prog)
		cmat.set_shader_parameter(&"surge", surge)
		cmat.set_shader_parameter(&"front", front)
		cmat.set_shader_parameter(&"front_gain", front_gain)
		cmat.set_shader_parameter(&"brightness", rad_bright)
		cmat.set_shader_parameter(&"cool", cool)
		cmat.set_shader_parameter(&"opacity", op)

	# Perimeter hexagonal edge cracks (grow from both ends F48+i .. F53+i, closed by F58, independent of show_telegraph)
	var edge_surge := smoothstep(62.8, 64.0, fe) * 0.45
	for i in OUTER_COUNT:
		var emi := _edge_cracks[i]
		var emat := _edge_crack_mats[i]
		var f_start := 48.0 + float(i)
		if f < f_start - 0.001 or fe >= 87.999:
			emi.visible = false
			continue
		emi.visible = true
		var p0 := _sword_land_pos(i)
		var p1 := _sword_land_pos((i + 1) % OUTER_COUNT)
		var diff := p1 - p0
		diff.y = 0.0
		var dist := maxf(diff.length(), 0.1)
		var dir_x := diff / dist
		var dir_z := Vector3.UP.cross(dir_x).normalized()
		var prog := clampf((f - f_start) / 5.0, 0.0, 1.0)
		var op := (1.0 - smoothstep(73.0, 88.0, fe)) * 0.85
		var strip_w := 1.65 * 0.6
		emi.transform = Transform3D(Basis(dir_x * dist, Vector3.UP, dir_z * strip_w), Vector3(p0.x, 0.030, p0.z))
		emat.set_shader_parameter(&"progress", prog)
		emat.set_shader_parameter(&"surge", edge_surge)
		emat.set_shader_parameter(&"front", -1.0)
		emat.set_shader_parameter(&"brightness", edge_bright)
		emat.set_shader_parameter(&"cool", cool)
		emat.set_shader_parameter(&"opacity", op)

func _update_slabs(t: float) -> void:
	var fe := t * 30.0 - EXEC_SHIFT_F
	var zero_xf := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -100.0, 0.0))
	if fe < 60.999 or fe >= 93.2:
		_slab_mm.visible = false
		return
	var mm := _slab_mm.multimesh
	var spin_end := _ring_spin(T_AIM_END)
	var sc := ring_radius / 5.30
	var any_vis := false
	var do_slab_log := debug_slab_only and (not _logged_slab_f70) and absf(fe - 70.0) < 0.02
	if do_slab_log:
		_logged_slab_f70 = true
	# 3 varied slot tables per sector: [radial_frac, tangent_frac, sx_base, sz_base, tilt_sign]
	const SLOTS_TABLES := [
		[
			[0.29,  0.00, 0.96, 0.96,  1.0],
			[0.52,  0.00, 1.02, 1.52, -1.0],
			[0.72, -0.18, 0.96, 1.30,  1.0],
			[0.72,  0.18, 0.96, 1.30, -1.0],
		],
		[
			[0.26, -0.05, 0.80, 1.25,  1.0],
			[0.50,  0.10, 1.30, 0.85, -1.0],
			[0.74, -0.16, 0.70, 1.10,  1.0],
			[0.66,  0.22, 1.15, 0.75, -1.0],
		],
		[
			[0.33,  0.06, 1.20, 0.80,  1.0],
			[0.55, -0.10, 0.75, 1.45, -1.0],
			[0.70,  0.17, 1.05, 1.05,  1.0],
			[0.78, -0.12, 0.65, 0.90, -1.0],
		],
	]
	for s in OUTER_COUNT:
		var sec_ord: int = SECTOR_ORDER[s]
		var ang0 := _sword_azimuth(s, spin_end)
		var ang_mid := ang0 + PI / 6.0
		var dir_r := Vector3(cos(ang_mid), 0.0, sin(ang_mid))
		var dir_t := Vector3(-sin(ang_mid), 0.0, cos(ang_mid))
		var slots: Array = SLOTS_TABLES[(s * 2 + 1) % 3]
		for m in SLABS_PER_SECTOR:
			var idx := s * SLABS_PER_SECTOR + m
			var sd := float(s * 13 + m * 5) * 2.71 + 1.3
			var h1 := _hash(sd)
			var h2 := _hash(sd + 7.3)
			var h3 := _hash(sd + 15.9)
			var h4 := _hash(sd + 23.1)
			var sl: Array = slots[m]
			var r_frac := float(sl[0])
			var f_start := 59.75 + 3.45 * r_frac + float(sec_ord) * 0.06 + h4 * 0.18
			var age := fe - f_start
			if age < -0.001:
				mm.set_instance_transform(idx, zero_xf)
				mm.set_instance_custom_data(idx, Color(0.0, 0.0, 0.0, 0.0))
				continue
			any_vis = true
			var r_dist := (r_frac + (h1 - 0.5) * 0.025) * ring_radius
			var t_dist := (float(sl[1]) + (h2 - 0.5) * 0.025) * ring_radius
			var sx := float(sl[2]) * lerpf(0.48, 1.55, h3) * sc
			var sz := float(sl[3]) * lerpf(0.48, 1.55, h4) * sc
			var thick := lerpf(0.10, 0.34, h2) * clampf(sc, 0.68, 1.0)
			var yaw := h1 * TAU

			# Phase 1: 1.5F ease-out heave -> Phase 2: parabolic drop (g=20 m/s^2) to -drop_m -> landing rattle
			# Stage 8: per-slab heave strength (inner strong / outer weak, wider spread), heave then ballistic arc
			var h5 := _hash(sd + 31.7)
			var amp := lerpf(0.50, 0.15, smoothstep(0.25, 0.75, r_frac)) * lerpf(0.62, 1.42, h5)
			var drop_m := lerpf(0.10, 0.18, h2)
			var g_s := 20.0
			var a_h := amp
			var v1 := sqrt(2.0 * g_s * 0.38 * amp)
			var age_land := 1.5 + 30.0 * (v1 + sqrt(v1 * v1 + 2.0 * g_s * (a_h + drop_m))) / g_s
			var y_rel := 0.0
			if age <= 1.5:
				var ru := clampf(age / 1.5, 0.0, 1.0)
				y_rel = a_h * (1.0 - (1.0 - ru) * (1.0 - ru))
			else:
				var tf := (age - 1.5) / 30.0
				y_rel = maxf(a_h + v1 * tf - 0.5 * g_s * tf * tf, -drop_m)
			var r_age := age - age_land
			var rattle := 0.036 * sin(r_age * PI * 1.4) * smoothstep(-0.2, 0.4, r_age) * (1.0 - smoothstep(1.0, 2.6, r_age))
			var tilt_deg := lerpf(4.0, 24.0, h3)
			var tilt_end := age_land * lerpf(0.55, 1.30, h5)
			var tilt_ang := deg_to_rad(tilt_deg) * smoothstep(0.5, tilt_end, age) + rattle * 0.85
			var air_u := smoothstep(0.0, age_land, age)
			# Phase 3: inner-to-outer gravity collapse (fe 82..93)
			var t0 := 82.0 + 4.5 * (r_frac - 0.26) / 0.52 + h3 * 0.8
			var sink_dt := maxf(fe - t0, 0.0) / 30.0
			var sink_m := minf(0.5 * 40.0 * sink_dt * sink_dt, 1.0)

			var y_c := thick * 0.42 + y_rel + rattle - sink_m
			var pos := target_pos + dir_r * r_dist + dir_t * t_dist + Vector3.UP * y_c
			var base_b := Basis(dir_r, Vector3.UP, dir_t)
			# Inner/mid tilt lifts center-facing edge (-dir_t rotated +/-35 deg); outer keeps crack-edge axis
			var tilt_axis := (Basis(Vector3.UP, (h2 - 0.5) * deg_to_rad(70.0)) * (-dir_t)).normalized() if m < 2 else (Basis(Vector3.UP, (h5 - 0.5) * deg_to_rad(36.0)) * (dir_r * float(sl[4]))).normalized()
			var yaw_air := (h4 - 0.5) * deg_to_rad(18.0) * air_u
			var rot := Basis(tilt_axis, tilt_ang) * base_b * Basis(Vector3.UP, yaw + yaw_air)
			var xf := Transform3D(rot * Basis.from_scale(Vector3(sx, thick, sz)), pos)
			var glow := (1.0 - smoothstep(0.0, 7.0, age)) * (1.0 - smoothstep(80.0, 90.0, fe))
			mm.set_instance_transform(idx, xf)
			mm.set_instance_custom_data(idx, Color(h2, glow, 1.0, h4))
			if do_slab_log:
				print("SLAB %d %.3f %.3f %.4f %.4f %.4f %.4f %.2f %.2f" % [idx, r_frac, f_start, amp, thick, sx, sz, tilt_deg, rad_to_deg(yaw)])
	_slab_mm.visible = any_vis

func _charge_center_level(f: float) -> float:
	if f < 57.0 or f >= 78.0:
		return 0.0
	var c := 0.0
	for ai in CHARGE_DISC_F.size():
		var a_f: float = CHARGE_DISC_F[ai]
		c = maxf(c, exp(-pow((f - a_f) / 0.45, 2.0)) * lerpf(0.5, 1.0, float(ai) / 5.0))
	return c

func _update_impact_fx(t: float) -> void:
	var f := t * 30.0
	var fe := f - EXEC_SHIFT_F
	var zero_xf := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -100.0, 0.0))

	# ---- 1. Executioner Contact Flash (tight core disc on fe 60..61 only; pillar always off) ----
	var flash_vis := fe >= 59.999 and fe < 61.999
	var pl_c := _charge_center_level(f) if fe < 59.999 else 0.0
	var charge_disc_vis := pl_c > 0.01
	_flash_disc.visible = flash_vis or charge_disc_vis
	_flash_pillar.visible = false
	if charge_disc_vis:
		var disc_rc := lerpf(0.95, 1.35, clampf((f - 57.0) / 19.0, 0.0, 1.0)) * (ring_radius / 5.30)
		_flash_disc.transform = Transform3D(Basis.from_scale(Vector3(disc_rc * 2.0, 1.0, disc_rc * 2.0)), target_pos + Vector3.UP * 0.046)
		_flash_disc_mat.set_shader_parameter(&"intensity", CHARGE_DISC_GAIN * pl_c)
	elif flash_vis:
		var fu := clampf((fe - 60.0) / 1.3, 0.0, 1.0)
		var disc_r := ring_radius * 0.14 * lerpf(0.92, 1.0, smoothstep(0.0, 1.0, fu))
		var inten := pow(1.0 - fu, 1.85) * 2.65
		_flash_disc.transform = Transform3D(Basis.from_scale(Vector3(disc_r * 2.0, 1.0, disc_r * 2.0)), target_pos + Vector3.UP * 0.048)
		_flash_disc_mat.set_shader_parameter(&"intensity", inten)

	# ---- 2. Executioner Main Shockwave Ring (always off unless debug_force_rings) ----
	var ring_vis := debug_force_rings and fe >= 59.999 and fe < 71.999
	_exec_ring.visible = ring_vis
	if ring_vis:
		var ru := clampf((fe - 60.0) / 11.0, 0.0, 1.0)
		var ease_r := 1.0 - pow(1.0 - ru, 2.72)
		var max_r := ring_radius * 1.15
		var cur_r := lerpf(0.40, max_r, ease_r)
		var band_m := lerpf(0.50, 0.12, ease_r)
		var plane_r := max_r + 0.55
		_exec_ring.transform = Transform3D(Basis.from_scale(Vector3(plane_r * 2.0, 1.0, plane_r * 2.0)), target_pos + Vector3.UP * 0.044)
		var env := lerpf(2.25, 2.55, smoothstep(0.0, 0.09, ru)) * pow(1.0 - ru, 2.35)
		_exec_ring_mat.set_shader_parameter(&"ring_r", cur_r / plane_r)
		_exec_ring_mat.set_shader_parameter(&"ring_w", band_m / plane_r)
		_exec_ring_mat.set_shader_parameter(&"intensity", env)
		_exec_ring_mat.set_shader_parameter(&"progress", ru)

	# ---- 3. Executioner Purple OmniLight3D (fe 60..65, 5F, peak 5.0, range ring_radius*0.75) ----
	var light_vis := fe >= 59.999 and fe < 65.2
	_impact_light.visible = light_vis or charge_disc_vis
	if charge_disc_vis:
		_impact_light.position = target_pos + Vector3(0.0, 0.85, 0.0)
		_impact_light.omni_range = ring_radius * 0.70
		_impact_light.light_energy = CHARGE_LIGHT_GAIN * pl_c
	elif light_vis:
		var lu := clampf((fe - 60.0) / 5.0, 0.0, 1.0)
		_impact_light.position = target_pos + Vector3(0.0, 0.8, 0.0)
		_impact_light.omni_range = ring_radius * 0.75
		_impact_light.light_energy = 5.0 * pow(1.0 - lu, 2.25)
	else:
		_impact_light.light_energy = 0.0

	# ---- 4. Outer Small Shockwave Rings (always off unless debug_force_rings) ----
	if debug_force_rings:
		var or_mm := _outer_rings_mm.multimesh
		var any_or := false
		for i in OUTER_COUNT:
			var order: int = OUTER_SPEC[i].order
			var hf := float(ORDER_HIT_T[order]) * 30.0
			var age := f - hf
			if age >= -0.001 and age < 6.2:
				any_or = true
				var u := clampf(age / 6.0, 0.0, 1.0)
				var ease := 1.0 - pow(1.0 - u, 2.35)
				var cur_r := lerpf(0.15, 0.90, ease)
				var band_m := lerpf(0.22, 0.055, ease)
				var plane_r := 1.10
				var gpos := _sword_land_pos(i)
				var env := lerpf(1.25, 1.40, smoothstep(0.0, 0.17, u)) * pow(1.0 - u, 1.35)
				or_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(plane_r * 2.0, 1.0, plane_r * 2.0)), Vector3(gpos.x, 0.040, gpos.z)))
				or_mm.set_instance_custom_data(i, Color(cur_r / plane_r, band_m / plane_r, env, float(i) * 1.9 + 0.3))
			else:
				or_mm.set_instance_transform(i, zero_xf)
				or_mm.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, 0.0))
		_outer_rings_mm.visible = any_or
	else:
		_outer_rings_mm.visible = false

	# ---- 5. Executioner Smoke / Dust: 6 clumps along the 6 radial cracks (low outward push in first 4F, then slow rise), fe 61..92 ----
	var ed_vis := fe >= 60.999 and fe < 95.7
	_dust_exec_mm.visible = ed_vis
	if ed_vis:
		var dmm := _dust_exec_mm.multimesh
		var spin_end := _ring_spin(T_AIM_END)
		var sc_d := clampf(ring_radius / 5.30, 0.50, 1.0)
		for k in EXEC_DUST_COUNT:
			var crack_i := k / 4
			var sub_i := k % 4
			var sd := float(crack_i * 19 + sub_i * 7) * 3.13 + 2.7
			var h1 := _hash(sd)
			var h2 := _hash(sd + 11.3)
			var h3 := _hash(sd + 23.7)
			var h4 := _hash(sd + 37.1)
			var h5 := _hash(sd + 51.9)
			var f_lag := float(sub_i) * 0.55 + h4 * 3.0
			var age_d := fe - (61.0 + f_lag)
			var life_d := lerpf(20.0, 34.0, h5)
			life_d = minf(life_d, maxf(95.5 - (61.0 + f_lag), 8.0))
			if age_d >= 0.0 and age_d < life_d:
				var du := clampf(age_d / life_d, 0.0, 1.0)
				var ease_d := 1.0 - pow(1.0 - du, 1.85)
				var push4 := 1.0 - pow(1.0 - clampf(age_d / 4.0, 0.0, 1.0), 2.3)
				var blast4 := 1.0 - smoothstep(1.2, 4.2, age_d)
				var alpha_env := smoothstep(0.0, 0.08, du) * pow(1.0 - smoothstep(0.30, 1.0, du), 0.55)
				var bounce := (1.0 - smoothstep(0.0, 0.14, du)) * 0.55 * blast4
				var ang := _sword_azimuth(crack_i, spin_end)
				var dir_r := Vector3(cos(ang), 0.0, sin(ang))
				var dir_t := Vector3(-sin(ang), 0.0, cos(ang))
				# Clustered along radial crack: sharp 4F outward shock blast, then settles into slow dark smoke
				var frac := lerpf(0.10, 0.52, clampf((float(sub_i) + (h1 - 0.5) * 1.3) / 3.0, 0.0, 1.0))
				var spd := lerpf(0.70, 1.15, h5)
				var rad := ring_radius * frac + push4 * 1.90 * sc_d * spd + ease_d * 0.62 * sc_d * spd
				var lat := (h2 - 0.5) * 1.10 * sc_d * (0.6 + 0.6 * ease_d)
				var rise := lerpf(0.12, 0.40, h3) * pow(du, 0.9) * smoothstep(1.5, 5.0, age_d)
				var size_k := lerpf(0.60, 1.60, h4)
				var sx := lerpf(0.80, 2.10, push4 * 0.50 + ease_d * 0.50) * lerpf(0.80, 1.30, h1) * sc_d * size_k
				var sy := lerpf(0.36, 0.85, push4 * 0.45 + ease_d * 0.55) * lerpf(0.80, 1.10, h2) * sc_d * size_k
				var cy := sy * 0.38 + rise * 0.45
				var pos := target_pos + dir_r * rad + dir_t * lat + Vector3.UP * cy
				var thin := lerpf(1.0, 0.70, smoothstep(0.25, 0.65, rad / ring_radius))
				dmm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(sx, sy, 1.0)), pos))
				dmm.set_instance_custom_data(k, Color(du, (0.29 + 0.36 * blast4) * alpha_env * lerpf(0.90, 1.35, h3) * thin, bounce, 20.0 + h1 * 10.0))
			else:
				dmm.set_instance_transform(k, zero_xf)
				dmm.set_instance_custom_data(k, Color(0.0, 0.0, 0.0, 0.0))

	# ---- 6. Outer Sword Dust Puffs (landing H+1..H+9, shock arrival fe 63+react*0.5..+8, + cage-close puffs at F47+order) ----
	var od_mm := _dust_outer_mm.multimesh
	var any_od := false
	var od_idx := 0
	for i in OUTER_COUNT:
		var spec_d: Dictionary = OUTER_SPEC[i]
		var order: int = spec_d.order
		var hf := float(ORDER_HIT_T[order]) * 30.0
		var age1 := f - (hf + 1.0)
		var age2 := fe - 63.0 - float(spec_d.react_f) * 0.5
		var is_shock := not (age1 >= -0.001 and age1 < 8.2)
		var age := age2 if is_shock else age1
		var dur := 15.0 if is_shock else 8.0
		var cnt: int = OUTER_DUST_COUNTS[i]
		var gpos := _sword_land_pos(i)
		if is_shock and age >= -0.001 and age < 29.5:
			any_od = true
			var out_dir := gpos - target_pos
			out_dir.y = 0.0
			var out_ang := atan2(out_dir.z, out_dir.x)
			for k in cnt:
				var sd := float(i * 17 + k) * 3.7 + 1.2 + 31.7
				var h1 := _hash(sd)
				var h2 := _hash(sd + 9.4)
				var h3 := _hash(sd + 18.2)
				var h4 := _hash(sd + 27.5)
				var h5 := _hash(sd + 36.1)
				var age_k := age - h3 * 3.0
				var dur_k := lerpf(13.0, 26.0, h5)
				if age_k < 0.0 or age_k >= dur_k:
					od_mm.set_instance_transform(od_idx, zero_xf)
					od_mm.set_instance_custom_data(od_idx, Color(0.0, 0.0, 0.0, 0.0))
					od_idx += 1
					continue
				var u := clampf(age_k / dur_k, 0.0, 1.0)
				var u_f := clampf(age_k / 4.5, 0.0, 1.0)
				var a_fast := smoothstep(0.0, 0.14, u_f) * pow(1.0 - smoothstep(0.14, 1.0, u_f), 1.3)
				var a_slow := smoothstep(2.0, 4.5, age_k) * pow(1.0 - u, 1.5)
				var push := 1.0 - pow(1.0 - u_f, 2.0)
				var drift := 1.0 - pow(1.0 - u, 1.6)
				var spd := lerpf(0.55, 1.55, h2)
				var ang := out_ang + (h1 - 0.5) * 3.4 + (float(k) - float(cnt) * 0.5) * 0.31
				var outward := 0.5 + 0.5 * cos(ang - out_ang)
				var rad := (0.20 + push * lerpf(0.35, 0.70, h4) + drift * outward * 0.75 * spd) * 1.45
				var size_k := lerpf(0.50, 1.75, h4 * h4) * (1.0 + 0.55 * drift)
				var sx := lerpf(0.55, 1.05, push) * lerpf(0.80, 1.35, h1) * 1.45 * size_k
				var sy := lerpf(0.26, 0.42, push) * lerpf(0.75, 1.0, h2) * 1.45 * minf(size_k, 1.2)
				var cy := minf(sy * 0.40 + 0.02, 0.42 - sy * 0.5)
				var pos := Vector3(gpos.x + cos(ang) * rad, cy, gpos.z + sin(ang) * rad)
				var a_k := (0.48 * a_fast + 0.22 * a_slow) * lerpf(0.70, 1.20, h5) * lerpf(1.0, 0.75, drift * outward)
				var bounce_k := (1.0 - smoothstep(0.0, 0.105, u)) * 0.35
				od_mm.set_instance_transform(od_idx, Transform3D(Basis.from_scale(Vector3(sx, sy, 1.0)), pos))
				od_mm.set_instance_custom_data(od_idx, Color(u, a_k, bounce_k, 20.0 + h1 * 10.0))
				od_idx += 1
		elif (not is_shock) and age >= -0.001 and age < dur + 0.2:
			any_od = true
			var u := clampf(age / dur, 0.0, 1.0)
			var ease := 1.0 - pow(1.0 - u, 2.0)
			var a_env := smoothstep(0.0, 0.14, u) * pow(1.0 - smoothstep(0.14, 1.0, u), 1.3)
			var bounce := (1.0 - smoothstep(0.0, 0.105, u)) * 0.35 if is_shock else (1.0 - smoothstep(0.0, 0.45, u))
			var sd_off := 31.7 if is_shock else 0.0
			var sc_sh := 1.0
			var a_max := 0.30
			if is_shock:
				# Stage 8: stage-7 4.5F burst, then a thin veil that keeps drifting outward and thins out by 15F
				var u_f := clampf(age / 4.5, 0.0, 1.0)
				var a_fast := smoothstep(0.0, 0.14, u_f) * pow(1.0 - smoothstep(0.14, 1.0, u_f), 1.3)
				var a_slow := smoothstep(2.0, 4.5, age) * pow(1.0 - u, 1.5)
				ease = 1.0 - pow(1.0 - u_f, 2.0)
				sc_sh = 1.45 + 0.75 * smoothstep(0.0, 1.0, u)
				a_env = 1.0
				a_max = 0.48 * a_fast + 0.22 * a_slow
			for k in cnt:
				var sd := float(i * 17 + k) * 3.7 + 1.2 + sd_off
				var h1 := _hash(sd)
				var h2 := _hash(sd + 9.4)
				var ang := (float(k) + (h1 - 0.5) * 0.65) / float(cnt) * TAU + float(i) * 0.91
				var rad := lerpf(0.22, lerpf(0.68, 0.92, h2), ease) * sc_sh
				var sx := lerpf(0.48, 0.95, ease) * lerpf(0.85, 1.15, h1) * sc_sh
				var sy := lerpf(0.28, 0.46, ease) * lerpf(0.85, 1.04, h2) * sc_sh
				var cy := minf(sy * 0.44 + 0.03, (0.68 if is_shock else 0.48) - sy * 0.5)
				var pos := Vector3(gpos.x + cos(ang) * rad, cy, gpos.z + sin(ang) * rad)
				od_mm.set_instance_transform(od_idx, Transform3D(Basis.from_scale(Vector3(sx, sy, 1.0)), pos))
				od_mm.set_instance_custom_data(od_idx, Color(u, a_max * a_env, bounce, h1 * 10.0))
				od_idx += 1
		else:
			for k in cnt:
				od_mm.set_instance_transform(od_idx, zero_xf)
				od_mm.set_instance_custom_data(od_idx, Color(0.0, 0.0, 0.0, 0.0))
				od_idx += 1
	# 6b. Small cage-close ground dust puffs (2..3 per sword on F47+order..+7)
	for i in OUTER_COUNT:
		var order: int = OUTER_SPEC[i].order
		var age_c := f - (47.0 + float(order))
		var gpos := _sword_land_pos(i)
		if age_c >= -0.001 and age_c < 7.2:
			any_od = true
			var u := clampf(age_c / 7.0, 0.0, 1.0)
			var ease := 1.0 - pow(1.0 - u, 2.0)
			var a_env := smoothstep(0.0, 0.16, u) * pow(1.0 - smoothstep(0.16, 1.0, u), 1.35)
			for k in CAGE_DUST_PER_SWORD:
				var sd := float(i * 29 + k) * 4.3 + 5.1
				var h1 := _hash(sd)
				var h2 := _hash(sd + 6.7)
				var ang := (float(k) + (h1 - 0.5) * 0.5) / float(CAGE_DUST_PER_SWORD) * TAU + float(i) * 1.13
				var rad := lerpf(0.14, lerpf(0.45, 0.65, h2), ease)
				var sx := lerpf(0.36, 0.68, ease) * lerpf(0.85, 1.15, h1)
				var sy := lerpf(0.20, 0.34, ease) * lerpf(0.85, 1.05, h2)
				var cy := sy * 0.42 + 0.02
				var pos := Vector3(gpos.x + cos(ang) * rad, cy, gpos.z + sin(ang) * rad)
				od_mm.set_instance_transform(od_idx, Transform3D(Basis.from_scale(Vector3(sx, sy, 1.0)), pos))
				od_mm.set_instance_custom_data(od_idx, Color(u, 0.24 * a_env, 0.15 * (1.0 - u), h1 * 10.0))
				od_idx += 1
		else:
			for k in CAGE_DUST_PER_SWORD:
				od_mm.set_instance_transform(od_idx, zero_xf)
				od_mm.set_instance_custom_data(od_idx, Color(0.0, 0.0, 0.0, 0.0))
				od_idx += 1
	_dust_outer_mm.visible = any_od

	# ---- 7. Stone Debris (36 exec chunks + 24 outer chips at landing AND shock arrival) ----
	var deb_mm := _debris_mm.multimesh
	var any_deb := false
	var deb_idx := 0
	# 7a. Executioner stone chunks: 6 big (parabolic, 1 bounce, long fe 60..85) + 30 small (fast drop, short fe 60..74)
	var ed_age_f := fe - 60.0
	if ed_age_f >= -0.001 and ed_age_f < 25.5:
		any_deb = true
		var dt := maxf(ed_age_f, 0.0) / 30.0
		var max_dist := ring_radius * 0.88
		var imp_tint := 1.0 - smoothstep(0.0, 9.0, ed_age_f)
		var spin_deb := _ring_spin(T_AIM_END)
		var fi_deb := roundi(f)
		var do_deb_log := debug_slab_only and fi_deb >= 83 and fi_deb <= 108 and fi_deb != _last_deb_log_f
		if do_deb_log:
			_last_deb_log_f = fi_deb
		for k in EXEC_DEBRIS_COUNT:
			var sd := float(k) * 7.13 + 3.1
			var h1 := _hash(sd)
			var h2 := _hash(sd + 13.7)
			var h3 := _hash(sd + 27.3)
			var h4 := _hash(sd + 41.9)
			var is_big := k < 6
			var is_fling := (not is_big) and (k % 3 == 0)
			var grav := 18.5 if is_big else (22.0 if is_fling else 33.0)
			var sz := float(BIG_SIZE_M[k]) if is_big else (lerpf(0.05, 0.13, h1) if is_fling else lerpf(0.05, 0.19, h1))
			var sec := int(_hash(sd + 55.5) * 6.0)
			var ang := _sword_azimuth(sec, spin_deb) + PI / 6.0 + (h2 - 0.5) * 0.75
			var v0 := lerpf(4.8, 6.6, h3) if is_big else lerpf(4.2, 6.4, h3)
			var elev := deg_to_rad(lerpf(38.0, 70.0, h4) if is_big else lerpf(42.0, 66.0, h4))
			var vh := v0 * cos(elev)
			var vy0 := v0 * sin(elev)
			var r0 := lerpf(0.55, 0.95, h2)
			var y0 := sz * 0.5 + 0.16
			var restit := 0.0
			var fling_slide := 0.0
			var is_bouncer := is_fling and BOUNCE_CHIPS.has(k)
			if is_big:
				var apex: float = BIG_APEX_M[k]
				r0 = lerpf(0.85, 0.50, clampf((apex - 0.28) / 0.36, 0.0, 1.0))
				y0 = sz * 0.45 + 0.02
				vy0 = sqrt(2.0 * grav * maxf(apex - y0, 0.05))
				vh = lerpf(2.2, 1.4, clampf((apex - 0.28) / 0.36, 0.0, 1.0)) * lerpf(0.9, 1.1, h3)
				restit = 0.0
			elif is_fling:
				var t_fl := lerpf(0.36, 0.40, h4)
				if is_bouncer:
					r0 = 0.55
					t_fl = lerpf(0.30, 0.32, h4)
				var d_land := lerpf(1.02, 1.20, h3) * ring_radius
				fling_slide = 0.0 if is_bouncer else lerpf(0.05, 0.08, h2) * ring_radius
				vh = (d_land - r0) / t_fl
				vy0 = (sz * 0.45 - y0 + 0.5 * grav * t_fl * t_fl) / t_fl
				restit = 0.47 if is_bouncer else 0.0
			var launch_f := roundf(DEB_LAUNCH_SPREAD_F * clampf((r0 - 0.50) / 0.45, 0.0, 1.0))
			dt = maxf(ed_age_f - launch_f, 0.0) / 30.0
			var t_land1 := (vy0 + sqrt(vy0 * vy0 + 2.0 * grav * y0)) / grav
			var vy1 := (vy0 - grav * t_land1) * -restit
			var t_bounce := (2.0 * vy1) / grav
			var t_land2 := t_land1 + t_bounce
			var y := sz * 0.45
			var dist := 0.0
			var spin_t := dt
			if is_fling and not is_bouncer:
				if dt < t_land1:
					y = y0 + vy0 * dt - 0.5 * grav * dt * dt
					dist = r0 + vh * dt
				else:
					var su := clampf((dt - t_land1) / 0.05, 0.0, 1.0)
					dist = r0 + vh * t_land1 + fling_slide * (1.0 - (1.0 - su) * (1.0 - su))
					spin_t = t_land1 + 0.06 * (1.0 - (1.0 - su) * (1.0 - su))
			elif dt < t_land1:
				y = y0 + vy0 * dt - 0.5 * grav * dt * dt
				dist = r0 + vh * dt
			elif dt < t_land2:
				var bt := dt - t_land1
				y = sz * 0.45 + vy1 * bt - 0.5 * grav * bt * bt
				dist = r0 + vh * t_land1 + vh * (0.12 if is_bouncer else 0.52) * bt
				spin_t = t_land1 + bt * 0.6
			else:
				y = sz * 0.45
				dist = r0 + vh * t_land1 + vh * (0.12 if is_bouncer else 0.52) * t_bounce
				spin_t = t_land1 + t_bounce * 0.6
			y = clampf(y, sz * 0.38, 1.72)
			dist = minf(dist, 1.28 * ring_radius if is_fling else max_dist)
			var shrink_start := lerpf(19.0, 21.5, h2) if is_big else (lerpf(19.5, 22.0, h2) if is_fling else lerpf(9.5, 11.5, h2))
			var shrink_end := 25.0 if (is_big or is_fling) else 14.0
			var shrink := 1.0 - smoothstep(shrink_start, shrink_end, ed_age_f)
			var s := sz * shrink
			var fly_dir := Vector3(cos(ang), 0.0, sin(ang))
			var spin_rate := float(BIG_SPIN[k]) if is_big else vh * lerpf(1.6, 3.2, h4)
			var rot_rad := spin_t * spin_rate + h1 * TAU
			var axis := (Vector3.UP.cross(fly_dir) + Vector3(h1 - 0.5, h3 - 0.5, h4 - 0.5) * 0.35).normalized()
			if is_big:
				var ax_l: Vector3 = BIG_AXIS[k]
				axis = (fly_dir * ax_l.x + Vector3.UP * ax_l.y + Vector3.UP.cross(fly_dir) * ax_l.z).normalized()
			if do_deb_log and (is_big or is_fling) and ed_age_f >= launch_f - 0.001:
				print("%s %d %d %.4f %.4f %.2f %.2f %.3f %.4f %.4f %.4f %.3f" % ["DEB" if is_big else "DEBS", k, fi_deb, y, dist, rad_to_deg(rot_rad), fposmod(rad_to_deg(ang), 360.0), sz, axis.x, axis.y, axis.z, spin_rate])
			if s > 0.003:
				var rot := Basis(axis, rot_rad)
				var pos := target_pos + Vector3(cos(ang) * dist, y, sin(ang) * dist)
				deb_mm.set_instance_transform(deb_idx, Transform3D(rot * Basis.from_scale(Vector3(s * lerpf(0.6, 1.4, h2), s * lerpf(0.35, 1.0, h3), s * lerpf(0.7, 1.3, h4))), pos))
				deb_mm.set_instance_custom_data(deb_idx, Color(h2 * 0.12 if is_fling else h2 * 0.45, imp_tint * (0.5 if is_fling else 1.0), 1.0, h1))
			else:
				deb_mm.set_instance_transform(deb_idx, zero_xf)
				deb_mm.set_instance_custom_data(deb_idx, Color(0.0, 0.0, 0.0, 0.0))
			deb_idx += 1
	else:
		for k in EXEC_DEBRIS_COUNT:
			deb_mm.set_instance_transform(deb_idx, zero_xf)
			deb_mm.set_instance_custom_data(deb_idx, Color(0.0, 0.0, 0.0, 0.0))
			deb_idx += 1

	# 7b. Outer sword stone chips (landing H..H+10 AND shock arrival fe 63+react*0.5..+10)
	for i in OUTER_COUNT:
		var spec_c: Dictionary = OUTER_SPEC[i]
		var order: int = spec_c.order
		var hf := float(ORDER_HIT_T[order]) * 30.0
		var age1 := f - hf
		var age2 := fe - 63.0 - float(spec_c.react_f) * 0.5
		var age_f := age1 if (age1 >= -0.001 and age1 < 10.2) else age2
		var burst_seed := 0.0 if (age1 >= -0.001 and age1 < 10.2) else 41.3
		var cnt: int = OUTER_CHIP_COUNTS[i]
		var gpos := _sword_land_pos(i)
		if age_f >= -0.001 and age_f < 10.2:
			any_deb = true
			var dt := maxf(age_f, 0.0) / 30.0
			var grav := 30.0
			var imp_tint := 1.0 - smoothstep(0.0, 4.0, age_f)
			for k in cnt:
				var sd := float(i * 23 + k) * 5.3 + 2.1 + burst_seed
				var h1 := _hash(sd)
				var h2 := _hash(sd + 11.1)
				var h3 := _hash(sd + 23.7)
				var sz := lerpf(0.045, 0.125, h1)
				var ang := (float(k) + (h2 - 0.5) * 0.8) / float(cnt) * TAU + float(i) * 1.17
				var v0 := lerpf(2.2, 4.2, h3)
				var elev := deg_to_rad(lerpf(50.0, 75.0, h2))
				var vh := v0 * cos(elev)
				var vy0 := v0 * sin(elev)
				var y := maxf(sz * 0.45, 0.05 + vy0 * dt - 0.5 * grav * dt * dt)
				var dist := 0.14 + vh * dt
				var shrink := 1.0 - smoothstep(6.8, 10.0, age_f)
				var s := sz * shrink
				if s > 0.003:
					var axis := Vector3(h1 - 0.5, h2 - 0.5, h3 - 0.5).normalized()
					var rot := Basis(axis, dt * 11.0 + h1 * TAU)
					var pos := Vector3(gpos.x + cos(ang) * dist, y, gpos.z + sin(ang) * dist)
					deb_mm.set_instance_transform(deb_idx, Transform3D(rot * Basis.from_scale(Vector3.ONE * s), pos))
					deb_mm.set_instance_custom_data(deb_idx, Color(h3, imp_tint, 1.0, h1))
				else:
					deb_mm.set_instance_transform(deb_idx, zero_xf)
					deb_mm.set_instance_custom_data(deb_idx, Color(0.0, 0.0, 0.0, 0.0))
				deb_idx += 1
		else:
			for k in cnt:
				deb_mm.set_instance_transform(deb_idx, zero_xf)
				deb_mm.set_instance_custom_data(deb_idx, Color(0.0, 0.0, 0.0, 0.0))
				deb_idx += 1
	_debris_mm.visible = any_deb

	# ---- 8. Sparks / Micro-particles (44 outer at landing AND shock arrival + 24 fast-drag exec sparks) ----
	var sp_mm := _sparks_mm.multimesh
	var any_sp := false
	var sp_idx := 0
	for i in OUTER_COUNT:
		var spec_s: Dictionary = OUTER_SPEC[i]
		var order: int = spec_s.order
		var hf := float(ORDER_HIT_T[order]) * 30.0
		var age1 := f - hf
		var age2 := fe - 63.0 - float(spec_s.react_f) * 0.5
		var age_f := age1 if (age1 >= -0.001 and age1 < 5.2) else age2
		var burst_seed := 0.0 if (age1 >= -0.001 and age1 < 5.2) else 37.9
		var cnt: int = OUTER_SPARK_COUNTS[i]
		var gpos := _sword_land_pos(i)
		if age_f >= -0.001 and age_f < 5.2:
			any_sp = true
			var dt := maxf(age_f, 0.0) / 30.0
			var u := clampf(age_f / 5.0, 0.0, 1.0)
			var grav := 11.0
			for k in cnt:
				var sd := float(i * 31 + k) * 4.7 + 0.9 + burst_seed
				var h1 := _hash(sd)
				var h2 := _hash(sd + 7.9)
				var h3 := _hash(sd + 19.3)
				var ang := (float(k) + (h1 - 0.5) * 0.72) / float(cnt) * TAU + float(i) * 0.83
				var v0 := lerpf(2.5, 5.2, h2)
				var elev := deg_to_rad(lerpf(32.0, 72.0, h3))
				var dir_h := Vector3(cos(ang), 0.0, sin(ang))
				var vel0 := dir_h * (v0 * cos(elev)) + Vector3.UP * (v0 * sin(elev))
				var vel := vel0 + Vector3.DOWN * (grav * dt)
				var pos := gpos + Vector3.UP * 0.08 + vel0 * dt + Vector3.DOWN * (0.5 * grav * dt * dt)
				pos.y = maxf(pos.y, 0.04)
				var vdir := vel.normalized()
				var slen := lerpf(0.18, 0.40, h1) * lerpf(1.0, 0.45, u)
				var swid := lerpf(0.055, 0.085, h2) * (1.0 - 0.4 * u)
				var right := vdir.cross(Vector3.UP)
				if right.length_squared() < 0.001:
					right = Vector3.RIGHT
				right = right.normalized()
				var fwd := right.cross(vdir).normalized()
				var bx := Basis(right * swid, vdir * slen, fwd)
				var a := pow(1.0 - u, 1.25)
				sp_mm.set_instance_transform(sp_idx, Transform3D(bx, pos))
				sp_mm.set_instance_custom_data(sp_idx, Color(u, 1.35, a, h1))
				sp_idx += 1
		else:
			for k in cnt:
				sp_mm.set_instance_transform(sp_idx, zero_xf)
				sp_mm.set_instance_custom_data(sp_idx, Color(0.0, 0.0, 0.0, 0.0))
				sp_idx += 1

	# 8b. Executioner micro-particles / sparks (fe 60..67: high initial speed, rapid exponential drag!)
	var esp_age := fe - 60.0
	if esp_age >= -0.001 and esp_age < 7.2:
		any_sp = true
		var dt := maxf(esp_age, 0.0) / 30.0
		var u := clampf(esp_age / 7.0, 0.0, 1.0)
		var drag := 8.5
		var drag_disp := (1.0 - exp(-drag * dt)) / drag
		var drag_vel := exp(-drag * dt)
		var grav := 10.0
		for k in EXEC_SPARK_COUNT:
			var sd := float(k) * 8.3 + 5.7
			var h1 := _hash(sd)
			var h2 := _hash(sd + 14.3)
			var h3 := _hash(sd + 29.1)
			var ang := (float(k) + (h1 - 0.5) * 0.65) / float(EXEC_SPARK_COUNT) * TAU
			var v0 := lerpf(8.5, 14.5, h2)
			var elev := deg_to_rad(lerpf(16.0, 52.0, h3))
			var dir_h := Vector3(cos(ang), 0.0, sin(ang))
			var vel0 := dir_h * (v0 * cos(elev)) + Vector3.UP * (v0 * sin(elev))
			var vel := vel0 * drag_vel + Vector3.DOWN * (grav * dt)
			var pos := target_pos + dir_h * 0.35 + Vector3.UP * 0.12 + vel0 * drag_disp + Vector3.DOWN * (0.5 * grav * dt * dt)
			pos.y = maxf(pos.y, 0.05)
			var vdir := vel.normalized()
			var slen := lerpf(0.55, 1.05, h1) * lerpf(1.0, 0.18, u)
			var swid := lerpf(0.075, 0.12, h2) * (1.0 - 0.45 * u)
			var right := vdir.cross(Vector3.UP)
			if right.length_squared() < 0.001:
				right = Vector3.RIGHT
			right = right.normalized()
			var fwd := right.cross(vdir).normalized()
			var bx := Basis(right * swid, vdir * slen, fwd)
			var a := pow(1.0 - u, 1.45)
			sp_mm.set_instance_transform(sp_idx, Transform3D(bx, pos))
			sp_mm.set_instance_custom_data(sp_idx, Color(u, 1.85, a, h1))
			sp_idx += 1
	else:
		for k in EXEC_SPARK_COUNT:
			sp_mm.set_instance_transform(sp_idx, zero_xf)
			sp_mm.set_instance_custom_data(sp_idx, Color(0.0, 0.0, 0.0, 0.0))
			sp_idx += 1
	_sparks_mm.visible = any_sp

	# ---- 9. Dissolve Rising Motes (4-C: 6..10 per outer, 26 exec, rise 0.6..1.2 m, all 0 by fe 95 = F118) ----
	var mt_mm := _motes_mm.multimesh
	var any_mt := false
	var mt_idx := 0
	var global_cut := 1.0 - smoothstep(93.2, 95.0, fe)
	if fe >= 71.0 and fe < 95.0:
		# 9a. Outer sword dissolve motes
		for i in OUTER_COUNT:
			var spec: Dictionary = OUTER_SPEC[i]
			var order: int = spec.order
			var f_dis0 := 71.0 + float(order) * 0.8
			var depth := OUTER_BLADE * (1.0 - float(spec.exposed))
			var xf := _outer_planted_xf(i)
			var cnt: int = OUTER_MOTE_COUNTS[i]
			for k in cnt:
				var sd := float(i * 41 + k) * 3.9 + 7.1
				var h1 := _hash(sd)
				var h2 := _hash(sd + 8.7)
				var h3 := _hash(sd + 17.3)
				var u_sp := (float(k) + h1 * 0.7) / float(cnt)
				var f_sp := f_dis0 + u_sp * 8.4
				var life := lerpf(12.0, 17.5, h2)
				life = minf(life, maxf(94.8 - f_sp, 4.0))
				var age := fe - f_sp
				if age >= 0.0 and age < life:
					any_mt = true
					var u := clampf(age / life, 0.0, 1.0)
					# Spawn right on the descending dissolve boundary along the sword axis
					var y_loc := lerpf(OUTER_LEN * 0.94, depth + 0.15, u_sp)
					var x_loc := (h2 - 0.5) * 0.52
					var z_loc := (h3 - 0.5) * 0.16
					var base_p := xf * Vector3(x_loc, y_loc, z_loc)
					var rise := lerpf(0.60, 1.18, h3) * pow(u, 0.82)
					var drift := Vector3(sin(u * 5.0 + sd) * 0.12, rise, cos(u * 4.5 + sd) * 0.12)
					var sz := lerpf(0.09, 0.17, h1) * smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.35, 1.0, u))
					var a := smoothstep(0.0, 0.10, u) * pow(1.0 - u, 1.2) * global_cut
					mt_mm.set_instance_transform(mt_idx, Transform3D(Basis.from_scale(Vector3(sz, sz, 1.0)), base_p + drift))
					mt_mm.set_instance_custom_data(mt_idx, Color(u, 1.35, a, h1))
				else:
					mt_mm.set_instance_transform(mt_idx, zero_xf)
					mt_mm.set_instance_custom_data(mt_idx, Color(0.0, 0.0, 0.0, 0.0))
				mt_idx += 1

		# 9b. Executioner dissolve motes (26 motes spawning along fe 83..91.5, all 0 by fe 95)
		var ex_b := Basis(Vector3.UP, deg_to_rad(EXEC_YAW_DEG))
		var ex_xf := Transform3D(ex_b, target_pos + Vector3.UP * (-EXEC_MAX_DEPTH_M))
		for k in EXEC_MOTE_COUNT:
			var sd := float(k) * 6.7 + 19.3
			var h1 := _hash(sd)
			var h2 := _hash(sd + 11.3)
			var h3 := _hash(sd + 23.9)
			var u_sp := (float(k) + h1 * 0.65) / float(EXEC_MOTE_COUNT)
			var f_sp := 83.0 + u_sp * 7.8
			var life := minf(lerpf(12.0, 16.0, h2), maxf(94.9 - f_sp, 3.6))
			var age := fe - f_sp
			if age >= 0.0 and age < life:
				any_mt = true
				var u := clampf(age / life, 0.0, 1.0)
				var y_loc := lerpf(EXEC_LEN * 0.94, EXEC_MAX_DEPTH_M + 0.25, u_sp)
				var x_loc := (h2 - 0.5) * 1.15
				var z_loc := (h3 - 0.5) * 0.24
				var base_p := ex_xf * Vector3(x_loc, y_loc, z_loc)
				var rise := lerpf(0.62, 1.20, h3) * pow(u, 0.85)
				var drift := Vector3(sin(u * 5.2 + sd) * 0.18, rise, cos(u * 4.8 + sd) * 0.18)
				var sz := lerpf(0.11, 0.22, h1) * smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.32, 1.0, u))
				var a := smoothstep(0.0, 0.10, u) * pow(1.0 - u, 1.15) * global_cut
				mt_mm.set_instance_transform(mt_idx, Transform3D(Basis.from_scale(Vector3(sz, sz, 1.0)), base_p + drift))
				mt_mm.set_instance_custom_data(mt_idx, Color(u, 1.45, a, h1))
			else:
				mt_mm.set_instance_transform(mt_idx, zero_xf)
				mt_mm.set_instance_custom_data(mt_idx, Color(0.0, 0.0, 0.0, 0.0))
			mt_idx += 1
	_motes_mm.visible = any_mt

## Round contact shadow k (0..5 outer, 6 executioner): flat soft disc of radius r on the ground under pos.
func _set_blob(k: int, pos: Vector3, r: float, a: float) -> void:
	var mm := _blob_mm.multimesh
	if a <= 0.0005:
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -100.0, 0.0)))
		mm.set_instance_custom_data(k, Color(0.0, 0.0, 0.0, 0.0))
		return
	mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(r * 2.0, 1.0, r * 2.0)), Vector3(pos.x, target_pos.y + 0.012, pos.z)))
	mm.set_instance_custom_data(k, Color(0.0, 0.0, 0.0, a))

func _apply(t: float) -> void:
	if not _built:
		return
	var key := key_light_dir.normalized()
	var gy := (global_position.y if is_inside_tree() else 0.0) + target_pos.y
	for m in _outer_mats:
		m.set_shader_parameter(&"key_dir", key)
		m.set_shader_parameter(&"ground_y", gy)
	_exec_mat.set_shader_parameter(&"key_dir", key)
	_exec_mat.set_shader_parameter(&"ground_y", gy)
	_slab_mat.set_shader_parameter(&"ground_y", gy)
	var spin := _ring_spin(t)
	for i in OUTER_COUNT:
		_update_outer_sword(i, t, spin)
	_update_executioner(t)
	_update_telegraphs(t)
	_update_cracks(t)
	_update_slabs(t)
	_update_impact_fx(t)
	var any_blob := false
	if t < TOTAL_DURATION - 0.0001:
		for k in OUTER_COUNT + 1:
			if _blob_mm.multimesh.get_instance_custom_data(k).a > 0.0005:
				any_blob = true
	_blob_mm.visible = any_blob
	if debug_blob_only:
		for c in get_children(true):
			if c != _blob_mm and (c is GeometryInstance3D or c is Light3D):
				c.visible = false
	elif debug_slab_only:
		for c in get_children(true):
			if c != _slab_mm and (c is GeometryInstance3D or c is Light3D):
				c.visible = false

	if _playing and _cut_at < 0.0:
		while _next_hit < OUTER_COUNT and t + 0.0001 >= ORDER_HIT_T[_next_hit]:
			var sword_idx: int = DROP_ORDER[_next_hit]
			var pos := to_global(_sword_land_pos(sword_idx))
			_next_hit += 1
			hit.emit(sword_idx, pos)
			sfx_cue.emit(&"outer_hit", pos)
		if _next_hit == OUTER_COUNT and t + 0.0001 >= T_EXEC_HIT:
			_next_hit += 1
			hit.emit(OUTER_COUNT, to_global(target_pos))
		if _next_hit == OUTER_COUNT + 1 and t + 0.0001 >= T_BLAST:
			_next_hit += 1
			finished_strike.emit()
		while _next_cue < CUES.size() and t + 0.0001 >= float(CUES[_next_cue][0]):
			var cue_name: StringName = CUES[_next_cue][1]
			_next_cue += 1
			sfx_cue.emit(cue_name, to_global(target_pos))
