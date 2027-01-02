@tool
class_name VfxBossAttack
extends VfxBossEffect
## Base of every boss attack. One list of hit shapes (_hit_shapes) drives the hit test, the escape check and the debug
## drawing. Give it a player and it judges the strike itself and sends resolved once; leave player empty and ask
## contains_point() yourself at get_strike_time().

enum Outcome { NONE, HIT, DODGED, COUNTER, BLOCKED, EARLY_OUT }

## The warning on the ground starts.
signal telegraph_started
## The time to get out starts running (get_escape_window() seconds before the strike).
signal danger_started
## The moment damage lands. pos = the strike point (world).
signal strike(pos: Vector3)
## The result, once per play. Sent only when player is set. pos = the strike point (world).
signal resolved(outcome: int, pos: Vector3)
## Sound cue. pos = where the sound comes from (world).
signal sfx_cue(cue: StringName, pos: Vector3)

## Where the attack lands, local to the effect node.
@export var target_pos := Vector3(0.0, 0.0, -6.0):
	set(value):
		target_pos = value
		_attack_changed()
## Optional. Only its global_position is read, at the strike.
@export var player: Node3D
## Body radius (m) used by the escape check.
@export var player_radius := 0.4:
	set(value):
		player_radius = maxf(value, 0.0)
		_attack_changed(false)
@export var show_telegraph := true:
	set(value):
		show_telegraph = value
		_attack_changed()
## Draws the hit shapes on the ground: red = danger, green = safe, dashed = not live yet.
@export var debug_hit_area := false:
	set(value):
		debug_hit_area = value
		_sync_debug()
## Extra seconds of warning: the wait before the strike is stretched by this much, nothing else changes.
@export var hold_extra := 0.0:
	set(value):
		hold_extra = maxf(value, 0.0)
		_attack_changed(false)
@export_group("Escape check")
## Run speed (m/s) the escape check assumes.
@export var assume_speed := 5.0:
	set(value):
		assume_speed = maxf(value, 0.01)
		_attack_changed(false)
## Reaction time (s) the escape check assumes.
@export var assume_reaction := 0.2:
	set(value):
		assume_reaction = maxf(value, 0.0)
		_attack_changed(false)

const _EV_EPS := 0.0001

var _atk_sent := 0   # 0 nothing, 1 telegraph_started, 2 danger_started, 3 strike
var _outcome := Outcome.NONE
var _last_resolve := {}
var _actions := {}
var _debug: VfxBossHitDebug

# ---- public ----

## true if the point is inside the danger area (height is ignored). at = effect time (s), -1 = the strike.
func contains_point(world_pos: Vector3, at := -1.0) -> bool:
	return _clearance(_flat(_to_local_pt(world_pos)), _strike_at() if at < 0.0 else at) <= 0.0

## Seconds from play() to the strike, at the current hold_extra and time_scale.
func get_strike_time() -> float:
	return _real_time(_strike_at())

## Seconds the player has to get out: from danger_started to the strike.
func get_escape_window() -> float:
	return _real_time(_strike_at()) - _real_time(_danger_at())

## Seconds a player standing at from_world needs to get clear (0 = already clear). -1 = the assume_* values.
func get_escape_need(from_world: Vector3, speed := -1.0, reaction := -1.0) -> float:
	var p := _to_local_pt(from_world)
	if _clearance(_flat(p), _strike_at()) > 0.0:
		return 0.0
	return _need_local(p, assume_speed if speed <= 0.0 else speed, assume_reaction if reaction < 0.0 else reaction)

## The longest get_escape_need() over the danger area.
func get_worst_escape_time(speed := -1.0, reaction := -1.0) -> float:
	return _worst(assume_speed if speed <= 0.0 else speed, assume_reaction if reaction < 0.0 else reaction)[0]

## { window, need, margin, ok, worst_pos, assumptions }: margin = window - need, ok = margin >= 0.
## It assumes flat ground, a straight run at constant speed and no obstacles. It finds settings that cannot be
## escaped; it does not promise that a real player escapes.
func get_escape_report(speed := -1.0, reaction := -1.0) -> Dictionary:
	var sp := assume_speed if speed <= 0.0 else speed
	var re := assume_reaction if reaction < 0.0 else reaction
	var w := _worst(sp, re)
	var window := get_escape_window()
	var need: float = w[0]
	return {
		window = window, need = need, margin = window - need, ok = window - need >= 0.0, worst_pos = w[1],
		assumptions = { speed = sp, reaction = re, player_radius = player_radius, time_scale = time_scale,
			hold_extra = hold_extra, model = "flat ground, straight line, constant speed, no obstacles, no dash or jump" },
	}

