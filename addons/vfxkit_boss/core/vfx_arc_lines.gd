@tool
extends RefCounted
## Arcane Circle line mesh baker: 3 spiral ribbons (m_bolt groups 0..2) + 2 floating rings (groups 3 / 4) in ONE ArrayMesh,
## m_bolt vertex format (BOLT._strip). Ribbons are baked in metres (u = 0 bottom -> 1 top); rings at radius 1 (m_bolt
## u_rscale = radius in m), u = draw order around the ring (angle from the ring's draw start). Ring slots: 0 = double line,
## 1 = grouped ticks, 2 = rune arcs + rune marks. The ring decoration layout lives here; sizes / timing in arcane_circle.gd.

const ARC_STEP_DEG := 1.0          # ring arc tessellation (deg per segment): no visible kink at 1080p
const ARC_END_DEG := 1.5           # alpha ramp at each arc end next to a gap
const HALO_STEP := 3               # halo strip every n-th node of a line (ticks / runes: no halo)
# [radius, gaps [[centre deg, width deg], ...]] per line; ring draw starts at the end of line 0's first gap
const RING_LAYOUT := [
	{   # ring A: double line, 3 groups x 4 ticks, 3 rune arcs inside
		"lines": [[1.0, [[38.0, 7.0], [163.0, 5.0], [291.0, 9.0]]], [0.955, [[102.0, 6.0], [224.0, 8.0], [333.0, 5.0]]]],
		"tick_groups": [14.0, 127.0, 241.0], "tick_n": 4, "tick_step": 3.6, "tick_r": [0.935, 1.025], "tick_r0": [0.915, 1.045],
		"rune_arcs": [[62.0, 26.0], [190.0, 18.0], [306.0, 22.0]], "rune_arc_r": 0.905, "rune_r": [0.845, 0.89], "rune_step": 5.0,
		"w_line": 0.008, "w_tick": 0.007, "w_rune": 0.006, "a_line": 1.0, "a_tick": 0.9, "a_rune": 0.85,
	},
	{   # ring B: double line, 3 groups x 6 ticks, 3 rune arcs outside
		"lines": [[1.0, [[75.0, 8.0], [205.0, 6.0], [318.0, 5.0]]], [0.94, [[140.0, 7.0], [300.0, 9.0]]]],
		"tick_groups": [48.0, 166.0, 279.0], "tick_n": 6, "tick_step": 3.0, "tick_r": [0.94, 1.0], "tick_r0": [0.925, 1.03],
		"rune_arcs": [[110.0, 30.0], [236.0, 20.0], [352.0, 16.0]], "rune_arc_r": 1.06, "rune_r": [1.075, 1.135], "rune_step": 6.0,
		"w_line": 0.007, "w_tick": 0.006, "w_rune": 0.0055, "a_line": 1.0, "a_tick": 0.9, "a_rune": 0.85,
	},
]
# rune marks: strokes in (tangential -1..1, radial -1..1 = inner..outer) units, half size = RUNE_HALF_DEG x rune band
const RUNE_HALF_DEG := 1.5
const RUNES := [
	[[Vector2(0.0, -1.0), Vector2(0.0, 1.0)], [Vector2(0.0, 0.3), Vector2(0.8, 1.0)]],
	[[Vector2(-0.5, -1.0), Vector2(-0.5, 1.0), Vector2(0.5, 0.5), Vector2(-0.5, 0.0)], [Vector2(-0.5, 0.0), Vector2(0.6, -1.0)]],
	[[Vector2(-0.7, -1.0), Vector2(0.0, 1.0), Vector2(0.7, -1.0)]],
	[[Vector2(0.0, -1.0), Vector2(0.0, 1.0)], [Vector2(-0.7, 0.6), Vector2(0.0, 0.2), Vector2(0.7, 0.6)]],
	[[Vector2(-0.6, 1.0), Vector2(0.6, 0.3), Vector2(-0.6, -0.3), Vector2(0.6, -1.0)]],
	[[Vector2(-0.6, -1.0), Vector2(-0.6, 1.0)], [Vector2(0.6, -1.0), Vector2(0.6, 1.0)], [Vector2(-0.6, 0.0), Vector2(0.6, 0.0)]],
]
const RUNE_SUB := 3                # points per stroke segment
const SLOT_SHIFT := 4
# Toon mesh (bake(rib, true), arcane_circle.gd Toon only): no halo strips; every line twice, flag TOON_BACK = fragments behind the
# effect axis only, TOON_FRONT = in front only (m_bolt u_arc_toon). Order: ribbons back, rings back, rings front, ribbons front.
const TOON_BACK := 64
const TOON_FRONT := 128
const BOLT := preload("res://addons/vfxkit_boss/core/vfx_bolt.gd")
static var _toon_cp := 0           # Toon bake: copy flag of the lines being emitted (0 = Modern / PSX mesh)

