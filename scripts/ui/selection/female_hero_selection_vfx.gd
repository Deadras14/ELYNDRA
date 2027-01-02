class_name FemaleHeroSelectionVFX
extends Node3D

## Exclusive cinematic VFX controller for the FEMALE HERO in Character Selection (FEMALE_HERO_SELECTION_VFX).
## Features elegant emerald magical particles, soft golden energy accents, subtle weapon glow,
## graceful curved weapon swing trail, rotating platform runes, boot contact shadow,
## balanced studio rim/key reflection lights (equal visibility to Male Hero), and unique selection pulse.

const MAX_TRAIL_POINTS: int = 20

var _active: bool = false
var _clock: float = 0.0
var _ambient_pulse_timer: float = 6.0

var _emerald_particles: GPUParticles3D
var _gold_accent_particles: GPUParticles3D
var _emerald_ring: MeshInstance3D
var _emerald_ring_mat: StandardMaterial3D
var _platform_runes: MeshInstance3D
var _platform_runes_mat: StandardMaterial3D
var _contact_shadow: MeshInstance3D
var _ground_light: OmniLight3D
var _pulse_ring: MeshInstance3D
var _pulse_ring_mat: StandardMaterial3D
var _pulse_particles: GPUParticles3D
var _armor_light: OmniLight3D
var _silhouette_light: OmniLight3D

var _weapon_ref: Node3D = null
var _weapon_particles: GPUParticles3D = null
var _weapon_glow: MeshInstance3D = null
var _weapon_glow_mat: StandardMaterial3D = null
var _weapon_light: OmniLight3D = null

var _trail_mesh_inst: MeshInstance3D = null
var _trail_imm: ImmediateMesh = null
var _trail_mat: StandardMaterial3D = null
var _trail_emitting: bool = false
var _trail_points: Array[Dictionary] = []


func _ready() -> void:
	name = "FEMALE_HERO_SELECTION_VFX"
	_build_vfx_nodes()
	set_active(false)


