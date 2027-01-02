class_name VFXEffect
extends Node3D

## Unified controller for all KromaFX 3D v1.1 effects.
## Drop any effect scene into your level, or call VFXEffect.spawn() from code.

signal finished

@export var effect_name: String = "VFX Effect"
@export_enum(
	"Generic",
	"IceSpike",
	"RockBurst",
	"Explosion",
	"MagicAura",
	"Lightning",
	"Projectile",
	"Campfire",
	"SmokePlume",
	"Tornado",
	"WaterFountain",
	"SwordSlash",
	"HealingWave"
) var behavior: String = "Generic"
@export var is_looping: bool = false
@export var auto_play: bool = true
@export var auto_free: bool = false
@export var auto_repeat_delay: float = 0.0
@export_range(0.1, 10.0, 0.05) var effect_scale: float = 1.0:
	set(value):
		effect_scale = max(value, 0.05)
		scale = Vector3.ONE * effect_scale
@export var effect_color: Color = Color.WHITE:
	set(value):
		effect_color = value
		if is_inside_tree():
			_apply_color_override()
@export var duration: float = 2.4
@export var projectile_orbit_demo: bool = true

var _elapsed: float = 0.0
var _playing: bool = false

func _ready() -> void:
	scale = Vector3.ONE * effect_scale
	if effect_color != Color.WHITE:
		_apply_color_override()
	if auto_play:
		play()

func _process(delta: float) -> void:
	if not _playing:
		return
	_elapsed += delta
	_on_vfx_process(delta, _elapsed)
	if not is_looping and _elapsed >= duration:
		if auto_repeat_delay > 0.0:
			if _elapsed >= duration + auto_repeat_delay:
				play()
		else:
			_playing = false
			finished.emit()
			if auto_free:
				queue_free()

func play() -> void:
	_elapsed = 0.0
	_playing = true
	visible = true
	for child in _get_all_descendants(self):
		if child is GPUParticles3D:
			child.restart()
			child.emitting = true
		elif child is CPUParticles3D:
			child.restart()
			child.emitting = true
	_on_vfx_process(0.0, 0.0)

func stop() -> void:
	_playing = false
	for child in _get_all_descendants(self):
		if child is GPUParticles3D or child is CPUParticles3D:
			child.emitting = false

func restart() -> void:
	stop()
	play()

func _apply_color_override() -> void:
	for child in _get_all_descendants(self):
		if child is OmniLight3D:
			child.light_color = effect_color
		elif child is MeshInstance3D:
			var mat: Material = child.get_active_material(0)
			if mat is ShaderMaterial:
				var m := mat.duplicate() as ShaderMaterial
				for param in ["color_mid", "ring_color", "base_color", "outer_color", "deep_water"]:
					if m.get_shader_parameter(param) != null:
						m.set_shader_parameter(param, effect_color)
				child.material_override = m

func _get_all_descendants(node: Node) -> Array[Node]:
	var list: Array[Node] = []
	for c in node.get_children():
		list.append(c)
		list.append_array(_get_all_descendants(c))
	return list

static func spawn(scene: PackedScene, parent: Node, pos: Vector3, vfx_scale: float = 1.0, tint: Color = Color.WHITE) -> Node3D:
	var inst := scene.instantiate() as Node3D
	inst.position = pos
	inst.set("effect_scale", vfx_scale)
	if tint != Color.WHITE:
		inst.set("effect_color", tint)
	if not inst.get("is_looping"):
		inst.set("auto_free", true)
	parent.add_child(inst)
	return inst

func _on_vfx_process(delta: float, t: float) -> void:
	match behavior:
		"IceSpike":
			_anim_ice_spike(t)
		"RockBurst":
			_anim_rock_burst(t)
		"Explosion":
			_anim_explosion(t)
		"MagicAura":
			_anim_magic_aura(delta, t)
		"Lightning":
			_anim_lightning(t)
		"Projectile":
			_anim_projectile(delta, t)
		"Campfire":
			_anim_campfire(t)
		"Tornado":
			_anim_tornado(delta, t)
		"WaterFountain":
			_anim_water_fountain(t)
		"SwordSlash":
			_anim_sword_slash(t)
		"HealingWave":
			_anim_healing_wave(t)

func _ease_out_back(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	var u := clampf(x, 0.0, 1.0)
	return 1.0 + c3 * pow(u - 1.0, 3.0) + c1 * pow(u - 1.0, 2.0)

func _ease_out_cubic(x: float) -> float:
	var u := clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)

func _set_shader_opacity(node: Node, val: float) -> void:
	if node is MeshInstance3D:
		var mat: Material = node.get_active_material(0)
		if mat is ShaderMaterial:
			mat.set_shader_parameter("opacity", clampf(val, 0.0, 1.0))

