class_name VulnaluxFlash3D
extends VulnaluxEffect3D
## The "you were hit" cue, in the world rather than on the screen: a short soft flash at the
## hit point with a light pulse, and - when you pass the body that was hit - a rim of light
## that flares over that body and falls back (drawn as its material_overlay, so it follows a
## skinned, walking character too). One node flashes as often as you like: eight flashes can
## overlap, any number of bodies can pulse at once, nothing is allocated per flash except the
## first pulse on a new body.
##
##   flash.flash(hit_point)                    # just the flash
##   flash.flash(hit_point, $Enemy/Body)       # and the body's rim pulse
##   flash.flash_body($Enemy)                  # only the body (every mesh under $Enemy)
##
## With body_fill above 0 (or blinks above 1) the body pulse is the classic hit flash instead of
## a rim: the whole body turns body_color for an instant and falls back, or blinks on and off
## (invincibility frames). It is drawn over the body's own material (material_overlay; an
## overlay the body already had is kept, drawn after the flash) and nothing of that material is
## changed, so it works on any mesh, skinned or not, in every renderer.

const _SH_FLASH: String = "res://addons/vulnalux_fx/shaders/vulnalux_flash.gdshader"
const _SH_RIM: String = "res://addons/vulnalux_fx/shaders/vulnalux_rim.gdshader"
const _SH_BODY: String = "res://addons/vulnalux_fx/shaders/vulnalux_hitflash.gdshader"
## Meshes in this group are never flashed (a weapon in the hand, a shadow blob).
const NO_FLASH_GROUP: StringName = &"vulnalux_no_flash"
## Compatibility blends in sRGB: a part-way body flash is lifted by this power there so it reads
## as bright as in Forward+ (measured on the white mannequin, free_hitflash_1029).
const COMPAT_BLEND_POW: float = 0.6
const SLOTS: int = 8

@export_group("Flash")
## The soft flash and its light at the hit point (flash()); flash_body() never draws it.
@export var spot_enabled: bool = true
## Flash size (half the quad), metres.
@export_range(0.02, 3.0, 0.01, "or_greater") var size_m: float = 0.45
@export_range(0.03, 0.6, 0.005) var life_seconds: float = 0.14
## Thin rays (0 = a soft round flash).
@export_range(0.0, 1.0, 0.01) var rays: float = 0.0
@export_group("Rim pulse")
@export var rim_enabled: bool = true
@export_range(0.05, 1.0, 0.01) var rim_seconds: float = 0.18
## Higher = a thinner rim.
@export_range(0.5, 8.0, 0.1) var rim_power: float = 2.2
@export_range(0.0, 4.0, 0.01) var rim_strength: float = 1.0
@export_group("Body flash")
## How much of the hit body takes body_color: 0 = the rim pulse only (above), 1 = the whole body
## turns body_color for an instant (the classic hit flash). rim_seconds is how long it lasts,
## rim_power / rim_strength how much brighter its rim is.
@export_range(0.0, 1.0, 0.01) var body_fill: float = 0.0
@export var body_color: Color = Color(1.0, 1.0, 1.0)
## The rim's colour in the body flash (the edge of the body, where it turns away from you).
@export var body_rim_color: Color = Color(1.0, 1.0, 1.0)
## Above 1 the flash is brighter than white in Forward+ / Mobile (HDR, it catches the glow);
## Compatibility shows it as plain body_color.
@export_range(0.0, 4.0, 0.01) var body_energy: float = 1.0
## Seconds the flash stays at full before it falls back (inside rim_seconds).
@export_range(0.0, 0.5, 0.005) var body_hold_seconds: float = 0.04
## 1 = one flash. More = the body blinks this many times over blink_seconds (invincibility
## frames after a hit); a new hit restarts the blinking.
@export_range(1, 40) var blinks: int = 1
@export_range(0.1, 6.0, 0.05, "or_greater") var blink_seconds: float = 1.0
## Part of each blink the flash is on (0.5 = on half the time).
@export_range(0.1, 0.9, 0.01) var blink_on: float = 0.5
@export_group("Light")
@export_range(0.0, 8.0, 0.01, "or_greater") var light_energy: float = 1.2
@export_range(0.1, 10.0, 0.1) var light_range_m: float = 3.0

var _slots: VulnaluxBurstSlots
var _mat: ShaderMaterial
var _light: OmniLight3D
var _t_flash: float = -100.0
var _flashes: int = 0
## instance id -> {"node": GeometryInstance3D, "mat": ShaderMaterial, "prev": Material, "t0": float}
var _rims: Dictionary = {}


func _ready() -> void:
	super._ready()
	_slots = VulnaluxBurstSlots.new(SLOTS)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "VulnaluxFlashQuads"
	mi.mesh = VulnaluxMeshes.batch(SLOTS, _effective_seed)
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-500.0, -500.0, -500.0), Vector3(1000.0, 1000.0, 1000.0))
	_mat = _make_material(_SH_FLASH)
	_mat.set_shader_parameter("seed", float(_effective_seed % 83) * 0.61)
	_mat.set_shader_parameter("core_w", 0.06)
	mi.material_override = _mat
	add_child(mi, false, Node.INTERNAL_MODE_BACK)
	mi.global_transform = Transform3D.IDENTITY
	_light = _make_light()
	if _light:
		_light.top_level = true
	_slots.push(_mat)


