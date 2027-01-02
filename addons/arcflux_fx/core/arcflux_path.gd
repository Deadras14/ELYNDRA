class_name ArcfluxPath
extends RefCounted
## Procedural channel generation shared by the 3D and 2D effects.
## Paths are built with midpoint displacement; branches are grown recursively from the parent.


## One continuous polyline of a discharge.
class Strand:
	extends RefCounted
	var points: PackedVector3Array = PackedVector3Array()
	## Width multiplier per point (0..1).
	var widths: PackedFloat32Array = PackedFloat32Array()
	## Reveal parameter per point, 0 at the source and 1 at the far end of the main channel.
	var reveal: PackedFloat32Array = PackedFloat32Array()
	## 0 = main channel, 1+ = branch depth, 3 = spark.
	var level: int = 0
	var brightness: float = 1.0
	## Kink sharpness per point (0 = straight, 1 = 60 degrees or more). Empty means "unknown".
	## The ribbon brightens hot points, so sharp corners read as the brightest part of a flash.
	var heat: PackedFloat32Array = PackedFloat32Array()
	## Optional brightness multiplier per point (empty means 1.0 everywhere). Carries both the
	## kink bonus derived from heat and a branch's fade toward its tip; it is baked here at
	## build time so re-meshing a strand every stroke costs no extra work.
	var bright: PackedFloat32Array = PackedFloat32Array()


## Settings for a branched discharge. Kept as a plain object so nodes can reuse one instance.
class Shape:
	extends RefCounted
	## Target length of the smallest segment, in local units.
	var segment_length: float = 0.25
	## Sideways displacement relative to segment length.
	var chaos: float = 0.32
	## Expected number of first-level branches.
	var branches: float = 4.0
	## Branch length as a fraction of the remaining main length.
	var branch_length: float = 0.45
	## Spread of branches away from the main direction, in radians.
	var branch_angle: float = 0.65
	## Maximum branch depth (0 disables branching).
	var branch_depth: int = 2
	## Width multiplier at the far end of the main channel.
	var end_width: float = 0.55
	## Constrain displacement to a plane with this normal (used by 2D). Zero means free 3D.
	var plane_normal: Vector3 = Vector3.ZERO
	## Builds the channel as a short arc crawling over a struck surface rather than as a bolt
	## in the air (see the SURFACE_* constants). Everything the natural path does to make a
	## 6 m channel read well - fading the fine levels out, splitting segments off-centre,
	## leaving some whole - works against a metre-long arc, where one of those straight runs
	## is a third of the whole thing and the fine levels are a sub-pixel wobble.
	var surface_arc: bool = false
	## Optional sideways bow of the main channel, relative to its length.
	var bow: float = 0.0
	var bow_direction: Vector3 = Vector3.UP
	## true uses displace_natural()/the natural branch rules (coarse kinks, straight runs,
	## tapering branches). false reproduces the pre-1.1.0 look through displace().
	var natural: bool = true
	## Short stubs off the sharpest corners of the trunk. On for channels in the air, off for
	## the arcs crawling over a struck surface: at a metre long they are already most of a
	## Lichtenberg figure, the stubs add nothing a viewer can see at that size, and building
	## them is the single most expensive part of a sky strike's strike() call.
	var twigs: bool = true
	## Soft budget for the total point count of one build(). Twigs are dropped first.
	var max_points: int = 1400


const MAX_DETAIL: int = 9
## Natural paths bend at full amplitude for this many of the coarsest midpoint-displacement
## levels and then fall away by NATURAL_LEVEL_DECAY per level, so the trunk reads as a few hard
## corners joining runs that are nearly straight.
## Both numbers are tuned against the "shape" criteria of SPEC_renew_1129 section 12 (the log of
## the sweep is in log/step_renew_1c.md). The single `0.62 ^ level` the spec first wrote cannot
## satisfy them at once: it leaves 1.8 corners of 30 degrees or more per 6 m against the 6-12
## asked for, and raising it until the corners appear (0.78) drops the share of near-straight
## vertices to 0.21 against the 0.40 asked for. Splitting the ramp in two gives both.
## Step 1e re-tuned the split (sweep in log/step_renew_1e.md): at 2 coarse levels and a decay of
## 0.40 the trunk kept only 4.3 corners of 30 degrees or more per 6 m and 69% of its vertices
## nearly straight, which reads as a smooth glowing rope rather than lightning. One more coarse
## level, a slightly steeper decay and a lower skip rate give 8.0 corners, 52% near-straight and
## a readable kink every 0.29 m - the band the gate set on 2026-11-30.
const NATURAL_COARSE_LEVELS: int = 3
const NATURAL_LEVEL_DECAY: float = 0.38
## Chance that a segment of level 3 or finer is left whole, which is what makes the straight
## runs between the corners. Lowered from 0.28 with the extra coarse level above: with more
## large corners in play, fewer skips are needed to keep the runs reading as straight.
const NATURAL_SKIP_CHANCE: float = 0.22
## Overall amplitude of the natural displacement, relative to Shape.chaos. Lowered from 1.15 in
## step 1e so the extra coarse level does not push path/chord past the 1.30 the criteria allow.
const NATURAL_AMP: float = 1.00

