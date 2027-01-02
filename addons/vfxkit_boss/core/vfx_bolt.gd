@tool
class_name VfxBossBolt
extends RefCounted
## Lightning polyline baker (hatchfx boltPath midpoint displacement). bake() puts every group x variant into ONE ArrayMesh,
## once at build time; the runtime never edits it. m_bolt.gdshader lights one variant per group (u_var[g], -1 = off).
## Vertex: VERTEX = point (rings at R = 1), NORMAL = next - prev, UV = (u, side -1/+1), UV2 = (half width m, alpha),
## COLOR = (group/255, variant/255, flags/255, random). flags: 1 = lies on the ground, 2 = halo strip, 4 = big ring node,
## 8 = length colour ramp (main -> outer -> tip from u 0.5), bits 4-5 = strand slot 0..3 (m_bolt u_sgain / u_srad per slot).
## Strand slot = strand index % 4, except G6: arcs k % 3, tail sparks 3. G0: slot 0 = main ring arcs, 1 = inner ring arcs,
## 3 = inward spikes (no afterimage strand). G1: slot = ground arc 0..3. G4: slot 0 = big branches, 1 = small branches.
## Every shape number lives in GROUPS below: change the table and the mesh re-bakes with it.

const SEED := 7177
const MAX_TRY := 64             # G5 / G6 tail sparks / G7 re-roll a strand (next seed) until its rule holds
# ---- screen straight-run rule (G5, G6 tail sparks, G7), checked at bake time ----
# Reference view for this check = the development camera (values copied below, vertical fov, 1920x1080).
# Views: that camera turned about the look point's vertical axis in VIEW_AZ steps (30 deg) x elevation (seen from the
# look point) + VIEW_EL offsets = 36 views, same distance. A strand is projected (perspective) into every view; a straight
# run = consecutive points that all stay within STRAIGHT_TOL x run length of the segment joining the run's two ends.
# The longest straight run must be <= STRAIGHT_PX, else the strand is re-rolled.
const VIEW_POS := Vector3(0.0, 2.6, 6.0)
const VIEW_LOOK := Vector3(0.0, 1.0, 0.0)
const VIEW_FOV := 42.0
const VIEW_AZ := 12
const VIEW_EL := [-15.0, 0.0, 15.0]
const VIEW_K := 1406.8          # px focal = (1080 / 2) / tan(VIEW_FOV / 2)
const PX_PER_M := 215.1         # px per m at the strike point (0, 0, 0): VIEW_K / |VIEW_POS| (6.54 m) -> 50 px ~ 0.232 m
const STRAIGHT_PX := 50.0
const STRAIGHT_TOL := 0.04
const G6_CHECK_R := 2.2         # G6 tail sparks are checked at this ring scale (thunder_strike SHOCK_R.y, the largest ring)
const FLAG_FLAT := 1
const FLAG_HALO := 2
const FLAG_NODE := 4
const FLAG_TIP := 8
const SLOT_SHIFT := 4
const BOLT_TOP := Vector3(0.8, 7.5, -1.2)
const AABB_BOLT := AABB(Vector3(-6, -1, -6), Vector3(12, 10, 12))
# Trunk height on screen at the review camera (VIEW_*): the trunk leaves the top of the 1080 frame at y ~ 3.3 m. Branch roots,
# leader stop and stub heights are fractions of this (design "trunk height %" is read on screen).
const TRUNK_H_REF := 3.38           # x 0.5 = 1.69 m = half of the trunk's on-screen length (perspective: not 3.3 / 2)
# ---- bent arches (G1 ground arcs, G7 residual arches), re-rolled at bake time until all three rules hold ----
const ARCH_BEND_DEG := 35.0         # a bend = direction change >= this between two consecutive segments
const ARCH_BENDS := 3               # at least this many bends on the main strand
const ARCH_RES := 0.18              # vertical RMS off the parabola through both feet + the highest point, x arch height
const ARCH_TRY := 8                # bent-arch tries per strand (shape rules built in: the first try passes ~98%); G7 also
                                   # tries for the straight rule, none passing -> keep the arch_ok try with the shortest run
const G1_CHECK_R := 1.6            # G1 is built at this ring scale, then x / z back to R = 1 (thunder_strike ring 1.75 -> 1.3 m)

