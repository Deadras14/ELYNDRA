@tool
extends RefCounted
## Hue recolour for effects whose look is baked into textures / palettes (Thunder Strike, Arcane Circle texture layers) and for
## their real light: a linear-RGB matrix that keeps the grey axis and turns the default main colour's hue onto the new colour's
## hue (chroma scaled by the saturation ratio). Identity (no matrix, shader branch off) while the colour is the default.
## Shaders: uniform bool u_recol + vec3 u_rc0 / u_rc1 / u_rc2 (matrix rows), applied to the linear colour before the output.

const N := Vector3(0.57735027, 0.57735027, 0.57735027)

## Matrix rows [r0, r1, r2] turning `from` into `to` (sRGB colours), [] = identity.
static func rows(from: Color, to: Color) -> Array:
	if from.is_equal_approx(to):
		return []
	var fl := from.srgb_to_linear()
	var tl := to.srgb_to_linear()
	var a := Vector3(fl.r, fl.g, fl.b)
	var b := Vector3(tl.r, tl.g, tl.b)
	var c0 := a - N * a.dot(N)
	var c1 := b - N * b.dot(N)
	if c0.length() < 1e-5:
		return []
	var sat0 := c0.length() / maxf(a.dot(N), 1e-5)
	var sat1 := c1.length() / maxf(b.dot(N), 1e-5)
	var s := clampf(sat1 / sat0, 0.0, 1.6)
	var ang := 0.0 if c1.length() < 1e-5 else atan2(N.dot(c0.cross(c1)), c0.dot(c1))
	var rot := Basis(N, ang)
	var cols: Array[Vector3] = []
	for e in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]:
		var g: Vector3 = N * e.dot(N)
		cols.append(g + rot * (e - g) * s)
	return [Vector3(cols[0].x, cols[1].x, cols[2].x), Vector3(cols[0].y, cols[1].y, cols[2].y), Vector3(cols[0].z, cols[1].z, cols[2].z)]

## A linear colour through the matrix (negative channels clamped).
static func lin(r: Array, c: Vector3) -> Vector3:
	if r.is_empty():
		return c
	return Vector3(maxf(r[0].dot(c), 0.0), maxf(r[1].dot(c), 0.0), maxf(r[2].dot(c), 0.0))

## A light colour (sRGB Color) through the matrix in linear space; unchanged when identity.
static func light(r: Array, c: Color) -> Color:
	if r.is_empty():
		return c
	var l := c.srgb_to_linear()
	var v := lin(r, Vector3(l.r, l.g, l.b))
	return Color(v.x, v.y, v.z, c.a).linear_to_srgb()

## Every ShaderMaterial under `root` (material_override and next_pass chain) whose shader has u_recol.
static func collect(root: Node) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	_walk(root, out)
	return out

static func _walk(n: Node, out: Array[ShaderMaterial]) -> void:
	if n is GeometryInstance3D:
		var m: Material = (n as GeometryInstance3D).material_override
		while m != null:
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("u_recol") and not out.has(m):
				out.append(m)
			m = m.next_pass
	for ch in n.get_children(true):
		_walk(ch, out)

## Effects that keep their own per-style material sets (not in VfxBossEffect._mats): the three colour exports to every material
## of the sets whose shader reads them (sets = {style: {"mats": [...], ...}}, `keys` = the material lists to walk).
static func push_cols(fx: VfxBossEffect, sets: Dictionary, keys := ["mats"]) -> void:
	var cm := Vector3(fx.color_main.r, fx.color_main.g, fx.color_main.b)
	var cs := Vector3(fx.color_sub.r, fx.color_sub.g, fx.color_sub.b)
	var ch := Vector3(fx.color_hot.r, fx.color_hot.g, fx.color_hot.b)
	for s in sets:
		for k in keys:
			for m: ShaderMaterial in sets[s].get(k, []):
				if m.shader == null or not m.shader.code.contains("color_main"):
					continue
				m.set_shader_parameter(&"color_main", cm)
				m.set_shader_parameter(&"color_sub", cs)
				m.set_shader_parameter(&"color_hot", ch)

## The materials of per-style sets whose shader has u_recol (Fireball / Meteor: their fire is a fixed palette, color_main turns it).
static func set_mats(sets: Dictionary, keys := ["mats"]) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for s in sets:
		for k in keys:
			for m: ShaderMaterial in sets[s].get(k, []):
				if m.shader != null and m.shader.code.contains("u_recol"):
					out.append(m)
	return out

## Matrix to the materials (branch off when identity).
static func push(mats: Array, r: Array) -> void:
	for m: ShaderMaterial in mats:
		m.set_shader_parameter(&"u_recol", not r.is_empty())
		if not r.is_empty():
			m.set_shader_parameter(&"u_rc0", r[0])
			m.set_shader_parameter(&"u_rc1", r[1])
			m.set_shader_parameter(&"u_rc2", r[2])
