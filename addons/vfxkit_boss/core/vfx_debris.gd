extends RefCounted
## Lit 3D rock debris: one MultiMesh (1 draw) of flat-shaded procedural basalt wedges + m_debris.gdshader.
## The shader computes flight / one bounce / roll / tumble / shrink from age; this file only builds the mesh and the launch table.
## Use: mat = _mat(SHADER); setup(mat, t_launch, fade); node(mat) -> add_child; each frame mat.u_t = effect time.

const SHADER := preload("res://addons/vfxkit_boss/core/shaders/m_debris.gdshader")
# ---- tuning constants ----
const COUNT := 24
const BASE_LEN := 0.125                  # long-axis length (m) at scale 1
const SIZE_CLASSES := [[3, 1.30, 1.60], [9, 0.80, 1.20], [12, 0.40, 0.70]]   # [count, min, max] scale x BASE_LEN: big / mid / small
const G := 27.0                          # = m_debris DEB_G (m/s2)
const R0 := 0.20                         # = m_debris DEB_R0 (launch ring, m)
const FLIGHT := Vector2(0.26, 0.48)      # first-landing time after launch (s); must stay <= T_LAND_MAX
const T_LAND_MAX := 0.533                # every chip lands first before launch + this (s)
const VH_MAX := 10.0                     # horizontal speed cap (m/s): a longer flight is used instead
const RANGE_FAR := Vector2(1.95, 3.40)   # first landing distance (m), far chips
const RANGE_NEAR := Vector2(0.75, 1.55)  # first landing distance (m), near chips
const NEAR_EVERY := 3                    # every 3rd chip is a near one (16 / 24 far)
const BIG_RANGE := 0.80                  # big chips fly this much shorter (heavier)
const FAR_R := 1.7                       # first landing beyond this (m) ...
const FAR_SHARE := 0.6                   # ... for at least this share of the chips
const GOLDEN_ANG := 2.3999632            # azimuth step (rad)
const AZ_JIT := 0.35                     # rad
const SEED := 7.0
const FADE := Vector2(1.15, 1.43)        # default staggered shrink-out, effect time (s): first chip starts .. last chip gone (m_debris DEB_FADE_*)
const HALF := Vector3(0.5, 0.175, 0.30)  # wedge half axes before jitter: long 1 : mid 0.6 : thin 0.35 (y = thin)
const JITTER := 0.12                     # point jitter (fraction of each half axis)
const HOT_FACE_NX := -0.70               # 2nd fracture face if its normal.x is below this (1st = most -x face, the broken end)
const BRIGHT_FACES := Vector2i(1, 2)     # random lighter-grey faces per variant (besides the fracture faces)
const AABB_DEB := AABB(Vector3(-9.0, -1.0, -9.0), Vector3(18.0, 6.0, 18.0))
# point sets in half-axis units (x long, y thin, z mid): 6 / 7 / 8 / 9 points -> 8 / 10 / 12 / 14 hull triangles
const SHAPES := [
	[[-1.0, 1.0, 1.0], [-0.85, 1.0, -1.0], [-1.0, -1.0, 0.85], [-0.9, -1.0, -0.95], [1.0, 0.05, 0.75], [0.95, -0.1, -0.8]],
	[[-1.0, 1.0, 0.55], [-1.0, -1.0, 1.0], [-0.8, -0.9, -1.0], [0.05, 1.0, -0.95], [0.25, -1.0, 0.7], [1.0, 0.25, -0.15], [0.3, 0.7, 1.0]],
	[[-1.0, 1.0, -0.55], [-0.45, 1.0, 1.0], [0.6, 0.85, 0.55], [0.9, 1.0, -0.9], [-0.95, -1.0, 0.45], [-0.25, -1.0, -1.0], [1.0, -0.8, 0.1], [0.25, -1.0, 1.0]],
	[[-1.0, 0.9, 0.9], [-1.0, 1.0, -0.6], [-0.75, -1.0, 1.0], [-0.95, -0.95, -0.9], [-0.1, 1.0, 1.0], [0.2, -1.0, -1.0], [0.55, 0.9, -0.75], [1.0, -0.4, 0.55], [0.8, 0.3, 0.2]],
]
const VARIANTS := 4
const TRAIL_SEGS := 4                    # Toon speed trail ribbon segments (baked per variant, two-sided)
const PART_STEP := 10.0                  # = m_debris TDEB_PART: UV2.x offset of the Toon shell (1x) and trail (2x); size 0 outside Toon

static var _mesh: ArrayMesh
static var _faces: PackedInt32Array