func _anim_ice_spike(t: float) -> void:
	var cluster := get_node_or_null("CrystalCluster") as Node3D
	var frost := get_node_or_null("FrostDecal") as MeshInstance3D
	var light := get_node_or_null("Light") as OmniLight3D
	if cluster:
		var children := cluster.get_children()
		for i in range(children.size()):
			var c := children[i] as Node3D
			var delay := 0.0 if i == 0 else (0.08 + float(i % 5) * 0.035)
			var lt := t - delay
			if lt <= 0.0:
				c.scale = Vector3(0.01, 0.01, 0.01)
				c.visible = false
			elif lt < 0.22:
				c.visible = true
				var e := _ease_out_back(lt / 0.22)
				c.scale = Vector3(clampf(e, 0.1, 1.15), maxf(0.05, e), clampf(e, 0.1, 1.15))
			elif lt < 1.55:
				c.visible = true
				c.scale = Vector3.ONE
			else:
				var f := clampf(1.0 - (lt - 1.55) / 0.45, 0.0, 1.0)
				c.visible = f > 0.02
				c.scale = Vector3(f, f * f, f)
	if frost:
		var rs := 0.25 + 0.85 * _ease_out_cubic(t / 0.35)
		frost.scale = Vector3(rs, 1.0, rs)
		var op := clampf(t / 0.15, 0.0, 1.0) * clampf(1.0 - (t - 1.5) / 0.65, 0.0, 1.0)
		_set_shader_opacity(frost, op)
	if light:
		light.light_energy = 1.6 * clampf(t / 0.12, 0.0, 1.0) * clampf(1.0 - (t - 1.4) / 0.7, 0.0, 1.0)

func _anim_rock_burst(t: float) -> void:
	var cluster := get_node_or_null("RockCluster") as Node3D
	var light := get_node_or_null("Light") as OmniLight3D
	if cluster:
		var children := cluster.get_children()
		for i in range(children.size()):
			var c := children[i] as Node3D
			var delay := float(i % 4) * 0.03
			var lt := t - delay
			if lt <= 0.0:
				c.scale = Vector3(0.01, 0.01, 0.01)
				c.visible = false
			elif lt < 0.20:
				c.visible = true
				var e := _ease_out_back(lt / 0.20)
				c.scale = Vector3.ONE * maxf(0.05, e)
			elif lt < 1.50:
				c.visible = true
				c.scale = Vector3.ONE
			else:
				var f := clampf(1.0 - (lt - 1.50) / 0.50, 0.0, 1.0)
				c.visible = f > 0.02
				c.scale = Vector3.ONE * f
	if light:
		light.light_energy = 1.1 * clampf(1.0 - t / 0.45, 0.0, 1.0)

func _anim_explosion(t: float) -> void:
	var flash := get_node_or_null("FlashCore") as MeshInstance3D
	var ring := get_node_or_null("ShockwaveRing") as MeshInstance3D
	var light := get_node_or_null("Light") as OmniLight3D
	if flash:
		if t < 0.16:
			flash.visible = true
			var s := 0.5 + 1.85 * _ease_out_cubic(t / 0.14)
			flash.scale = Vector3.ONE * s
			var op := clampf(1.0 - (t - 0.03) / 0.13, 0.0, 1.0)
			_set_shader_opacity(flash, op)
		else:
			flash.visible = false
	if ring:
		var u := clampf(t / 0.65, 0.0, 1.0)
		var rs := 0.35 + 4.35 * _ease_out_cubic(u)
		ring.scale = Vector3(rs, 1.0, rs)
		var op := clampf(1.0 - pow(u, 1.6), 0.0, 1.0)
		ring.visible = op > 0.01
		_set_shader_opacity(ring, op)
	if light:
		light.light_energy = 4.5 * exp(-t * 5.0)

func _anim_magic_aura(delta: float, t: float) -> void:
	var ribbons := get_node_or_null("AuraRibbons") as Node3D
	var cyl := get_node_or_null("AuraCylinder") as Node3D
	var light := get_node_or_null("Light") as OmniLight3D
	if ribbons:
		ribbons.rotation.y += delta * 1.45
	if cyl:
		cyl.rotation.y -= delta * 0.55
	if light:
		light.light_energy = 1.4 + sin(t * 3.5) * 0.45