## How much of its parent's width a branch starts with, how fast it dims toward its tip, and
## how much dimmer each depth is than the one above. Step 1e raised all three (from 0.45, 0.7
## and 0.5): at the old values a branch measured 0.23 of the trunk's width and 0.34 of its
## brightness, which drew a one-pixel hair that read as nothing at all next to the trunk, and
## SPEC_renew_1129 section 12 now asks for 0.30-0.50 and 0.40-0.65. The taper is on s squared
## rather than s for the same reason: the tip still ends at 0.05 of the root (the criterion),
## but the branch keeps a readable width over most of its length instead of only at the root.
const BRANCH_ROOT_WIDTH: float = 0.50
const BRANCH_TIP_FADE: float = 0.60
const BRANCH_BRIGHTNESS: float = 0.80
## The "arc crawling over a struck surface" profile (Shape.surface_arc). The fine levels keep
## their amplitude instead of fading out, every segment is split close to its middle and none
## is skipped, and no kink comes out much smaller than its level asks for. All three shorten
## the longest straight run of the drawn core, which is what SPEC_renew_1129 section 12 holds
## an impact to; the sweep behind the numbers is in log/step_renew_2.md.
const SURFACE_LEVEL_GROWTH: float = 1.0
const SURFACE_SPLIT_SPREAD: float = 0.08
const SURFACE_KINK_FLOOR: float = 0.5

## Twigs stay well under a branch - they are stubs off a corner, not channels.
const TWIG_ROOT_WIDTH: float = 0.34
const TWIG_BRIGHTNESS: float = 0.42


static func random_unit_perpendicular(dir: Vector3, rng: RandomNumberGenerator, plane_normal: Vector3) -> Vector3:
	if plane_normal != Vector3.ZERO:
		var side: Vector3 = dir.cross(plane_normal)
		if side.length_squared() < 1e-8:
			return Vector3.RIGHT
		return side.normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
	var helper: Vector3 = Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var u: Vector3 = dir.cross(helper).normalized()
	var v: Vector3 = dir.cross(u).normalized()
	var ang: float = rng.randf() * TAU
	return u * cos(ang) + v * sin(ang)


## Midpoint displacement between a and b. Returns the full point list including both ends.
static func displace(a: Vector3, b: Vector3, shape: Shape, rng: RandomNumberGenerator, chaos_scale: float = 1.0) -> PackedVector3Array:
	var length: float = a.distance_to(b)
	var pts: PackedVector3Array = PackedVector3Array([a, b])
	if length < 1e-5:
		return pts
	var detail: int = clampi(ceili(log(length / maxf(shape.segment_length, 0.01)) / log(2.0)), 1, MAX_DETAIL)
	var dir: Vector3 = (b - a) / length
	var basis_u: Vector3
	var basis_v: Vector3
	if shape.plane_normal != Vector3.ZERO:
		basis_u = dir.cross(shape.plane_normal).normalized()
		basis_v = Vector3.ZERO
	else:
		var helper: Vector3 = Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
		basis_u = dir.cross(helper).normalized()
		basis_v = dir.cross(basis_u).normalized()
	var amp: float = shape.chaos * chaos_scale
	for level in detail:
		# Coarse levels bend less than fine ones: long straight-ish runs with lots of small kinks.
		var level_amp: float = amp * lerpf(0.3, 1.0, clampf(float(level) / 4.0, 0.0, 1.0))
		var next: PackedVector3Array = PackedVector3Array()
		next.resize(pts.size() * 2 - 1)
		for j in pts.size() - 1:
			var p: Vector3 = pts[j]
			var q: Vector3 = pts[j + 1]
			var seg: float = p.distance_to(q)
			var off: Vector3 = basis_u * clampf(rng.randfn(0.0, 1.0), -2.2, 2.2) + basis_v * clampf(rng.randfn(0.0, 1.0), -2.2, 2.2)
			next[j * 2] = p
			next[j * 2 + 1] = (p + q) * 0.5 + off * seg * level_amp
		next[next.size() - 1] = pts[pts.size() - 1]
		pts = next
	if shape.bow != 0.0:
		var bow_dir: Vector3 = shape.bow_direction - dir * shape.bow_direction.dot(dir)
		if bow_dir.length_squared() > 1e-6:
			bow_dir = bow_dir.normalized() * shape.bow * length
			var n: int = pts.size()
			for j in range(1, n - 1):
				var s: float = float(j) / float(n - 1)
				pts[j] += bow_dir * 4.0 * s * (1.0 - s)
	return pts


