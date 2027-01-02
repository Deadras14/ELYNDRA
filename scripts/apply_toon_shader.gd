extends Node3D

## Preserves VRM StandardMaterial3D textures, transparency, alpha-scissor
## settings, and normal maps while switching lighting to stylized cel shading.

const TOON_SHADER_PATH := "res://shaders/stylized/elyndra_toon.gdshader"
static var _cached_toon_shader: Shader = null


func _ready() -> void:
	apply_to_node(self)


static func get_toon_shader() -> Shader:
	if _cached_toon_shader == null:
		_cached_toon_shader = load(TOON_SHADER_PATH) as Shader
	return _cached_toon_shader


static func make_toon_material_from_standard(src: StandardMaterial3D) -> ShaderMaterial:
	var shader: Shader = get_toon_shader()
	if shader == null or src == null:
		return null
	var sm := ShaderMaterial.new()
	sm.shader = shader
	sm.set_shader_parameter("tint_color", src.albedo_color)
	if src.albedo_texture != null:
		sm.set_shader_parameter("use_albedo_texture", true)
		sm.set_shader_parameter("albedo_texture", src.albedo_texture)
	else:
		sm.set_shader_parameter("use_albedo_texture", false)
	sm.set_shader_parameter("roughness_value", maxf(src.roughness, 0.72))
	if src.emission_enabled:
		if src.emission_texture != null:
			sm.set_shader_parameter("use_emission_texture", true)
			sm.set_shader_parameter("emission_texture", src.emission_texture)
			sm.set_shader_parameter("emission_color", src.emission)
			sm.set_shader_parameter("emission_strength", clampf(src.emission_energy_multiplier, 0.0, 2.0))
		elif not (src.emission.r > 0.98 and src.emission.g > 0.98 and src.emission.b > 0.98):
			# Skip solid pure-white fallback emission exported on VRM skin/cloth/hair surfaces
			# while preserving intentional colored emissives (e.g. Forest Scout amber eyes).
			sm.set_shader_parameter("use_emission_texture", false)
			sm.set_shader_parameter("emission_color", src.emission)
			sm.set_shader_parameter("emission_strength", src.emission_energy_multiplier)
		else:
			sm.set_shader_parameter("use_emission_texture", false)
			sm.set_shader_parameter("emission_strength", 0.0)
	if src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		sm.set_shader_parameter("alpha_scissor", src.alpha_scissor_threshold)
	return sm


static func apply_to_node(root_node: Node) -> int:
	if root_node == null:
		return 0
	return _apply_recursive(root_node)


static func _apply_recursive(node: Node) -> int:
	var applied := 0
	if node is MeshInstance3D:
		applied += _apply_to_mesh_instance(node as MeshInstance3D)
	for child in node.get_children():
		applied += _apply_recursive(child)
	return applied


static func _apply_to_mesh_instance(mesh_instance: MeshInstance3D) -> int:
	if mesh_instance.mesh == null:
		return 0
	var count := 0
	var surface_count := mesh_instance.mesh.get_surface_count()
	for i in range(surface_count):
		var src_mat := mesh_instance.get_active_material(i)
		if src_mat is StandardMaterial3D:
			var std := src_mat as StandardMaterial3D
			# Keep full alpha-blended overlays (e.g. eye highlights) as StandardMaterial3D toon
			if std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				var mat := std.duplicate() as StandardMaterial3D
				mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
				mat.roughness = maxf(mat.roughness, 0.75)
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mesh_instance.set_surface_override_material(i, mat)
			else:
				var sm: ShaderMaterial = make_toon_material_from_standard(std)
				if sm != null:
					mesh_instance.set_surface_override_material(i, sm)
			count += 1
		elif src_mat is BaseMaterial3D:
			var mat := (src_mat as BaseMaterial3D).duplicate() as BaseMaterial3D
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
			mat.roughness = maxf(mat.roughness, 0.75)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh_instance.set_surface_override_material(i, mat)
			count += 1
	return count