func _anim_lightning(t: float) -> void:
	var bolt_a := get_node_or_null("BoltA") as Node3D
	var bolt_b := get_node_or_null("BoltB") as Node3D
	var flash := get_node_or_null("ImpactFlash") as MeshInstance3D
	var ring := get_node_or_null("ShockwaveRing") as MeshInstance3D
	var light := get_node_or_null("Light") as OmniLight3D
	var active := t < 0.36
	var flip := int(floor(t * 28.0)) % 2 == 0
	if bolt_a:
		bolt_a.visible = active and flip
		_set_shader_opacity(bolt_a, clampf(1.0 - t / 0.36, 0.0, 1.0))
	if bolt_b:
		bolt_b.visible = active and (not flip)
		_set_shader_opacity(bolt_b, clampf(1.0 - t / 0.36, 0.0, 1.0))
	if flash:
		flash.visible = t < 0.32
		var fs := 0.8 + 0.9 * _ease_out_cubic(t / 0.12)
		flash.scale = Vector3.ONE * fs
		_set_shader_opacity(flash, clampf(1.0 - t / 0.32, 0.0, 1.0))
	if ring:
		var u := clampf(t / 0.72, 0.0, 1.0)
		var rs := 0.3 + 2.85 * _ease_out_cubic(u)
		ring.scale = Vector3(rs, 1.0, rs)
		var op := clampf(1.0 - pow(u, 1.45), 0.0, 1.0)
		ring.visible = op > 0.01
		_set_shader_opacity(ring, op)
	if light:
		light.light_energy = (3.2 if active else 0.0) * clampf(1.0 - t / 0.38, 0.0, 1.0)

func _anim_projectile(delta: float, t: float) -> void:
	var orbit := get_node_or_null("CometOrbit") as Node3D
	var light := get_node_or_null("Light") as OmniLight3D
	if orbit and projectile_orbit_demo:
		orbit.rotation.y += delta * 3.4
		orbit.position.y = 0.65 + sin(t * 2.8) * 0.14
	if light and orbit:
		var head := orbit.get_node_or_null("CometHead") as Node3D
		if head:
			light.global_position = head.global_position
		light.light_energy = 1.4 + sin(t * 8.0) * 0.4

func _anim_campfire(t: float) -> void:
	var light := get_node_or_null("Light") as OmniLight3D
	if light:
		light.light_energy = 1.8 + sin(t * 11.3) * 0.45 + cos(t * 17.7) * 0.25

func _anim_tornado(delta: float, _t: float) -> void:
	var funnel := get_node_or_null("FunnelMesh") as Node3D
	var ribbons := get_node_or_null("OuterRibbons") as Node3D
	if funnel:
		funnel.rotation.y += delta * 3.2
	if ribbons:
		ribbons.rotation.y += delta * 4.8

func _anim_water_fountain(t: float) -> void:
	var r1 := get_node_or_null("RipplesA") as MeshInstance3D
	var r2 := get_node_or_null("RipplesB") as MeshInstance3D
	if r1:
		var u1 := fmod(t * 0.65, 1.0)
		var s1 := 0.72 + u1 * 0.58
		r1.scale = Vector3(s1, 1.0, s1)
		_set_shader_opacity(r1, sin(u1 * PI) * 0.92)
	if r2:
		var u2 := fmod(t * 0.65 + 0.5, 1.0)
		var s2 := 0.72 + u2 * 0.58
		r2.scale = Vector3(s2, 1.0, s2)
		_set_shader_opacity(r2, sin(u2 * PI) * 0.92)

func _anim_sword_slash(t: float) -> void:
	var slash := get_node_or_null("SlashMesh") as MeshInstance3D
	var light := get_node_or_null("Light") as OmniLight3D
	var u := clampf(t / 0.34, 0.0, 1.0)
	if slash:
		slash.rotation.y = lerpf(-1.25, 1.15, _ease_out_cubic(u))
		var op := clampf(sin(u * PI), 0.0, 1.0)
		slash.visible = u < 0.98
		_set_shader_opacity(slash, op)
	if light:
		light.light_energy = 4.2 * sin(u * PI)

func _anim_healing_wave(t: float) -> void:
	var ring := get_node_or_null("HealRing") as MeshInstance3D
	var wave := get_node_or_null("HealCylinder") as MeshInstance3D
	var light := get_node_or_null("Light") as OmniLight3D
	var u := clampf(t / 1.4, 0.0, 1.0)
	if ring:
		var rs := 0.5 + 1.1 * _ease_out_cubic(clampf(t / 0.55, 0.0, 1.0))
		ring.scale = Vector3(rs, 1.0, rs)
		_set_shader_opacity(ring, clampf(1.0 - maxf(0.0, t - 0.9) / 0.5, 0.0, 1.0))
	if wave:
		var ws := 0.4 + 1.2 * _ease_out_cubic(u)
		wave.scale = Vector3(ws, 1.0 + u * 0.65, ws)
		_set_shader_opacity(wave, sin(u * PI) * 0.9)
	if light:
		light.light_energy = 3.5 * sin(u * PI)