func get_outcome() -> int:
	return _outcome

## { outcome, t, player_pos, margin_m, shape } of the last resolved ({} before it). margin_m: how far the player was
## from the edge of the danger area, > 0 = outside, < 0 = inside.
func get_last_resolve() -> Dictionary:
	return _last_resolve

## Tell the attack what the player did (for attacks that react, e.g. &"core_hit").
func notify_player_action(kind: StringName, amount := 1.0) -> void:
	_actions[kind] = float(_actions.get(kind, 0.0)) + amount
	_on_player_action(kind, amount)

func play(skip_charge := false) -> void:
	_atk_sent = 2 if skip_charge else 0
	_outcome = Outcome.NONE
	_last_resolve = {}
	_actions = {}
	super.play(skip_charge)

# ---- shapes: the one source for hit test, escape check and debug drawing (effect-local, on the ground plane) ----

static func shape_disc(center: Vector3, r: float, t_on: float, t_off := -1.0, safe := false) -> Dictionary:
	return _shape(&"disc", center, r, 0.0, 0.0, PI, center, center, t_on, t_off, safe)

static func shape_ring(center: Vector3, r_in: float, r: float, t_on: float, t_off := -1.0, safe := false) -> Dictionary:
	return _shape(&"ring", center, r, r_in, 0.0, PI, center, center, t_on, t_off, safe)

## ang = direction of the middle of the fan (rad, 0 = +X, PI/2 = +Z), half_arc = half of its opening.
static func shape_sector(center: Vector3, r_in: float, r: float, ang: float, half_arc: float, t_on: float, t_off := -1.0,
		safe := false) -> Dictionary:
	return _shape(&"sector", center, r, r_in, ang, half_arc, center, center, t_on, t_off, safe)

static func shape_capsule(a: Vector3, b: Vector3, r: float, t_on: float, t_off := -1.0, safe := false) -> Dictionary:
	return _shape(&"capsule", (a + b) * 0.5, r, 0.0, 0.0, PI, a, b, t_on, t_off, safe)

static func _shape(kind: StringName, center: Vector3, r: float, r_in: float, ang: float, half_arc: float, a: Vector3,
		b: Vector3, t_on: float, t_off: float, safe: bool) -> Dictionary:
	return { kind = kind, center = center, r = r, r_in = r_in, ang = ang, half_arc = half_arc, a = a, b = b,
		t_on = t_on, t_off = maxf(t_off, t_on), safe = safe }

# ---- for attacks ----

## The hit shapes (shape_disc() etc.). safe = true cuts a hole in the danger area.
func _hit_shapes() -> Array:
	return []

## Nearest local point where the body is clear of the danger area. The default searches around from_local.
func _safe_point(from_local: Vector3) -> Vector3:
	var t := _strike_at()
	var pr := player_radius / _unit()
	var from := _flat(from_local)
	var reach := pr + 1.0
	for s in _hit_shapes():
		if not s.safe:
			reach = maxf(reach, (_flat(s.center) - from).length() + _shape_reach(s) + pr + 1.0)
	var best := from
	var best_d := INF
	for i in 32:
		var dir := Vector2.from_angle(TAU * float(i) / 32.0)
		var d := 0.0
		for _k in 64:
			var c := _clearance(from + dir * d, t)
			if c >= pr:
				if d < best_d:
					best_d = d
					best = from + dir * d
				break
			d += maxf(pr - c, 0.05)
			if d > reach or d >= best_d:
				break
	return Vector3(best.x, from_local.y, best.y)

## Effect-clock span (s) of the wait that hold_extra stretches. (0, 0) = hold_extra does nothing.
func _hold_range() -> Vector2:
	return Vector2.ZERO

## Effect time (s) of the strike.
func _strike_at() -> float:
	return t_impact