# ---- shape table (one entry per group, read by bake()) ----
# amp = displacement x path length, fall = per-octave factor, axis = world x : y : z weights ("perp" = sideways in the ground plane)
# tip = length colour ramp (m_bolt: main -> outer -> tip colour over u 0.5..1, white core fades)
# G0 "wob" = per-arc ring wobble target (max - min node radius) / 2 / mean, node radii are rescaled to hit it exactly.
# G0 ring = "gaps" open arcs per strand (radii[s], base half width width[s]) covering cover% of the circle, the same gap
# angles on every strand; width x w_mod over the circle (w_cells alternating high / low cells, plateau blend w_blend);
# spikes = inward zigzag spikes (slot 3) rooted on the main strand, length in R = 1 units (scaled with the ring).
# G1 ground arcs: arches standing on the R = 1 ring (feet foot m apart at G1_CHECK_R; "inner" of the strands put one foot at inner_r R),
# apex height h m, plane leaned inward by lean deg. Built at G1_CHECK_R like a bent arch (below).
# Bent arch (G1, G7 "arch"): skeleton = foot -> apex -> shoulder -> foot (or mirrored) straight legs, apex at s in one
# apex_s band (never the middle), shoulder at shoulder_s of the long side, shoulder_h x apex height, apex / shoulder pushed
# +-off x height out of the arch plane (off_lo set: one side, off_lo..off x foot chord); segs segments over the three legs by length, each leg zig_n (uneven 0.5 +- split
# halves, pushed by disp x chord, two planes alternating). Width root foot -> far foot x taper. sub = 1..2 sub branches
# from the most bent vertices (incoming direction turned sub_deg), sub_len m, sub_segs segments, width sub_w x root width.
# G2 leader: variant v stops at stop[v] x TRUNK_H_REF (0 = ground) with stubs[v] stubs; wmul x the G3 width (u_wmul 1 ~ 10 px).
# G4: big branches root at big_h[k] x TRUNK_H_REF, alternating screen left / right (+-x, side_jit deg), width big_w x trunk,
# then small branches: small_on_big of them root on big branches (at small_at of their length), the rest on the trunk.
# G7 "arch" = strand indices built as bent arches of arch_h m (foot chord arch_len), the rest stay flat mpd arcs.
const GROUPS := {
	0: {"name": "charge_ring", "vars": 12, "flat": true, "tip": false, "gain": 1.0, "halo_step": 4,
		"radii": [1.0, 0.93], "width": [0.026, 0.013], "gaps": 4, "cover": [0.72, 0.78], "gap_jit": [0.6, 1.4],
		"w_mod": [0.4, 1.6], "w_cells": 12, "w_blend": 0.5, "nodes": [14, 22], "jit": [0.13, 0.19], "wob": [0.13, 0.19],
		"flip": 0.3, "ang_jit": 0.25, "pts": 96, "sub_jit": 0.04, "y": 0.02,
		"spikes": 8, "spike_len": [0.15, 0.30], "spike_yaw": 20.0, "spike_w": [0.8, 0.12],
		"spike_zig": {"seg_max": 0.06, "split": [0.1667, 0.25], "disp": [0.12, 0.2], "mix": 30.0}},
	1: {"name": "ground_arc", "vars": 8, "flat": false, "tip": true, "gain": 1.0, "halo_step": 2,
		"strands": 4, "az_jit": 25.0, "foot": [0.35, 0.7], "h": [0.25, 0.6], "lean": [15.0, 30.0],
		"inner": 2, "inner_r": [0.6, 0.85],
		"apex_s": [[0.25, 0.42], [0.58, 0.75]], "shoulder_s": [0.35, 0.65], "shoulder_h": [0.35, 0.6], "off": 0.3,
		"segs": [14, 18], "leaf": 0.09, "zig": {"split": [0.17, 0.25], "disp": [0.2, 0.3], "mix": 30.0},
		"width": 0.014, "taper": 0.3,
		"sub": [1, 2], "sub_len": [0.15, 0.35], "sub_segs": [2, 3], "sub_deg": 25.0, "sub_w": [0.5, 0.15], "y": 0.02},
	2: {"name": "leader", "vars": 2, "flat": false, "tip": false, "gain": 0.35, "halo_step": 4,
		"oct": 5, "amp": 0.22, "fall": 0.55, "axis": Vector3(1.0, 0.3, 0.6), "wmul": 0.38, "stop": [0.35, 0.0],
		"stubs": [2, 4], "stub_h": [0.12, 0.95], "stub_len": [0.3, 0.7], "stub_oct": 3, "stub_amp": 0.34, "stub_tilt": [20.0, 60.0]},
	3: {"name": "main_bolt", "vars": 5, "flat": false, "tip": false, "gain": 1.0, "halo_step": 8,
		"oct": 6, "amp": 0.22, "fall": 0.55, "axis": Vector3(1.0, 0.3, 0.6), "w_ground": 0.045, "w_top": 0.11},
	4: {"name": "branch", "vars": 5, "flat": false, "tip": true, "gain": 1.0, "halo_step": 2,
		"big_h": [[0.30, 0.45], [0.50, 0.65], [0.70, 0.85]], "big_w": [0.35, 0.50], "big_len": [0.8, 1.4],
		"side_jit": 35.0, "tilt": [30.0, 60.0], "w_end": 0.3, "alpha": [0.95, 0.3],
		"small": 5, "small_on_big": 3, "small_at": [0.3, 0.65], "small_w": [0.15, 0.25], "small_len": [0.3, 0.6],
		"small_turn": 0.8, "small_h": [[0.10, 0.28], [0.55, 0.95]],
		"oct": 4, "amp": 0.34, "fall": 0.58, "axis": Vector3(1.0, 1.0, 1.0), "sub_oct": 3},
	# G5 zig(): seg_max = leaf chord (m), split = halves at 0.5 +- this (1:2..1:3), disp = sideways push x chord,
	# axes alternate by depth between two directions across the strand, each turned +-mix deg about the chord
	5: {"name": "impact_zigzag", "vars": 4, "flat": false, "tip": true, "gain": 1.0, "halo_step": 1,
		"count": 6, "elev": [10.0, 75.0], "az_jit": 12.0, "len": [0.5, 1.6], "seg_max": 0.1, "split": [0.1667, 0.25],
		"disp": [0.12, 0.2], "mix": 30.0, "width": [0.035, 0.008], "alpha": [1.0, 0.6], "y": 0.02},
	6: {"name": "shock_ring", "vars": 8, "flat": true, "tip": false, "gain": 1.0, "halo_step": 4,
		"arcs": [6, 8], "cover": [0.25, 0.35], "nodes": [22, 26], "jit": [0.04, 0.06], "flip": 0.3, "ang_jit": 0.2,
		"sub": 4, "sub_jit": 0.15, "end": 0.15, "width": 0.03, "w_noise": [0.3, 1.7], "noise_cells": 12,
		"y": 0.015, "sparks": 12, "spark_r": [0.92, 1.0], "spark_len": [0.15, 0.4], "spark_yaw": 20.0,
		"spark_zig": {"seg_max": 0.1, "split": [0.1667, 0.25], "disp": [0.12, 0.2], "mix": 30.0}, "spark_w": [0.012, 0.004]},
	# G7 "arch" strands: feet / height / width from a seed without the variant (the same arc in every variant), the inner
	# skeleton + zigzag re-rolled per variant (h x 1 +- h_jit) -> the arc jumps in place when the variant steps. off_lo..off =
# the whole arch leans out of its plane by this x foot chord, side re-rolled per variant (inner move ~0.16 m between variants,
# design 0.12..0.25 m, under 0.45 x chord).
	7: {"name": "residual_arc", "vars": 6, "flat": false, "tip": true, "gain": 1.0, "halo_step": 2,
		"count": 10, "r": [0.15, 1.0], "len": [0.25, 0.7], "oct": 3, "amp": 0.36, "fall": 0.6,
		"axis": Vector3(1.0, 0.6, 1.0), "y": 0.02, "width": [0.012, 0.02],
		"arch": [2, 3, 6], "arch_h": [0.15, 0.40], "arch_len": [0.45, 0.8], "h_jit": 0.15,
		"apex_s": [[0.25, 0.42], [0.58, 0.75]], "shoulder_s": [0.35, 0.65], "shoulder_h": [0.35, 0.6], "off_lo": 0.15, "off": 0.3,
		"segs": [8, 12], "leaf": 0.06, "zig": {"split": [0.17, 0.25], "disp": [0.2, 0.3], "mix": 30.0}, "taper": 0.3,
		"sub": [1, 2], "sub_len": [0.10, 0.22], "sub_segs": [2, 3], "sub_deg": 25.0, "sub_w": [0.5, 0.15]},
}

class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var i := PackedInt32Array()
	var c0 := PackedFloat32Array()   # PSX: previous node (x, y, z, width); strand start = mirrored next
	var c1 := PackedFloat32Array()   # PSX: next node (x, y, z, width); strand end = mirrored previous
	var c2 := PackedFloat32Array()   # PSX: (previous alpha, next alpha, u step, 0)

# ---- path generators ----
## hatchfx boltPath: midpoint displacement, both ends fixed. perp = sideways in the ground plane (axis.x) + y (axis.y).
static func mpd(rng: RandomNumberGenerator, a: Vector3, b: Vector3, octaves: int, amp_k: float, fall: float, axis: Vector3, perp := false) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	var amp := a.distance_to(b) * amp_k
	for _o in octaves:
		var np := PackedVector3Array([pts[0]])
		for i in pts.size() - 1:
			var p := pts[i]
			var q := pts[i + 1]
			var m := (p + q) * 0.5
			if perp:
				var lat := Vector3(p.z - q.z, 0.0, q.x - p.x).normalized()
				m += lat * (rng.randf() - 0.5) * amp * axis.x
				m.y += (rng.randf() - 0.5) * amp * axis.y
			else:
				m.x += (rng.randf() - 0.5) * amp * axis.x
				m.z += (rng.randf() - 0.5) * amp * axis.z
				m.y += (rng.randf() - 0.5) * amp * axis.y
			np.append(m)
			np.append(q)
		pts = np
		amp *= fall
	return pts