func _build_vfx_nodes() -> void:
	var em_orb := SphereMesh.new()
	em_orb.radius = 0.020
	em_orb.height = 0.040
	em_orb.radial_segments = 6
	em_orb.rings = 4
	var em_mat := StandardMaterial3D.new()
	em_mat.albedo_color = Color(0.36, 0.96, 0.78, 0.82)
	em_mat.emission_enabled = true
	em_mat.emission = Color(0.28, 0.94, 0.74)
	em_mat.emission_energy_multiplier = 1.5
	em_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	em_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em_orb.material = em_mat

	var gold_orb := SphereMesh.new()
	gold_orb.radius = 0.018
	gold_orb.height = 0.036
	gold_orb.radial_segments = 6
	gold_orb.rings = 4
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(1.0, 0.92, 0.62, 0.80)
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(0.98, 0.86, 0.48)
	gold_mat.emission_energy_multiplier = 1.45
	gold_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold_orb.material = gold_mat

	# 1. Elegant emerald magical particles drifting gently around the female hero
	_emerald_particles = GPUParticles3D.new()
	_emerald_particles.name = "FemaleEmeraldParticles"
	_emerald_particles.amount = 18
	_emerald_particles.lifetime = 2.4
	_emerald_particles.preprocess = 0.8
	_emerald_particles.emitting = false
	_emerald_particles.position = Vector3(0.0, 0.34, 0.0)
	var epm := ParticleProcessMaterial.new()
	epm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	epm.emission_ring_radius = 0.88
	epm.emission_ring_inner_radius = 0.44
	epm.emission_ring_height = 0.12
	epm.direction = Vector3(0.0, 1.0, 0.0)
	epm.spread = 16.0
	epm.initial_velocity_min = 0.20
	epm.initial_velocity_max = 0.44
	epm.gravity = Vector3(0.0, 0.03, 0.0)
	epm.scale_min = 0.42
	epm.scale_max = 0.82
	_emerald_particles.process_material = epm
	_emerald_particles.draw_pass_1 = em_orb
	add_child(_emerald_particles)

	# 2. Soft golden energy accent particles
	_gold_accent_particles = GPUParticles3D.new()
	_gold_accent_particles.name = "FemaleGoldenAccents"
	_gold_accent_particles.amount = 12
	_gold_accent_particles.lifetime = 2.2
	_gold_accent_particles.preprocess = 0.6
	_gold_accent_particles.emitting = false
	_gold_accent_particles.position = Vector3(0.0, 0.32, 0.0)
	var gpm := ParticleProcessMaterial.new()
	gpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	gpm.emission_ring_radius = 1.18
	gpm.emission_ring_inner_radius = 0.86
	gpm.emission_ring_height = 0.08
	gpm.direction = Vector3(0.0, 1.0, 0.0)
	gpm.spread = 18.0
	gpm.initial_velocity_min = 0.16
	gpm.initial_velocity_max = 0.34
	gpm.gravity = Vector3(0.0, 0.02, 0.0)
	gpm.scale_min = 0.38
	gpm.scale_max = 0.72
	_gold_accent_particles.process_material = gpm
	_gold_accent_particles.draw_pass_1 = gold_orb
	add_child(_gold_accent_particles)

	# Platform emerald ring
	_emerald_ring = MeshInstance3D.new()
	_emerald_ring.name = "FemaleEmeraldPlatformRing"
	var etorus := TorusMesh.new()
	etorus.inner_radius = 1.08
	etorus.outer_radius = 1.20
	etorus.rings = 28
	etorus.ring_segments = 10
	_emerald_ring.mesh = etorus
	_emerald_ring_mat = StandardMaterial3D.new()
	_emerald_ring_mat.albedo_color = Color(0.32, 0.92, 0.78, 0.42)
	_emerald_ring_mat.emission_enabled = true
	_emerald_ring_mat.emission = Color(0.28, 0.90, 0.76)
	_emerald_ring_mat.emission_energy_multiplier = 1.25
	_emerald_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_emerald_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_emerald_ring.material_override = _emerald_ring_mat
	_emerald_ring.position = Vector3(0.0, 0.295, 0.0)
	add_child(_emerald_ring)

	# Rotating ancient runes inlaid on platform
	_platform_runes = MeshInstance3D.new()
	_platform_runes.name = "FemalePlatformRunes"
	var rplane := PlaneMesh.new()
	rplane.size = Vector2(2.15, 2.15)
	_platform_runes.mesh = rplane
	_platform_runes_mat = StandardMaterial3D.new()
	_platform_runes_mat.albedo_texture = _build_rune_texture()
	_platform_runes_mat.albedo_color = Color(0.40, 0.95, 0.80, 0.56)
	_platform_runes_mat.emission_enabled = true
	_platform_runes_mat.emission = Color(0.32, 0.94, 0.78)
	_platform_runes_mat.emission_texture = _platform_runes_mat.albedo_texture
	_platform_runes_mat.emission_energy_multiplier = 1.35
	_platform_runes_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_platform_runes_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_platform_runes_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_platform_runes.material_override = _platform_runes_mat
	_platform_runes.position = Vector3(0.0, 0.284, 0.0)
	add_child(_platform_runes)

	# Grounded boot contact shadow
	_contact_shadow = MeshInstance3D.new()
	_contact_shadow.name = "FemaleFootContactShadow"
	var splane := PlaneMesh.new()
	splane.size = Vector2(0.98, 0.98)
	_contact_shadow.mesh = splane
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_texture = _build_contact_shadow_texture()
	sh_mat.albedo_color = Color(0.02, 0.04, 0.04, 0.70)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_contact_shadow.material_override = sh_mat
	_contact_shadow.position = Vector3(0.0, 0.286, 0.0)
	add_child(_contact_shadow)

	# Balanced lighting matching Male Hero visibility (never darker)
	_ground_light = OmniLight3D.new()
	_ground_light.name = "FemaleGroundEmeraldLight"
	_ground_light.light_color = Color("#5cf2c8")
	_ground_light.light_energy = 0.65
	_ground_light.omni_range = 2.6
	_ground_light.position = Vector3(0.0, 0.42, 0.32)
	add_child(_ground_light)

	_armor_light = OmniLight3D.new()
	_armor_light.name = "FemaleArmorReflectionLight"
	_armor_light.light_color = Color("#fff0cc")
	_armor_light.light_energy = 0.56
	_armor_light.omni_range = 4.4
	_armor_light.position = Vector3(1.05, 1.45, 1.38)
	add_child(_armor_light)

	_silhouette_light = OmniLight3D.new()
	_silhouette_light.name = "FemaleRimHighlightLight"
	_silhouette_light.light_color = Color("#8ef5d8")
	_silhouette_light.light_energy = 1.05
	_silhouette_light.omni_range = 5.0
	_silhouette_light.position = Vector3(-0.45, 1.80, -1.65)
	add_child(_silhouette_light)

	# Unique female selection activation pulse
	_pulse_ring = MeshInstance3D.new()
	_pulse_ring.name = "FemaleSelectionPulseRing"
	var ptorus := TorusMesh.new()
	ptorus.inner_radius = 0.94
	ptorus.outer_radius = 1.12
	ptorus.rings = 24
	ptorus.ring_segments = 10
	_pulse_ring.mesh = ptorus
	_pulse_ring_mat = StandardMaterial3D.new()
	_pulse_ring_mat.albedo_color = Color(0.45, 0.98, 0.84, 0.0)
	_pulse_ring_mat.emission_enabled = true
	_pulse_ring_mat.emission = Color(0.48, 0.96, 0.80)
	_pulse_ring_mat.emission_energy_multiplier = 2.1
	_pulse_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pulse_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pulse_ring.material_override = _pulse_ring_mat
	_pulse_ring.position = Vector3(0.0, 0.31, 0.0)
	_pulse_ring.visible = false
	add_child(_pulse_ring)

	_pulse_particles = GPUParticles3D.new()
	_pulse_particles.name = "FemaleSelectionPulseParticles"
	_pulse_particles.amount = 20
	_pulse_particles.lifetime = 0.90
	_pulse_particles.one_shot = true
	_pulse_particles.explosiveness = 0.82
	_pulse_particles.emitting = false
	_pulse_particles.position = Vector3(0.0, 0.34, 0.0)
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	ppm.emission_ring_radius = 1.08
	ppm.emission_ring_inner_radius = 0.78
	ppm.emission_ring_height = 0.12
	ppm.direction = Vector3(0.0, 1.0, 0.0)
	ppm.spread = 22.0
	ppm.initial_velocity_min = 1.1
	ppm.initial_velocity_max = 2.2
	ppm.gravity = Vector3(0.0, -0.30, 0.0)
	ppm.scale_min = 0.45
	ppm.scale_max = 0.95
	_pulse_particles.process_material = ppm
	_pulse_particles.draw_pass_1 = em_orb
	add_child(_pulse_particles)

	# Graceful curved magical ribbon trail during FEMALE_SELECTION_WEAPON_SWING
	_trail_imm = ImmediateMesh.new()
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.vertex_color_use_as_albedo = true
	_trail_mat.emission_enabled = true
	_trail_mat.emission = Color(0.48, 0.98, 0.84)
	_trail_mat.emission_energy_multiplier = 1.85
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_trail_mesh_inst = MeshInstance3D.new()
	_trail_mesh_inst.name = "FemaleWeaponSwingTrail"
	_trail_mesh_inst.mesh = _trail_imm
	_trail_mesh_inst.material_override = _trail_mat
	_trail_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_mesh_inst.top_level = true
	add_child(_trail_mesh_inst)