## Flat-shaded wedge mesh, long axis 1 (shader scales by size). COLOR = (fracture face, lighter face, face random), UV = (half x, half y), UV2 = (variant id, half z).
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	_faces = PackedInt32Array()
	var body_box := AABB()
	for vi in SHAPES.size():
		var pts := []
		for j in SHAPES[vi].size():
			var q: Array = SHAPES[vi][j]
			var jit := Vector3(_h(SEED * 13.0 + vi * 101.0 + j * 3.0), _h(SEED * 17.0 + vi * 103.0 + j * 5.0), _h(SEED * 19.0 + vi * 107.0 + j * 7.0)) - Vector3(0.5, 0.5, 0.5)
			pts.append((Vector3(q[0], q[1], q[2]) + jit * 2.0 * JITTER) * HALF)
		var lo: Vector3 = pts[0]
		var hi: Vector3 = pts[0]
		for p in pts:
			lo = lo.min(p)
			hi = hi.max(p)
		var ctr := (lo + hi) * 0.5
		var k := 1.0 / maxf(hi.x - lo.x, 1e-4)
		for j in pts.size():
			pts[j] = ((pts[j] as Vector3) - ctr) * k
		var he := (hi - lo) * 0.5 * k
		var cen := Vector3.ZERO
		for p in pts:
			cen += p
		cen /= float(pts.size())
		var faces := _hull(pts)
		_faces.append(faces.size())
		# fracture faces: the most -x face (broken end), plus the next one if it also faces -x
		var order := []
		for fi in faces.size():
			var f: Array = faces[fi]
			order.append([((pts[f[1]] - pts[f[0]]) as Vector3).cross(pts[f[2]] - pts[f[0]]).normalized(), fi])
		for o in order:
			var f: Array = faces[o[1]]
			if (o[0] as Vector3).dot((pts[f[0]] + pts[f[1]] + pts[f[2]]) / 3.0 - cen) < 0.0:
				o[0] = -(o[0] as Vector3)
		order.sort_custom(func(a, b): return (a[0] as Vector3).x < (b[0] as Vector3).x)
		var hot := {order[0][1]: true}
		if order.size() > 1 and (order[1][0] as Vector3).x < HOT_FACE_NX:
			hot[order[1][1]] = true
		var bright := {}
		var nb := BRIGHT_FACES.x + int(_h(SEED * 23.0 + vi * 7.0) * float(BRIGHT_FACES.y - BRIGHT_FACES.x + 1) * 0.999)
		for g in faces.size():
			if bright.size() >= nb:
				break
			var fi := int(_h(SEED * 29.0 + vi * 11.0 + g * 1.3) * float(faces.size()) * 0.999)
			if not hot.has(fi):
				bright[fi] = true
		for fi in faces.size():
			var f: Array = faces[fi]
			var a: Vector3 = pts[f[0]]
			var b: Vector3 = pts[f[1]]
			var d: Vector3 = pts[f[2]]
			var nn := (b - a).cross(d - a).normalized()
			if nn.dot((a + b + d) / 3.0 - cen) < 0.0:
				nn = -nn
			else:
				var tmp := b   # Godot front face = clockwise: (b - a) x (d - a) must point inward
				b = d
				d = tmp
			var fl := 1.0 if hot.has(fi) else 0.0
			var br := 1.0 if bright.has(fi) else 0.0
			var rn := _h(SEED * 31.0 + vi * 13.0 + fi * 2.7)
			for q in [a, b, d]:
				v.append(q)
				body_box = AABB(q, Vector3.ZERO) if v.size() == 1 else body_box.expand(q)
				n.append(nn)
				c.append(Color(fl, br, rn))
				uv.append(Vector2(he.x, he.y))
				uv2.append(Vector2(float(vi), he.z))
		# Toon only: inverted-hull ink shell (same faces, reversed winding, NORMAL = centre -> vertex, COLOR.a 0) and a
		# speed-trail ribbon (VERTEX = (u along the trail, side, 0), COLOR.a 0.5); UV as the body (lift), UV2.x = variant + PART_STEP x part
		# (shell 1, trail 2): the shader variant keep is 0 for them outside Toon (COLOR reads 0 in Compatibility, so it is not the selector)
		for fi in faces.size():
			var f: Array = faces[fi]
			var a: Vector3 = pts[f[0]]
			var b: Vector3 = pts[f[1]]
			var d: Vector3 = pts[f[2]]
			var nn := (b - a).cross(d - a).normalized()
			if nn.dot((a + b + d) / 3.0 - cen) >= 0.0:
				var tmp := b
				b = d
				d = tmp
			for q in [a, d, b]:
				v.append(q)
				n.append(((q as Vector3) - cen).normalized())
				c.append(Color(0.0, 0.0, 0.0, 0.0))
				uv.append(Vector2(he.x, he.y))
				uv2.append(Vector2(float(vi) + PART_STEP, he.z))
		for sg in TRAIL_SEGS:
			var u0 := float(sg) / float(TRAIL_SEGS)
			var u1 := float(sg + 1) / float(TRAIL_SEGS)
			var quad := [Vector3(u0, -1.0, 0.0), Vector3(u1, -1.0, 0.0), Vector3(u1, 1.0, 0.0), Vector3(u0, 1.0, 0.0)]
			for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
				for ti in tri:
					v.append(quad[ti])
					n.append(Vector3.UP)
					c.append(Color(0.0, 0.0, 0.0, 0.5))
					uv.append(Vector2(he.x, he.y))
					uv2.append(Vector2(float(vi) + 2.0 * PART_STEP, he.z))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mesh.custom_aabb = body_box   # body bounds only: the Toon trail vertex coordinates (u, side, 0) must not grow the mesh AABB (Modern / PSX unchanged)
	return _mesh