## open ring arc on the ground: big nodes (n_full per circle, radius jitter, mostly alternating in / out) joined by
## straight chords filled with sub points (small alternating side jitter). Returns [points, node mask].
static func ring_arc(rng: RandomNumberGenerator, r0: float, th0: float, span: float, n_full: int, jit: float, flip: float,
		ang_jit: float, sub: int, total_pts: int, sub_jit: float, y: float, wob := 0.0) -> Array:
	var nn := maxi(3, int(round(n_full * span / TAU)) + 1)
	var step := span / float(nn - 1)
	var nodes := PackedVector3Array()
	var ths := PackedFloat32Array()
	var rs := PackedFloat32Array()
	for i in nn:
		var th := th0 + step * i
		if i > 0 and i < nn - 1:
			th += rng.randf_range(-ang_jit, ang_jit) * step
		var sg := (1.0 if i % 2 == 0 else -1.0) * (-1.0 if rng.randf() < flip else 1.0)
		ths.append(th)
		rs.append(r0 * (1.0 + sg * rng.randf_range(0.35, 1.0) * jit))
	if wob > 0.0:
		# rescale the node radii about their mean so (max - min) / 2 / mean == wob exactly
		var mean := 0.0
		for r in rs:
			mean += r
		mean /= rs.size()
		var cur := (_maxf(rs) - _minf(rs)) * 0.5 / mean
		if cur > 1e-6:
			for i in nn:
				rs[i] = mean + (rs[i] - mean) * wob / cur
	for i in nn:
		nodes.append(Vector3(cos(ths[i]) * rs[i], y, sin(ths[i]) * rs[i]))
	var pts := PackedVector3Array()
	var mask := PackedByteArray()
	var segs := total_pts - 1
	for i in nn - 1:
		var a := nodes[i]
		var c := nodes[i + 1] - a
		var lat := Vector3(-c.z, 0.0, c.x).normalized()
		var k_n := sub if sub > 0 else (segs * (i + 1)) / (nn - 1) - (segs * i) / (nn - 1)
		pts.append(a)
		mask.append(1)
		for k in range(1, k_n):
			var sg := (1.0 if k % 2 == 0 else -1.0) * (-1.0 if rng.randf() < flip else 1.0)
			pts.append(a + c * (float(k) / k_n) + lat * sg * rng.randf_range(0.35, 1.0) * sub_jit * c.length())
			mask.append(0)
	pts.append(nodes[nn - 1])
	mask.append(1)
	return [pts, mask]

static func _maxf(a: PackedFloat32Array) -> float:
	var m := a[0]
	for x in a:
		m = maxf(m, x)
	return m

static func _minf(a: PackedFloat32Array) -> float:
	var m := a[0]
	for x in a:
		m = minf(m, x)
	return m

## direction tilted from the trunk direction t by tilt (rad) toward azimuth az (outward).
static func tilt_dir(t: Vector3, az: float, tilt: float) -> Vector3:
	var h := Vector3(cos(az), 0.0, sin(az))
	var hp := h - t * t.dot(h)
	if hp.length_squared() < 1e-6:
		hp = Vector3(-t.y, t.x, 0.0)
	return (t * cos(tilt) + hp.normalized() * sin(tilt)).normalized()

## G5 zigzag a -> b: every chord longer than seg_max is split at 0.5 +- split (uneven halves) and its split point pushed
## sideways by disp x chord along axis 0 (even depth) / axis 1 (odd depth), two directions across a -> b, each turned
## +-mix deg about the chord. Bends exist at every scale and in two planes -> no view lines them up into one straight line.
static func zig(rng: RandomNumberGenerator, a: Vector3, b: Vector3, p: Dictionary) -> PackedVector3Array:
	var d := (b - a).normalized()
	var e1 := d.cross(Vector3.UP)
	if e1.length_squared() < 1e-6:
		e1 = Vector3.RIGHT
	e1 = e1.normalized()
	var e2 := d.cross(e1)
	var ph := rng.randf() * TAU
	var axes := [e1 * cos(ph) + e2 * sin(ph), e2 * cos(ph) - e1 * sin(ph)]
	var out := [a]
	_zig_split(rng, a, b, 0, axes, p, out)
	return PackedVector3Array(out)