func attach_weapon_vfx(weapon_node: Node3D) -> void:
	detach_weapon_vfx()
	if weapon_node == null or not is_instance_valid(weapon_node):
		return
	_weapon_ref = weapon_node

	_weapon_glow = MeshInstance3D.new()
	_weapon_glow.name = "FemaleWeaponGlowAura"
	var gcap := CapsuleMesh.new()
	gcap.radius = 0.044
	gcap.height = 0.88
	gcap.radial_segments = 10
	gcap.rings = 4
	_weapon_glow.mesh = gcap
	_weapon_glow_mat = StandardMaterial3D.new()
	_weapon_glow_mat.albedo_color = Color(0.42, 0.96, 0.82, 0.22)
	_weapon_glow_mat.emission_enabled = true
	_weapon_glow_mat.emission = Color(0.44, 0.96, 0.80)
	_weapon_glow_mat.emission_energy_multiplier = 1.45
	_weapon_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_weapon_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_weapon_glow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_weapon_glow.material_override = _weapon_glow_mat
	_weapon_glow.position = Vector3(0.0, -0.54, 0.0)
	_weapon_glow.visible = _active
	weapon_node.add_child(_weapon_glow)

	_weapon_light = OmniLight3D.new()
	_weapon_light.name = "FemaleWeaponGlowLight"
	_weapon_light.light_color = Color("#8ef8dc")
	_weapon_light.light_energy = 0.55
	_weapon_light.omni_range = 2.1
	_weapon_light.position = Vector3(0.0, -0.52, 0.0)
	_weapon_light.visible = _active
	weapon_node.add_child(_weapon_light)

	_weapon_particles = GPUParticles3D.new()
	_weapon_particles.name = "FemaleWeaponMagicParticles"
	_weapon_particles.amount = 12
	_weapon_particles.lifetime = 1.4
	_weapon_particles.emitting = _active
	_weapon_particles.position = Vector3(0.0, -0.52, 0.0)
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(0.05, 0.34, 0.05)
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 35.0
	spm.initial_velocity_min = 0.06
	spm.initial_velocity_max = 0.16
	spm.gravity = Vector3(0.0, 0.02, 0.0)
	spm.scale_min = 0.35
	spm.scale_max = 0.68
	_weapon_particles.process_material = spm
	var smesh := SphereMesh.new()
	smesh.radius = 0.014
	smesh.height = 0.028
	smesh.radial_segments = 6
	smesh.rings = 4
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.96, 0.94, 0.72, 0.84)
	smat.emission_enabled = true
	smat.emission = Color(0.46, 0.96, 0.82)
	smat.emission_energy_multiplier = 1.65
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smesh.material = smat
	_weapon_particles.draw_pass_1 = smesh
	weapon_node.add_child(_weapon_particles)


