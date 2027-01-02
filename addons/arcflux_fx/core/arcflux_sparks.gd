class_name ArcfluxSparks
extends RefCounted
## Small CPU spark simulation drawn as velocity-stretched ribbons.
## Works identically on every renderer (no GPU particles or trails involved).
## Positions are simulated in world space; the mesh instance is top-level.

var mesh_instance: MeshInstance3D
var gravity: float = 9.8
var drag: float = 2.0
## Seconds of velocity used for the streak length.
var streak: float = 0.03
## Random spread of the streak length around `streak`, per spark (0 = every spark uses the
## same number of seconds, so the only thing that varies the lengths is the speed).
var streak_jitter: float = 0.0
## Width of the drawn streak at its tail, as a fraction of its width at the head.
var tail_width: float = 0.25
## Shortest drawn streak, so slow particles still show as dots.
var min_length: float = 0.0
## Exponent of the brightness fade over a spark's life. 2 (the default everywhere else) makes a
## spark drop to a quarter of its brightness by the time half its life is gone, which is right
## for a shower thrown off an impact. The railgun's spiral wants the opposite - an ember that
## is still readable most of the way through - so it sets 1 (step 4, SPEC_renew_1129 section 7).
var fade_power: float = 2.0
var width: float = 0.035
var floor_enabled: bool = true
var floor_y: float = 0.0
var bounce: float = 0.35
## Pull toward attract_point (units/s^2). Used for charge-up effects.
var attract: float = 0.0
var attract_point: Vector3 = Vector3.ZERO

var _pos: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _streak_scale: PackedFloat32Array = PackedFloat32Array()
var _max_life: PackedFloat32Array = PackedFloat32Array()
var _builder: ArcfluxRibbon = ArcfluxRibbon.new()


func _init(mi: MeshInstance3D) -> void:
	mesh_instance = mi
	mesh_instance.top_level = true


func count() -> int:
	return _pos.size()


func clear() -> void:
	_pos.clear()
	_vel.clear()
	_life.clear()
	_max_life.clear()
	_streak_scale.clear()
	_builder.clear()
	_builder.commit(mesh_instance.mesh as ArrayMesh)


## Emits sparks in a cone around dir (spread in radians, PI = hemisphere, TAU = sphere).
## speed_bias shapes the draw between speed_min and speed_max: 1 is uniform, higher values
## give a crowd of slow sparks and a few fast ones (SPEC_renew_1129 section 5).
func emit(n: int, origin: Vector3, dir: Vector3, spread: float, speed_min: float, speed_max: float, life_min: float, life_max: float, rng: RandomNumberGenerator, speed_bias: float = 1.0) -> void:
	var d: Vector3 = dir.normalized() if dir.length_squared() > 1e-8 else Vector3.UP
	var helper: Vector3 = Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
	var u: Vector3 = d.cross(helper).normalized()
	var v: Vector3 = d.cross(u)
	for _i in n:
		var cos_max: float = cos(minf(spread, PI))
		var ct: float = lerpf(1.0, cos_max, rng.randf())
		if spread > PI:
			ct = rng.randf_range(-1.0, 1.0)
		var st: float = sqrt(maxf(0.0, 1.0 - ct * ct))
		var ph: float = rng.randf() * TAU
		var vd: Vector3 = d * ct + (u * cos(ph) + v * sin(ph)) * st
		_pos.append(origin)
		var l: float
		if speed_bias == 1.0:
			# Unchanged for every caller that does not ask for a bias, down to the order the
			# random numbers are drawn in.
			_vel.append(vd * rng.randf_range(speed_min, speed_max))
			l = rng.randf_range(life_min, life_max)
		else:
			var q: float = pow(rng.randf(), speed_bias)
			_vel.append(vd * lerpf(speed_min, speed_max, q))
			# The fast ones burn out first, so the shower thins into a few slow embers with
			# time to fall instead of ending as a ball of equal-length streaks.
			l = lerpf(life_max, life_min, q) * rng.randf_range(0.75, 1.25)
		_life.append(l)
		_max_life.append(l)
		_streak_scale.append(1.0 + streak_jitter * rng.randf_range(-1.0, 1.0) if streak_jitter > 0.0 else 1.0)


## Adds a single spark with an explicit velocity.
func add(pos: Vector3, vel: Vector3, life: float) -> void:
	_pos.append(pos)
	_vel.append(vel)
	_life.append(life)
	_max_life.append(life)
	_streak_scale.append(1.0)


## Advances the simulation and rebuilds the mesh. Returns true while sparks remain.
func update(delta: float, width_scale: float = 1.0) -> bool:
	mesh_instance.global_transform = Transform3D.IDENTITY
	var i: int = 0
	var damp: float = exp(-drag * delta)
	while i < _pos.size():
		_life[i] -= delta
		if _life[i] <= 0.0:
			_remove(i)
			continue
		var v: Vector3 = _vel[i] * damp + Vector3.DOWN * gravity * delta
		if attract != 0.0:
			v += (attract_point - _pos[i]).normalized() * attract * delta
		var p: Vector3 = _pos[i] + v * delta
		if floor_enabled and p.y < floor_y and v.y < 0.0:
			p.y = floor_y + (floor_y - p.y) * bounce
			v.y = -v.y * bounce
			v.x *= 0.7
			v.z *= 0.7
		_pos[i] = p
		_vel[i] = v
		i += 1
	_builder.clear()
	# Three points, not two: the middle one follows where the spark actually was half a streak
	# ago, which is below the straight line back along its velocity. A slow spark's streak
	# therefore hangs the way it fell instead of drawing as a perfectly straight white stick.
	var widths: PackedFloat32Array = PackedFloat32Array([tail_width, (tail_width + 1.0) * 0.5, 1.0])
	var empty: PackedFloat32Array = PackedFloat32Array()
	for k in _pos.size():
		var f: float = _life[k] / _max_life[k]
		var dim: float = f * f if is_equal_approx(fade_power, 2.0) else pow(f, fade_power)
		var dt: float = streak * _streak_scale[k]
		var v: Vector3 = _vel[k]
		if min_length > 0.0 and v.length() * dt < min_length:
			dt = min_length / maxf(v.length(), 1e-4)
			# A nearly stopped spark would otherwise get a dt of seconds, and the gravity term
			# (0.5 * g * dt^2) stretches it into a needle. Cap it (review 1208, C3).
			dt = minf(dt, maxf(streak * 3.0, 0.05))
		var half: Vector3 = _pos[k] - v * (dt * 0.5) - Vector3.UP * (0.5 * gravity * dt * dt * 0.25)
		var tail: Vector3 = _pos[k] - v * dt - Vector3.UP * (0.5 * gravity * dt * dt)
		if tail.is_equal_approx(_pos[k]):
			tail = _pos[k] + Vector3(0.0, 0.001, 0.0)
			half = _pos[k] + Vector3(0.0, 0.0005, 0.0)
		_builder.add_polyline(PackedVector3Array([tail, half, _pos[k]]), widths, empty, width * width_scale, 3, dim)
	_builder.commit(mesh_instance.mesh as ArrayMesh)
	mesh_instance.extra_cull_margin = width * width_scale
	return not _pos.is_empty()


func _remove(i: int) -> void:
	var last: int = _pos.size() - 1
	_pos[i] = _pos[last]
	_vel[i] = _vel[last]
	_life[i] = _life[last]
	_max_life[i] = _max_life[last]
	_streak_scale[i] = _streak_scale[last]
	_pos.resize(last)
	_vel.resize(last)
	_life.resize(last)
	_max_life.resize(last)
	_streak_scale.resize(last)
