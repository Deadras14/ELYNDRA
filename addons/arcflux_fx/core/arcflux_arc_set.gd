class_name ArcfluxArcSet
extends RefCounted
## A set of short-lived or persistent arcs between pairs of points.
## Paths are stored in a normalised frame (unit length along +X) so an arc keeps its
## shape while its endpoints move; the shape is re-randomised on a timer.


class Arc:
	extends RefCounted
	var a: Vector3
	var b: Vector3
	## Direction the arc bows toward (perpendicular part is used).
	var up: Vector3 = Vector3.UP
	var life: float = -1.0
	var max_life: float = -1.0
	var width: float = 0.1
	var brightness: float = 1.0
	var flicker: float = 1.0
	var timer: float = 0.0
	## Both endpoints move by this velocity every update, so short arcs crawl.
	var drift: Vector3 = Vector3.ZERO
	var strands: Array[ArcfluxPath.Strand] = []


var shape: ArcfluxPath.Shape = ArcfluxPath.Shape.new()
var arcs: Array[Arc] = []
## Seconds between re-randomising each arc's path.
var rejitter_interval: float = 0.05
## Random brightness variation per re-randomise (0 = steady).
var flicker_amount: float = 0.45
var halo_width: float = 4.0
## Builds the bleed strip along the channel itself instead of along a heavily decimated copy
## of it. The old strip was resampled to a sixth of the channel's points and box-filtered over
## half of it, which on a 0.9 m field arc or a 1.6 m impact discharge left four or five points
## running nowhere near the channel: the wide strip then drew as a straight-edged sail beside
## the arc, with the floor next to it reading as a dark face (the step 4/5 review, items 2 and
## 4). Following the channel brings sharp corners back, so the strip's width is clamped at each
## vertex to what the turn there can carry without the two sides crossing.
var halo_follow: bool = false
var _builder: ArcfluxRibbon = ArcfluxRibbon.new()


## Adds an arc. life < 0 keeps it until removed.
func add(a: Vector3, b: Vector3, width: float, life: float, up: Vector3, rng: RandomNumberGenerator) -> Arc:
	var arc: Arc = Arc.new()
	arc.a = a
	arc.b = b
	arc.width = width
	arc.life = life
	arc.max_life = life
	arc.up = up
	arc.timer = rng.randf() * rejitter_interval
	_regen(arc, rng)
	arcs.append(arc)
	return arc


func clear() -> void:
	arcs.clear()


func _regen(arc: Arc, rng: RandomNumberGenerator) -> void:
	var length: float = maxf(arc.a.distance_to(arc.b), 0.001)
	var raw: Array[ArcfluxPath.Strand] = ArcfluxPath.build(Vector3.ZERO, Vector3(length, 0.0, 0.0), shape, rng)
	var inv: float = 1.0 / length
	for st in raw:
		for i in st.points.size():
			st.points[i] = st.points[i] * inv
	arc.strands = raw
	arc.flicker = 1.0 - flicker_amount * rng.randf()


## Advances timers, drops expired arcs and rebuilds the mesh.
func update(delta: float, rng: RandomNumberGenerator, mesh: ArrayMesh) -> float:
	var i: int = 0
	while i < arcs.size():
		var arc: Arc = arcs[i]
		if arc.max_life > 0.0:
			arc.life -= delta
			if arc.life <= 0.0:
				arcs.remove_at(i)
				continue
		if arc.drift != Vector3.ZERO:
			arc.a += arc.drift * delta
			arc.b += arc.drift * delta
		arc.timer -= delta
		if arc.timer <= 0.0:
			arc.timer += rejitter_interval * rng.randf_range(0.7, 1.3)
			if arc.timer <= 0.0:
				arc.timer = rejitter_interval
			_regen(arc, rng)
		i += 1
	return rebuild(mesh)


