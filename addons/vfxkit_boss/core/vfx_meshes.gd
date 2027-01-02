class_name VfxBossMeshes
extends RefCounted
## Code-built meshes shared by all effects (cached).

const RIBBON_SEG := 64
const TUBE_SEG := 48
const TUBE_ROWS := 12

static var _cache := {}

## Plane 2 x 2 in XZ (UV 0..1). Node scale = half size.
static func plane() -> Mesh:
	if not _cache.has(&"plane"):
		var m := PlaneMesh.new()
		m.size = Vector2(2.0, 2.0)
		_cache[&"plane"] = m
	return _cache[&"plane"]

## Quad 1 x 1 facing +Z (billboards, particles).
static func quad() -> Mesh:
	if not _cache.has(&"quad"):
		var m := QuadMesh.new()
		m.size = Vector2(1.0, 1.0)
		_cache[&"quad"] = m
	return _cache[&"quad"]

## Ribbon: n strips of RIBBON_SEG segments. UV = (u along, side -1/+1), UV2.x = strip id. Shape comes from the shader.
static func ribbon(strips: int) -> Mesh:
	var key := StringName("ribbon%d" % strips)
	if _cache.has(key):
		return _cache[key]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for s in strips:
		var base := v.size()
		for i in RIBBON_SEG + 1:
			var u := float(i) / RIBBON_SEG
			for side in [-1.0, 1.0]:
				v.append(Vector3(side * 0.1, 7.5 * (1.0 - u), 0.0))
				uv.append(Vector2(u, side))
				uv2.append(Vector2(float(s), 0.0))
		for i in RIBBON_SEG:
			var a := base + i * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cache[key] = m
	return m

## Open tube radius 1, y 0..1, outward normals. UV = (around 0..1, up 0..1). Node scale = (radius, height, radius).
static func tube() -> Mesh:
	if _cache.has(&"tube"):
		return _cache[&"tube"]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in TUBE_ROWS + 1:
		var y := float(j) / TUBE_ROWS
		for i in TUBE_SEG + 1:
			var u := float(i) / TUBE_SEG
			var a := u * TAU
			v.append(Vector3(cos(a), y, sin(a)))
			n.append(Vector3(cos(a), 0.0, sin(a)))
			uv.append(Vector2(u, y))
	for j in TUBE_ROWS:
		for i in TUBE_SEG:
			var a := j * (TUBE_SEG + 1) + i
			var b := a + TUBE_SEG + 1
			idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cache[&"tube"] = m
	return m

## MultiMesh of quads; custom data per instance = (kind, seed 0..1, delay, scale). kinds: Array of [kind, count] or [kind, count, delay (s), scale]
## or [kind, count, delay, scale, true] (5th = index phase: delay slot gets delay + j / count, for evenly spread angles).
## Instances keep the array order (= draw order inside the one draw call): put dark kinds first.
static func particles(kinds: Array) -> MultiMesh:
	var total := 0
	for k in kinds:
		total += int(k[1])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad()
	mm.instance_count = total
	var i := 0
	for k in kinds:
		for j in int(k[1]):
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			var dl: float = k[2] if k.size() > 2 else 0.0
			var sc: float = k[3] if k.size() > 3 else 0.0
			if k.size() > 4 and bool(k[4]):
				dl += float(j) / float(k[1])
			mm.set_instance_custom_data(i, Color(float(k[0]), fposmod(float(i) * 0.6180339 + 0.1234, 1.0), dl, sc))
			i += 1
	return mm
