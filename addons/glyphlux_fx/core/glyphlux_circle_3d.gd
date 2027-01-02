@tool
@icon("res://addons/glyphlux_fx/icons/effect.svg")
class_name GlyphluxCircle3D
extends GlyphluxEffect3D
## A magic circle on the floor (its origin on the floor, +Y up). Style SUMMON:
## outer double ring with ticks, a turning band of procedural glyphs, an inner ring, a
## pentagram drawn stroke by stroke and a small counter-turning glyph ring - and the floor
## inside goes dark and smoky so the violet lines read in daylight (concept 01).
##
##   var circle := GlyphluxCircle3D.new()
##   circle.school = Glyphlux.School.DARK
##   floor_point.add_child(circle)
##   circle.draw_in(0.8)
##   circle.charge(1.5)
##   circle.release()
##
## ARCANE draws a hexagram instead of the pentagram. Style WARD is one circle standing upright
## a radius above the origin, facing +Z: a shield or a portal. One flat quad, no texture. The
## full pack adds a column of light that rises out of the circle and three circles stacked in
## space.
## The lines burn past 1.0 at their core (a WorldEnvironment glow blooms them), an
## OmniLight3D over the middle lights the floor and whoever stands on it, motes rise off the
## rings (more as it charges) and release() throws sparks up out of it.

const _SHADER: String = "res://addons/glyphlux_fx/shaders/glyphlux_circle.gdshader"

enum Style { SUMMON, WARD }

const _WARD: Array[Array] = [[Vector3(0.0, 1.0, 0.0), Vector3(90.0, 0.0, 0.0), 1.0, 1.0]]
## SUMMON: one circle on the floor: [position, rotation in degrees, radius fraction, spin x].
const _FLOOR: Array[Array] = [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.0), 1.0, 1.0]]

signal drawn()
signal released()

@export var style: Style = Style.SUMMON:
	set(value):
		var changed: bool = value != style
		style = value
		if changed:
			_rebuild_queued = true
## Radius in metres.
@export_range(0.2, 10.0, 0.01) var radius: float = 1.2:
	set(value):
		radius = value
		_rebuild_queued = true
## Line width in metres (not scaled with the radius).
@export_range(0.004, 0.1, 0.001) var line_width_m: float = 0.022
## Halo past each line, in metres.
@export_range(0.0, 0.3, 0.005) var halo_width_m: float = 0.07
## How dark the floor inside the circle goes, 0..1.
@export_range(0.0, 1.0, 0.01) var ground_dark: float = 0.45
## Radians per second the glyph band turns (the inner ring turns the other way, faster).
@export_range(-3.0, 3.0, 0.01) var spin_speed: float = 0.35
## Brightness on top of the palette.
@export_range(0.1, 2.0, 0.01) var brightness: float = 0.9
## Step 7b (user 10/22: show where the magic comes from): the floor circle opens this many metres
## up - at the caster's hand - small, and settles onto the floor as draw_in() draws it, so it
## reads as cast down from the hand. 0 = it opens on the floor (the step 3 look).
@export_range(0.0, 3.0, 0.01) var drop_from: float = 0.0
## Seconds the circle takes to come down from `drop_from` (from draw_in()).
@export_range(0.05, 2.0, 0.01) var drop_time: float = 0.45

var _clock: float = 0.0
var _draw_t0: float = -1.0
var _draw_len: float = 0.8
var _charge_t0: float = -1.0
var _charge_len: float = 1.5
var _release_t0: float = -1.0
var _drawn_sent: bool = false
var _spin_k: Array[float] = []
var _motes_mat: ShaderMaterial
var _burst_mat: ShaderMaterial
var _smoke_mat: ShaderMaterial
var _light: OmniLight3D
var _burst_t0: float = -1.0


## Draws the circle in over `seconds`, element by element.
func draw_in(seconds: float = 0.8) -> void:
	_draw_t0 = _clock
	_draw_len = maxf(seconds, 0.01)
	_release_t0 = -1.0
	_drawn_sent = false


## Brightens and quickens over `seconds` (call after draw_in, or alone to draw it at once).
func charge(seconds: float = 1.5) -> void:
	if _draw_t0 < 0.0:
		_draw_t0 = _clock - _draw_len
	_charge_t0 = _clock
	_charge_len = maxf(seconds, 0.01)


## trigger(): draws in and charges.
func trigger() -> void:
	draw_in(0.8)
	charge(1.5)


## A burst of light, then the circle fades out.
func release() -> void:
	if _draw_t0 < 0.0:
		_draw_t0 = _clock - _draw_len
	_release_t0 = _clock
	_burst_t0 = _clock


## 0..1, how far draw_in() has got.
func get_draw_progress() -> float:
	if _draw_t0 < 0.0:
		return 0.0
	return clampf((_clock - _draw_t0) / _draw_len, 0.0, 1.0)