static func _zig_split(rng: RandomNumberGenerator, a: Vector3, b: Vector3, depth: int, axes: Array, p: Dictionary, out: Array) -> void:
	var c := b - a
	var l := c.length()
	if l <= float(p["seg_max"]):
		out.append(b)
		return
	var cd := c / l
	var e: Vector3 = axes[depth % 2]
	e = (e - cd * cd.dot(e)).normalized()
	var th := deg_to_rad(rng.randf_range(-float(p["mix"]), float(p["mix"])))
	var ax := e * cos(th) + cd.cross(e) * sin(th)
	var t := 0.5 + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(p["split"][0], p["split"][1])
	var m := a + c * t + ax * (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(p["disp"][0], p["disp"][1]) * l
	_zig_split(rng, a, m, depth + 1, axes, p, out)
	_zig_split(rng, m, b, depth + 1, axes, p, out)

## zig() with an exact segment count n (instead of seg_max): each split hands round(n x t) segments to the first half.
static func zig_n(rng: RandomNumberGenerator, a: Vector3, b: Vector3, n: int, p: Dictionary) -> PackedVector3Array:
	var d := (b - a).normalized()
	var e1 := d.cross(Vector3.UP)
	if e1.length_squared() < 1e-6:
		e1 = Vector3.RIGHT
	e1 = e1.normalized()
	var e2 := d.cross(e1)
	var ph := rng.randf() * TAU
	var axes := [e1 * cos(ph) + e2 * sin(ph), e2 * cos(ph) - e1 * sin(ph)]
	var out := [a]
	_zign_split(rng, a, b, n, 0, axes, p, out)
	return PackedVector3Array(out)

static func _zign_split(rng: RandomNumberGenerator, a: Vector3, b: Vector3, n: int, depth: int, axes: Array, p: Dictionary, out: Array) -> void:
	if n <= 1:
		out.append(b)
		return
	var c := b - a
	var l := c.length()
	var cd := c / l
	var e: Vector3 = axes[depth % 2]
	e = (e - cd * cd.dot(e)).normalized()
	var th := deg_to_rad(rng.randf_range(-float(p["mix"]), float(p["mix"])))
	var ax := e * cos(th) + cd.cross(e) * sin(th)
	var t := 0.5 + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(p["split"][0], p["split"][1])
	var nl := clampi(int(round(n * t)), 1, n - 1)
	var m := a + c * t + ax * (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(p["disp"][0], p["disp"][1]) * l
	_zign_split(rng, a, m, nl, depth + 1, axes, p, out)
	_zign_split(rng, m, b, n - nl, depth + 1, axes, p, out)

## direction change (deg) at every inner point (index 1..n-2; ends 0)
static func bend_deg(pts: PackedVector3Array) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	r.resize(pts.size())
	for i in range(1, pts.size() - 1):
		var d0 := pts[i] - pts[i - 1]
		var d1 := pts[i + 1] - pts[i]
		if d0.length_squared() > 1e-12 and d1.length_squared() > 1e-12:
			r[i] = rad_to_deg(d0.angle_to(d1))
	return r

## vertical RMS of the points off the parabola through both feet + the highest point (s = share along the ground chord),
## divided by that point's height above y0
static func para_res(pts: PackedVector3Array, y0: float) -> float:
	var a := pts[0]
	var c := pts[pts.size() - 1] - a
	c.y = 0.0
	var cl2 := maxf(c.length_squared(), 1e-9)
	var top := 0
	for i in pts.size():
		if pts[i].y > pts[top].y:
			top = i
	var h := maxf(pts[top].y - y0, 1e-6)
	var sa := clampf(Vector3(pts[top].x - a.x, 0.0, pts[top].z - a.z).dot(c) / cl2, 0.05, 0.95)
	var r := 0.0
	for q in pts:
		var s := clampf(Vector3(q.x - a.x, 0.0, q.z - a.z).dot(c) / cl2, 0.0, 1.0)
		var e := (q.y - y0) - h * s * (1.0 - s) / (sa * (1.0 - sa))
		r += e * e
	return sqrt(r / pts.size()) / h

## bent arch pa -> pb (see GROUPS notes). up = rise vector for 1 m of height (y part 1), h = height m. Segments: a roll
## in segs, raised to skeleton length / leaf (long leaves break the screen straight rule), capped at segs[1].
static func arch_path(rng: RandomNumberGenerator, pa: Vector3, pb: Vector3, up: Vector3, h: float, p: Dictionary) -> PackedVector3Array:
	var c := pb - pa
	var band: Array = p["apex_s"][rng.randi() % 2]
	var sa := rng.randf_range(band[0], band[1])
	var f := rng.randf_range(p["shoulder_s"][0], p["shoulder_s"][1])
	var ss := sa + (1.0 - sa) * f if sa < 0.5 else sa * (1.0 - f)
	var hs := h * rng.randf_range(p["shoulder_h"][0], p["shoulder_h"][1])
	var out := c.cross(up).normalized()
	var oa: float
	var os: float
	if p.has("off_lo"):
		# one side for both (the whole arch leans out of its plane), off_lo..off x foot chord
		var sg := (1.0 if rng.randf() < 0.5 else -1.0) * c.length()
		oa = sg * rng.randf_range(p["off_lo"], p["off"])
		os = sg * rng.randf_range(p["off_lo"], p["off"])
	else:
		oa = rng.randf_range(-float(p["off"]), float(p["off"])) * h
		os = rng.randf_range(-float(p["off"]), float(p["off"])) * h
	var ap := pa + c * sa + up * h + out * oa
	var sh := pa + c * ss + up * hs + out * os
	var sk := [pa, ap, sh, pb] if sa < 0.5 else [pa, sh, ap, pb]
	var ls := PackedFloat32Array()
	var lt := 0.0
	for i in 3:
		ls.append((sk[i + 1] - sk[i]).length())
		lt += ls[i]
	var n := clampi(maxi(rng.randi_range(p["segs"][0], p["segs"][1]), ceili(lt / float(p["leaf"]))), p["segs"][0], p["segs"][1])
	var ns := PackedInt32Array()
	var tot := 0
	var big := 0
	for i in 3:
		ns.append(maxi(2, int(round(n * ls[i] / lt))))
		tot += ns[i]
		if ls[i] > ls[big]:
			big = i
	ns[big] = maxi(2, ns[big] + n - tot)
	var pts := PackedVector3Array([pa])
	for i in 3:
		pts.append_array(zig_n(rng, sk[i], sk[i + 1], ns[i], p["zig"]).slice(1))
	return pts

## bent-arch re-roll: try tr = seed hash(key + [tr]), height h0 x (1 +- hj). The shape rules are built in (arch_path), so
## the first arch_ok try normally wins at once. screen = also the straight rule (G7 only): the first try passing both wins,
## after ARCH_TRY the arch_ok try with the shortest straight run is kept (counted in arch_fails). rng ends after that try.
static func _arch_pick(rng: RandomNumberGenerator, key: Array, pa: Vector3, pb: Vector3, up: Vector3, h0: float, hj: float,
		p: Dictionary, y0: float, screen: bool) -> PackedVector3Array:
	var best_tr := ARCH_TRY - 1
	var best_run := INF
	for tr in ARCH_TRY:
		var pts := _arch_try(rng, key, tr, pa, pb, up, h0, hj, p, y0)
		arch_tries += 1
		if not arch_ok(pts, y0):
			continue
		if not screen:
			return pts
		# longest run above STRAIGHT_PX only, stopped once it is no better than the best kept try
		var run := screen_run(pts, 1.0, STRAIGHT_PX, best_run)
		if run <= STRAIGHT_PX:
			return pts
		if run < best_run:
			best_run = run
			best_tr = tr
	arch_fails += 1
	return _arch_try(rng, key, best_tr, pa, pb, up, h0, hj, p, y0)

static func _arch_try(rng: RandomNumberGenerator, key: Array, tr: int, pa: Vector3, pb: Vector3, up: Vector3, h0: float, hj: float,
		p: Dictionary, y0: float) -> PackedVector3Array:
	rng.seed = hash(key + [tr])
	var h := h0 * rng.randf_range(1.0 - hj, 1.0 + hj) if hj > 0.0 else h0
	return _floor(arch_path(rng, pa, pb, up, h, p), y0)

## true when the main arch strand meets the bend / parabola-residual rules
static func arch_ok(pts: PackedVector3Array, y0: float) -> bool:
	var nb := 0
	for d in bend_deg(pts):
		if d >= ARCH_BEND_DEG:
			nb += 1
	return nb >= ARCH_BENDS and para_res(pts, y0) >= ARCH_RES

## 1..2 sub branches from the most bent inner points of pts: incoming direction turned sub_deg about a random axis,
## sub_len m, sub_segs segments (zig_n), folded above y0; screen = each re-rolled (same root, up to 8 tries) until screen_ok
## (pts must already be at the scale they are seen at), else one try.
static func arch_subs(rng: RandomNumberGenerator, pts: PackedVector3Array, y0: float, p: Dictionary, screen: bool) -> Array:
	var bd := bend_deg(pts)
	var order := []
	for i in range(1, pts.size() - 1):
		order.append([bd[i], i])
	order.sort_custom(func(x, y): return x[0] > y[0])
	var res := []
	for j in mini(rng.randi_range(p["sub"][0], p["sub"][1]), order.size()):
		var i: int = order[j][1]
		var din := (pts[i] - pts[i - 1]).normalized()
		var bp := PackedVector3Array()
		for tr in 8:
			var rv := Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5)
			var axv := din.cross(rv)
			if axv.length_squared() < 1e-8:
				axv = din.cross(Vector3.UP if absf(din.y) < 0.9 else Vector3.RIGHT)
			var dir := din.rotated(axv.normalized(), deg_to_rad(float(p["sub_deg"])))
			var en := pts[i] + dir * rng.randf_range(p["sub_len"][0], p["sub_len"][1])
			bp = _floor(zig_n(rng, pts[i], en, rng.randi_range(p["sub_segs"][0], p["sub_segs"][1]), p["zig"]), y0)
			if not screen or screen_ok(bp):
				break
		res.append(bp)
	return res

## bake log: bent-arch main strand tries / strands that used up MAX_TRY (kept the last try)
static var arch_tries := 0
static var arch_fails := 0

## the 36 check views: [camera position, right, up, forward]
static var _views: Array = []

static func views() -> Array:
	if _views.is_empty():
		var off := VIEW_POS - VIEW_LOOK
		var dist := off.length()
		var el0 := asin(off.y / dist)
		var az0 := atan2(off.x, off.z)
		for de in VIEW_EL:
			for i in VIEW_AZ:
				var el := el0 + deg_to_rad(float(de))
				var az := az0 + TAU * float(i) / float(VIEW_AZ)
				var c := VIEW_LOOK + Vector3(cos(el) * sin(az), sin(el), cos(el) * cos(az)) * dist
				var f := (VIEW_LOOK - c).normalized()
				var r := f.cross(Vector3.UP).normalized()
				_views.append([c, r, r.cross(f), f])
	return _views

## true when no straight run longer than STRAIGHT_PX shows in any check view. xz = ring scale applied before projecting.
static func screen_ok(pts: PackedVector3Array, xz := 1.0) -> bool:
	var n := pts.size()
	var q := PackedVector2Array()
	q.resize(n)
	for vw in views():
		var c: Vector3 = vw[0]
		var r: Vector3 = vw[1]
		var u: Vector3 = vw[2]
		var f: Vector3 = vw[3]
		for k in n:
			var rel := Vector3(pts[k].x * xz, pts[k].y, pts[k].z * xz) - c
			q[k] = Vector2(rel.dot(r), rel.dot(u)) * (VIEW_K / rel.dot(f))
		if _has_straight(q, STRAIGHT_PX):
			return false
	return true

## longest straight run (px) over the 36 check views (the number screen_ok compares with STRAIGHT_PX). lo = runs up to
## this are not looked for (returns lo when none is longer); returns early once the run passes stop.
static func screen_run(pts: PackedVector3Array, xz := 1.0, lo := 0.0, stop := INF) -> float:
	var n := pts.size()
	var q := PackedVector2Array()
	q.resize(n)
	var best := lo
	for vw in views():
		if best > stop:
			return best
		var c: Vector3 = vw[0]
		var r: Vector3 = vw[1]
		var u: Vector3 = vw[2]
		var f: Vector3 = vw[3]
		for k in n:
			var rel := Vector3(pts[k].x * xz, pts[k].y, pts[k].z * xz) - c
			q[k] = Vector2(rel.dot(r), rel.dot(u)) * (VIEW_K / rel.dot(f))
		for i in n - 1:
			for j in range(i + 1, n):
				var ab := q[j] - q[i]
				var l := ab.length()
				if l <= best:
					continue
				var straight := true
				for k in range(i + 1, j):
					var m := q[k] - q[i]
					var t := clampf(m.dot(ab) / (l * l), 0.0, 1.0)
					if (m - ab * t).length() > STRAIGHT_TOL * l:
						straight = false
						break
				if straight:
					best = l
	return best

static func _has_straight(q: PackedVector2Array, thr: float) -> bool:
	var n := q.size()
	for i in n - 1:
		for j in range(i + 1, n):
			var ab := q[j] - q[i]
			var l := ab.length()
			if l <= thr:
				continue
			var straight := true
			for k in range(i + 1, j):
				var m := q[k] - q[i]
				var t := clampf(m.dot(ab) / (l * l), 0.0, 1.0)
				if (m - ab * t).length() > STRAIGHT_TOL * l:
					straight = false
					break
			if straight:
				return true
	return false

static func y2_changes(pts: PackedVector3Array) -> int:
	var n := 0
	var last := 0.0
	for i in range(1, pts.size() - 1):
		var d2 := pts[i + 1].y - 2.0 * pts[i].y + pts[i - 1].y
		if absf(d2) < 1e-6:
			continue
		if last != 0.0 and signf(d2) != last:
			n += 1
		last = signf(d2)
	return n

static func bolt_width(p: Dictionary, y: float) -> float:
	return lerpf(float(p["w_ground"]), float(p["w_top"]), clampf(y / BOLT_TOP.y, 0.0, 1.0))

# ---- bake ----
static func bake(table: Dictionary = GROUPS, sd: int = SEED) -> ArrayMesh:
	var b := Buf.new()
	var rng := RandomNumberGenerator.new()
	arch_tries = 0
	arch_fails = 0
	var bolts := []   # G3 paths per variant (G4 roots sit on them)
	var p3: Dictionary = table[3]
	for v in int(p3["vars"]):
		rng.seed = hash([sd, 3, v])
		var path := mpd(rng, BOLT_TOP, Vector3.ZERO, int(p3["oct"]), float(p3["amp"]), float(p3["fall"]), p3["axis"])
		bolts.append(path)
	for g in 8:
		var p: Dictionary = table[g]
		for v in int(p["vars"]):
			rng.seed = hash([sd, g, v, 1])
			match g:
				0: _g0(b, rng, p, v)
				1: _g1(b, rng, p, v, sd)
				2: _g2(b, rng, p, v, p3, sd)
				3: _g3(b, p, v, bolts[v])
				4: _g4(b, rng, p, v, bolts[v % bolts.size()], p3)
				5: _g5(b, rng, p, v, sd)
				6: _g6(b, rng, p, v, sd)
				7: _g7(b, rng, p, v, sd)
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
	mesh.custom_aabb = AABB_BOLT
	return mesh

## one strand = core strip (all points) + halo strip (every halo_step-th point, 0 = none). w / a: per point.
static func _strand(b: Buf, g: int, v: int, flags: int, pts: PackedVector3Array, w: PackedFloat32Array, a: PackedFloat32Array,
		rnd: float, halo_step: int, mask := PackedByteArray()) -> void:
	var us := PackedFloat32Array()
	for k in pts.size():
		us.append(float(k) / float(pts.size() - 1))
	_strip(b, g, v, flags, pts, w, a, us, rnd, mask)
	if halo_step <= 0:
		return
	var hp := PackedVector3Array()
	var hw := PackedFloat32Array()
	var ha := PackedFloat32Array()
	var hu := PackedFloat32Array()   # halo keeps the core u of its points (u_ucut cuts both strips at the same place)
	var i := 0
	while true:
		hp.append(pts[i])
		hw.append(w[i])
		ha.append(a[i])
		hu.append(us[i])
		if i == pts.size() - 1:
			break
		i = mini(i + halo_step, pts.size() - 1)
	_strip(b, g, v, flags | FLAG_HALO, hp, hw, ha, hu, rnd, PackedByteArray())

static func _strip(b: Buf, g: int, v: int, flags: int, pts: PackedVector3Array, w: PackedFloat32Array, a: PackedFloat32Array,
		us: PackedFloat32Array, rnd: float, mask: PackedByteArray) -> void:
	var n := pts.size()
	var base := b.v.size()
	for k in n:
		var t := pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]
		if t.length_squared() < 1e-12:
			t = Vector3.UP
		var fl := flags | (FLAG_NODE if mask.size() == n and mask[k] == 1 else 0)
		var col := Color(g / 255.0, v / 255.0, fl / 255.0, rnd)
		var u := us[k]
		# PSX neighbours (m_bolt screen-segment shape): ends get the mirrored neighbour (straight continuation)
		var kp := maxi(k - 1, 0)
		var kn := mini(k + 1, n - 1)
		var pp := pts[kp] if k > 0 else pts[0] * 2.0 - pts[kn]
		var pn := pts[kn] if k < n - 1 else pts[n - 1] * 2.0 - pts[kp]
		var du := (us[kn] - us[kp]) / float(maxi(kn - kp, 1))
		for side in [-1.0, 1.0]:
			b.c0.append_array([pp.x, pp.y, pp.z, w[kp]])
			b.c1.append_array([pn.x, pn.y, pn.z, w[kn]])
			b.c2.append_array([a[kp], a[kn], du, 0.0])
			b.v.append(pts[k])
			b.n.append(t.normalized())
			b.c.append(col)
			b.uv.append(Vector2(u, side))
			b.uv2.append(Vector2(w[k], a[k]))
	for k in n - 1:
		var q := base + k * 2
		b.i.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])