## Effect time (s) the escape window starts.
func _danger_at() -> float:
	return 0.0

## Effect time (s) the ground warning starts.
func _telegraph_at() -> float:
	return 0.0

## Local point strike and resolved report.
func _strike_pos() -> Vector3:
	return target_pos

## The result for a player at world_pos at the strike.
func _judge(world_pos: Vector3) -> int:
	return Outcome.HIT if contains_point(world_pos) else Outcome.DODGED

func _on_player_action(_kind: StringName, _amount: float) -> void:
	pass

## Sends resolved (once per play). Attacks with their own outcomes call it before the strike.
func _resolve(outcome: int, player_world: Vector3) -> void:
	if _outcome != Outcome.NONE:
		return
	_outcome = outcome
	var info := _margin_info(player_world)
	_last_resolve = { outcome = outcome, t = _t, player_pos = player_world, margin_m = info[0], shape = info[1] }
	resolved.emit(outcome, to_global(_strike_pos()))

## Call from the setter of any export the hit shapes depend on.
func _attack_changed(redraw := true) -> void:
	if not _built:
		return
	if redraw:
		_apply(_eff_t())
	if _debug != null:
		_debug.draw(_hit_shapes(), _t)
	if Engine.is_editor_hint() and is_inside_tree():
		update_configuration_warnings()

# ---- engine ----

func _ready() -> void:
	super._ready()
	_sync_debug()

func _process(delta: float) -> void:
	var live := _playing and _cut_at < 0.0 and not Engine.is_editor_hint()
	var t := _t   # the time this frame shows
	super._process(delta)
	if _debug != null:
		_debug.draw(_hit_shapes(), t)
	if not live or _atk_sent >= 3:
		return
	if _atk_sent < 1 and t + _EV_EPS >= _telegraph_at():
		_atk_sent = 1
		telegraph_started.emit()
	if _atk_sent < 2 and t + _EV_EPS >= _danger_at():
		_atk_sent = 2
		danger_started.emit()
	if _atk_sent < 3 and t + _EV_EPS >= _strike_at():
		_atk_sent = 3
		strike.emit(to_global(_strike_pos()))
		if _outcome == Outcome.NONE and is_instance_valid(player) and player.is_inside_tree():
			var pp := player.global_position
			_resolve(_judge(pp), pp)

## The clock runs slower inside _hold_range() so that the wait lasts hold_extra seconds longer.
func _advance(t: float, dt: float) -> float:
	var hr := _hold_range()
	var span := hr.y - hr.x
	if hold_extra <= 0.0 or span <= 0.0:
		return t + dt
	if t < hr.x:
		var step := minf(dt, hr.x - t)
		t += step
		dt -= step
	if dt > 0.0 and t < hr.y:
		var k := span / (span + hold_extra)
		var use := minf(dt, (hr.y - t) / k)
		t += use * k
		dt -= use
	return t + dt

func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var r := get_escape_report()
	if not r.ok:
		out.append("Escape check: a player at the worst spot needs %.2f s to get clear, the window is %.2f s (speed %.1f m/s, reaction %.2f s, body radius %.2f m). Make the area smaller, or raise hold_extra." % [
			r.need, r.window, r.assumptions.speed, r.assumptions.reaction, player_radius])
	return out

# ---- inside ----

func _sync_debug() -> void:
	if not _built:
		return
	if debug_hit_area and _debug == null:
		_debug = VfxBossHitDebug.new()
		_attach(self, _debug)
		_debug.draw(_hit_shapes(), _t)
	elif not debug_hit_area and _debug != null:
		_debug.queue_free()
		_debug = null

## Effect-clock time -> seconds after play() at the current hold_extra and time_scale.
func _real_time(te: float) -> float:
	var hr := _hold_range()
	var span := hr.y - hr.x
	if hold_extra > 0.0 and span > 0.0:
		te += hold_extra * clampf((te - hr.x) / span, 0.0, 1.0)
	return te / maxf(time_scale, 0.001)

func _xf() -> Transform3D:
	return global_transform if is_inside_tree() else transform

func _to_local_pt(world_pos: Vector3) -> Vector3:
	return _xf().affine_inverse() * world_pos

## World metres per local unit.
func _unit() -> float:
	return maxf(_xf().basis.get_scale().x, 0.0001)

