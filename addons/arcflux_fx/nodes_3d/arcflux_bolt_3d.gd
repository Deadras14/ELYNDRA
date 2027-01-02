@tool
@icon("res://addons/arcflux_fx/icons/bolt.svg")
class_name ArcfluxBolt3D
extends ArcfluxEffect3D
## One-shot branching lightning bolt. Every strike grows a new channel, flashes with a few
## return strokes and leaves a coloured afterglow.
##
## [codeblock]
## $Bolt.strike(hand.global_position, enemy.global_position)
## [/codeblock]

## Default end point in local space, used by play() when no target is set.
@export var end_point: Vector3 = _default(&"end_point", Vector3(0.0, -6.0, 0.0))
## Optional node to strike at when play() is called.
@export var target: Node3D
## Strike once, then stay idle. When false the bolt repeats every [member interval] seconds.
@export var one_shot: bool = true
@export_range(0.05, 10.0, 0.01, "or_greater") var interval: float = _default(&"interval", 1.2)
@export_range(0.0, 1.0, 0.01) var interval_jitter: float = 0.4
## Free the node after a one-shot strike has faded (runtime only).
@export var free_on_finish: bool = false

@export_group("Shape")
@export_range(0.005, 2.0, 0.001, "or_greater") var width: float = _default(&"width", 0.42)
@export_range(0.0, 1.0, 0.01) var chaos: float = _default(&"chaos", 0.24)
@export_range(0.02, 2.0, 0.01, "or_greater") var segment_length: float = _default(&"segment_length", 0.14)
@export_range(0.0, 16.0, 0.1) var branches: float = _default(&"branches", 4.0)
@export_range(0.05, 1.0, 0.01) var branch_length: float = _default(&"branch_length", 0.42)
@export_range(0.0, 90.0, 0.5, "degrees") var branch_angle: float = 34.0
@export_range(0, 3) var branch_depth: int = 2
@export_range(0.0, 1.0, 0.01) var end_width: float = 0.55
## Sideways bow of the main channel relative to its length (bows toward local +Y).
@export_range(-1.0, 1.0, 0.01) var bow: float = 0.0
## Width of the soft outer glow layer relative to width. 0 disables it.
## Step 1e raised the default from 4.0. Until 1e a pale sheet from the air-glow strip sat
## beside the bolt and happened to carry the cross-section's profile out to 47 px; once that
## sheet was fixed the profile crossed Y = 120 at 12 px, where it falls 34 levels in a pixel
## against the 30 section 12 allows. A bleed strip half again as wide puts the crossing back
## out where the fall is gentle (23.8) without widening the white core at all.
@export_range(0.0, 20.0, 0.1) var halo_width: float = _default(&"halo_width", 6.0)
## Very wide, very faint wash of light around the main channel only, so the air around the bolt
## reads as lit even where the renderer has no glow (Compatibility, or glow switched off).
@export_range(0.0, 1.0, 0.01) var air_glow: float = _default(&"air_glow", 0.5)
## Short discharges that crawl outward over the struck surface from the point of impact.
## 0 switches them off. They are drawn into the same ribbon mesh, so they cost no extra draw
## call, but they do roughly double the channel's vertex count. Off for a plain bolt, which is
## usually fired between two points in mid-air; ArcfluxSkyStrike3D turns them on.
@export_range(0, 24) var ground_arcs: int = _default(&"ground_arcs", 0)

@export_group("Timing")
## Time for the leader to reach the end point.
@export_range(0.0, 0.5, 0.001) var leader_time: float = _default(&"leader_time", 0.045)
## Advance the leader in discrete jumps like a real stepped leader.
@export var stepped_leader: bool = _default(&"stepped_leader", false)
## Number of extra return strokes after the first flash.
@export_range(0, 8) var restrikes: int = _default(&"restrikes", 2)
## Window in which the return strokes happen.
@export_range(0.02, 2.0, 0.01) var flicker_time: float = _default(&"flicker_time", 0.28)
## Time the channel keeps glowing after the last stroke.
@export_range(0.0, 3.0, 0.01) var afterglow: float = _default(&"afterglow", 0.45)
## How fast side branches fade compared to the main channel.
## Step 1e lowered the default from 7.0: at 7 a branch had lost half its light 0.1 s after the
## leader landed, so by the frame the flash peaks the branches were already going.
@export_range(0.0, 40.0, 0.1) var branch_decay: float = 4.0