static func _ramp(n: int, a0: float, a1: float) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	for k in n:
		r.append(lerpf(a0, a1, float(k) / float(n - 1)))
	return r

static func _ends(n: int, val: float, edge: float) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	for k in n:
		var u := float(k) / float(n - 1)
		r.append(val * smoothstep(0.0, edge, u) * smoothstep(1.0, 1.0 - edge, u))
	return r

## group flags + strand slot (0..3, bits 4-5)
static func _fl(p: Dictionary, slot := 0) -> int:
	return (FLAG_FLAT if bool(p["flat"]) else 0) | (FLAG_TIP if bool(p["tip"]) else 0) | ((slot % 4) << SLOT_SHIFT)

# G0 charge ring: per strand "gaps" open zigzag arcs (same gap angles on every strand), big nodes with +-jit radius, width
# modulated over the circle; then inward spikes rooted on the main strand (slot 3). No afterimage strand.
static func _g0(b: Buf, rng: RandomNumberGenerator, p: Dictionary, v: int) -> void:
	var n_arc := int(p["gaps"])
	var cover := rng.randf_range(p["cover"][0], p["cover"][1])
	var wts := PackedFloat32Array()
	var gws := PackedFloat32Array()
	var ws := 0.0
	var gs := 0.0
	for k in n_arc:
		wts.append(rng.randf_range(0.6, 1.4))
		gws.append(rng.randf_range(p["gap_jit"][0], p["gap_jit"][1]))
		ws += wts[k]
		gs += gws[k]
	var th0 := rng.randf() * TAU
	var radii: Array = p["radii"]
	var roots := []   # main strand points away from the arc ends: [point, half width]
	for s in radii.size():
		var cells := _wcells(rng, p)
		var n_full := rng.randi_range(p["nodes"][0], p["nodes"][1])
		var jit := rng.randf_range(p["jit"][0], p["jit"][1])
		var wob := rng.randf_range(p["wob"][0], p["wob"][1])
		var th := th0
		for k in n_arc:
			var span := TAU * cover * wts[k] / ws
			var npts := maxi(8, int(round(float(p["pts"]) * span / TAU)))
			var res := ring_arc(rng, float(radii[s]), th, span, n_full, jit, float(p["flip"]), float(p["ang_jit"]), 0, npts,
				float(p["sub_jit"]), float(p["y"]), wob)
			var pts: PackedVector3Array = res[0]
			var w := PackedFloat32Array()
			for q in pts:
				w.append(float(p["width"][s]) * _wmod(cells, q, float(p["w_blend"])))
			_strand(b, 0, v, _fl(p, s), pts, w, _ends(pts.size(), 1.0, 0.08), rng.randf(), int(p["halo_step"]), res[1])
			if s == 0:
				for i in range(int(pts.size() * 0.15), int(pts.size() * 0.85)):
					roots.append([pts[i], w[i]])
			th += span + TAU * (1.0 - cover) * gws[k] / gs
	var n_sp := int(p["spikes"])
	for k in n_sp:
		var rt: Array = roots[clampi(int((k + rng.randf_range(0.2, 0.8)) * roots.size() / n_sp), 0, roots.size() - 1)]
		var q: Vector3 = rt[0]
		var a := atan2(q.z, q.x) + deg_to_rad(rng.randf_range(-float(p["spike_yaw"]), float(p["spike_yaw"])))
		var en := q - Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(p["spike_len"][0], p["spike_len"][1])
		var pts := _floor(zig(rng, q, en, p["spike_zig"]), float(p["y"]))
		var wr := float(rt[1])
		_strand(b, 0, v, _fl(p, 3), pts, _ramp(pts.size(), wr * float(p["spike_w"][0]), wr * float(p["spike_w"][1])),
			_ramp(pts.size(), 1.0, 0.15), rng.randf(), 0)