func detach_weapon_vfx() -> void:
	_trail_emitting = false
	_trail_points.clear()
	if _trail_imm != null:
		_trail_imm.clear_surfaces()
	_weapon_ref = null
	if _weapon_particles != null and is_instance_valid(_weapon_particles):
		_weapon_particles.emitting = false
		_weapon_particles.queue_free()
	_weapon_particles = null
	if _weapon_glow != null and is_instance_valid(_weapon_glow):
		_weapon_glow.queue_free()
	_weapon_glow = null
	_weapon_glow_mat = null
	if _weapon_light != null and is_instance_valid(_weapon_light):
		_weapon_light.queue_free()
	_weapon_light = null


func set_weapon_trail_emitting(enabled: bool) -> void:
	_trail_emitting = enabled and _active
	if _weapon_glow_mat != null:
		_weapon_glow_mat.emission_energy_multiplier = 2.4 if _trail_emitting else 1.45
	if _weapon_light != null and is_instance_valid(_weapon_light):
		_weapon_light.light_energy = 1.10 if _trail_emitting else 0.55


func is_weapon_trail_emitting() -> bool:
	return _trail_emitting


func get_weapon_trail_point_count() -> int:
	return _trail_points.size()


func set_active(enabled: bool) -> void:
	_active = enabled
	visible = enabled
	if _emerald_particles != null:
		_emerald_particles.emitting = enabled
	if _gold_accent_particles != null:
		_gold_accent_particles.emitting = enabled
	if _emerald_ring != null:
		_emerald_ring.visible = enabled
	if _platform_runes != null:
		_platform_runes.visible = enabled
	if _contact_shadow != null:
		_contact_shadow.visible = enabled
	if _ground_light != null:
		_ground_light.visible = enabled
	if _armor_light != null:
		_armor_light.visible = enabled
	if _silhouette_light != null:
		_silhouette_light.visible = enabled
	if _weapon_particles != null and is_instance_valid(_weapon_particles):
		_weapon_particles.emitting = enabled
		_weapon_particles.visible = enabled
	if _weapon_glow != null and is_instance_valid(_weapon_glow):
		_weapon_glow.visible = enabled
	if _weapon_light != null and is_instance_valid(_weapon_light):
		_weapon_light.visible = enabled
	if _trail_mesh_inst != null:
		_trail_mesh_inst.visible = enabled
	if not enabled:
		_trail_emitting = false
		_trail_points.clear()
		if _trail_imm != null:
			_trail_imm.clear_surfaces()
		if _pulse_ring != null:
			_pulse_ring.visible = false


func is_vfx_active() -> bool:
	return _active


