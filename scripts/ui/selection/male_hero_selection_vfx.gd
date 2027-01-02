class_name MaleHeroSelectionVFX
extends Node3D

## Exclusive cinematic VFX controller for the MALE HERO in Character Selection (MALE_HERO_SELECTION_VFX).
## Implements:
##   A. SWORD GLOW (emerald & golden emissive blade aura + light following the sword)
##   B. SWORD TRAIL (curved ImmediateMesh ribbon trail following the blade during MALE_HERO_SWORD_SWING)
##   C. MAGIC PARTICLES (golden hero particles, emerald platform particles, sword sparks)
##   D. SELECTION ACTIVATION (emerald energy pulse + illuminated platform ring + golden burst)
##   E. HERO AURA (subtle non-obscuring emerald/golden magical aura + armor/silhouette lights)

const MAX_TRAIL_POINTS: int = 20

var _active: bool = false
var _clock: float = 0.0
var _foot_particles: GPUParticles3D
var _emerald_platform_particles: GPUParticles3D
var _emerald_ring: MeshInstance3D
var _emerald_ring_mat: StandardMaterial3D
var _platform_runes: MeshInstance3D
var _platform_runes_mat: StandardMaterial3D
var _contact_shadow: MeshInstance3D
var _ground_emerald_light: OmniLight3D
var _hero_aura: MeshInstance3D
var _ambient_pulse_timer: float = 5.5
var _hero_aura_mat: StandardMaterial3D
var _pulse_ring: MeshInstance3D
var _pulse_ring_mat: StandardMaterial3D
var _pulse_particles: GPUParticles3D
var _armor_light: OmniLight3D
var _silhouette_light: OmniLight3D

var _sword_ref: Node3D = null
var _sword_particles: GPUParticles3D = null
var _sword_glow: MeshInstance3D = null
var _sword_glow_mat: StandardMaterial3D = null
var _sword_light: OmniLight3D = null

var _trail_mesh_inst: MeshInstance3D = null
var _trail_imm: ImmediateMesh = null
var _trail_mat: StandardMaterial3D = null
var _trail_emitting: bool = false
var _trail_points: Array[Dictionary] = [] # [{base: Vector3, tip: Vector3, age: float}]


func _ready() -> void:
	name = "MALE_HERO_SELECTION_VFX"
	_build_vfx_nodes()
	set_active(false)