## G0 width cells: w_cells values alternating high (w_mod.y - 0.4 .. w_mod.y) / low (w_mod.x .. w_mod.x + 0.3)
static func _wcells(rng: RandomNumberGenerator, p: Dictionary) -> PackedFloat32Array:
	var c := PackedFloat32Array()
	var lo := float(p["w_mod"][0])
	var hi := float(p["w_mod"][1])
	var ph := rng.randi_range(0, 1)
	for i in int(p["w_cells"]):
		c.append(rng.randf_range(hi - 0.4, hi) if (i + ph) % 2 == 0 else rng.randf_range(lo, lo + 0.3))
	return c

## width factor at point q from the cells around the circle: flat plateaus, blended over the middle `blend` of each cell
static func _wmod(cells: PackedFloat32Array, q: Vector3, blend: float) -> float:
	var n := cells.size()
	var x := fposmod(atan2(q.z, q.x) / TAU, 1.0) * n
	var i0 := int(floor(x))
	var k := smoothstep(0.5 - blend * 0.5, 0.5 + blend * 0.5, x - i0)
	return lerpf(cells[i0 % n], cells[(i0 + 1) % n], k)

# G1 ground static arcs: "strands" arches standing on the R = 1 ring (one per slot, spread around the circle), feet foot m
# apart, "inner" of them with the second foot inside the ring at inner_r), apex h m high, the arch plane leaned inward
# (toward the centre) by lean deg. Bent arch (arch_path) + sub branches, built and checked at G1_CHECK_R, x / z back to R = 1.
static func _g1(b: Buf, rng: RandomNumberGenerator, p: Dictionary, v: int, sd: int) -> void:
	var y0 := float(p["y"])
	var n := int(p["strands"])
	var az0 := rng.randf() * TAU
	var in0 := rng.randi() % n
	var in1 := (in0 + 1 + rng.randi() % (n - 1)) % n
	var cr := G1_CHECK_R
	for s in n:
		rng.seed = hash([sd, 1, v, s])
		var a0 := az0 + TAU * float(s) / float(n) + deg_to_rad(rng.randf_range(-float(p["az_jit"]), float(p["az_jit"])))
		var dd := rng.randf_range(p["foot"][0], p["foot"][1]) / cr
		var pa := Vector3(cos(a0 - dd * 0.5), y0, sin(a0 - dd * 0.5))
		var pb := Vector3(cos(a0 + dd * 0.5), y0, sin(a0 + dd * 0.5))
		if (s == in0 or s == in1) and int(p["inner"]) > 0:
			# second foot at radius ri, dd away from pa (closest possible when the ring step is too big)
			var ri := rng.randf_range(p["inner_r"][0], p["inner_r"][1])
			var ca := clampf((1.0 + ri * ri - dd * dd) / (2.0 * ri), -1.0, cos(0.12))
			var ab := a0 - dd * 0.5 + acos(ca)
			pb = Vector3(cos(ab) * ri, y0, sin(ab) * ri)
		var mid := Vector3(pa.x + pb.x, 0.0, pa.z + pb.z).normalized()
		var lean := deg_to_rad(rng.randf_range(p["lean"][0], p["lean"][1]))
		var up := (Vector3.UP * cos(lean) - mid * sin(lean)) / cos(lean)
		var h := rng.randf_range(p["h"][0], p["h"][1])
		var pw := _arch_pick(rng, [sd, 1, v, s], _xz(pa, cr), _xz(pb, cr), up, h, 0.0, p, y0, false)
		var subs := arch_subs(rng, pw, y0, p, false)
		var w0 := float(p["width"])
		var pts: PackedVector3Array = _xz(pw, 1.0 / cr)
		_strand(b, 1, v, _fl(p, s), pts, _ramp(pts.size(), w0, w0 * float(p["taper"])), _ends(pts.size(), 1.0, 0.1), rng.randf(), int(p["halo_step"]))
		for sb in subs:
			var q: PackedVector3Array = _xz(sb, 1.0 / cr)
			_strand(b, 1, v, _fl(p, s), q, _ramp(q.size(), w0 * float(p["sub_w"][0]), w0 * float(p["sub_w"][1])), _ramp(q.size(), 1.0, 0.4), rng.randf(), int(p["halo_step"]))

# G2 leader: path (own seed) from the top down to stop[v] x TRUNK_H_REF (0 = the ground) + stubs[v] short stubs below the top
static func _g2(b: Buf, rng: RandomNumberGenerator, p: Dictionary, v: int, p3: Dictionary, sd: int) -> void:
	rng.seed = hash([sd, 2, v, 7])
	var path := mpd(rng, BOLT_TOP, Vector3.ZERO, int(p["oct"]), float(p["amp"]), float(p["fall"]), p["axis"])
	var stop_y := float(p["stop"][v % p["stop"].size()]) * TRUNK_H_REF
	if stop_y > 0.0:
		var cut := path.size()
		for i in path.size():
			if path[i].y < stop_y:
				cut = i
				break
		path = path.slice(0, maxi(cut, 2))
	var w := PackedFloat32Array()
	for q in path:
		w.append(bolt_width(p3, q.y) * float(p["wmul"]))
	var one := PackedFloat32Array()
	one.resize(path.size())
	one.fill(1.0)
	_strand(b, 2, v, _fl(p, 0), path, w, one, rng.randf(), int(p["halo_step"]))
	var n_st := int(p["stubs"][v % p["stubs"].size()])
	var h_lo := maxf(float(p["stub_h"][0]) * TRUNK_H_REF, stop_y + 0.15)
	var h_hi := float(p["stub_h"][1]) * TRUNK_H_REF
	for k in n_st:
		var i0 := _at_height(path, lerpf(h_lo, h_hi, (float(k) + rng.randf()) / float(n_st)))
		var t := (path[mini(i0 + 2, path.size() - 1)] - path[maxi(i0 - 2, 0)]).normalized()
		var d := tilt_dir(t, rng.randf() * TAU, deg_to_rad(rng.randf_range(p["stub_tilt"][0], p["stub_tilt"][1])))
		var st := mpd(rng, path[i0], path[i0] + d * rng.randf_range(p["stub_len"][0], p["stub_len"][1]), int(p["stub_oct"]), float(p["stub_amp"]), float(p["fall"]), p["axis"])
		_strand(b, 2, v, _fl(p, k + 1), st,_ramp(st.size(), w[i0], w[i0] * 0.3), _ramp(st.size(), 1.0, 0.0), rng.randf(), 0)