## rib: {r0, r1 (m), y0, y1 (m), turns, w0, w1 (peak half width m, bottom -> top; m_bolt tapers it over the visible window), segs}. ring groups 3, 4 use RING_LAYOUT[0], [1].
static func bake(rib: Dictionary, toon := false) -> ArrayMesh:
	var b = BOLT.Buf.new()
	if toon:
		_toon_cp = TOON_BACK
		for i in 3:
			_ribbon(b, i, rib, float(i) / 3.0 * TAU)
		for k in 2:
			_ring(b, 3 + k, RING_LAYOUT[k])
		_toon_cp = TOON_FRONT
		for k in 2:
			_ring(b, 3 + k, RING_LAYOUT[k])
		for i in 3:
			_ribbon(b, i, rib, float(i) / 3.0 * TAU)
		_toon_cp = 0
	else:
		for i in 3:
			_ribbon(b, i, rib, float(i) / 3.0 * TAU)
		for k in 2:
			_ring(b, 3 + k, RING_LAYOUT[k])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.v
	arr[Mesh.ARRAY_NORMAL] = b.n
	arr[Mesh.ARRAY_COLOR] = b.c
	arr[Mesh.ARRAY_TEX_UV] = b.uv
	arr[Mesh.ARRAY_TEX_UV2] = b.uv2
	arr[Mesh.ARRAY_INDEX] = b.i
	arr[Mesh.ARRAY_CUSTOM0] = b.c0
	arr[Mesh.ARRAY_CUSTOM1] = b.c1
	arr[Mesh.ARRAY_CUSTOM2] = b.c2
	var fmt := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
			| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	mesh.custom_aabb = BOLT.AABB_BOLT
	return mesh

## Ribbon point at u (cone helix): radius r0 -> r1, height y0 -> y1, turns around Y from th0.
static func ribbon_point(rib: Dictionary, u: float, th0: float) -> Vector3:
	var r := lerpf(float(rib["r0"]), float(rib["r1"]), u)
	var th := th0 + float(rib["turns"]) * TAU * u
	return Vector3(r * cos(th), lerpf(float(rib["y0"]), float(rib["y1"]), u), r * sin(th))

static func _ribbon(b, g: int, rib: Dictionary, th0: float) -> void:
	var n := int(rib["segs"]) + 1
	var pts := PackedVector3Array()
	var w := PackedFloat32Array()
	var a := PackedFloat32Array()
	var us := PackedFloat32Array()
	for k in n:
		var u := float(k) / float(n - 1)
		pts.append(ribbon_point(rib, u, th0))
		w.append(lerpf(float(rib["w0"]), float(rib["w1"]), u))
		a.append(smoothstep(0.0, 0.04, u))
		us.append(u)
	# no halo strip: the ribbon band carries its own soft indigo rim (m_bolt u_arib), width taper applied in the shader
	_line(b, g, 0, pts, w, a, us, _hash(float(g) * 7.3), 0)

static func _ring(b, g: int, L: Dictionary) -> void:
	var lines: Array = L["lines"]
	var g0: Array = lines[0][1][0]
	var a0 := float(g0[0]) + float(g0[1]) * 0.5   # draw start angle (deg)
	var rnd := _hash(float(g) * 3.7)
	# slot 0: double line, open at the gaps
	for ln in lines:
		var r := float(ln[0])
		var gaps: Array = ln[1].duplicate()
		gaps.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
		for j in gaps.size():
			var ga: Array = gaps[j]
			var gb: Array = gaps[(j + 1) % gaps.size()]
			var s := float(ga[0]) + float(ga[1]) * 0.5
			var e := float(gb[0]) - float(gb[1]) * 0.5
			if e <= s:
				e += 360.0
			_ring_arc(b, g, 0, r, s, e, a0, float(L["w_line"]), float(L["a_line"]), rnd, HALO_STEP)
	# slot 1: grouped ticks (first tick of a group longer)
	var tn := int(L["tick_n"])
	for c in L["tick_groups"]:
		for j in tn:
			var ang := float(c) + (float(j) - float(tn - 1) * 0.5) * float(L["tick_step"])
			var rr: Array = L["tick_r0"] if j == 0 else L["tick_r"]
			var pts := PackedVector3Array()
			var w := PackedFloat32Array()
			var al := PackedFloat32Array()
			var us := PackedFloat32Array()
			for k in 3:
				var r := lerpf(float(rr[0]), float(rr[1]), float(k) / 2.0)
				pts.append(_pol(r, ang))
				w.append(float(L["w_tick"]))
				al.append(float(L["a_tick"]))
				us.append(_u(ang, a0))
			_line(b, g, 1, pts, w, al, us, rnd, 0)
	# slot 2: rune arcs + rune marks beside them
	var rb: Array = L["rune_r"]
	var rmid := (float(rb[0]) + float(rb[1])) * 0.5
	var rhalf := (float(rb[1]) - float(rb[0])) * 0.5
	var idx := g * 5
	for ra in L["rune_arcs"]:
		var c := float(ra[0])
		var span := float(ra[1])
		_ring_arc(b, g, 2, float(L["rune_arc_r"]), c - span * 0.5, c + span * 0.5, a0, float(L["w_rune"]), float(L["a_rune"]), rnd, 0)
		var m := int(floorf(span / float(L["rune_step"])))
		for q in m:
			var ang := c + (float(q) - float(m - 1) * 0.5) * float(L["rune_step"])
			var rune: Array = RUNES[idx % RUNES.size()]
			idx += 1
			for st in rune:
				var pts := PackedVector3Array()
				var w := PackedFloat32Array()
				var al := PackedFloat32Array()
				var us := PackedFloat32Array()
				for si in (st as Array).size() - 1:
					var p0: Vector2 = st[si]
					var p1: Vector2 = st[si + 1]
					var last := si == (st as Array).size() - 2
					for k in (RUNE_SUB + 1 if last else RUNE_SUB):
						var v := p0.lerp(p1, float(k) / float(RUNE_SUB))
						pts.append(_pol(rmid + v.y * rhalf, ang + v.x * RUNE_HALF_DEG))
						w.append(float(L["w_rune"]))
						al.append(float(L["a_rune"]))
						us.append(_u(ang, a0))
				_line(b, g, 2, pts, w, al, us, rnd, 0)