## Uniform point inside the unit disk spanned by u and v (v may be zero for plane-locked paths).
static func _disk_offset(u: Vector3, v: Vector3, rng: RandomNumberGenerator) -> Vector3:
	if v == Vector3.ZERO:
		return u * rng.randf_range(-1.0, 1.0)
	var r: float = sqrt(rng.randf())
	var ang: float = rng.randf() * TAU
	return u * (r * cos(ang)) + v * (r * sin(ang))


## Midpoint displacement for the natural look (SPEC_renew_1129 section 2): the split sits
## anywhere in t = 0.3..0.7 instead of the exact middle, coarse levels bend much more than fine
## ones, and from level 3 on a segment is sometimes left whole - which is what produces straight
## runs joined by sharp corners instead of an evenly serrated wire. Returns both ends.
## seg_scale > 1 makes the result coarser (branches subdivide one level less than their parent).
static func displace_natural(a: Vector3, b: Vector3, shape: Shape, rng: RandomNumberGenerator, chaos_scale: float = 1.0, seg_scale: float = 1.0) -> PackedVector3Array:
	var length: float = a.distance_to(b)
	var pts: PackedVector3Array = PackedVector3Array([a, b])
	if length < 1e-5:
		return pts
	var seg_target: float = maxf(shape.segment_length * seg_scale, 0.01)
	var detail: int = clampi(ceili(log(length / seg_target) / log(2.0)), 1, MAX_DETAIL)
	var dir: Vector3 = (b - a) / length
	var basis_u: Vector3
	var basis_v: Vector3
	if shape.plane_normal != Vector3.ZERO:
		basis_u = dir.cross(shape.plane_normal).normalized()
		basis_v = Vector3.ZERO
	else:
		var helper: Vector3 = Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
		basis_u = dir.cross(helper).normalized()
		basis_v = dir.cross(basis_u).normalized()
	var amp: float = shape.chaos * chaos_scale * NATURAL_AMP
	var skip: float = 0.0 if shape.surface_arc else NATURAL_SKIP_CHANCE
	var spread: float = SURFACE_SPLIT_SPREAD if shape.surface_arc else 0.2
	for level in detail:
		var level_amp: float = amp
		if shape.surface_arc:
			level_amp = amp * pow(SURFACE_LEVEL_GROWTH, float(level))
		elif level > NATURAL_COARSE_LEVELS:
			level_amp = amp * pow(NATURAL_LEVEL_DECAY, float(level - NATURAL_COARSE_LEVELS))
		var next: PackedVector3Array = PackedVector3Array()
		next.append(pts[0])
		for j in pts.size() - 1:
			var p: Vector3 = pts[j]
			var q: Vector3 = pts[j + 1]
			if level >= 3 and rng.randf() < skip:
				next.append(q)
				continue
			var seg: float = p.distance_to(q)
			var t: float = rng.randf_range(0.5 - spread, 0.5 + spread)
			var off: Vector3 = _disk_offset(basis_u, basis_v, rng)
			if shape.surface_arc:
				# A kink drawn at a tenth of its level's amplitude is a kink nobody sees, and
				# three of those in a row are a straight wire. Keep the direction, floor the
				# size.
				var mag: float = off.length()
				if mag > 1e-6 and mag < SURFACE_KINK_FLOOR:
					off = off * (SURFACE_KINK_FLOOR / mag)
			next.append(p.lerp(q, t) + off * (seg * level_amp))
			next.append(q)
		pts = next
	if shape.bow != 0.0:
		var bow_dir: Vector3 = shape.bow_direction - dir * shape.bow_direction.dot(dir)
		if bow_dir.length_squared() > 1e-6:
			bow_dir = bow_dir.normalized() * shape.bow * length
			var n: int = pts.size()
			for j in range(1, n - 1):
				var s: float = float(j) / float(n - 1)
				pts[j] += bow_dir * 4.0 * s * (1.0 - s)
	return pts