static func _at_height(path: PackedVector3Array, h: float) -> int:
	var best := 1
	for i in range(1, path.size() - 1):
		if absf(path[i].y - h) < absf(path[best].y - h):
			best = i
	return best

# G3 main bolt (65 points)
static func _g3(b: Buf, p: Dictionary, v: int, path: PackedVector3Array) -> void:
	var w := PackedFloat32Array()
	for q in path:
		w.append(bolt_width(p, q.y))
	var one := PackedFloat32Array()
	one.resize(path.size())
	one.fill(1.0)
	_strand(b, 3, v, _fl(p, 0), path, w, one, 0.5, int(p["halo_step"]))

# G4 branches on the G3 path of the same variant. Big (slot 0): one per big_h band (x TRUNK_H_REF), alternating screen
# right / left (+x / -x +- side_jit), tilted tilt deg out of the trunk, width big_w x the trunk at the root. Small (slot 1):
# the first small_on_big root on big branches 0, 1, 2.., the rest on the trunk in the small_h bands; width small_w x trunk.
static func _g4(b: Buf, rng: RandomNumberGenerator, p: Dictionary, v: int, bolt: PackedVector3Array, p3: Dictionary) -> void:
	var nb := bolt.size()
	var side0 := 1.0 if rng.randf() < 0.5 else -1.0
	var bigs := []   # [points, alpha, direction]
	var bh: Array = p["big_h"]
	for k in bh.size():
		var i0 := _root_at(bolt, rng.randf_range(bh[k][0], bh[k][1]) * TRUNK_H_REF, float(bh[k][0]) * TRUNK_H_REF)
		var root := bolt[i0]
		var t := (bolt[mini(i0 + 4, nb - 1)] - bolt[maxi(i0 - 4, 0)]).normalized()
		var side := side0 * (1.0 if k % 2 == 0 else -1.0)
		var az := (0.0 if side > 0.0 else PI) + deg_to_rad(rng.randf_range(-float(p["side_jit"]), float(p["side_jit"])))
		var d := tilt_dir(t, az, deg_to_rad(rng.randf_range(p["tilt"][0], p["tilt"][1])))
		var ln := rng.randf_range(p["big_len"][0], p["big_len"][1])
		if d.y < -0.01:
			ln = minf(ln, maxf(0.3, (root.y - 0.05) / -d.y))
		var pts := _floor(mpd(rng, root, root + d * ln, int(p["oct"]), float(p["amp"]), float(p["fall"]), p["axis"]), 0.03)
		var wr := bolt_width(p3, root.y) * rng.randf_range(p["big_w"][0], p["big_w"][1])
		var a := _ramp(pts.size(), p["alpha"][0], p["alpha"][1])
		_strand(b, 4, v, _fl(p, 0), pts, _ramp(pts.size(), wr, wr * float(p["w_end"])), a, rng.randf(), int(p["halo_step"]))
		bigs.append([pts, a, d])
	var n_on := int(p["small_on_big"])
	var sh: Array = p["small_h"]
	for k in int(p["small"]):
		var root: Vector3
		var d: Vector3
		var a0 := float(p["alpha"][0])
		if k < n_on:
			var bg: Array = bigs[k % bigs.size()]
			var bp: PackedVector3Array = bg[0]
			var j := clampi(int(round(rng.randf_range(p["small_at"][0], p["small_at"][1]) * (bp.size() - 1))), 1, bp.size() - 2)
			root = bp[j]
			var bd: Vector3 = bg[2]
			var sd3 := Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5).normalized()
			d = (bd + (sd3 - bd * bd.dot(sd3)).normalized() * float(p["small_turn"])).normalized()
			a0 = float(bg[1][j])
		else:
			var hr: Array = sh[(k - n_on) % sh.size()]
			var i0 := _root_at(bolt, rng.randf_range(hr[0], hr[1]) * TRUNK_H_REF, float(hr[0]) * TRUNK_H_REF)
			root = bolt[i0]
			var t := (bolt[mini(i0 + 4, nb - 1)] - bolt[maxi(i0 - 4, 0)]).normalized()
			d = tilt_dir(t, rng.randf() * TAU, deg_to_rad(rng.randf_range(p["tilt"][0], p["tilt"][1])))
		var ln := rng.randf_range(p["small_len"][0], p["small_len"][1])
		if d.y < -0.01:
			ln = minf(ln, maxf(0.15, (root.y - 0.05) / -d.y))
		var pts := _floor(mpd(rng, root, root + d * ln, int(p["sub_oct"]), float(p["amp"]), float(p["fall"]), p["axis"]), 0.03)
		var wr := bolt_width(p3, root.y) * rng.randf_range(p["small_w"][0], p["small_w"][1])
		_strand(b, 4, v, _fl(p, 1), pts, _ramp(pts.size(), wr, wr * float(p["w_end"])), _ramp(pts.size(), a0, float(p["alpha"][1])),
			rng.randf(), int(p["halo_step"]))

## trunk point nearest height h, moved up the path (index down) until it is at least lo high
static func _root_at(path: PackedVector3Array, h: float, lo: float) -> int:
	var i0 := _at_height(path, h)
	while i0 > 1 and path[i0].y < lo:
		i0 -= 1
	return i0

## x / z times k (one point or a whole path)
static func _xz(x: Variant, k: float) -> Variant:
	if x is Vector3:
		return Vector3(x.x * k, x.y, x.z * k)
	var o: PackedVector3Array = x.duplicate()
	for i in o.size():
		o[i] = Vector3(o[i].x * k, o[i].y, o[i].z * k)
	return o

static func _floor(pts: PackedVector3Array, y0: float) -> PackedVector3Array:
	var o := pts.duplicate()
	for k in o.size():
		if o[k].y < y0:
			o[k] = Vector3(o[k].x, y0 + (y0 - o[k].y), o[k].z)
	return o

# G5 impact zigzags: count strands into the upper hemisphere (even azimuth steps). Direction / length from the strand
# seed, the zigzag (zig) re-rolled until screen_ok (no straight run over STRAIGHT_PX in the 36 views).
static func _g5(b: Buf, rng: RandomNumberGenerator, p: Dictionary, v: int, sd: int) -> void:
	var y0 := float(p["y"])
	var n := int(p["count"])
	for k in n:
		rng.seed = hash([sd, 5, v, k])
		var az := deg_to_rad(360.0 / n * k + rng.randf_range(-float(p["az_jit"]), float(p["az_jit"])))
		var el := deg_to_rad(rng.randf_range(p["elev"][0], p["elev"][1]))
		var ln := rng.randf_range(p["len"][0], p["len"][1])
		var o := Vector3(0.0, y0, 0.0)
		var tip := o + Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az)) * ln
		var pts: PackedVector3Array
		for tr in MAX_TRY:
			rng.seed = hash([sd, 5, v, k, tr])
			pts = _floor(zig(rng, o, tip, p), y0)
			if screen_ok(pts):
				break
		_strand(b, 5, v, _fl(p, k), pts,_ramp(pts.size(), p["width"][0], p["width"][1]), _ramp(pts.size(), p["alpha"][0], p["alpha"][1]), rng.randf(), int(p["halo_step"]))