## Returns the widest ribbon so callers can set a cull margin.
func rebuild(mesh: ArrayMesh) -> float:
	_builder.clear()
	for arc in arcs:
		var d: Vector3 = arc.b - arc.a
		var length: float = d.length()
		if length < 1e-5:
			continue
		var x: Vector3 = d / length
		var y: Vector3 = arc.up - x * arc.up.dot(x)
		if y.length_squared() < 1e-6:
			y = (Vector3.UP if absf(x.y) < 0.95 else Vector3.RIGHT)
			y = (y - x * y.dot(x))
		y = y.normalized()
		var z: Vector3 = x.cross(y)
		var basis: Basis = Basis(x * length, y * length, z * length)
		var env: float = 1.0
		# Step 4 (SPEC_renew_1129 section 7): a dying arc thins as well as dims. Fading the
		# brightness alone left a full-width band going grey, which reads as a tube switching
		# off; narrowing it to 0.4 of its width over the second half of its life reads as the
		# channel pinching out.
		var wmul: float = 1.0
		if arc.max_life > 0.0:
			var t: float = 1.0 - arc.life / arc.max_life
			env = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.55, 1.0, t))
			wmul = 1.0 - 0.6 * clampf((t - 0.5) * 2.0, 0.0, 1.0)
		var bright: float = arc.brightness * arc.flicker * env
		var w: float = arc.width * wmul
		for st in arc.strands:
			var pts: PackedVector3Array = PackedVector3Array()
			pts.resize(st.points.size())
			for k in st.points.size():
				pts[k] = arc.a + basis * st.points[k]
			_builder.add_polyline(pts, st.widths, st.reveal, w, st.level, st.brightness * bright)
			if halo_width > 0.0 and st.level == 0:
				var hw: float = w * halo_width
				var soft: PackedVector3Array
				var hwidths: PackedFloat32Array = PackedFloat32Array()
				if halo_follow:
					# Every other point, lightly filtered: close enough to the channel that the
					# bleed reads as the air around it.
					soft = ArcfluxPath.smoothed(pts, 2, 2)
					hwidths = _fold_free_widths(soft, hw * 0.5)
				else:
					# Heavily smoothed and decimated so the wide strip never folds over itself.
					var n: int = pts.size()
					soft = ArcfluxPath.smoothed(pts, maxi(2, floori(n / 4.0)), maxi(1, floori(n / 6.0)))
				_builder.add_polyline(soft, hwidths, PackedFloat32Array(), hw, 0, bright, 1.0, PackedFloat32Array(), hw * 0.6)
	_builder.commit(mesh)
	return _builder.max_width


## Per-vertex width multipliers that keep a camera-facing strip of half width `half` from
## crossing itself at a corner. A strip through a turn of theta reaches `half * tan(theta / 2)`
## back along the shorter of the two segments, so anything past half that segment folds over -
## which is what draws the pale straight-edged triangle. ArcfluxRibbon widens a corner by
## 1 / cos(theta / 2) to keep the channel an even thickness, so that factor is part of the
## budget here.
func _fold_free_widths(points: PackedVector3Array, half: float) -> PackedFloat32Array:
	var n: int = points.size()
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	out.fill(1.0)
	if n < 3 or half <= 0.0:
		return out
	for i in range(1, n - 1):
		var a: Vector3 = points[i] - points[i - 1]
		var b: Vector3 = points[i + 1] - points[i]
		var la: float = a.length()
		var lb: float = b.length()
		if la < 1e-6 or lb < 1e-6:
			continue
		var sum: Vector3 = a / la + b / lb
		# |a_hat + b_hat| is 2 cos(theta / 2); the ribbon's own corner widening is its inverse.
		var cos_half: float = clampf(sum.length() * 0.5, 0.05, 1.0)
		var sin_half: float = sqrt(maxf(1.0 - cos_half * cos_half, 0.0))
		# reach = half * tan(theta/2) / cos(theta/2), budget = half the shorter segment.
		var reach: float = half * sin_half / (cos_half * cos_half)
		if reach > 1e-6:
			out[i] = clampf(minf(la, lb) * 0.5 / reach, 0.3, 1.0)
	# No spikes: a single pinched vertex between two full-width ones is a waist, so the clamp
	# is carried one vertex either side.
	var smoothed: PackedFloat32Array = out.duplicate()
	for i in n:
		var lo: float = out[i]
		if i > 0:
			lo = minf(lo, out[i - 1])
		if i < n - 1:
			lo = minf(lo, out[i + 1])
		smoothed[i] = lerpf(out[i], lo, 0.6)
	return smoothed