## Fills strand.heat: 0 where the channel runs straight, 1 at a 60 degree or sharper kink.
static func fill_heat(st: Strand) -> void:
	var n: int = st.points.size()
	st.heat.resize(n)
	if n == 0:
		return
	st.heat[0] = 0.0
	st.heat[n - 1] = 0.0
	for i in range(1, n - 1):
		var d1: Vector3 = st.points[i] - st.points[i - 1]
		var d2: Vector3 = st.points[i + 1] - st.points[i]
		if d1.length_squared() < 1e-12 or d2.length_squared() < 1e-12:
			st.heat[i] = 0.0
			continue
		var c: float = clampf(d1.normalized().dot(d2.normalized()), -1.0, 1.0)
		st.heat[i] = clampf(acos(c) / (PI / 3.0), 0.0, 1.0)


## Builds a main channel plus recursive branches. The returned array starts with the main strand.
static func build(a: Vector3, b: Vector3, shape: Shape, rng: RandomNumberGenerator) -> Array[Strand]:
	var out: Array[Strand] = []
	var main: Strand = Strand.new()
	main.points = displace_natural(a, b, shape, rng) if shape.natural else displace(a, b, shape, rng)
	var n: int = main.points.size()
	main.widths.resize(n)
	main.reveal.resize(n)
	var total: float = 0.0
	var cum: PackedFloat32Array = PackedFloat32Array()
	cum.resize(n)
	for i in n:
		if i > 0:
			total += main.points[i].distance_to(main.points[i - 1])
		cum[i] = total
	for i in n:
		var s: float = cum[i] / maxf(total, 1e-5)
		main.reveal[i] = s
		main.widths[i] = lerpf(1.0, shape.end_width, s) * rng.randf_range(0.85, 1.0)
	main.widths[0] = main.widths[0] * 0.7
	out.append(main)
	if shape.natural:
		fill_heat(main)
		main.bright.resize(n)
		for i in n:
			main.bright[i] = 1.0 + 0.6 * main.heat[i]
		if shape.branch_depth > 0 and shape.branches > 0.0:
			_grow_branches_natural(main, total, 1, shape.branches, shape, rng, out)
			if shape.twigs:
				_grow_twigs(main, shape, rng, out)
	elif shape.branch_depth > 0 and shape.branches > 0.0:
		_grow_branches(main, total, 1, shape.branches, shape, rng, out)
	return out


static func _grow_branches(parent: Strand, parent_length: float, depth: int, count: float, shape: Shape, rng: RandomNumberGenerator, out: Array[Strand]) -> void:
	var n: int = parent.points.size()
	if n < 4:
		return
	var k: int = int(floor(count + rng.randf()))
	var overall: Vector3 = (parent.points[n - 1] - parent.points[0]).normalized()
	for _b in k:
		var idx: int = int(clampf(pow(rng.randf(), 1.3) * 0.85 + 0.05, 0.0, 0.95) * float(n - 1))
		idx = clampi(idx, 1, n - 3)
		var origin: Vector3 = parent.points[idx]
		var remaining: float = parent_length * (1.0 - float(idx) / float(n - 1))
		var length: float = remaining * shape.branch_length * rng.randf_range(0.45, 1.0)
		if length < shape.segment_length * 2.0:
			continue
		var local_dir: Vector3 = (parent.points[idx + 1] - parent.points[idx - 1]).normalized()
		var fwd: Vector3 = (overall * 0.8 + local_dir * 0.2).normalized()
		var perp: Vector3 = random_unit_perpendicular(fwd, rng, shape.plane_normal)
		var ang: float = shape.branch_angle * rng.randf_range(0.5, 1.25)
		var dir: Vector3 = (fwd * cos(ang) + perp * sin(ang)).normalized()
		var strand: Strand = Strand.new()
		strand.level = depth
		strand.brightness = pow(0.55, float(depth))
		strand.points = displace(origin, origin + dir * length, shape, rng, 1.15)
		var m: int = strand.points.size()
		strand.widths.resize(m)
		strand.reveal.resize(m)
		var r0: float = parent.reveal[idx]
		var r1: float = r0 + (parent.reveal[n - 1] - r0) * (length / maxf(remaining, 1e-5))
		var w0: float = parent.widths[idx] * 0.62
		for i in m:
			var s: float = float(i) / float(m - 1)
			strand.widths[i] = w0 * (1.0 - s * s * 0.95)
			strand.reveal[i] = lerpf(r0, r1, s)
		out.append(strand)
		if depth < shape.branch_depth:
			_grow_branches(strand, length, depth + 1, count * 0.45, shape, rng, out)