static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

static func _shape_live(s: Dictionary, t: float) -> bool:
	return t + _EV_EPS >= s.t_on and t - _EV_EPS <= s.t_off

## Signed distance (local units) to the edge of a shape: < 0 inside.
static func _shape_sd(s: Dictionary, p: Vector2) -> float:
	match s.kind:
		&"capsule":
			var a := _flat(s.a)
			var ab := _flat(s.b) - a
			var h := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
			return (p - a - ab * h).length() - s.r
		&"ring":
			var d := (p - _flat(s.center)).length()
			return maxf(s.r_in - d, d - s.r)
		&"sector":
			var v := p - _flat(s.center)
			var d := v.length()
			var radial := maxf(s.r_in - d, d - s.r)
			if s.half_arc >= PI - 0.0001:
				return radial
			var off: float = absf(angle_difference(s.ang, v.angle())) - s.half_arc
			var side := d * sin(clampf(off, -PI * 0.5, PI * 0.5))
			return maxf(radial, side)
	return (p - _flat(s.center)).length() - s.r

## Farthest edge of a shape from its centre (local units).
static func _shape_reach(s: Dictionary) -> float:
	return s.r + (_flat(s.a) - _flat(s.b)).length() * 0.5

## Distance (local units) to the danger area at effect time t: <= 0 = in danger. Inside a safe shape it is the depth
## inside that shape. INF = nothing is live.
func _clearance(p: Vector2, t: float) -> float:
	var c := INF
	for s in _hit_shapes():
		if not _shape_live(s, t):
			continue
		var sd := _shape_sd(s, p)
		if s.safe:
			if sd <= 0.0:
				return maxf(-sd, _EV_EPS)
		else:
			c = minf(c, sd)
	return c

func _need_local(p: Vector3, speed: float, reaction: float) -> float:
	return reaction + (_flat(_safe_point(p)) - _flat(p)).length() * _unit() / speed

## [longest need (s), its world position] over the danger area: shape centres and ends + an 8 x 8 grid.
func _worst(speed: float, reaction: float) -> Array:
	var t := _strike_at()
	var pts: Array[Vector3] = []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var y := target_pos.y
	for s in _hit_shapes():
		if s.safe or not _shape_live(s, t):
			continue
		var c := _flat(s.center)
		var reach := _shape_reach(s)
		lo = lo.min(c - Vector2(reach, reach))
		hi = hi.max(c + Vector2(reach, reach))
		y = s.center.y
		pts.append(s.center)
		pts.append(s.a)
		pts.append(s.b)
		if s.kind == &"ring" or s.kind == &"sector":
			var mid: float = (s.r_in + s.r) * 0.5
			var n := 8 if s.half_arc >= PI - 0.0001 else 3
			for i in n:
				var a: float = s.ang + (TAU * float(i) / 8.0 if n == 8 else s.half_arc * 0.8 * float(i - 1))
				pts.append(s.center + Vector3(cos(a), 0.0, sin(a)) * mid)
	if pts.is_empty():
		return [0.0, to_global(target_pos) if is_inside_tree() else target_pos]
	for iy in 8:
		for ix in 8:
			pts.append(Vector3(lerpf(lo.x, hi.x, (float(ix) + 0.5) / 8.0), y, lerpf(lo.y, hi.y, (float(iy) + 0.5) / 8.0)))
	var best := 0.0
	var best_p := pts[0]
	for p in pts:
		if _clearance(_flat(p), t) > 0.0:
			continue
		var need := _need_local(p, speed, reaction)
		if need > best:
			best = need
			best_p = p
	return [best, _xf() * best_p]

## [distance (m) from the edge of the danger area, > 0 outside, the shape kind that decided it].
func _margin_info(world_pos: Vector3) -> Array:
	var p := _flat(_to_local_pt(world_pos))
	var t := _strike_at()
	var best := INF
	var kind := &""
	for s in _hit_shapes():
		if not _shape_live(s, t):
			continue
		var sd := _shape_sd(s, p)
		if s.safe:
			if sd <= 0.0:
				return [-sd * _unit(), s.kind]
		elif sd < best:
			best = sd
			kind = s.kind
	return [best * _unit() if kind != &"" else 0.0, kind]