func _build_vfx_nodes() -> void:
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.022
	orb_mesh.height = 0.044
	orb_mesh.radial_segments = 6
	orb_mesh.rings = 4
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(1.0, 0.88, 0.48, 0.82)
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(0.96, 0.78, 0.32)
	gold_mat.emission_energy_multiplier = 1.45
	gold_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb_mesh.material = gold_mat

	var em_orb := SphereMesh.new()
	em_orb.radius = 0.020
	em_orb.height = 0.040
	em_orb.radial_segments = 6
	em_orb.rings = 4
	var em_mat := StandardMaterial3D.new()
	em_mat.albedo_color = Color(0.32, 0.94, 0.68, 0.78)
	em_mat.emission_enabled = true
	em_mat.emission = Color(0.24, 0.88, 0.62)
	em_mat.emission_energy_multiplier = 1.4
	em_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	em_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em_orb.material = em_mat

	# C1. Subtle golden particles rising around the male hero's feet
	_foot_particles = GPUParticles3D.new()
	_foot_particles.name = "MaleGoldenFootParticles"
	_foot_particles.amount = 16
	_foot_particles.lifetime = 2.2
	_foot_particles.preprocess = 0.8
	_foot_particles.emitting = false
	_foot_particles.position = Vector3(0.0, 0.32, 0.0)
	var fpm := ParticleProcessMaterial.new()
	fpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	fpm.emission_ring_radius = 0.72
	fpm.emission_ring_inner_radius = 0.36
	fpm.emission_ring_height = 0.08
	fpm.direction = Vector3(0.0, 1.0, 0.0)
	fpm.spread = 14.0
	fpm.initial_velocity_min = 0.18
	fpm.initial_velocity_max = 0.42
	fpm.gravity = Vector3(0.0, 0.04, 0.0)
	fpm.scale_min = 0.45
	fpm.scale_max = 0.85
	_foot_particles.process_material = fpm
	_foot_particles.draw_pass_1 = orb_mesh
	add_child(_foot_particles)

	# C2. Subtle emerald particles near the platform edge
	_emerald_platform_particles = GPUParticles3D.new()
	_emerald_platform_particles.name = "MaleEmeraldPlatformParticles"
	_emerald_platform_particles.amount = 14
	_emerald_platform_particles.lifetime = 2.4
	_emerald_platform_particles.preprocess = 0.6
	_emerald_platform_particles.emitting = false
	_emerald_platform_particles.position = Vector3(0.0, 0.30, 0.0)
	var epm := ParticleProcessMaterial.new()
	epm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	epm.emission_ring_radius = 1.24
	epm.emission_ring_inner_radius = 0.96
	epm.emission_ring_height = 0.06
	epm.direction = Vector3(0.0, 1.0, 0.0)
	epm.spread = 18.0
	epm.initial_velocity_min = 0.14
	epm.initial_velocity_max = 0.32
	epm.gravity = Vector3(0.0, 0.02, 0.0)
	epm.scale_min = 0.40
	epm.scale_max = 0.78
	_emerald_platform_particles.process_material = epm
	_emerald_platform_particles.draw_pass_1 = em_orb
	add_child(_emerald_platform_particles)

	# Emerald magical energy ring around platform
	_emerald_ring = MeshInstance3D.new()
	_emerald_ring.name = "MaleEmeraldPlatformRing"
	var etorus := TorusMesh.new()
	etorus.inner_radius = 1.08
	etorus.outer_radius = 1.20
	etorus.rings = 28
	etorus.ring_segments = 10
	_emerald_ring.mesh = etorus
	_emerald_ring_mat = StandardMaterial3D.new()
	_emerald_ring_mat.albedo_color = Color(0.24, 0.88, 0.64, 0.40)
	_emerald_ring_mat.emission_enabled = true
	_emerald_ring_mat.emission = Color(0.22, 0.86, 0.60)
	_emerald_ring_mat.emission_energy_multiplier = 1.20
	_emerald_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_emerald_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_emerald_ring.material_override = _emerald_ring_mat
	_emerald_ring.position = Vector3(0.0, 0.295, 0.0)
	add_child(_emerald_ring)

	# 2B. Ancient Magic Runes embedded into the circular sanctuary platform surface
	_platform_runes = MeshInstance3D.new()
	_platform_runes.name = "MalePlatformRunes"
	var rune_plane := PlaneMesh.new()
	rune_plane.size = Vector2(2.15, 2.15)
	_platform_runes.mesh = rune_plane
	_platform_runes_mat = StandardMaterial3D.new()
	_platform_runes_mat.albedo_texture = _build_ancient_rune_texture()
	_platform_runes_mat.albedo_color = Color(0.32, 0.92, 0.68, 0.58)
	_platform_runes_mat.emission_enabled = true
	_platform_runes_mat.emission = Color(0.24, 0.90, 0.62)
	_platform_runes_mat.emission_texture = _platform_runes_mat.albedo_texture
	_platform_runes_mat.emission_energy_multiplier = 1.35
	_platform_runes_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_platform_runes_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_platform_runes_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_platform_runes.material_override = _platform_runes_mat
	_platform_runes.position = Vector3(0.0, 0.284, 0.0)
	add_child(_platform_runes)

	# 2C. Convincing grounded contact shadow directly beneath both boots
	_contact_shadow = MeshInstance3D.new()
	_contact_shadow.name = "MaleFootContactShadow"
	var sh_plane := PlaneMesh.new()
	sh_plane.size = Vector2(1.05, 1.05)
	_contact_shadow.mesh = sh_plane
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_texture = _build_contact_shadow_texture()
	sh_mat.albedo_color = Color(0.02, 0.04, 0.04, 0.72)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_contact_shadow.material_override = sh_mat
	_contact_shadow.position = Vector3(0.0, 0.286, 0.0)
	add_child(_contact_shadow)

	# 2D. Subtle emerald ground lighting illuminating shoes & lower coat hem
	_ground_emerald_light = OmniLight3D.new()
	_ground_emerald_light.name = "MaleGroundEmeraldLight"
	_ground_emerald_light.light_color = Color("#46eba8")
	_ground_emerald_light.light_energy = 0.65
	_ground_emerald_light.omni_range = 2.6
	_ground_emerald_light.position = Vector3(0.0, 0.42, 0.32)
	add_child(_ground_emerald_light)

	# E. Subtle Hero Aura (very soft, low-alpha emerald-gold veil — never obscures hero/UI)
	_hero_aura = MeshInstance3D.new()
	_hero_aura.name = "MaleHeroAura"
	var aura_cyl := CylinderMesh.new()
	aura_cyl.top_radius = 0.62
	aura_cyl.bottom_radius = 0.84
	aura_cyl.height = 1.75
	aura_cyl.radial_segments = 20
	aura_cyl.cap_top = false
	aura_cyl.cap_bottom = false
	_hero_aura.mesh = aura_cyl
	_hero_aura_mat = StandardMaterial3D.new()
	_hero_aura_mat.albedo_color = Color(0.42, 0.90, 0.68, 0.07)
	_hero_aura_mat.emission_enabled = true
	_hero_aura_mat.emission = Color(0.54, 0.86, 0.52)
	_hero_aura_mat.emission_energy_multiplier = 0.65
	_hero_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hero_aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hero_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hero_aura_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_hero_aura.material_override = _hero_aura_mat
	_hero_aura.position = Vector3(0.0, 1.15, 0.0)
	add_child(_hero_aura)

	# Armor reflection & golden silhouette rim lights
	_armor_light = OmniLight3D.new()
	_armor_light.name = "MaleArmorReflectionLight"
	_armor_light.light_color = Color("#ffe2a8")
	_armor_light.light_energy = 0.52
	_armor_light.omni_range = 4.2
	_armor_light.position = Vector3(1.1, 1.45, 1.35)
	add_child(_armor_light)

	_silhouette_light = OmniLight3D.new()
	_silhouette_light.name = "MaleGoldenSilhouetteLight"
	_silhouette_light.light_color = Color("#ffd574")
	_silhouette_light.light_energy = 1.05
	_silhouette_light.omni_range = 5.0
	_silhouette_light.position = Vector3(0.45, 1.85, -1.65)
	add_child(_silhouette_light)

	# D. Selection Activation Pulse (emerald pulse ring + golden particle burst)
	_pulse_ring = MeshInstance3D.new()
	_pulse_ring.name = "MaleSelectionPulseRing"
	var ptorus := TorusMesh.new()
	ptorus.inner_radius = 0.96
	ptorus.outer_radius = 1.14
	ptorus.rings = 24
	ptorus.ring_segments = 10
	_pulse_ring.mesh = ptorus
	_pulse_ring_mat = StandardMaterial3D.new()
	_pulse_ring_mat.albedo_color = Color(0.28, 0.94, 0.68, 0.0)
	_pulse_ring_mat.emission_enabled = true
	_pulse_ring_mat.emission = Color(0.32, 0.96, 0.66)
	_pulse_ring_mat.emission_energy_multiplier = 2.0
	_pulse_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pulse_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pulse_ring.material_override = _pulse_ring_mat
	_pulse_ring.position = Vector3(0.0, 0.31, 0.0)
	_pulse_ring.visible = false
	add_child(_pulse_ring)

	_pulse_particles = GPUParticles3D.new()
	_pulse_particles.name = "MaleSelectionPulseParticles"
	_pulse_particles.amount = 20
	_pulse_particles.lifetime = 0.85
	_pulse_particles.one_shot = true
	_pulse_particles.explosiveness = 0.85
	_pulse_particles.emitting = false
	_pulse_particles.position = Vector3(0.0, 0.34, 0.0)
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	ppm.emission_ring_radius = 1.12
	ppm.emission_ring_inner_radius = 0.82
	ppm.emission_ring_height = 0.10
	ppm.direction = Vector3(0.0, 1.0, 0.0)
	ppm.spread = 20.0
	ppm.initial_velocity_min = 1.0
	ppm.initial_velocity_max = 2.1
	ppm.gravity = Vector3(0.0, -0.35, 0.0)
	ppm.scale_min = 0.5
	ppm.scale_max = 1.0
	_pulse_particles.process_material = ppm
	_pulse_particles.draw_pass_1 = orb_mesh
	add_child(_pulse_particles)

	# B. Curved Magical Sword Swing Trail (ImmediateMesh ribbon in world space)
	_trail_imm = ImmediateMesh.new()
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.vertex_color_use_as_albedo = true
	_trail_mat.emission_enabled = true
	_trail_mat.emission = Color(0.42, 0.96, 0.72)
	_trail_mat.emission_energy_multiplier = 1.85
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_trail_mesh_inst = MeshInstance3D.new()
	_trail_mesh_inst.name = "MaleSwordSwingTrail"
	_trail_mesh_inst.mesh = _trail_imm
	_trail_mesh_inst.material_override = _trail_mat
	_trail_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_mesh_inst.top_level = true
	add_child(_trail_mesh_inst)