func _build() -> void:
	_teardown()
	_spin_k.clear()
	var rings: Array[Array] = _FLOOR
	if style == Style.WARD:
		rings = _WARD
	for i in rings.size():
		var cfg: Array = rings[i]
		var frac: float = cfg[2]
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "GlyphluxCircle" if i == 0 else "GlyphluxCircle%d" % i
		mi.mesh = GlyphluxMeshes.ground_quad(radius * frac * 1.02 + halo_width_m + 0.05)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# 1.2 cm up: above an Aura3D's floor stain (1 cm) and clear of the floor's depth.
		var at: Vector3 = cfg[0]
		mi.position = at * radius + Vector3(0.0, 0.012, 0.0)
		var rot: Vector3 = cfg[1]
		mi.rotation_degrees = rot
		var mat: ShaderMaterial = _make_material(_SHADER)
		mat.set_meta(&"radius_frac", frac)
		mat.set_meta(&"floor", i == 0 and style != Style.WARD)
		mi.material_override = mat
		add_child(mi)
		_layers.append(mi)
		var sk: float = cfg[3]
		_spin_k.append(sk)
	var q: float = quality_factor()
	var floor_on: bool = style != Style.WARD
	_motes_mat = _add_particles("GlyphluxCircleMotes", GlyphluxMeshes.puffs(maxi(int(roundf(70.0 * q)), 8), _effective_seed + 3), 2, false, radius * 2.0 + 4.0)
	if school == Glyphlux.School.DARK and floor_on:
		_smoke_mat = _add_particles("GlyphluxCircleSmoke", GlyphluxMeshes.puffs(maxi(int(roundf(22.0 * q)), 4), _effective_seed + 5), 0, false, radius * 2.0 + 4.0)
	_burst_mat = _add_particles("GlyphluxCircleBurst", GlyphluxMeshes.puffs(maxi(int(roundf(60.0 * q)), 8), _effective_seed + 7), 3, false, radius * 2.0 + 6.0)
	_light = _make_light()
	if Engine.is_editor_hint():
		_draw_t0 = -100.0
	_built = true
	_palette_dirty = true
	_apply_palette()
	_push_uniforms()


func _process(delta: float) -> void:
	super._process(delta)
	if not _built:
		return
	_clock += delta
	if not _drawn_sent and _draw_t0 >= 0.0 and get_draw_progress() >= 1.0:
		_drawn_sent = true
		drawn.emit()
	if _release_t0 >= 0.0 and _clock - _release_t0 >= 1.0:
		_release_t0 = -1.0
		_draw_t0 = -1.0
		_charge_t0 = -1.0
		released.emit()
	_push_uniforms()


func reset() -> void:
	super.reset()
	_draw_t0 = -1.0
	_charge_t0 = -1.0
	_release_t0 = -1.0
	_burst_t0 = -1.0
	_drawn_sent = false
	_motes_mat = null
	_burst_mat = null
	_smoke_mat = null
	_light = null


func _push_uniforms() -> void:
	_push_drop()
	var dt: float = 1.0 if _draw_t0 < -50.0 else get_draw_progress()
	var ch: float = 0.0
	if _charge_t0 >= 0.0:
		ch = clampf((_clock - _charge_t0) / _charge_len, 0.0, 1.0)
	var fl: float = 0.0
	var fd: float = 1.0
	if _release_t0 >= 0.0:
		var k: float = clampf((_clock - _release_t0) / 1.0, 0.0, 1.0)
		fl = exp(-k * 6.0)
		fd = 1.0 - smoothstep(0.2, 1.0, k)
	_push_parts(dt, ch, fl, fd)
	var ci: int = 0
	for mat: ShaderMaterial in _materials:
		if mat == null or (mat.shader and mat.shader.resource_path == _PARTICLE_SHADER):
			continue
		var frac: float = 1.0
		var fv: Variant = mat.get_meta(&"radius_frac", 1.0)
		if fv is float:
			frac = fv
		var on_floor: bool = mat.get_meta(&"floor", true) == true
		var sk: float = _spin_k[ci] if ci < _spin_k.size() else 1.0
		ci += 1
		mat.set_shader_parameter("sg_time", _clock)
		mat.set_shader_parameter("radius", radius * frac)
		mat.set_shader_parameter("star_n", 6 if school == Glyphlux.School.ARCANE else 5)
		mat.set_shader_parameter("line_w", line_width_m)
		mat.set_shader_parameter("halo_w", halo_width_m)
		mat.set_shader_parameter("draw_t", dt)
		mat.set_shader_parameter("charge", ch)
		mat.set_shader_parameter("flash", fl)
		mat.set_shader_parameter("fade", fd)
		mat.set_shader_parameter("spin", _clock * spin_speed * sk)
		# Only the circle on the floor darkens what is behind it; a floating one is just lines.
		# HOLY lays no floor tint: its cream tint filled the circle like a sticker (blind m14 item 6).
		mat.set_shader_parameter("ground_dark", ground_dark if (on_floor and school != Glyphlux.School.HOLY) else 0.0)
		mat.set_shader_parameter("pattern_seed", float(_effective_seed % 997) * 0.37)
		# Lines on a darkened floor are half additive, like the Mark3D veins (NOTES.md 3 note).
		mat.set_shader_parameter("glow_gain", Glyphlux.renderer_gain_opaque() * brightness)
		mat.set_shader_parameter("hdr", 1.3 + 0.4 * ch)