## Natural branching (SPEC_renew_1129 section 2): one branch per equal slice of the parent,
## always leaving from the sharpest kink in that slice, aimed 18-40 degrees off the local
## tangent and then pulled a third of the way back toward the overall direction, so no branch
## ever runs backwards or straight sideways. Short branches are the common case, long ones rare.
static func _grow_branches_natural(parent: Strand, parent_length: float, depth: int, count: float, shape: Shape, rng: RandomNumberGenerator, out: Array[Strand]) -> void:
	var n: int = parent.points.size()
	if n < 4:
		return
	var k: int = int(floor(count + rng.randf()))
	if k < 1:
		return
	var has_heat: bool = parent.heat.size() == n
	var has_w: bool = parent.widths.size() == n
	var has_r: bool = parent.reveal.size() == n
	var overall: Vector3 = (parent.points[n - 1] - parent.points[0]).normalized()
	var lo: int = 1
	for b in k:
		if lo > n - 3:
			break
		var hi: int = clampi(int(round(float(b + 1) / float(k) * float(n - 1))) - 1, lo, n - 3)
		var idx: int = lo
		var best: float = -1.0
		for i in range(lo, hi + 1):
			var h: float = parent.heat[i] if has_heat else 0.0
			if h > best:
				best = h
				idx = i
		lo = hi + 1
		var origin: Vector3 = parent.points[idx]
		var remaining: float = parent_length * (1.0 - float(idx) / float(n - 1))
		var u: float = rng.randf()
		var length: float = remaining * shape.branch_length * (0.2 + 0.8 * u * u)
		if length < shape.segment_length * 0.4:
			continue
		var tangent: Vector3 = (parent.points[idx + 1] - parent.points[idx - 1]).normalized()
		var dir: Vector3 = _aim_branch(tangent, overall, shape, rng, 0.53, 1.18, 0.35)
		if dir == Vector3.ZERO:
			continue
		var strand: Strand = Strand.new()
		strand.level = depth
		strand.brightness = pow(BRANCH_BRIGHTNESS, float(depth))
		strand.points = displace_natural(origin, origin + dir * length, shape, rng, 1.0, pow(2.0, float(depth)))
		var m: int = strand.points.size()
		if m < 2:
			continue
		strand.widths.resize(m)
		strand.reveal.resize(m)
		strand.bright.resize(m)
		var r0: float = parent.reveal[idx] if has_r else 0.0
		var r1: float = r0 + ((parent.reveal[n - 1] if has_r else 1.0) - r0) * (length / maxf(remaining, 1e-5))
		var w0: float = (parent.widths[idx] if has_w else 1.0) * BRANCH_ROOT_WIDTH
		fill_heat(strand)
		for i in m:
			var s: float = float(i) / float(m - 1)
			strand.widths[i] = w0 * lerpf(1.0, 0.05, s * s * s)
			strand.reveal[i] = lerpf(r0, r1, s)
			strand.bright[i] = (1.0 - BRANCH_TIP_FADE * s) * (1.0 + 0.6 * strand.heat[i])
		out.append(strand)
		if depth < shape.branch_depth:
			_grow_branches_natural(strand, length, depth + 1, count * 0.45, shape, rng, out)


