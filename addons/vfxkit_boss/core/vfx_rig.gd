class_name VfxBossRig
extends RefCounted
## Transform rig: named parts move between named poses on a time table, with overshoot / bounce set by weight class and contact events.
## Stateless: every transform is a function of effect time t, so scrubbing and replays give the same picture.
##
## parts    part -> {"node": Node3D or null, "rest": Transform3D, "weight": class name, "pivot": Vector3, "touch": Vector3}
## poses    pose -> {part -> {"pos": Vector3 (m), "rot": Vector3 (degrees), "scale": Vector3}}
##          Measured from the part's rest, in the rest's own axes, turning about the pivot. A key left out leaves that channel alone.
##          set_pose_xform writes the same rows from a finished transform (it stores the turn as "quat").
## weights  class -> {"over", "over_hz", "over_damp", "bounce", "bounce_hz", "bounce_damp"}  (fraction of the travel, Hz, 1/s)
##
## Use: add_part / bind -> set_pose -> blend(...) in time order -> every frame apply(t) (or delta / xform) and emit_contacts(t).

## A part touched something: blend with a cue (at arrival) or add_contact. pos is global when the part's node is in the tree.
signal contact(part: StringName, pos: Vector3, t: float, cue: StringName)

const REST := &"rest"          # the pose with nothing in it: every part at its rest
const SETTLED := 0.004         # ring envelope below this = at the pose exactly
const WEIGHTS := {
	&"light": {"over": 0.14, "over_hz": 7.0, "over_damp": 9.0, "bounce": 0.10, "bounce_hz": 9.0, "bounce_damp": 12.0},
	&"medium": {"over": 0.08, "over_hz": 5.0, "over_damp": 11.0, "bounce": 0.06, "bounce_hz": 7.0, "bounce_damp": 14.0},
	&"heavy": {"over": 0.04, "over_hz": 3.5, "over_damp": 12.0, "bounce": 0.03, "bounce_hz": 5.0, "bounce_damp": 16.0},
}

var parts := {}
var poses := {}
var weights := WEIGHTS.duplicate(true)

var _segs: Array[Dictionary] = []
var _hits: Array[Array] = []
var _tracks := {}              # part -> [[start s, blend index], ...] in start order
var _events: Array[Array] = [] # [t, part, cue, local point or null] in time order
var _sent_t := -INF
var _dirty := true

# ---- tables ----
## node may be null (the effect then reads delta / xform itself). rest = a Transform3D, or null for the node's transform now.
func add_part(part: StringName, node: Node3D, weight: StringName = &"medium", pivot := Vector3.ZERO, rest: Variant = null) -> void:
	if not rest is Transform3D:
		rest = node.transform if node != null else Transform3D.IDENTITY
	parts[part] = {"node": node, "rest": rest, "weight": weight, "pivot": pivot, "touch": pivot}
	_dirty = true

## table: glb node name -> {"weight": class, "pivot": Vector3, "touch": Vector3} (each optional). Rest = the node's transform now.
## Returns the names that were not found under root.
func bind(root: Node, table: Dictionary) -> PackedStringArray:
	var missing := PackedStringArray()
	for key: Variant in table:
		var n := root.find_child(String(key), true, false) as Node3D
		if n == null:
			missing.append(String(key))
			continue
		var row: Dictionary = table[key]
		add_part(StringName(key), n, row.get("weight", &"medium"), row.get("pivot", Vector3.ZERO))
		if row.has("touch"):
			parts[StringName(key)]["touch"] = row["touch"]
	return missing

func set_rest(part: StringName, xf: Transform3D) -> void:
	parts[part]["rest"] = xf

func set_pose(pose: StringName, table: Dictionary) -> void:
	poses[pose] = table
	_dirty = true

## One part of a pose from a finished transform (same space as the node's own transform). pos / rot = which channels the pose holds.
func set_pose_xform(pose: StringName, part: StringName, xf: Transform3D, pos := true, rot := true) -> void:
	var pv: Vector3 = parts[part]["pivot"]
	var d: Transform3D = (parts[part]["rest"] as Transform3D).affine_inverse() * xf
	var row := {}
	if pos:
		row["pos"] = d * pv - pv
	if rot:
		row["quat"] = d.basis.orthonormalized().get_rotation_quaternion()
		if not d.basis.get_scale().is_equal_approx(Vector3.ONE):
			row["scale"] = d.basis.get_scale()
	if not poses.has(pose):
		poses[pose] = {}
	poses[pose][part] = row
	_dirty = true

