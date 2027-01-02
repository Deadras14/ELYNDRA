class_name MaleHeroSelectionVFX
extends Node3D

## Exclusive visual presentation for the MALE HERO in Character Selection (MALE_HERO_SELECTION_VFX).
## Features golden foot particles, emerald platform energy, sword-attached particles,
## subtle armor reflection light, soft golden silhouette highlight, and selection pulse.
## Mobile-optimized GPU particles; strictly isolated from Female Hero selection VFX.

var _active: bool = false
var _clock: float = 0.0
var _foot_particles: GPUParticles3D
var _emerald_ring: MeshInstance3D
var _emerald_ring_mat: StandardMaterial3D
var _pulse_ring: MeshInstance3D
var _pulse_ring_mat: StandardMaterial3D
var _pulse_particles: GPUParticles3D
var _armor_light: OmniLight3D
var _silhouette_light: OmniLight3D
var _sword_particles: GPUParticles3D = null


func _ready() -> void:
	name = "MALE_HERO_SELECTION_VFX"
	_build_vfx_nodes()
	set_active(false)


func _build_vfx_nodes() -> void:
	# 1. Subtle golden particles rising gently around the male hero's feet
	_foot_particles = GPUParticles3D.new()
	_foot_particles.name = "MaleGoldenFootParticles"
	_foot_particles.amount = 18
	_foot_particles.lifetime = 2.2
	_foot_particles.preprocess = 0.8
	_foot_particles.emitting = false
	_foot_particles.position = Vector3(0.0, 0.32, 0.0)
	var fpm := ParticleProcessMaterial.new()
	fpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	fpm.emission_ring_radius = 0.72
	fpm.emission_ring_inner_radius = 0.38
	fpm.emission_ring_height = 0.08
	fpm.direction = Vector3(0.0, 1.0, 0.0)
	fpm.spread = 14.0
	fpm.initial_velocity_min = 0.18
	fpm.initial_velocity_max = 0.42
	fpm.gravity = Vector3(0.0, 0.04, 0.0)
	fpm.scale_min = 0.45
	fpm.scale_max = 0.90
	fpm.color = Color(0.98, 0.84, 0.42, 0.75)
	_foot_particles.process_material = fpm
	var fmesh := SphereMesh.new()
	fmesh.radius = 0.022
	fmesh.height = 0.044
	fmesh.radial_segments = 6
	fmesh.rings = 4
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.88, 0.48, 0.82)
	fmat.emission_enabled = true
	fmat.emission = Color(0.96, 0.78, 0.32)
	fmat.emission_energy_multiplier = 1.5
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmesh.material = fmat
	_foot_particles.draw_pass_1 = fmesh
	add_child(_foot_particles)

	# 2. Gentle emerald magical energy ring flowing around the sanctuary platform
	_emerald_ring = MeshInstance3D.new()
	_emerald_ring.name = "MaleEmeraldPlatformRing"
	var etorus := TorusMesh.new()
	etorus.inner_radius = 1.08
	etorus.outer_radius = 1.20
	etorus.rings = 28
	etorus.ring_segments = 10
	_emerald_ring.mesh = etorus
	_emerald_ring_mat = StandardMaterial3D.new()
	_emerald_ring_mat.albedo_color = Color(0.24, 0.88, 0.64, 0.42)
	_emerald_ring_mat.emission_enabled = true
	_emerald_ring_mat.emission = Color(0.22, 0.86, 0.60)
	_emerald_ring_mat.emission_energy_multiplier = 1.25
	_emerald_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_emerald_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_emerald_ring.material_override = _emerald_ring_mat
	_emerald_ring.position = Vector3(0.0, 0.295, 0.0)
	add_child(_emerald_ring)

	# 4. Subtle warm light reflection on armor & clothing
	_armor_light = OmniLight3D.new()
	_armor_light.name = "MaleArmorReflectionLight"
	_armor_light.light_color = Color("#ffe2a8")
	_armor_light.light_energy = 0.52
	_armor_light.omni_range = 4.2
	_armor_light.position = Vector3(1.1, 1.45, 1.35)
	add_child(_armor_light)

	# 5. Soft golden highlight around the male hero's silhouette
	_silhouette_light = OmniLight3D.new()
	_silhouette_light.name = "MaleGoldenSilhouetteLight"
	_silhouette_light.light_color = Color("#ffd574")
	_silhouette_light.light_energy = 1.05
	_silhouette_light.omni_range = 5.0
	_silhouette_light.position = Vector3(0.45, 1.85, -1.65)
	add_child(_silhouette_light)

	# 6. Selection energy pulse wave + burst
	_pulse_ring = MeshInstance3D.new()
	_pulse_ring.name = "MaleSelectionPulseRing"
	var ptorus := TorusMesh.new()
	ptorus.inner_radius = 0.96
	ptorus.outer_radius = 1.14
	ptorus.rings = 24
	ptorus.ring_segments = 10
	_pulse_ring.mesh = ptorus
	_pulse_ring_mat = StandardMaterial3D.new()
	_pulse_ring_mat.albedo_color = Color(0.98, 0.84, 0.42, 0.0)
	_pulse_ring_mat.emission_enabled = true
	_pulse_ring_mat.emission = Color(0.96, 0.82, 0.36)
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
	ppm.color = Color(0.98, 0.86, 0.46, 0.85)
	_pulse_particles.process_material = ppm
	_pulse_particles.draw_pass_1 = fmesh
	add_child(_pulse_particles)