func trigger_selection_pulse() -> void:
	if not _active:
		return
	if _pulse_ring != null and _pulse_ring_mat != null:
		_pulse_ring.visible = true
		_pulse_ring.scale = Vector3(0.76, 1.0, 0.76)
		_pulse_ring_mat.albedo_color.a = 0.84
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(_pulse_ring, "scale", Vector3(1.44, 1.0, 1.44), 0.70).set_ease(Tween.EASE_OUT)
		tw.tween_property(_pulse_ring_mat, "albedo_color:a", 0.0, 0.70)
		tw.chain().tween_callback(func() -> void:
			if _pulse_ring != null:
				_pulse_ring.visible = false
		)
	if _pulse_particles != null:
		_pulse_particles.restart()
		_pulse_particles.emitting = true
	if _armor_light != null:
		_armor_light.light_energy = 1.45
		var ltw: Tween = create_tween()
		ltw.tween_property(_armor_light, "light_energy", 0.56, 0.55).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not _active:
		return
	_clock += delta
	if _emerald_ring != null and _emerald_ring_mat != null:
		_emerald_ring.rotation.y -= delta * 0.42
		_emerald_ring_mat.albedo_color.a = 0.35 + sin(_clock * 1.7) * 0.08
	if _platform_runes != null and _platform_runes_mat != null:
		_platform_runes.rotation.y += delta * 0.16
		_platform_runes_mat.emission_energy_multiplier = 1.22 + sin(_clock * 1.5) * 0.28

	_ambient_pulse_timer = maxf(_ambient_pulse_timer - delta, 0.0)
	if _ambient_pulse_timer <= 0.0:
		_ambient_pulse_timer = 7.8
		if _pulse_ring != null and not _pulse_ring.visible and _pulse_ring_mat != null:
			_pulse_ring.visible = true
			_pulse_ring.scale = Vector3(0.84, 1.0, 0.84)
			_pulse_ring_mat.albedo_color.a = 0.46
			var ptw: Tween = create_tween()
			ptw.set_parallel(true)
			ptw.tween_property(_pulse_ring, "scale", Vector3(1.32, 1.0, 1.32), 1.1).set_ease(Tween.EASE_OUT)
			ptw.tween_property(_pulse_ring_mat, "albedo_color:a", 0.0, 1.1)
			ptw.chain().tween_callback(func() -> void:
				if _pulse_ring != null:
					_pulse_ring.visible = false
			)

	_update_weapon_trail(delta)


func _update_weapon_trail(delta: float) -> void:
	if _trail_imm == null:
		return
	var kept: Array[Dictionary] = []
	for pt in _trail_points:
		var age: float = float(pt["age"]) + delta
		if age < 0.38:
			pt["age"] = age
			kept.append(pt)
	_trail_points = kept

	if _trail_emitting and _weapon_ref != null and is_instance_valid(_weapon_ref):
		var base_w: Vector3 = _weapon_ref.global_transform * Vector3(0.0, -0.16, 0.0)
		var tip_w: Vector3 = _weapon_ref.global_transform * Vector3(0.0, -1.02, 0.0)
		_trail_points.append({"base": base_w, "tip": tip_w, "age": 0.0})
		while _trail_points.size() > MAX_TRAIL_POINTS:
			_trail_points.remove_at(0)

	_trail_imm.clear_surfaces()
	if _trail_points.size() < 2:
		return
	_trail_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var count: int = _trail_points.size()
	for i in range(count):
		var pt: Dictionary = _trail_points[i]
		var frac: float = float(i) / float(count - 1)
		var fade: float = (1.0 - clampf(float(pt["age"]) / 0.38, 0.0, 1.0)) * frac
		var col_base := Color(0.32, 0.96, 0.80, fade * 0.58)
		var col_tip := Color(1.0, 0.92, 0.58, fade * 0.86)
		_trail_imm.surface_set_color(col_base)
		_trail_imm.surface_add_vertex(pt["base"] as Vector3)
		_trail_imm.surface_set_color(col_tip)
		_trail_imm.surface_add_vertex(pt["tip"] as Vector3)
	_trail_imm.surface_end()


func _build_rune_texture() -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c := Vector2(float(sz) * 0.5, float(sz) * 0.5)
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x), float(y)).distance_to(c) / (float(sz) * 0.5)
			var ang: float = atan2(float(y) - c.y, float(x) - c.x)
			var outer_ring: float = 1.0 - clampf(absf(d - 0.86) * 28.0, 0.0, 1.0)
			var inner_ring: float = 1.0 - clampf(absf(d - 0.62) * 30.0, 0.0, 1.0)
			var rune_band: float = 1.0 if (d > 0.66 and d < 0.82) else 0.0
			var rune_glyph: float = 1.0 if (rune_band > 0.5 and cos(ang * 10.0) > 0.20 and absf(cos(ang * 20.0 - d * 16.0)) > 0.35) else 0.0
			var a: float = clampf(maxf(maxf(outer_ring * 0.85, inner_ring * 0.68), rune_glyph * 0.88), 0.0, 1.0)
			if a > 0.02:
				img.set_pixel(x, y, Color(0.80, 1.0, 0.92, a))
	return ImageTexture.create_from_image(img)


func _build_contact_shadow_texture() -> ImageTexture:
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(float(sz) * 0.5, float(sz) * 0.5)
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x), float(y)).distance_to(c) / (float(sz) * 0.5)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.8)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	return ImageTexture.create_from_image(img)