## Parts, poses and time table gone; the contact clock stays (so a rebuild in mid play does not fire old contacts again).
func clear() -> void:
	parts.clear()
	poses.clear()
	clear_timeline()

func clear_timeline() -> void:
	_segs.clear()
	_hits.clear()
	_dirty = true

# ---- time table ----
## Every part named in pose `to` (and in `from`) travels to `to` between t0 and t1 (s). A part named only in `from` goes back to rest.
## from     the pose a part holds before its first blend. Later blends go on from wherever the part is, so overlaps stay smooth.
## easing   &"linear" &"in" &"out" &"inout", or a number (> 0 = fast start slow end with that power, < 0 = slow start fast end),
##          or keys [[x, y], ...] in any units (first..last x = t0..t1, last y = the pose; y past it = overshoot), or a Curve.
## stagger  seconds between one part and the next, in the order the pose lists them; or {part: delay s}.
## cue      empty = the part swings past the pose and settles (weight "over"); a name = it hits and stops there:
##          damped bounce back (weight "bounce") and contact(part, pos, arrival time, cue).
func blend(from: StringName, to: StringName, t0: float, t1: float, easing: Variant = &"inout", stagger: Variant = 0.0, cue: StringName = &"") -> void:
	_segs.append({"from": from, "to": to, "t0": t0, "dur": maxf(t1 - t0, 0.0001), "ease": easing, "stagger": stagger, "cue": cue})
	_dirty = true

## A contact that is not the end of a blend. at = point on the part (its own axes), null = the part's "touch" point.
func add_contact(part: StringName, t: float, cue: StringName, at: Variant = null) -> void:
	_hits.append([t, part, cue, at])
	_dirty = true

# ---- every frame ----
## The part's offset from rest at time t (multiply on the right of any base transform: base * delta).
func delta(part: StringName, t: float) -> Transform3D:
	if _dirty:
		_compile()
	var track: Array = _tracks.get(part, [])
	if track.is_empty():
		return Transform3D.IDENTITY
	var w: Dictionary = weights.get(parts[part]["weight"], WEIGHTS[&"medium"])
	var pos := Vector3.ZERO
	var q := Quaternion.IDENTITY
	var sc := Vector3.ONE
	var first: Dictionary = _row(_segs[track[0][1]]["from"], part)
	if first.has("pos"):
		pos = first["pos"]
	if first.has("quat") or first.has("rot"):
		q = _quat(first)
	if first.has("scale"):
		sc = first["scale"]
	for item: Array in track:
		var tau := t - float(item[0])
		if tau < 0.0:
			break
		var sg: Dictionary = _segs[item[1]]
		var s := _progress(sg, tau, w)
		var to: Dictionary = _row(sg["to"], part)
		var whole := to.is_empty()
		if whole or to.has("pos"):
			pos = pos.lerp(to.get("pos", Vector3.ZERO), s)
		if whole or to.has("quat") or to.has("rot"):
			q = _turn(q, _quat(to), s)
		if whole or to.has("scale"):
			sc = sc.lerp(to.get("scale", Vector3.ONE), s)
	var pv: Vector3 = parts[part]["pivot"]
	var b := Basis(q) * Basis.from_scale(sc)
	return Transform3D(b, pv + pos - b * pv)

func xform(part: StringName, t: float) -> Transform3D:
	return (parts[part]["rest"] as Transform3D) * delta(part, t)

## Writes every part that has a node.
func apply(t: float) -> void:
	for part: Variant in parts:
		var n: Variant = parts[part]["node"]
		if is_instance_valid(n):
			(n as Node3D).transform = xform(part, t)

## Fires contact for everything due up to t. Call once per frame from the effect's event step.
func emit_contacts(t: float) -> void:
	if _dirty:
		_compile()
	for ev: Array in _events:
		var et: float = ev[0]
		if et > t + 0.0001:
			break
		if et > _sent_t + 0.0001:
			contact.emit(ev[1], contact_pos(ev[1], et, ev[3]), et, ev[2])
	_sent_t = maxf(_sent_t, t)

## Contacts fire again from the start (or from time `from`).
func rewind(from := -INF) -> void:
	_sent_t = from