func attach_sword_vfx(sword_node: Node3D) -> void:
	detach_sword_vfx()
	if sword_node == null or not is_instance_valid(sword_node):
		return
	_sword_ref = sword_node

	# A. Subtle emerald & golden blade glow aura following the sword
	_sword_glow = MeshInstance3D.new()
	_sword_glow.name = "MaleSwordGlowAura"
	var gcap := CapsuleMesh.new()
	gcap.radius = 0.048
	gcap.height = 0.92
	gcap.radial_segments = 10
	gcap.rings = 4
	_sword_glow.mesh = gcap
	_sword_glow_mat = StandardMaterial3D.new()
	_sword_glow_mat.albedo_color = Color(0.46, 0.96, 0.70, 0.22)
	_sword_glow_mat.emission_enabled = true
	_sword_glow_mat.emission = Color(0.68, 0.94, 0.52)
	_sword_glow_mat.emission_energy_multiplier = 1.45
	_sword_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sword_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sword_glow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_sword_glow.material_override = _sword_glow_mat
	_sword_glow.position = Vector3(0.0, -0.58, 0.0)
	_sword_glow.visible = _active
	sword_node.add_child(_sword_glow)

	_sword_light = OmniLight3D.new()
	_sword_light.name = "MaleSwordGlowLight"
	_sword_light.light_color = Color("#7ff5b8")
	_sword_light.light_energy = 0.55
	_sword_light.omni_range = 2.2
	_sword_light.position = Vector3(0.0, -0.55, 0.0)
	_sword_light.visible = _active
	sword_node.add_child(_sword_light)

	# C3. Floating magical sparks around the sword
	_sword_particles = GPUParticles3D.new()
	_sword_particles.name = "MaleSwordMagicParticles"
	_sword_particles.amount = 12
	_sword_particles.lifetime = 1.4
	_sword_particles.emitting = _active
	_sword_particles.position = Vector3(0.0, -0.55, 0.0)
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(0.06, 0.36, 0.06)
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 35.0
	spm.initial_velocity_min = 0.06
	spm.initial_velocity_max = 0.18
	spm.gravity = Vector3(0.0, 0.02, 0.0)
	spm.scale_min = 0.35
	spm.scale_max = 0.70
	_sword_particles.process_material = spm
	var smesh := SphereMesh.new()
	smesh.radius = 0.015
	smesh.height = 0.030
	smesh.radial_segments = 6
	smesh.rings = 4
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.88, 0.96, 0.64, 0.85)
	smat.emission_enabled = true
	smat.emission = Color(0.42, 0.95, 0.70)
	smat.emission_energy_multiplier = 1.65
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smesh.material = smat
	_sword_particles.draw_pass_1 = smesh
	sword_node.add_child(_sword_particles)