@export_group("Extras")
@export var impact_flare: bool = true
@export_range(0.0, 8.0, 0.01) var impact_flare_size: float = _default(&"impact_flare_size", 2.2)
@export var source_flare: bool = true
@export_range(0, 128) var impact_sparks: int = _default(&"impact_sparks", 18)
## Where the light sits along the channel (0 = source, 1 = end).
@export_range(0.0, 1.0, 0.01) var light_position: float = _default(&"light_position", 0.85)

@export_tool_button("Strike", "Play") var strike_button: Callable = _preview_strike

var _ribbon: MeshInstance3D
var _mat: ShaderMaterial
var _flare_end: MeshInstance3D
var _flare_start: MeshInstance3D
var _light: OmniLight3D
var _sparks: ArcfluxSparks
var _shape: ArcfluxPath.Shape = ArcfluxPath.Shape.new()
var _builder: ArcfluxRibbon = ArcfluxRibbon.new()
var _strands: Array[ArcfluxPath.Strand] = []
var _ground: Array[ArcfluxPath.Strand] = []
var _from: Vector3
var _to: Vector3
var _normal: Vector3 = Vector3.UP
var _sparks_pending: bool = false
var _age: float = -1.0
var _stroke_times: PackedFloat32Array = PackedFloat32Array()
var _stroke_amps: PackedFloat32Array = PackedFloat32Array()
var _next_stroke: int = 0
var _repeat_timer: float = 0.0
var _wait: float = 1.0
var _looping: bool = false
var _phase: float = 0.0


## The ribbon's Gaussian core only blows out to white where it carries several times the
## display's white point, and core_energy belongs to the palette (so presets own it). The flash
## therefore drives core_gain past 1 instead. Tuned so the white thread of the step 1c probe
## shot measures 3-7 px across - see log/step_renew_1c.md.
const CORE_FLASH_GAIN: float = 3.0
## The coloured bleed is carried by the wide halo strip, not by the channel strip (whose own
## falloff has to stop at its outer edge). The strip therefore has to pick the profile up at
## about the brightness the channel has already fallen to, or the join shows as a step across
## the cross-section - the criterion asks for 10 levels per pixel at most.
const HALO_BLEED_GAIN: float = 2.5
## Points the wide air-glow strip is resampled down to, whatever the channel's own count.
const AIR_GLOW_POINTS: int = 20
## Strands shorter than this many points get no bleed layer of their own.
const HALO_MIN_POINTS: int = 7
## Crawling ground arcs are thin compared with the channel that fed them.
const GROUND_ARC_WIDTH: float = 0.35
## Step 1e, E3: a crawling arc is a Lichtenberg figure, not a crack. It leaves the strike at
## full width and ends at a tenth of it, it is between these lengths (times world scale) so it
## can never run off the far side of the frame, it kinks every segment_length = L / KINK_STEPS,
## and it forks on the way out. At step 1d it was a 0.5-1.8 m unscaled run of near-constant
## width - three of them crossed the whole of camera B and the burn they left read as a crack
## in the floor.
const GROUND_ARC_END_WIDTH: float = 0.10
const GROUND_ARC_LEN_MIN: float = 0.58
const GROUND_ARC_LEN_MAX: float = 0.95
const GROUND_ARC_KINK_STEPS: float = 26.0
## Brightness at the tip of a crawling arc, as a fraction of its root.
const GROUND_ARC_TIP_BRIGHT: float = 0.2


func _class_defaults() -> Dictionary:
	return {
		&"light_energy": 6.0,
		&"light_range": 9.0,
	}


