class_name FrostPulseEffect
extends Node3D

const ICE_IMPACT_VFX_SCENE: PackedScene = preload("res://assets/vfx/elemental_spells/ice_impact/ice_impact.tscn")

static var _shared_torus: TorusMesh = null
static var _shared_disc: CylinderMesh = null
static var _shared_shard: CylinderMesh = null


static func _ensure_shared_meshes() -> void:
	if _shared_torus == null:
		_shared_torus = TorusMesh.new()
		_shared_torus.inner_radius = 0.78
		_shared_torus.outer_radius = 1.0
		_shared_torus.rings = 24
		_shared_torus.ring_segments = 6
	if _shared_disc == null:
		_shared_disc = CylinderMesh.new()
		_shared_disc.top_radius = 1.0
		_shared_disc.bottom_radius = 1.0
		_shared_disc.height = 0.04
		_shared_disc.radial_segments = 20
	if _shared_shard == null:
		_shared_shard = CylinderMesh.new()
		_shared_shard.top_radius = 0.02
		_shared_shard.bottom_radius = 0.14
		_shared_shard.height = 0.95
		_shared_shard.radial_segments = 5


func play(origin: Vector3, target_radius: float) -> void:
	_ensure_shared_meshes()
	global_position = Vector3(origin.x, origin.y + 0.08, origin.z)
	if ICE_IMPACT_VFX_SCENE != null and get_parent() != null:
		var ice_fx: Node3D = ICE_IMPACT_VFX_SCENE.instantiate() as Node3D
		if ice_fx != null:
			ice_fx.name = "ElementalIceImpactFX"
			if DisplayServer.get_name() == "headless":
				for c in ice_fx.get_children():
					if c is AudioStreamPlayer3D:
						(c as AudioStreamPlayer3D).volume_db = -80.0
			get_parent().add_child(ice_fx)
			ice_fx.global_position = global_position

	var ring := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.54, 0.90, 1.0, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.35, 0.82, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.mesh = _shared_torus
	ring.material_override = mat
	ring.scale = Vector3(0.35, 0.25, 0.35)
	add_child(ring)

	var disc := MeshInstance3D.new()
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.68, 0.94, 1.0, 0.32)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.mesh = _shared_disc
	disc.material_override = dmat
	disc.scale = Vector3(0.35, 1.0, 0.35)
	add_child(disc)

	var end_r: float = maxf(target_radius, 0.5)
	var tw: Tween = create_tween()
	tw.tween_property(ring, "scale", Vector3(end_r, 0.45, end_r), 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(disc, "scale", Vector3(end_r, 1.0, end_r), 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.38)
	tw.parallel().tween_property(dmat, "albedo_color:a", 0.0, 0.36)

	var shard_mat := StandardMaterial3D.new()
	shard_mat.albedo_color = Color(0.76, 0.96, 1.0, 0.85)
	shard_mat.emission_enabled = true
	shard_mat.emission = Color(0.45, 0.85, 1.0)
	shard_mat.emission_energy_multiplier = 1.6
	shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in range(6):
		var ang: float = (float(i) / 6.0) * TAU
		var shard := MeshInstance3D.new()
		shard.mesh = _shared_shard
		shard.material_override = shard_mat
		var dist: float = end_r * 0.62
		shard.position = Vector3(cos(ang) * dist, -0.35, sin(ang) * dist)
		shard.rotation = Vector3(sin(ang) * 0.18, ang, -cos(ang) * 0.18)
		add_child(shard)
		tw.parallel().tween_property(shard, "position:y", 0.42, 0.22).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(shard_mat, "albedo_color:a", 0.0, 0.40)

	tw.finished.connect(queue_free)