func attach_sword_particles(sword_node: Node3D) -> void:
	attach_sword_vfx(sword_node)


func detach_sword_vfx() -> void:
	_trail_emitting = false
	_trail_points.clear()
	if _trail_imm != null:
		_trail_imm.clear_surfaces()
	_sword_ref = null
	if _sword_particles != null and is_instance_valid(_sword_particles):
		_sword_particles.emitting = false
		_sword_particles.queue_free()
	_sword_particles = null
	if _sword_glow != null and is_instance_valid(_sword_glow):
		_sword_glow.queue_free()
	_sword_glow = null
	_sword_glow_mat = null
	if _sword_light != null and is_instance_valid(_sword_light):
		_sword_light.queue_free()
	_sword_light = null


func detach_sword_particles() -> void:
	detach_sword_vfx()


func set_sword_trail_emitting(enabled: bool) -> void:
	_trail_emitting = enabled and _active
	if _sword_glow_mat != null:
		_sword_glow_mat.emission_energy_multiplier = 2.4 if _trail_emitting else 1.45
	if _sword_light != null and is_instance_valid(_sword_light):
		_sword_light.light_energy = 1.15 if _trail_emitting else 0.55


func is_sword_trail_emitting() -> bool:
	return _trail_emitting


func get_sword_trail_point_count() -> int:
	return _trail_points.size()