func _build() -> void:
	_ribbon = make_ribbon()
	_mat = _ribbon.material_override as ShaderMaterial
	_flare_end = make_flare(impact_flare_size)
	_flare_start = make_flare(impact_flare_size * 0.45)
	_light = make_light()
	_sparks = ArcfluxSparks.new(make_ribbon(RIBBON_SHADER, true))
	var sm: ShaderMaterial = _sparks.mesh_instance.material_override as ShaderMaterial
	sm.set_shader_parameter("core_ratio", 0.35)
	sm.set_shader_parameter("crackle", 0.0)
	_mat.set_shader_parameter("intensity", 0.0)


## Fires a new strike between two global positions. normal is the surface normal at the
## impact point, in global space; it is the plane the ground arcs crawl over.
func strike(from: Vector3, to: Vector3, normal: Vector3 = Vector3.UP) -> void:
	if not is_inside_tree():
		return
	_from = to_local(from)
	_to = to_local(to)
	var n: Vector3 = global_basis.inverse() * normal
	_normal = n.normalized() if n.length_squared() > 1e-10 else Vector3.UP
	_repeat_timer = 0.0
	_wait = maxf(interval, 0.05) * (1.0 + rng.randf_range(-interval_jitter, interval_jitter))
	_begin()


## Strikes toward the target, or toward end_point when no target is set.
func play() -> void:
	_looping = not one_shot or Engine.is_editor_hint()
	_repeat_timer = 0.0
	_fire_default()
	set_process(true)


func stop() -> void:
	_looping = false


func _start_preview() -> void:
	play()


func _preview_strike() -> void:
	play()


func is_active() -> bool:
	return _age >= 0.0


func total_time() -> float:
	return leader_time + flicker_time + afterglow


## Virtual: the strike used by play() and by repeating bolts.
func _fire_default() -> void:
	strike(global_position, _default_end())


func _default_end() -> Vector3:
	if target and target.is_inside_tree():
		return target.global_position
	return to_global(end_point)


func _begin() -> void:
	_shape.segment_length = segment_length
	_shape.chaos = chaos
	_shape.branches = branches
	_shape.branch_length = branch_length
	_shape.branch_angle = deg_to_rad(branch_angle)
	_shape.branch_depth = branch_depth
	_shape.end_width = end_width
	_shape.bow = bow
	_shape.bow_direction = Vector3.UP
	_strands = ArcfluxPath.build(_from, _to, _shape, rng)
	_build_ground_arcs()
	_rebuild_mesh()
	_age = 0.0
	_phase = rng.randf() * 100.0
	_stroke_times = PackedFloat32Array([leader_time])
	_stroke_amps = PackedFloat32Array([1.0])
	for i in restrikes:
		var t: float = leader_time + flicker_time * (float(i + 1) / float(restrikes + 1)) * rng.randf_range(0.7, 1.15)
		_stroke_times.append(t)
		_stroke_amps.append(rng.randf_range(0.45, 0.85) * pow(0.85, float(i)))
	_next_stroke = 1
	_flare_end.position = _to
	_flare_start.position = _from
	_light.position = _light_local_position()
	_on_strike_begin()
	# Sparks belong to the return stroke, not to the leader. Thrown at _begin() they lit the
	# frames the leader is supposed to own, and the criterion asks the first return stroke to
	# be at least three times as bright as the leader - see log/step_renew_1c.md.
	_sparks_pending = impact_sparks > 0
	_on_stroke_begin(0)
	set_process(true)


func _emit_sparks() -> void:
	var s: float = world_scale()
	var dir: Vector3 = (_from - _to).normalized()
	_sparks.floor_y = to_global(_to).y - 0.02 * s
	_sparks.gravity = 9.8 * s
	_sparks.emit(impact_sparks, to_global(_to), global_basis * dir, 1.3, 2.5 * s, 7.0 * s, 0.25, 0.7, rng)


## Virtual: where the pulse light sits, in local space. Subclasses that strike a surface put it
## just above the impact point instead of on the channel.
func _light_local_position() -> Vector3:
	return _from.lerp(_to, light_position)