## Flashes at `world_point`; with `target` (the body that was hit), its rim pulses too.
## Returns the flash's slot.
func flash(world_point: Vector3, target: GeometryInstance3D = null, strength: float = 1.0) -> int:
	if _slots == null:
		return -1
	var s: float = clampf(strength, 0.2, 2.0)
	if not spot_enabled:
		if rim_enabled and target != null and is_instance_valid(target):
			_pulse(target, s)
		return -1
	var k: int = _slots.put(Vector4(world_point.x, world_point.y, world_point.z, _t),
		Vector4(1.0, 0.0, 0.0, size_m * clampf(s, 0.5, 1.6) * world_scale()),
		Vector4(life_seconds, rays, s, 0.0))
	_slots.push(_mat)
	_t_flash = _t
	_flashes += 1
	if _light:
		_light.global_position = world_point
	if rim_enabled and target != null and is_instance_valid(target):
		_pulse(target, s)
	return k


## The body flash only (no flash at a point, no light): every MeshInstance3D at or under
## `target` (a character's root, or one mesh) pulses. Meshes of VULNALUX effects and of the
## NO_FLASH_GROUP group are skipped. Returns how many meshes flashed.
func flash_body(target: Node, strength: float = 1.0) -> int:
	if target == null or not is_instance_valid(target):
		return 0
	var s: float = clampf(strength, 0.2, 2.0)
	var meshes: Array[GeometryInstance3D] = []
	_collect(target, meshes)
	for g: GeometryInstance3D in meshes:
		_pulse(g, s)
	if not meshes.is_empty():
		_flashes += 1
	return meshes.size()


func _collect(n: Node, out: Array[GeometryInstance3D]) -> void:
	if n is VulnaluxEffect3D or n.is_in_group(NO_FLASH_GROUP):
		return
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		if mi.mesh != null:
			out.append(mi)
	for c: Node in n.get_children():
		_collect(c, out)


## Whether the body pulse is the body flash (body_fill / blinks) rather than the additive rim.
func is_body_flash() -> bool:
	return body_fill > 0.0 or blinks > 1


## Seconds one body pulse lasts.
func pulse_seconds() -> float:
	return blink_seconds if blinks > 1 else rim_seconds


func _pulse(target: GeometryInstance3D, s: float) -> void:
	var id: int = target.get_instance_id()
	var body: bool = is_body_flash()
	var r: Dictionary = _rims.get(id, {})
	if not r.is_empty() and bool(r["body"]) != body:
		_end_pulse(id)
		r = {}
	if r.is_empty():
		var mat: ShaderMaterial = _make_material(_SH_BODY if body else _SH_RIM)
		var prev: Material = target.material_overlay
		r = {"node": target, "mat": mat, "prev": prev, "t0": _t, "body": body}
		_rims[id] = r
		if body and prev != null:
			# Keep the body's own overlay: drawn after the flash, as our material's next pass.
			mat.next_pass = prev
		target.material_overlay = mat
	var m: ShaderMaterial = r["mat"]
	r["t0"] = _t
	m.set_shader_parameter("t0", _t)
	m.set_shader_parameter("rim_s", rim_seconds)
	m.set_shader_parameter("rim_pow", rim_power)
	if body:
		m.set_shader_parameter("strength", s)
		m.set_shader_parameter("rim_strength", rim_strength)
		m.set_shader_parameter("fill", body_fill)
		m.set_shader_parameter("body_color", body_color)
		m.set_shader_parameter("rim_color", body_rim_color)
		m.set_shader_parameter("energy", body_energy)
		m.set_shader_parameter("hold_s", minf(body_hold_seconds, rim_seconds))
		m.set_shader_parameter("blinks", blinks)
		m.set_shader_parameter("blink_s", blink_seconds)
		m.set_shader_parameter("blink_on", blink_on)
		var compat: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
		m.set_shader_parameter("srgb_blend", compat)
		m.set_shader_parameter("srgb_pow", COMPAT_BLEND_POW)
	else:
		m.set_shader_parameter("strength", rim_strength * s)


func _tick(_delta: float) -> void:
	if not _rims.is_empty():
		var done: Array[int] = []
		for id: int in _rims:
			var r: Dictionary = _rims[id]
			var t0: float = r["t0"]
			var life: float = pulse_seconds() if bool(r["body"]) else rim_seconds
			if _t - t0 > life + 0.02:
				done.append(id)
		for id: int in done:
			_end_pulse(id)
	if _light == null:
		return
	var age: float = _t - _t_flash
	if age < 0.0 or age > 0.3:
		_drive_light(_light, 0.0, light_range_m)
		return
	var env: float = clampf(age / 0.015, 0.0, 1.0) * exp(-age / 0.06)
	_drive_light(_light, light_energy * env, light_range_m)


func _end_pulse(id: int) -> void:
	var r: Dictionary = _rims[id]
	var mat: ShaderMaterial = r["mat"]
	if is_instance_valid(r["node"]):
		var g: GeometryInstance3D = r["node"]
		# Give the body its own overlay back, unless something else replaced ours meanwhile.
		if g.material_overlay == mat:
			g.material_overlay = r["prev"]
	mat.next_pass = null
	_forget_material(mat)
	_rims.erase(id)


## Flashes so far (since the last reset).
func flash_count() -> int:
	return _flashes


## Bodies whose rim is pulsing now.
func pulsing() -> int:
	return _rims.size()


func reset() -> void:
	_t_flash = -100.0
	_flashes = 0
	var ids: Array = _rims.keys()
	for id: int in ids:
		_end_pulse(id)
	if _slots:
		_slots.clear()
		_slots.push(_mat)
	if _light:
		_drive_light(_light, 0.0, light_range_m)


func _exit_tree() -> void:
	# Never leave a rim overlay on a body when this node goes away.
	var ids: Array = _rims.keys()
	for id: int in ids:
		_end_pulse(id)


func trigger() -> void:
	if spot_enabled:
		flash(global_position, null, 1.0)
	elif get_parent() != null:
		# A body-only flash (spot off) previews on the body it sits under.
		flash_body(get_parent(), 1.0)