func set_active(enabled: bool) -> void:
	_active = enabled
	visible = enabled
	if _foot_particles != null:
		_foot_particles.emitting = enabled
	if _emerald_platform_particles != null:
		_emerald_platform_particles.emitting = enabled
	if _emerald_ring != null:
		_emerald_ring.visible = enabled
	if _platform_runes != null:
		_platform_runes.visible = enabled
	if _contact_shadow != null:
		_contact_shadow.visible = enabled
	if _ground_emerald_light != null:
		_ground_emerald_light.visible = enabled
	if _hero_aura != null:
		_hero_aura.visible = enabled
	if _armor_light != null:
		_armor_light.visible = enabled
	if _silhouette_light != null:
		_silhouette_light.visible = enabled
	if _sword_particles != null and is_instance_valid(_sword_particles):
		_sword_particles.emitting = enabled
		_sword_particles.visible = enabled
	if _sword_glow != null and is_instance_valid(_sword_glow):
		_sword_glow.visible = enabled
	if _sword_light != null and is_instance_valid(_sword_light):
		_sword_light.visible = enabled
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
		_pulse_ring.scale = Vector3(0.78, 1.0, 0.78)
		_pulse_ring_mat.albedo_color.a = 0.84
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(_pulse_ring, "scale", Vector3(1.44, 1.0, 1.44), 0.65).set_ease(Tween.EASE_OUT)
		tw.tween_property(_pulse_ring_mat, "albedo_color:a", 0.0, 0.65)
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
		ltw.tween_property(_armor_light, "light_energy", 0.52, 0.55).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not _active:
		return
	_clock += delta
	if _emerald_ring != null and _emerald_ring_mat != null:
		_emerald_ring.rotation.y += delta * 0.45
		_emerald_ring_mat.albedo_color.a = 0.34 + sin(_clock * 1.8) * 0.08
		_emerald_ring_mat.emission_energy_multiplier = 1.15 + sin(_clock * 1.8) * 0.22
	if _platform_runes != null and _platform_runes_mat != null:
		_platform_runes.rotation.y -= delta * 0.14
		_platform_runes_mat.emission_energy_multiplier = 1.20 + sin(_clock * 1.4) * 0.28
	if _hero_aura != null and _hero_aura_mat != null:
		_hero_aura.rotation.y -= delta * 0.25
		_hero_aura_mat.albedo_color.a = 0.055 + sin(_clock * 1.5) * 0.02

	# Occasional soft ambient energy pulse moving around the platform
	_ambient_pulse_timer = maxf(_ambient_pulse_timer - delta, 0.0)
	if _ambient_pulse_timer <= 0.0:
		_ambient_pulse_timer = 7.5
		if _pulse_ring != null and not _pulse_ring.visible and _pulse_ring_mat != null:
			_pulse_ring.visible = true
			_pulse_ring.scale = Vector3(0.86, 1.0, 0.86)
			_pulse_ring_mat.albedo_color.a = 0.48
			var ptw: Tween = create_tween()
			ptw.set_parallel(true)
			ptw.tween_property(_pulse_ring, "scale", Vector3(1.32, 1.0, 1.32), 1.1).set_ease(Tween.EASE_OUT)
			ptw.tween_property(_pulse_ring_mat, "albedo_color:a", 0.0, 1.1)
			ptw.chain().tween_callback(func() -> void:
				if _pulse_ring != null:
					_pulse_ring.visible = false
			)

	_update_sword_trail(delta)