func contact_pos(part: StringName, t: float, at: Variant = null) -> Vector3:
	var local: Vector3 = at if at is Vector3 else parts[part]["touch"]
	var p := xform(part, t) * local
	var n: Variant = parts[part]["node"]
	if is_instance_valid(n) and (n as Node3D).is_inside_tree() and (n as Node3D).get_parent() is Node3D:
		p = ((n as Node3D).get_parent() as Node3D).global_transform * p
	return p

# ---- inside ----
func _compile() -> void:
	_dirty = false
	_tracks.clear()
	_events.clear()
	for si in _segs.size():
		var sg: Dictionary = _segs[si]
		var names: Array = (poses.get(sg["to"], {}) as Dictionary).keys()
		for k: Variant in (poses.get(sg["from"], {}) as Dictionary).keys():
			if not names.has(k):
				names.append(k)
		var st: Variant = sg["stagger"]
		for oi in names.size():
			var part: Variant = names[oi]
			if not parts.has(part):
				continue
			var delay: float = float((st as Dictionary).get(part, 0.0)) if st is Dictionary else float(st) * oi
			var start: float = float(sg["t0"]) + delay
			if not _tracks.has(part):
				_tracks[part] = []
			(_tracks[part] as Array).append([start, si])
			if sg["cue"] != &"":
				_events.append([start + float(sg["dur"]), StringName(part), sg["cue"], null])
	for part: Variant in _tracks:
		(_tracks[part] as Array).sort_custom(_by_start)
	for h: Array in _hits:
		if parts.has(h[1]):
			_events.append(h)
	_events.sort_custom(_by_time)

static func _by_start(a: Array, b: Array) -> bool:
	return a[0] < b[0] or (a[0] == b[0] and int(a[1]) < int(b[1]))

static func _by_time(a: Array, b: Array) -> bool:
	return a[0] < b[0] or (a[0] == b[0] and str(a[1]) < str(b[1]))

func _row(pose: StringName, part: StringName) -> Dictionary:
	return (poses.get(pose, {}) as Dictionary).get(part, {})

static func _quat(row: Dictionary) -> Quaternion:
	if row.has("quat"):
		return row["quat"]
	if row.has("rot"):
		var r: Vector3 = row["rot"]
		return Quaternion.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))
	return Quaternion.IDENTITY

## a turned toward b by s; s past 1 keeps turning the same way (overshoot).
static func _turn(a: Quaternion, b: Quaternion, s: float) -> Quaternion:
	var d := (a.inverse() * b).normalized()
	if d.w < 0.0:
		d = -d
	var ang := 2.0 * acos(clampf(d.w, -1.0, 1.0))
	if ang < 0.00001:
		return b
	return (a * Quaternion(Vector3(d.x, d.y, d.z).normalized(), ang * s)).normalized()

func _progress(sg: Dictionary, tau: float, w: Dictionary) -> float:
	var dur: float = sg["dur"]
	var e: Variant = sg["ease"]
	if tau < dur:
		return _ease(e, tau / dur)
	if e is Array or e is Curve:
		return 1.0   # keys already say how the part settles
	var after := tau - dur
	var hit: bool = sg["cue"] != &""
	var env := exp(-float(w["bounce_damp"] if hit else w["over_damp"]) * after)
	if env < SETTLED:
		return 1.0
	if hit:
		return 1.0 - float(w["bounce"]) * env * absf(sin(TAU * float(w["bounce_hz"]) * after))
	return 1.0 + float(w["over"]) * env * sin(TAU * float(w["over_hz"]) * after)

static func _ease(e: Variant, u: float) -> float:
	if e is Array:
		var keys: Array = e
		var x0: float = keys[0][0]
		var x := lerpf(x0, float(keys[-1][0]), u)
		var y0: float = keys[0][1]
		var span: float = float(keys[-1][1]) - y0
		for k in range(1, keys.size()):
			if x <= float(keys[k][0]):
				var y := lerpf(float(keys[k - 1][1]), float(keys[k][1]), (x - float(keys[k - 1][0])) / (float(keys[k][0]) - float(keys[k - 1][0])))
				return (y - y0) / span
		return 1.0
	if e is Curve:
		return (e as Curve).sample_baked(u)
	if e is float or e is int:
		var p := float(e)
		return 1.0 - pow(1.0 - u, p) if p > 0.0 else pow(u, -p)
	match String(e):
		"linear":
			return u
		"in":
			return u * u
		"out":
			return 1.0 - (1.0 - u) * (1.0 - u)
	return u * u * (3.0 - 2.0 * u)