func attach_sword_particles(sword_node: Node3D) -> void:
	detach_sword_particles()
	if sword_node == null or not is_instance_valid(sword_node):
		return
	# 3. Small floating magical particles around the sword blade
	_sword_particles = GPUParticles3D.new()
	_sword_particles.name = "MaleSwordMagicParticles"
	_sword_particles.amount = 12
	_sword_particles.lifetime = 1.4
	_sword_particles.emitting = _active
	_sword_particles.position = Vector3(0.0, -0.52, 0.0)
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(0.06, 0.34, 0.06)
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 35.0
	spm.initial_velocity_min = 0.06
	spm.initial_velocity_max = 0.18
	spm.gravity = Vector3(0.0, 0.02, 0.0)
	spm.scale_min = 0.35
	spm.scale_max = 0.70
	spm.color = Color(0.45, 0.95, 0.76, 0.78)
	_sword_particles.process_material = spm
	var smesh := SphereMesh.new()
	smesh.radius = 0.015
	smesh.height = 0.030
	smesh.radial_segments = 6
	smesh.rings = 4
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.75, 0.98, 0.84, 0.80)
	smat.emission_enabled = true
	smat.emission = Color(0.38, 0.94, 0.72)
	smat.emission_energy_multiplier = 1.6
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smesh.material = smat
	_sword_particles.draw_pass_1 = smesh
	sword_node.add_child(_sword_particles)


func detach_sword_particles() -> void:
	if _sword_particles != null and is_instance_valid(_sword_particles):
		_sword_particles.emitting = false
		_sword_particles.queue_free()
	_sword_particles = null


func set_active(enabled: bool) -> void:
	_active = enabled
	visible = enabled
	if _foot_particles != null:
		_foot_particles.emitting = enabled
	if _emerald_ring != null:
		_emerald_ring.visible = enabled
	if _armor_light != null:
		_armor_light.visible = enabled
	if _silhouette_light != null:
		_silhouette_light.visible = enabled
	if _sword_particles != null and is_instance_valid(_sword_particles):
		_sword_particles.emitting = enabled
		_sword_particles.visible = enabled
	if not enabled and _pulse_ring != null:
		_pulse_ring.visible = false


func is_vfx_active() -> bool:
	return _active


func trigger_selection_pulse() -> void:
	if not _active:
		return
	if _pulse_ring != null and _pulse_ring_mat != null:
		_pulse_ring.visible = true
		_pulse_ring.scale = Vector3(0.78, 1.0, 0.78)
		_pulse_ring_mat.albedo_color.a = 0.82
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(_pulse_ring, "scale", Vector3(1.42, 1.0, 1.42), 0.65).set_ease(Tween.EASE_OUT)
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
