class_name VfxBossDome
extends RefCounted
## Ground refraction lens (pressure wave) + bright broken ring, one draw: code-built flat annulus, pure functions of the time since the hit.
## (Name kept from the old hemisphere dome; the hemisphere, its fresnel rim and the 0.30 m lip are gone.)
## Shader: shaders/m_distort.gdshader (the only VFXKit shader that reads the screen texture).
## Progress from the time since the hit t:  k = t / REFR_TIME (push, radius), ring_k = t / RING_TIME (ring). Both lives are LIFE (0.233 s).
## Use: mi = _layer(VfxBossDome.mesh(), mat); VfxBossDome.setup(mat); per frame  VfxBossDome.push(mat, k[, ring_k]); mi.scale = Vector3.ONE * VfxBossDome.radius(k)
##   or simply  mi.scale = Vector3.ONE * VfxBossDome.push_t(mat, t); mi.visible = VfxBossDome.visible_t(t, style_a)
## u_strength is the ground push amplitude in METRES (strength(k)); the shader re-projects the moved floor point.
## The node scale is the nominal front radius R; the shader sets the annulus radii (R - a - 1.5 m .. R + a, a = max(WARP_K R, WARP_MIN)) and the absolute height.
## Debug switches (development checks): dbg_push false -> push 0 (strength() 0), dbg_ring false -> bright ring 0.

# ---- tuning constants ----
const LIFE := 0.233            # s, push and ring life
const R_START := 0.6           # m, R(t) = R_START + R_GROW (t / R_T)^R_POW (no hold: keeps growing to LIFE)
const R_GROW := 3.9            # m
const R_T := 0.167             # s, R = 4.5 m here
const R_POW := 0.75            # mild ease-out
const R_END := 4.5             # m, radius at R_T (reference only)
const REFR_TIME := LIFE        # s, push life: k 0..1
const RING_TIME := LIFE        # s, ring life: ring_k 0..1
const STR_M := 0.24            # m, ground push amplitude (= shader STR_REF)
const STR_HOLD := 0.133        # s, full push until here, linear to 0 at LIFE
const STR_KEYS := [Vector2(0.0, STR_M), Vector2(STR_HOLD / LIFE, STR_M), Vector2(1.0, 0.0)]   # (k, ground push m), linear
const CORE_G := 1.4            # core band additive gain (= shader CORE_REF; wider band, lower peak)
const CORE_END := Vector2(0.17, 0.25)   # ring_k: core fades out over this
const SKIRT_G_KEYS := [Vector2(0.0, 0.21), Vector2(0.6, 0.21), Vector2(1.0, 0.0)]   # (ring_k, dust skirt gain; 0.6 x 0.35)
const RING_THR_KEYS := [Vector2(0.0, 0.25), Vector2(1.0, 0.70)]   # (ring_k, skirt erosion noise threshold)
const BAND := Vector3(0.0, 0.12, 0.40)   # legacy (old dome band, not used by the effects)
const STYLE_MUL := [1.0, 0.7, 1.0]   # Modern / Toon / PSX (PSX: block-centre lens + block-dithered ring, shader psx_frag)
const SUBPX_PX := 1.0          # push alpha fades in over this push (px): no push -> nothing drawn (Mobile's screen copy loses up to 4/255 when passed through)
const COMPAT_BAND := true      # Compatibility: refraction push on? (pass-through = enc(untonemap(dec(T))) in the shader) false = ring only there
const COMPAT_REINHARD := false # Compatibility + Reinhard: push on? (inverse measured 7/255 off in pass-through > 2) -> ring only
const DRAW_PRIORITY := -10     # lower than every other VFXKit layer: bends the opaque background first, additive layers land on top
const WARP_K := 0.14           # front warp half amplitude x R (= shader WARP_K; mesh bounds)
const WARP_MIN := 0.12         # m, warp half amplitude floor at small R (= shader WARP_MIN; mesh bounds)
const ROWS := 4                # annulus radial rows (flat: rows only carry UV.y, the shader sets the radii)
const SEGS := 128              # around
const TOON_RING_TIME := 0.133  # s, Toon thunder ring life (= shader TOON_RING_LIFE; shader uniform u_toon_fx 1): hard cel ring gone from hit + this, lens still to LIFE