## Floor plate position / size for drop_from (step 7b). The plate opens at 30 % size at hand
## height and eases down (1 - (1 - t)^3) as it grows.
func _push_drop() -> void:
	if _layers.is_empty() or style == Style.WARD:
		return
	var plate: Node3D = _layers[0] as Node3D
	if plate == null:
		return
	var k: float = 1.0
	if drop_from > 0.0 and _draw_t0 >= 0.0:
		var t: float = clampf((_clock - _draw_t0) / maxf(drop_time, 0.01), 0.0, 1.0)
		k = 1.0 - pow(1.0 - t, 3.0)
	plate.position.y = 0.012 + drop_from * (1.0 - k)
	var s: float = lerpf(0.3, 1.0, k)
	plate.scale = Vector3(s, 1.0, s)


func _push_parts(dt: float, ch: float, fl: float, fd: float) -> void:
	var gain: float = Glyphlux.renderer_gain() * brightness
	var on: float = 0.0
	if _draw_t0 >= 0.0 or _draw_t0 < -50.0:
		on = dt * fd
	var dark: bool = school == Glyphlux.School.DARK
	var holy: bool = school == Glyphlux.School.HOLY
	var ward: bool = style == Style.WARD
	var ward_basis: Vector3 = Vector3(0.0, radius, 0.0)
	if _motes_mat:
		var m: ShaderMaterial = _motes_mat
		m.set_shader_parameter("sg_time", _clock)
		m.set_shader_parameter("mode", 0)
		m.set_shader_parameter("kind", 1)
		m.set_shader_parameter("shape", 2)
		m.set_shader_parameter("level", clampf(on * (0.35 + 0.65 * ch), 0.0, 1.0))
		m.set_shader_parameter("glow_gain", gain)
		m.set_shader_parameter("origin", ward_basis if ward else Vector3(0.0, 0.03, 0.0))
		m.set_shader_parameter("shape_r", radius * 1.0)
		m.set_shader_parameter("shape_inner", radius * (0.3 if holy else 0.75))
		m.set_shader_parameter("shape_h", 0.0)
		m.set_shader_parameter("dir_mode", 0)
		m.set_shader_parameter("emit_dir", Vector3(0.0, 0.0, 1.0) if ward else Vector3.UP)
		m.set_shader_parameter("spread", 0.25)
		m.set_shader_parameter("life_min", 0.9)
		m.set_shader_parameter("life_max", 2.0)
		m.set_shader_parameter("speed_min", 0.3)
		m.set_shader_parameter("speed_max", 1.2 if holy else 0.8)
		m.set_shader_parameter("drag", 0.8)
		m.set_shader_parameter("gravity", -0.4 if holy else -0.15)
		m.set_shader_parameter("turbulence", 0.15)
		m.set_shader_parameter("swirl", 0.6 * signf(spin_speed) if absf(spin_speed) > 0.001 else 0.0)
		m.set_shader_parameter("size_start", 0.035)
		m.set_shader_parameter("size_end", 0.012)
		m.set_shader_parameter("fade_in", 0.1)
		m.set_shader_parameter("fade_out", 0.5)
		m.set_shader_parameter("twinkle", 0.6)
		m.set_shader_parameter("cover", 0.08)
		m.set_shader_parameter("hdr", 2.0)
	if _smoke_mat:
		var m: ShaderMaterial = _smoke_mat
		m.set_shader_parameter("sg_time", _clock)
		m.set_shader_parameter("mode", 0)
		m.set_shader_parameter("kind", 3)
		m.set_shader_parameter("shape", 2)
		m.set_shader_parameter("level", clampf(on, 0.0, 1.0))
		m.set_shader_parameter("glow_gain", gain)
		m.set_shader_parameter("origin", Vector3(0.0, 0.12, 0.0))
		m.set_shader_parameter("shape_r", radius * 0.95)
		m.set_shader_parameter("shape_inner", radius * 0.6)
		m.set_shader_parameter("shape_h", 0.05)
		m.set_shader_parameter("dir_mode", 2)
		m.set_shader_parameter("spread", 0.4)
		m.set_shader_parameter("life_min", 2.2)
		m.set_shader_parameter("life_max", 3.8)
		m.set_shader_parameter("speed_min", 0.03)
		m.set_shader_parameter("speed_max", 0.12)
		m.set_shader_parameter("drag", 0.6)
		m.set_shader_parameter("gravity", -0.04)
		m.set_shader_parameter("turbulence", 0.08)
		m.set_shader_parameter("swirl", 0.25)
		m.set_shader_parameter("size_start", 0.3 * radius)
		m.set_shader_parameter("size_end", 0.55 * radius)
		m.set_shader_parameter("fade_in", 0.3)
		m.set_shader_parameter("fade_out", 0.45)
		m.set_shader_parameter("smoke_opacity", 0.32 * (0.8 if Glyphlux.renderer_gain() > 1.0 else 1.0))
		# Dark smoke lit violet from the lines underneath only (blind m14 items 3 / 7).
		m.set_shader_parameter("smoke_glow", 0.08)
		m.set_shader_parameter("smoke_col", Color(0.04, 0.02, 0.063))
	if _burst_mat:
		var m: ShaderMaterial = _burst_mat
		var bage: float = _clock - _burst_t0 if _burst_t0 >= 0.0 else -1.0
		m.set_shader_parameter("sg_time", _clock)
		m.set_shader_parameter("mode", 1)
		m.set_shader_parameter("kind", 0)
		m.set_shader_parameter("shape", 2)
		m.set_shader_parameter("age", bage if bage < 2.0 else -1.0)
		m.set_shader_parameter("glow_gain", gain)
		m.set_shader_parameter("origin", ward_basis if ward else Vector3(0.0, 0.05, 0.0))
		m.set_shader_parameter("shape_r", radius * 0.95)
		m.set_shader_parameter("shape_inner", radius * 0.2)
		m.set_shader_parameter("shape_h", 0.0)
		m.set_shader_parameter("dir_mode", 0)
		m.set_shader_parameter("emit_dir", Vector3(0.0, 0.0, 1.0) if ward else Vector3.UP)
		m.set_shader_parameter("spread", 0.35)
		m.set_shader_parameter("life_min", 0.35)
		m.set_shader_parameter("life_max", 0.9)
		m.set_shader_parameter("delay_spread", 0.12)
		m.set_shader_parameter("speed_min", 2.0)
		m.set_shader_parameter("speed_max", 6.0)
		m.set_shader_parameter("drag", 2.2)
		m.set_shader_parameter("gravity", 1.5)
		m.set_shader_parameter("size_start", 0.025)
		m.set_shader_parameter("size_end", 0.012)
		m.set_shader_parameter("streak", 0.06)
		m.set_shader_parameter("hot_time", 0.35)
		m.set_shader_parameter("fade_in", 0.0)
		m.set_shader_parameter("fade_out", 0.5)
		m.set_shader_parameter("cover", 0.1)
		m.set_shader_parameter("hdr", 2.6)
	if _light:
		# Off the middle, toward the camera: whoever stands in the circle must not have the light
		# inside their body (step 7: a hot spot on the knight's hip).
		_light.position = (ward_basis + Vector3(0.0, 0.0, 0.4)) if ward else _toward_camera_local(radius * 0.55, 0.12)
		var pulse: float = 1.0 + (0.08 + 0.15 * ch) * sin(_clock * lerpf(3.0, 9.0, ch))
		# k45 (10/22, "white light off the centre lights the statue too much"): a floor circle
		# lights the floor and the feet, low and short, not the statue's shoulders (was 0.3 m up,
		# 1.0 + 1.6 x charge, reach 2.6 r + 1 m).
		var e: float = (0.6 + 1.0 * ch) * on * pulse + 3.0 * fl
		if dark:
			e *= 1.1
		_drive_light(_light, e, (radius * 1.4 + 0.5) if not ward else (radius * 2.6 + 1.0))


## A point `dist` metres from the origin on the floor, on the camera's side, `h` metres up
## (in this node's space).
func _toward_camera_local(dist: float, h: float) -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var d: Vector3 = Vector3.BACK
	if cam:
		d = global_basis.inverse() * (cam.global_position - global_position)
		d.y = 0.0
		d = d.normalized() if d.length_squared() > 0.0001 else Vector3.BACK
	return d * dist + Vector3(0.0, h, 0.0)


func _apply_palette() -> void:
	super._apply_palette()
	_push_uniforms()


func _class_defaults() -> Dictionary:
	return {
		&"style": Style.SUMMON,
		&"radius": 1.2,
		&"line_width_m": 0.022,
		&"halo_width_m": 0.07,
		&"ground_dark": 0.45,
		&"spin_speed": 0.35,
		&"brightness": 0.9,
	}
