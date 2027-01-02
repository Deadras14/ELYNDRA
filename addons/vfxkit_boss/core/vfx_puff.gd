extends RefCounted
## Toon smoke + dust puffs: one MultiMesh (1 draw) of real displaced icosphere meshes + m_puff.gdshader.
## Opaque + depth write: overlapping puffs merge, the ink outline is an inverted hull baked into the same mesh (no post pass,
## no depth texture). The shader computes birth pop / rise / spread / spin / shrink + punch-out from effect time; this file
## only builds the mesh and the per-instance table.
## Use: mat = _mat(SHADER); setup(mat, t_hit); node(mat) -> add_child; each frame mat.u_t = effect time, u_temp, u_lit_hit.
## INSTANCE_CUSTOM = (kind 0 smoke / 1 dust, seed, i / n within the kind, size multiplier).

const SHADER := preload("res://addons/vfxkit_boss/core/shaders/m_puff.gdshader")
# ---- tuning constants ----
const N_SMOKE := 16
const N_DUST := 12
const SUBDIV := 2                        # icosphere subdivisions: 20 x 4^2 = 320 faces (+ the same 320 as the hull)
const PHI_STEP := 0.6180340              # s = fract(i x this): death order / size
const SMOKE_MUL := Vector2(1.25, 0.6)    # smoke size x mix(this.x, this.y, s): later deaths are smaller
const DUST_MUL := Vector2(0.4, 1.8)      # dust size x mix(this.x, this.y, pow(s, DUST_POW)); smallest s = x, largest s = y exactly
const DUST_POW := 1.6
const SEED := 11.0
const AABB_PUFF := AABB(Vector3(-3.5, -0.6, -3.5), Vector3(7.0, 4.2, 7.0))

static var _mesh: ArrayMesh

## Icosphere (unit radius, NORMAL = position) twice: body (COLOR.r = UV.x = 0) + inverted hull (same vertices, opposite winding,
## COLOR.r = UV.x = 1; the shader reads UV.x: Compatibility reads vertex COLOR as 0 on this MultiMesh). One surface, one draw with cull_back.
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var t := (1.0 + sqrt(5.0)) * 0.5
	var pts: Array[Vector3] = []
	for p in [[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]:
		pts.append(Vector3(p[0], p[1], p[2]).normalized())
	var tris := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for _s in SUBDIV:
		var mid := {}
		var nt := []
		for f in tris:
			var m := []
			for e in 3:
				var a: int = f[e]
				var b: int = f[(e + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mid.has(key):
					mid[key] = pts.size()
					pts.append((pts[a] + pts[b]).normalized())
				m.append(mid[key])
			nt.append([f[0], m[0], m[2]])
			nt.append([f[1], m[1], m[0]])
			nt.append([f[2], m[2], m[1]])
			nt.append([m[0], m[1], m[2]])
		tris = nt
	var nv := pts.size()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for shell in 2:
		for p in pts:
			v.append(p)
			n.append(p)
			c.append(Color(float(shell), 0.0, 0.0, 1.0))
			uv.append(Vector2(float(shell), 0.0))
	for f in tris:
		var a: int = f[0]
		var b: int = f[1]
		var d: int = f[2]
		# Godot front face = clockwise: (b - a) x (d - a) points inward for the body, outward for the hull
		if (pts[b] - pts[a]).cross(pts[d] - pts[a]).dot(pts[a] + pts[b] + pts[d]) > 0.0:
			var tmp := b
			b = d
			d = tmp
		idx.append_array([a, b, d])
		idx.append_array([a + nv, d + nv, b + nv])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _mesh

## Dust size multiplier of instance i of n (m_puff dust_mul does the same).
static func dust_mul(i: int, n: int) -> float:
	var lo := 0
	var hi := 0
	for k in n:
		if fposmod(float(k) * PHI_STEP, 1.0) < fposmod(float(lo) * PHI_STEP, 1.0):
			lo = k
		if fposmod(float(k) * PHI_STEP, 1.0) > fposmod(float(hi) * PHI_STEP, 1.0):
			hi = k
	if i == lo:
		return DUST_MUL.x
	if i == hi:
		return DUST_MUL.y
	return lerpf(DUST_MUL.x, DUST_MUL.y, pow(fposmod(float(i) * PHI_STEP, 1.0), DUST_POW))

static func multimesh(n_smoke := N_SMOKE, n_dust := N_DUST) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh()
	mm.instance_count = n_smoke + n_dust
	for i in n_smoke:
		var s := fposmod(float(i) * PHI_STEP, 1.0)
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(0.0, SEED + float(i) * 7.31, float(i) / float(n_smoke), lerpf(SMOKE_MUL.x, SMOKE_MUL.y, s)))
	for j in n_dust:
		mm.set_instance_transform(n_smoke + j, Transform3D.IDENTITY)
		mm.set_instance_custom_data(n_smoke + j, Color(1.0, SEED + 101.0 + float(j) * 7.31, float(j) / float(n_dust), dust_mul(j, n_dust)))
	return mm

## Hit time on a material made from SHADER (the puff timeline is designed for a hit at m_puff PUFF_T_REF and shifts with it).
static func setup(mat: ShaderMaterial, t_hit: float) -> void:
	mat.set_shader_parameter(&"u_t_hit", t_hit)
	mat.set_shader_parameter(&"u_n", Vector2(N_SMOKE, N_DUST))

## MultiMeshInstance3D (not added to the tree), shadows off, AABB covering the column and the dust ring.
static func node(mat: ShaderMaterial, n_smoke := N_SMOKE, n_dust := N_DUST) -> MultiMeshInstance3D:
	mat.set_shader_parameter(&"u_n", Vector2(n_smoke, n_dust))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = multimesh(n_smoke, n_dust)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB_PUFF
	return mi