# G6 shock ring: arcs (6..8 short zigzag arcs at R = 1, together cover 25..35% of the circle, noisy width) + inward
# tail sparks (zig at the G6_CHECK_R ring scale, re-rolled until screen_ok there). Arc slots k % 3, spark slot 3. The ring
# body is the dust ring / refraction dome, these ride in front of it.
static func _g6(b: Buf, rng: RandomNumberGenerator, p: Dictionary, v: int, sd: int) -> void:
	var cells := int(p["noise_cells"])
	var lat := PackedFloat32Array()
	for c in cells:
		lat.append(rng.randf())
	var n_p := rng.randi_range(p["arcs"][0], p["arcs"][1])
	var cover := rng.randf_range(p["cover"][0], p["cover"][1])
	var wts := PackedFloat32Array()
	var gws := PackedFloat32Array()
	var ws := 0.0
	var gs := 0.0
	for k in n_p:
		wts.append(rng.randf_range(0.6, 1.4))
		gws.append(rng.randf_range(0.6, 1.4))
		ws += wts[k]
		gs += gws[k]
	var th := rng.randf() * TAU
	var n_full := rng.randi_range(p["nodes"][0], p["nodes"][1])
	var jit := rng.randf_range(p["jit"][0], p["jit"][1])
	for k in n_p:
		var span := TAU * cover * wts[k] / ws
		var res := ring_arc(rng, 1.0, th, span, n_full, jit, float(p["flip"]), float(p["ang_jit"]), int(p["sub"]), 0, float(p["sub_jit"]), float(p["y"]))
		var pts: PackedVector3Array = res[0]
		var w := PackedFloat32Array()
		for q in pts:
			var x := fposmod(atan2(q.z, q.x) / TAU, 1.0) * cells
			var i0 := int(floor(x))
			var nz := lerpf(lat[i0 % cells], lat[(i0 + 1) % cells], smoothstep(0.0, 1.0, x - i0))
			w.append(float(p["width"]) * (float(p["w_noise"][0]) + float(p["w_noise"][1]) * nz * nz))
		_strand(b, 6, v, _fl(p, k % 3), pts, w, _ends(pts.size(), 1.0, float(p["end"])), rng.randf(), int(p["halo_step"]))
		th += span + TAU * (1.0 - cover) * gws[k] / gs
	for k in int(p["sparks"]):
		var a := rng.randf() * TAU
		var r0 := rng.randf_range(p["spark_r"][0], p["spark_r"][1])
		var st := Vector3(cos(a) * r0, float(p["y"]), sin(a) * r0)
		var yaw := deg_to_rad(rng.randf_range(-float(p["spark_yaw"]), float(p["spark_yaw"])))
		var d := Vector3(-cos(a + yaw), 0.0, -sin(a + yaw))
		var en := st + d * rng.randf_range(p["spark_len"][0], p["spark_len"][1])
		# zig() built at the check ring scale (isotropic there), folded above y, then x / z back to R = 1
		var pts: PackedVector3Array = _xz(_floor(zig(rng, _xz(st, G6_CHECK_R), _xz(en, G6_CHECK_R), p["spark_zig"]), float(p["y"])), 1.0 / G6_CHECK_R)
		var rnd := rng.randf()
		if not screen_ok(pts, G6_CHECK_R):
			# same start / direction / length, zigzag re-rolled on its own seed (the shared stream stays as it was)
			var r2 := RandomNumberGenerator.new()
			for tr in range(1, MAX_TRY):
				r2.seed = hash([sd, 6, v, k, tr])
				pts = _xz(_floor(zig(r2, _xz(st, G6_CHECK_R), _xz(en, G6_CHECK_R), p["spark_zig"]), float(p["y"])), 1.0 / G6_CHECK_R)
				if screen_ok(pts, G6_CHECK_R):
					break
		_strand(b, 6, v, _fl(p, 3), pts, _ramp(pts.size(), p["spark_w"][0], p["spark_w"][1]),_ramp(pts.size(), 1.0, 0.0), rnd, 0)

# G7 residual arcs: flat strands = mpd between two ground points, y folded by abs (>= y), re-rolled until y'' flips sign
# twice and screen_ok. "arch" strands (slots 2 / 3 = the ones thunder_strike lights) = bent arches (arch_path): feet,
# height and width from a seed without v, skeleton + zigzag per variant, re-rolled until arch_ok and screen_ok; + sub branches.
static func _g7(b: Buf, rng: RandomNumberGenerator, p: Dictionary, v: int, sd: int) -> void:
	var y0 := float(p["y"])
	var arch: Array = p["arch"]
	for k in int(p["count"]):
		if arch.has(k):
			_g7_arch(b, rng, p, v, sd, k)
			continue
		var pts: PackedVector3Array
		var lr: Array = p["len"]
		for tr in MAX_TRY:
			rng.seed = hash([sd, 7, v, k, tr])
			var a := rng.randf() * TAU
			var r := rng.randf_range(p["r"][0], p["r"][1])
			var c := Vector3(cos(a) * r, y0, sin(a) * r)
			var dir := rng.randf() * TAU
			var h := Vector3(cos(dir), 0.0, sin(dir)) * rng.randf_range(lr[0], lr[1]) * 0.5
			pts = mpd(rng, c - h, c + h, int(p["oct"]), float(p["amp"]), float(p["fall"]), p["axis"])
			for i in pts.size():
				pts[i] = Vector3(pts[i].x, y0 + absf(pts[i].y - y0), pts[i].z)
			if y2_changes(pts) >= 2 and screen_ok(pts):
				break
		var wv := rng.randf_range(p["width"][0], p["width"][1])
		var w := PackedFloat32Array()
		w.resize(pts.size())
		w.fill(wv)
		_strand(b, 7, v, _fl(p, k), pts,w, _ends(pts.size(), 1.0, 0.12), rng.randf(), int(p["halo_step"]))

## one G7 arch strand k at variant v (feet seed hash([sd, 7, k, -1]) has no v -> the feet never move between variants)
static func _g7_arch(b: Buf, rng: RandomNumberGenerator, p: Dictionary, v: int, sd: int, k: int) -> void:
	var y0 := float(p["y"])
	var fr := RandomNumberGenerator.new()
	fr.seed = hash([sd, 7, k, -1])
	var a := fr.randf() * TAU
	var r := fr.randf_range(p["r"][0], p["r"][1])
	var c := Vector3(cos(a) * r, y0, sin(a) * r)
	var dir := fr.randf() * TAU
	var hv := Vector3(cos(dir), 0.0, sin(dir)) * fr.randf_range(p["arch_len"][0], p["arch_len"][1]) * 0.5
	var h0 := fr.randf_range(p["arch_h"][0], p["arch_h"][1])
	var wv := fr.randf_range(p["width"][0], p["width"][1])
	var pts := _arch_pick(rng, [sd, 7, v, k], c - hv, c + hv, Vector3.UP, h0, float(p["h_jit"]), p, y0, true)
	var subs := arch_subs(rng, pts, y0, p, true)
	_strand(b, 7, v, _fl(p, k), pts, _ramp(pts.size(), wv, wv * float(p["taper"])), _ends(pts.size(), 1.0, 0.12), rng.randf(), int(p["halo_step"]))
	for sb in subs:
		_strand(b, 7, v, _fl(p, k), sb, _ramp(sb.size(), wv * float(p["sub_w"][0]), wv * float(p["sub_w"][1])), _ramp(sb.size(), 1.0, 0.4), rng.randf(), int(p["halo_step"]))