## The surface normal of the current strike, in local space.
func strike_normal() -> Vector3:
	return _normal


## Virtual: called when a new strike starts, after the channel is built.
func _on_strike_begin() -> void:
	pass


## Virtual: called every frame while the strike is active, with the flash envelope.
func _on_strike_tick(_env: float, _delta: float) -> void:
	pass


## Virtual: called when each stroke (0 = the leader's own stroke) starts, after the channel and
## the ground arcs for that stroke have been built.
func _on_stroke_begin(_index: int) -> void:
	pass


## The discharges crawling over the struck surface, in local space. Subclasses use them to lay
## the burn mark down along the same points.
func ground_strands() -> Array[ArcfluxPath.Strand]:
	return _ground


## Short arcs crawling away from the impact point inside the struck surface. They are rebuilt
## for every stroke, so each flash throws its charge a different way.
func _build_ground_arcs() -> void:
	_ground.clear()
	if ground_arcs <= 0:
		return
	var n: Vector3 = _normal.normalized() if _normal.length_squared() > 1e-10 else Vector3.UP
	var sh: ArcfluxPath.Shape = ArcfluxPath.Shape.new()
	# plane_normal keeps every displacement and every branch inside the surface, so an arc can
	# never lift off the floor or dig under it.
	sh.plane_normal = n
	sh.natural = true
	sh.twigs = false
	sh.chaos = maxf(chaos, 0.12) * 1.5
	# Two forks per arc rather than one: a single fork reads as a bent line, two read as a tree.
	sh.branches = 2.0
	sh.branch_depth = 1
	sh.branch_length = 0.45
	sh.branch_angle = deg_to_rad(40.0)
	sh.end_width = GROUND_ARC_END_WIDTH
	sh.max_points = 192
	var helper: Vector3 = Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD
	var u: Vector3 = n.cross(helper).normalized()
	var v: Vector3 = n.cross(u).normalized()
	var base_ang: float = rng.randf() * TAU
	for i in ground_arcs:
		var ang: float = base_ang + TAU * (float(i) + rng.randf_range(-0.32, 0.32)) / float(ground_arcs)
		var dir: Vector3 = (u * cos(ang) + v * sin(ang)).normalized()
		var length: float = rng.randf_range(GROUND_ARC_LEN_MIN, GROUND_ARC_LEN_MAX)
		sh.segment_length = maxf(length / GROUND_ARC_KINK_STEPS, 0.02)
		# Started a little out from the impact point: arcs sharing one vertex read as a drawn
		# asterisk, and the burn they leave would be a single blob instead of separate streaks.
		var start: Vector3 = _to + dir * rng.randf_range(0.08, 0.24)
		var arcs: Array[ArcfluxPath.Strand] = ArcfluxPath.build(start, start + dir * length, sh, rng)
		for k in arcs.size():
			var st: ArcfluxPath.Strand = arcs[k]
			st.level = 1
			st.brightness = 0.6 if k == 0 else 0.34
			var m: int = st.points.size()
			var has_heat: bool = st.heat.size() == m
			st.bright.resize(m)
			for j in m:
				# reveal 1 everywhere: the arcs stay hidden while the leader is on its way down
				# (the shader's head term) and appear whole with the first return stroke.
				st.reveal[j] = 1.0
				# Dim toward the tip as well as narrow toward it, or the thin end still reads
				# as a lit wire laid on the floor rather than as charge running out.
				var t: float = float(j) / float(maxi(m - 1, 1))
				st.bright[j] = lerpf(1.0, GROUND_ARC_TIP_BRIGHT, t) 						* (1.0 + 0.6 * (st.heat[j] if has_heat else 0.0))
			_ground.append(st)