## Short stubs off the sharpest corners of the trunk: thin, dim, no branches of their own.
## They are the first thing dropped when shape.max_points runs out.
static func _grow_twigs(parent: Strand, shape: Shape, rng: RandomNumberGenerator, out: Array[Strand]) -> void:
	var n: int = parent.points.size()
	if n < 4 or parent.heat.size() != n:
		return
	var overall: Vector3 = (parent.points[n - 1] - parent.points[0]).normalized()
	var chord: float = parent.points[0].distance_to(parent.points[n - 1])
	var budget: int = shape.max_points - count_points(out)
	var has_w: bool = parent.widths.size() == n
	var has_r: bool = parent.reveal.size() == n
	for i in range(1, n - 1):
		if budget <= 4:
			return
		if parent.heat[i] < 0.5 or rng.randf() >= 0.35:
			continue
		var length: float = minf(rng.randf_range(0.3, 0.9), chord * 0.2)
		if length < shape.segment_length * 1.2:
			continue
		var tangent: Vector3 = (parent.points[i + 1] - parent.points[i - 1]).normalized()
		var dir: Vector3 = _aim_branch(tangent, overall, shape, rng, 1.03, 1.77, 0.5)
		if dir == Vector3.ZERO:
			continue
		var strand: Strand = Strand.new()
		strand.level = 2
		strand.brightness = TWIG_BRIGHTNESS
		strand.points = displace_natural(parent.points[i], parent.points[i] + dir * length, shape, rng, 1.0, 2.0)
		var m: int = strand.points.size()
		if m < 2:
			continue
		strand.widths.resize(m)
		strand.reveal.resize(m)
		strand.bright.resize(m)
		var base_w: float = (parent.widths[i] if has_w else 1.0)
		var r0: float = parent.reveal[i] if has_r else 0.0
		fill_heat(strand)
		for j in m:
			var s: float = float(j) / float(m - 1)
			strand.widths[j] = base_w * TWIG_ROOT_WIDTH * lerpf(1.0, 0.05, s * s * s)
			strand.reveal[j] = r0
			strand.bright[j] = (1.0 - BRANCH_TIP_FADE * s) * (1.0 + 0.6 * strand.heat[j])
		out.append(strand)
		budget -= m


## Picks a direction `ang` off the tangent (ang = branch_angle * lo..hi), pulled `pull` of the
## way back toward `overall`, and rejects anything that would not keep heading downstream.
## Returns Vector3.ZERO after six failed tries, which drops the branch.
static func _aim_branch(tangent: Vector3, overall: Vector3, shape: Shape, rng: RandomNumberGenerator, lo: float, hi: float, pull: float) -> Vector3:
	for _try in 6:
		var perp: Vector3 = random_unit_perpendicular(tangent, rng, shape.plane_normal)
		var ang: float = shape.branch_angle * rng.randf_range(lo, hi)
		var away: Vector3 = (tangent * cos(ang) + perp * sin(ang)).normalized()
		var chord: Vector3 = away + overall * pull
		if chord.length_squared() < 1e-8:
			continue
		var dir: Vector3 = chord.normalized()
		if dir.dot(overall) > 0.2:
			return dir
	return Vector3.ZERO


## Total number of points across every strand built so far.
static func count_points(strands: Array[Strand]) -> int:
	var total: int = 0
	for s: Strand in strands:
		total += s.points.size()
	return total


## Box-filtered copy of a polyline, resampled every step points. Ends stay pinned.
## Used for wide glow layers, which would show fins on sharp corners otherwise.
static func smoothed(points: PackedVector3Array, radius: int, step: int) -> PackedVector3Array:
	var n: int = points.size()
	var out: PackedVector3Array = PackedVector3Array()
	if n < 3 or radius < 1:
		return points
	var i: int = 0
	while i < n:
		var acc: Vector3 = Vector3.ZERO
		var wsum: float = 0.0
		for k in range(-radius, radius + 1):
			var j: int = clampi(i + k, 0, n - 1)
			var w: float = 1.0 - absf(float(k)) / float(radius + 1)
			acc += points[j] * w
			wsum += w
		var p: Vector3 = acc / wsum
		var edge: float = minf(float(i), float(n - 1 - i)) / float(radius)
		out.append(points[i].lerp(p, clampf(edge * 2.0, 0.0, 1.0)))
		if i == n - 1:
			break
		i = mini(i + step, n - 1)
	return out


## Straight polyline with evenly spaced points, used by beams.
static func straight(a: Vector3, b: Vector3, segments: int) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	pts.resize(segments + 1)
	for i in segments + 1:
		pts[i] = a.lerp(b, float(i) / float(segments))
	return pts