## arc s -> e (deg, e > s) at radius r; split where it crosses the draw start so u keeps rising along each piece
static func _ring_arc(b, g: int, slot: int, r: float, s: float, e: float, a0: float, wv: float, av: float, rnd: float, halo: int) -> void:
	var s_rel := fposmod(s - a0, 360.0)
	var e_rel := s_rel + (e - s)
	if e_rel > 360.0 + 1e-4:
		_ring_arc_piece(b, g, slot, r, s_rel, 360.0, a0, wv, av, rnd, halo, true, false)
		_ring_arc_piece(b, g, slot, r, 0.0, e_rel - 360.0, a0, wv, av, rnd, halo, false, true)
	else:
		_ring_arc_piece(b, g, slot, r, s_rel, e_rel, a0, wv, av, rnd, halo, true, true)

static func _ring_arc_piece(b, g: int, slot: int, r: float, s_rel: float, e_rel: float, a0: float, wv: float, av: float,
		rnd: float, halo: int, fade_s: bool, fade_e: bool) -> void:
	var n := maxi(int(ceilf((e_rel - s_rel) / ARC_STEP_DEG)), 2) + 1
	var pts := PackedVector3Array()
	var w := PackedFloat32Array()
	var al := PackedFloat32Array()
	var us := PackedFloat32Array()
	for k in n:
		var d := lerpf(s_rel, e_rel, float(k) / float(n - 1))
		pts.append(_pol(r, a0 + d))
		w.append(wv)
		var f := 1.0
		if fade_s:
			f *= smoothstep(0.0, ARC_END_DEG, d - s_rel)
		if fade_e:
			f *= smoothstep(0.0, ARC_END_DEG, e_rel - d)
		al.append(av * f)
		us.append(clampf(d / 360.0, 0.0, 1.0))
	_line(b, g, slot, pts, w, al, us, rnd, halo)

static func _line(b, g: int, slot: int, pts: PackedVector3Array, w: PackedFloat32Array, a: PackedFloat32Array,
		us: PackedFloat32Array, rnd: float, halo_step: int) -> void:
	var fl := ((slot % 4) << SLOT_SHIFT) | _toon_cp
	BOLT._strip(b, g, 0, fl, pts, w, a, us, rnd, PackedByteArray())
	if halo_step <= 0 or _toon_cp != 0:
		return
	var hp := PackedVector3Array()
	var hw := PackedFloat32Array()
	var ha := PackedFloat32Array()
	var hu := PackedFloat32Array()
	var i := 0
	while true:
		hp.append(pts[i])
		hw.append(w[i])
		ha.append(a[i])
		hu.append(us[i])
		if i == pts.size() - 1:
			break
		i = mini(i + halo_step, pts.size() - 1)
	BOLT._strip(b, g, 0, fl | BOLT.FLAG_HALO, hp, hw, ha, hu, rnd, PackedByteArray())

static func _pol(r: float, deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(r * cos(a), 0.0, r * sin(a))

static func _u(deg: float, a0: float) -> float:
	return fposmod(deg - a0, 360.0) / 360.0

static func _hash(n: float) -> float:
	var v := sin(n * 12.9898 + 4.1414) * 43758.5453
	return v - floorf(v)