func _rebuild_mesh() -> void:
	_builder.clear()
	for st in _strands:
		_builder.add_strand(st, width)
		# Step 1e: twigs and depth-2 branches get a bleed as well (section 12 asks every branch
		# for one). Without it they were bare white hairs with a hard edge, which is what made
		# the branches read as scratched-on lines rather than as discharges. Strands under
		# HALO_MIN_POINTS points are skipped: they are a few centimetres long, their bleed is
		# invisible, and smoothing and re-striping each of them is what pushed strike() past
		# the 2 ms of section 10.
		if halo_width > 0.0 and st.level <= 2 and st.points.size() >= HALO_MIN_POINTS:
			_add_halo(st)
		if air_glow > 0.0 and st.level == 0:
			_add_air_glow(st)
	for st in _ground:
		_builder.add_strand(st, width * GROUND_ARC_WIDTH)
		if halo_width > 0.0 and st.points.size() >= HALO_MIN_POINTS:
			_builder.add_strand(st, width * GROUND_ARC_WIDTH * halo_width * 0.6, HALO_BLEED_GAIN, true)
	_builder.commit(_ribbon.mesh as ArrayMesh)
	_ribbon.extra_cull_margin = _builder.max_width


func _add_halo(st: ArcfluxPath.Strand) -> void:
	# Barely smoothed: the natural channel turns hard corners, and a halo built from a heavily
	# box-filtered copy (radius 4, every other point - what the even wire used) drifts several
	# pixels off the channel at every corner. The glow then sits beside the bolt rather than on
	# it, which shows as a gradual rise on one flank and a cliff on the other. add_polyline
	# already widens the strip through a corner, so the fins this smoothing used to hide no
	# longer appear.
	var soft: PackedVector3Array = ArcfluxPath.smoothed(st.points, 2, 1)
	var m: int = soft.size()
	var hw: PackedFloat32Array = PackedFloat32Array()
	var hr: PackedFloat32Array = PackedFloat32Array()
	hw.resize(m)
	hr.resize(m)
	var last: int = st.points.size() - 1
	for i in m:
		var src: int = mini(int(round(float(i) / float(m - 1) * float(last))), last)
		hw[i] = st.widths[src]
		hr[i] = st.reveal[src]
	# Branch halos stay narrower than the trunk's, or a branch reads as thick as the channel it
	# came off. Step 1e narrows them again (0.6 -> 0.45 at depth 1, 0.3 deeper): at 0.6 the strip
	# around a 2 m branch was a metre wide and, seen nearly edge-on, read as a pale flat sheet
	# fanning off the trunk rather than as light around a branch.
	var hscale: float = 1.0
	if st.level == 1:
		hscale = 0.45
	elif st.level >= 2:
		hscale = 0.3
	var hwidth: float = width * halo_width * hscale
	_builder.add_polyline(soft, hw, hr, hwidth, st.level, st.brightness * HALO_BLEED_GAIN, 1.0, PackedFloat32Array(), hwidth * 0.5)


## One more halo strip, 16x the channel width at 6% strength: too faint to read as a tube, wide
## enough to lift the air around the trunk without relying on the renderer's glow.
func _add_air_glow(st: ArcfluxPath.Strand) -> void:
	# Resampled down to about AIR_GLOW_POINTS points and box-filtered over the same span. The
	# strip is seven channel-widths to each side, so wherever the trunk turns a corner tighter
	# than that the two sides of the strip cross and the overlap shows as a pale straight-edged
	# triangle fanning off the bolt - which is exactly what step 1e's sharper corners produced
	# at the old radius 2 / every other point. Smoothed this hard the strip no longer has a
	# corner to fold at, and at this width its drift from the channel cannot be seen.
	var step: int = maxi(1, int(round(float(st.points.size()) / float(AIR_GLOW_POINTS))))
	var soft: PackedVector3Array = ArcfluxPath.smoothed(st.points, maxi(step, 3), step)
	var w: float = width * 16.0
	_builder.add_polyline(soft, PackedFloat32Array(), PackedFloat32Array(), w, st.level, 0.06 * air_glow, 1.0, PackedFloat32Array(), w * 0.5)


## Small sideways shift of the existing channel, used between return strokes.
func _jitter(amount: float) -> void:
	for st in _strands:
		var n: int = st.points.size()
		for i in range(1, n - 1):
			st.points[i] += Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * amount
	_rebuild_mesh()