func _build_ancient_rune_texture() -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c := Vector2(float(sz) * 0.5, float(sz) * 0.5)
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x), float(y)).distance_to(c) / (float(sz) * 0.5)
			var ang: float = atan2(float(y) - c.y, float(x) - c.x)
			var outer_ring: float = 1.0 - clampf(absf(d - 0.86) * 28.0, 0.0, 1.0)
			var inner_ring: float = 1.0 - clampf(absf(d - 0.64) * 32.0, 0.0, 1.0)
			var rune_band: float = 1.0 if (d > 0.68 and d < 0.82) else 0.0
			var rune_glyph: float = 1.0 if (rune_band > 0.5 and sin(ang * 12.0) > 0.25 and absf(sin(ang * 24.0 + d * 18.0)) > 0.35) else 0.0
			var a: float = clampf(maxf(maxf(outer_ring * 0.85, inner_ring * 0.65), rune_glyph * 0.90), 0.0, 1.0)
			if a > 0.02:
				img.set_pixel(x, y, Color(0.75, 1.0, 0.86, a))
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


func _update_sword_trail(delta: float) -> void:
	if _trail_imm == null:
		return
	# Age & expire existing ribbon points
	var kept: Array[Dictionary] = []
	for pt in _trail_points:
		var age: float = float(pt["age"]) + delta
		if age < 0.38:
			pt["age"] = age
			kept.append(pt)
	_trail_points = kept

	# Sample live blade base & tip when sword swing trail is active
	if _trail_emitting and _sword_ref != null and is_instance_valid(_sword_ref):
		var base_w: Vector3 = _sword_ref.global_transform * Vector3(0.0, -0.18, 0.0)
		var tip_w: Vector3 = _sword_ref.global_transform * Vector3(0.0, -1.08, 0.0)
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
		var col_base := Color(0.24, 0.90, 0.62, fade * 0.55)
		var col_tip := Color(1.0, 0.88, 0.44, fade * 0.85)
		_trail_imm.surface_set_color(col_base)
		_trail_imm.surface_add_vertex(pt["base"] as Vector3)
		_trail_imm.surface_set_color(col_tip)
		_trail_imm.surface_add_vertex(pt["tip"] as Vector3)
	_trail_imm.surface_end()