## Triangle count per variant (after mesh()).
static func face_counts() -> PackedInt32Array:
	mesh()
	return _faces

## Per chip [speed m/s, elevation rad, length m, azimuth rad]; flight time FLIGHT, first landing RANGE_NEAR / RANGE_FAR.
static func table(seed := SEED) -> Array:
	var out := []
	var i := 0
	for cl in SIZE_CLASSES:
		for j in int(cl[0]):
			var big := i < int(SIZE_CLASSES[0][0])
			var near := (i % NEAR_EVERY) == NEAR_EVERY - 1
			var rr: Vector2 = RANGE_NEAR if near else RANGE_FAR
			var d := lerpf(rr.x, rr.y, fposmod(float(i) * 0.618034 + _h(seed) * 0.5, 1.0)) * (BIG_RANGE if big and not near else 1.0)
			d = maxf(d, FAR_R + 0.05) if not near else d
			var t := lerpf(FLIGHT.x, FLIGHT.y, _h(seed * 3.0 + i * 1.7))
			t = clampf(maxf(t, (d - R0) / VH_MAX), FLIGHT.x, minf(FLIGHT.y, T_LAND_MAX))
			var vy := 0.5 * G * t
			var vh := (d - R0) / t
			var sz := BASE_LEN * lerpf(float(cl[1]), float(cl[2]), _h(seed * 5.0 + i * 2.3))
			var az := float(i) * GOLDEN_ANG + (_h(seed * 7.0 + i * 3.1) - 0.5) * AZ_JIT
			out.append([sqrt(vy * vy + vh * vh), atan2(vy, vh), sz, az])
			i += 1
	return out

static func first_landing(sp: float, el: float) -> float:
	return R0 + sp * cos(el) * 2.0 * sp * sin(el) / G

static func first_landing_time(sp: float, el: float) -> float:
	return 2.0 * sp * sin(el) / G

static func apex(sp: float, el: float) -> float:
	var vy := sp * sin(el)
	return vy * vy / (2.0 * G)

static func far_share(tab: Array) -> float:
	var k := 0
	for e in tab:
		if first_landing(e[0], e[1]) > FAR_R:
			k += 1
	return float(k) / maxf(float(tab.size()), 1.0)

static func multimesh(seed := SEED) -> MultiMesh:
	var tab := table(seed)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh()
	mm.instance_count = tab.size()
	for i in tab.size():
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(tab[i][0], tab[i][1], tab[i][2], tab[i][3]))
	return mm

## Launch time / shrink-out window on a material made from SHADER.
static func setup(mat: ShaderMaterial, t_launch: float, fade := FADE) -> void:
	mat.set_shader_parameter(&"u_t_launch", t_launch)
	mat.set_shader_parameter(&"u_fade", fade)
	mat.set_shader_parameter(&"u_variants", VARIANTS)

## MultiMeshInstance3D (not added to the tree), shadows off, AABB covering the flight.
static func node(mat: ShaderMaterial, seed := SEED) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = multimesh(seed)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB_DEB
	return mi

## Convex hull triangles of a small point set (brute force; points jittered so no 4 are coplanar).
static func _hull(pts: Array) -> Array:
	var f := []
	var n := pts.size()
	for i in n:
		for j in range(i + 1, n):
			for k in range(j + 1, n):
				var a: Vector3 = pts[i]
				var nn := ((pts[j] as Vector3) - a).cross((pts[k] as Vector3) - a)
				var pos := 0
				var neg := 0
				for m in n:
					if m == i or m == j or m == k:
						continue
					var dd := nn.dot((pts[m] as Vector3) - a)
					if dd > 1e-7:
						pos += 1
					elif dd < -1e-7:
						neg += 1
				if pos == 0 or neg == 0:
					f.append([i, j, k])
	return f

static func _h(x: float) -> float:
	var v := sin(x * 12.9898 + 4.1414) * 43758.5453
	return v - floorf(v)