func _envelope(t: float) -> float:
	var e: float = 0.0
	if t < leader_time:
		# The leader is a faint thread with a bright tip (the shader's own `tip` term), not a
		# lit channel: the first return stroke has to read as several times brighter.
		e = 0.05
	for i in _stroke_times.size():
		var dt: float = t - _stroke_times[i]
		if dt >= 0.0:
			e = maxf(e, _stroke_amps[i] * exp(-maxf(dt - 0.03, 0.0) * 9.0))
	var glow_t: float = t - leader_time
	var tail: float = 0.0
	if glow_t >= 0.0:
		var end_t: float = flicker_time + afterglow
		tail = 0.3 * (1.0 - smoothstep(0.0, maxf(end_t, 0.001), glow_t))
	return maxf(e, tail)


func _tick(delta: float) -> void:
	var sparks_alive: bool = false
	if _sparks.count() > 0:
		sparks_alive = _sparks.update(delta, world_scale())
	if _age >= 0.0:
		_age += delta
		_phase += delta * 28.0
		if _next_stroke < _stroke_times.size() and _age >= _stroke_times[_next_stroke]:
			_next_stroke += 1
			_build_ground_arcs()
			_jitter(segment_length * 0.08)
			_on_stroke_begin(_next_stroke - 1)
		if _sparks_pending and _age >= leader_time:
			_sparks_pending = false
			_emit_sparks()
		var env: float = _envelope(_age)
		var reveal: float = _age / maxf(leader_time, 0.0001) if _age < leader_time else 2.0
		if stepped_leader and reveal < 1.0:
			reveal = (floor(reveal * 7.0) + 1.0) / 7.0 * 0.98
		var post: float = maxf(_age - leader_time, 0.0)
		var core: float = clampf(env * 1.6, 0.0, 1.0) * CORE_FLASH_GAIN
		_mat.set_shader_parameter("intensity", env * intensity * 1.4)
		_mat.set_shader_parameter("core_gain", core)
		_mat.set_shader_parameter("reveal", reveal)
		_mat.set_shader_parameter("phase", _phase)
		_mat.set_shader_parameter("branch_intensity", exp(-post * branch_decay))
		_mat.set_shader_parameter("width_scale", lerpf(0.55, 1.0, clampf(env * 1.5, 0.0, 1.0)))
		var fm_end: ShaderMaterial = _flare_end.material_override as ShaderMaterial
		var fm_start: ShaderMaterial = _flare_start.material_override as ShaderMaterial
		var flash: float = env if _age >= leader_time else 0.0
		fm_end.set_shader_parameter("intensity", flash * intensity * (1.0 if impact_flare else 0.0))
		fm_end.set_shader_parameter("size", impact_flare_size * (0.6 + 0.5 * flash))
		# Both flares belong to the return stroke, not to the leader: while the leader is on
		# its way the channel is a faint thread (envelope 0.05) and a lit flare at the source
		# is the one thing that still gave the leader frames a flash of their own. See the
		# "first return stroke at least three times the leader" criterion in section 12.
		fm_start.set_shader_parameter("intensity", flash * intensity * 0.8 * (1.0 if source_flare else 0.0))
		drive_light(_light, env)
		_on_strike_tick(env, delta)
		if _age >= total_time():
			_age = -1.0
			_mat.set_shader_parameter("intensity", 0.0)
			fm_end.set_shader_parameter("intensity", 0.0)
			fm_start.set_shader_parameter("intensity", 0.0)
			drive_light(_light, 0.0)
			_ground.clear()
			_builder.clear()
			_builder.commit(_ribbon.mesh as ArrayMesh)
			_finish()
	if _looping:
		_repeat_timer += delta
		if _repeat_timer >= _wait:
			_fire_default()
	elif _age < 0.0 and not sparks_alive:
		if free_on_finish and not Engine.is_editor_hint() and _can_free():
			queue_free()
		else:
			set_process(false)


## Virtual: subclasses with lingering parts return false until those are done.
func _can_free() -> bool:
	return true