static var dbg_push := true    # false: refraction push 0 (debug)
static var dbg_ring := true    # false: bright ring 0 (debug)
static var _mesh: ArrayMesh

## Flat annulus: every vertex at the unit direction (cos a, 0, sin a), UV = (around 0..1, row 0..1 inner -> outer).
## The shader places the rows between the inner and outer radius regardless of the node scale.
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in ROWS + 1:
		for i in SEGS + 1:
			var u := float(i) / SEGS
			var a := u * TAU
			v.append(Vector3(cos(a), 0.0, sin(a)))
			n.append(Vector3.UP)
			uv.append(Vector2(u, float(j) / ROWS))
	for j in ROWS:
		for i in SEGS:
			var a := j * (SEGS + 1) + i
			var b := a + SEGS + 1
			idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var e := 1.0 + maxf(WARP_K, WARP_MIN / R_START) + 0.25   # + shader OUT_PAD 0.08 m at R_START
	_mesh.custom_aabb = AABB(Vector3(-e, -0.1, -e), Vector3(2.0 * e, 0.6, 2.0 * e))   # shader moves vertices out to R + max(WARP_K R, WARP_MIN)
	return _mesh

static func _keys(keys: Array, k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	for i in keys.size() - 1:
		var a: Vector2 = keys[i]
		var b: Vector2 = keys[i + 1]
		if k <= b.x:
			return lerpf(a.y, b.y, (k - a.x) / maxf(b.x - a.x, 1e-6))
	return (keys[keys.size() - 1] as Vector2).y

## (k, ring_k) at t s since the hit.
static func progress_at(t: float) -> Vector2:
	return Vector2(t / REFR_TIME, t / RING_TIME)

## ring_k when the caller gives only k (k may run past 1).
static func ring_of(k: float) -> float:
	return k * REFR_TIME / RING_TIME

## Nominal front radius (m) at progress k (keeps growing, no clamp).
static func radius(k: float) -> float:
	var t := maxf(k, 0.0) * REFR_TIME
	return R_START + R_GROW * pow(t / R_T, R_POW)

## Ground push amplitude (m) at progress k, before the style multiplier. 0 from k 1, or with dbg_push off.
static func strength(k: float) -> float:
	if not dbg_push or k >= 1.0:
		return 0.0
	return _keys(STR_KEYS, k)

## Legacy: the fresnel rim is gone. Always 0.
static func rim_alpha(_k: float) -> float:
	return 0.0

## Skirt erosion threshold / skirt gain / white core gain at ring progress ring_k.
static func ring_threshold(rk: float) -> float:
	return _keys(RING_THR_KEYS, rk)

static func skirt_gain(rk: float) -> float:
	return 0.0 if rk >= 1.0 else _keys(SKIRT_G_KEYS, rk)

static func core_gain(rk: float) -> float:
	return CORE_G * (1.0 - smoothstep(CORE_END.x, CORE_END.y, rk))

## Legacy: ring width (m) of the dust skirt (constant now).
static func ring_width(_rk: float) -> float:
	return 0.30

## (radius m, strength m, rim alpha = 0) at progress k.
static func at(k: float) -> Vector3:
	return Vector3(radius(k), strength(k), 0.0)

## Style multiplier from VfxBossStyle.style_a (same rule as the shader): PSX (vertex snap) 0, Toon (bands) 0.7, else 1.
static func style_mul(style_a: Vector4) -> float:
	if style_a.z > 0.5:
		return STYLE_MUL[2]
	if style_a.x > 0.5:
		return STYLE_MUL[1]
	return STYLE_MUL[0]

## Draw the node at all? (false: PSX, or neither the push nor the ring left). ring_k < 0: derived from k.
static func visible_at(k: float, style_a: Vector4, ring_k := -1.0) -> bool:
	var rk := ring_k if ring_k >= 0.0 else ring_of(k)
	return style_mul(style_a) > 0.0 and k >= 0.0 and (strength(k) > 0.0 or (dbg_ring and rk < 1.0))

## Same from t s since the hit.
static func visible_t(t: float, style_a: Vector4) -> bool:
	var p := progress_at(t)
	return visible_at(p.x, style_a, p.y)

## Constant uniforms (once, after the material is made).
static func setup(mat: ShaderMaterial) -> void:
	mat.render_priority = DRAW_PRIORITY
	mat.set_shader_parameter(&"u_subpx", SUBPX_PX)

## Compatibility only: the scene tonemapper (the shader writes through its inverse). env = the Environment the camera renders with.
## Linear / Reinhard / ACES are inverted; Filmic / AgX: push off (ring only) on Compatibility.
## Glow or adjustment on: Compatibility tonemaps in a post pass -> no inverse (tm 0, exposure 1). Call again when env changes.
static func setup_env(mat: ShaderMaterial, env: Environment) -> void:
	var tm := 0
	var white := 1.0
	var expo := 1.0
	if env != null:
		white = env.tonemap_white
		expo = env.tonemap_exposure
		match env.tonemap_mode:
			Environment.TONE_MAPPER_LINEAR:
				tm = 0
			Environment.TONE_MAPPER_REINHARDT:
				tm = 1 if COMPAT_REINHARD else -1
			Environment.TONE_MAPPER_ACES:
				tm = 2
			_:
				tm = -1
		if tm >= 0 and (env.glow_enabled or env.adjustment_enabled):
			tm = 0
			expo = 1.0
	# Toon ring on Forward+ / Mobile (tonemap after glow there): the scene tonemapper itself, ACES / linear inverted, other -> linear
	var stm := 0
	if env != null:
		stm = 2 if env.tonemap_mode == Environment.TONE_MAPPER_ACES else (0 if env.tonemap_mode == Environment.TONE_MAPPER_LINEAR else -1)
	mat.set_shader_parameter(&"u_scene_tm", stm)
	mat.set_shader_parameter(&"u_scene_white", env.tonemap_white if env != null else 1.0)
	mat.set_shader_parameter(&"u_scene_exp", env.tonemap_exposure if env != null else 1.0)
	if not COMPAT_BAND:
		tm = -1
	mat.set_shader_parameter(&"u_compat_tm", tm)
	mat.set_shader_parameter(&"u_compat_white", white)
	mat.set_shader_parameter(&"u_compat_exp", expo)

## Per-frame uniforms at push progress k and ring progress ring_k (< 0: derived from k). The node scale = radius(k) is the caller's.
static func push(mat: ShaderMaterial, k: float, ring_k := -1.0) -> void:
	var rk := ring_k if ring_k >= 0.0 else ring_of(k)
	mat.set_shader_parameter(&"u_progress", clampf(k, 0.0, 1.0))
	mat.set_shader_parameter(&"u_strength", strength(k))
	mat.set_shader_parameter(&"u_t", maxf(k * REFR_TIME, rk * RING_TIME))
	mat.set_shader_parameter(&"u_ring_k", clampf(rk, 0.0, 1.0))
	mat.set_shader_parameter(&"u_ring_g", 1.0 if dbg_ring else 0.0)
	mat.set_shader_parameter(&"u_core_g", core_gain(rk))
	mat.set_shader_parameter(&"u_skirt_g", skirt_gain(rk))
	mat.set_shader_parameter(&"u_ring_thr", ring_threshold(rk))

## Per-frame uniforms from t s since the hit; returns the radius (m) for the node scale.
static func push_t(mat: ShaderMaterial, t: float) -> float:
	var p := progress_at(t)
	push(mat, p.x, p.y)
	return radius(p.x)
