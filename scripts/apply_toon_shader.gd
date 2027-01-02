extends Node3D

## Preserves VRM StandardMaterial3D textures, transparency, alpha-scissor
## settings, and normal maps while switching lighting to stylized cel shading
## with proper skin/hair/cloth material response (eliminating blown-out VRM emission).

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

	var mat_name_lower: String = src.resource_name.to_lower()
	var is_skin: bool = mat_name_lower.contains("skin") or mat_name_lower.contains("face") or mat_name_lower.contains("body")
	var is_hair: bool = mat_name_lower.contains("hair")
	var is_eye: bool = mat_name_lower.contains("eye")

	sm.set_shader_parameter("tint_color", src.albedo_color)
	if src.albedo_texture != null:
		sm.set_shader_parameter("use_albedo_texture", true)
		sm.set_shader_parameter("albedo_texture", src.albedo_texture)
	else:
		sm.set_shader_parameter("use_albedo_texture", false)

	if src.normal_enabled and src.normal_texture != null:
		sm.set_shader_parameter("use_normal_texture", true)
		sm.set_shader_parameter("normal_texture", src.normal_texture)
	else:
		sm.set_shader_parameter("use_normal_texture", false)

	# Material-aware shading parameters for rich fantasy anime-RPG presentation
	if is_skin:
		sm.set_shader_parameter("shadow_color", Color(0.72, 0.56, 0.54, 1.0))
		sm.set_shader_parameter("shadow_threshold", 0.14)
		sm.set_shader_parameter("shadow_softness", 0.20)
		sm.set_shader_parameter("roughness_value", 0.88)
		sm.set_shader_parameter("specular_strength", 0.03)
		sm.set_shader_parameter("rim_strength", 0.14)
	elif is_hair:
		sm.set_shader_parameter("shadow_color", Color(0.54, 0.46, 0.56, 1.0))
		sm.set_shader_parameter("shadow_softness", 0.12)
		sm.set_shader_parameter("roughness_value", 0.52)
		sm.set_shader_parameter("specular_strength", 0.28)
		sm.set_shader_parameter("specular_shininess", 28.0)
		sm.set_shader_parameter("rim_strength", 0.42)
	elif is_eye:
		sm.set_shader_parameter("shadow_color", Color(0.85, 0.85, 0.90, 1.0))
		sm.set_shader_parameter("roughness_value", 0.35)
		sm.set_shader_parameter("specular_strength", 0.30)
		sm.set_shader_parameter("rim_strength", 0.10)
	else:
		sm.set_shader_parameter("shadow_color", Color(0.58, 0.54, 0.66, 1.0))
		sm.set_shader_parameter("roughness_value", maxf(src.roughness, 0.72))
		sm.set_shader_parameter("specular_strength", 0.16)
		sm.set_shader_parameter("rim_strength", 0.36)

	# Disable VRM unlit-style albedo-as-emission on skin/hair/cloth so faces never blow out pure white;
	# preserve intentional colored emissives (e.g., Forest Scout amber eyes, glowing runes).
	var skip_vrm_emission: bool = is_skin or is_hair or (src.emission_texture != null and src.emission_texture == src.albedo_texture)
	if src.emission_enabled and not skip_vrm_emission:
		if src.emission_texture != null:
			sm.set_shader_parameter("use_emission_texture", true)
			sm.set_shader_parameter("emission_texture", src.emission_texture)
			sm.set_shader_parameter("emission_color", src.emission)
			sm.set_shader_parameter("emission_strength", clampf(src.emission_energy_multiplier * 0.45, 0.0, 1.2))
		elif not (src.emission.r > 0.98 and src.emission.g > 0.98 and src.emission.b > 0.98):
			sm.set_shader_parameter("use_emission_texture", false)
			sm.set_shader_parameter("emission_color", src.emission)
			sm.set_shader_parameter("emission_strength", src.emission_energy_multiplier)
		else:
			sm.set_shader_parameter("use_emission_texture", false)
			sm.set_shader_parameter("emission_strength", 0.0)
	else:
		sm.set_shader_parameter("use_emission_texture", false)
		sm.set_shader_parameter("emission_strength", 0.0)

	if src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		sm.set_shader_parameter("alpha_scissor", src.alpha_scissor_threshold)
	return sm


static func apply_to_node(root_node: Node, accent_tint: Color = Color.WHITE) -> int:
	if root_node == null:
		return 0
	return _apply_recursive(root_node, accent_tint)


static func _apply_recursive(node: Node, accent_tint: Color) -> int:
	var applied := 0
	if node is MeshInstance3D:
		applied += _apply_to_mesh_instance(node as MeshInstance3D, accent_tint)
	for child in node.get_children():
		applied += _apply_recursive(child, accent_tint)
	return applied


static func _apply_to_mesh_instance(mesh_instance: MeshInstance3D, accent_tint: Color) -> int:
	if mesh_instance.mesh == null:
		return 0
	var count := 0
	var surface_count := mesh_instance.mesh.get_surface_count()
	for i in range(surface_count):
		var src_mat := mesh_instance.get_active_material(i)
		if src_mat is StandardMaterial3D:
			var std := src_mat as StandardMaterial3D
			var lname: String = std.resource_name.to_lower()
			var is_outfit: bool = not (lname.contains("skin") or lname.contains("face") or lname.contains("eye") or lname.contains("hair") or lname.contains("mouth") or lname.contains("brow"))
			var is_alpha_overlay: bool = (
				std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
				or std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			)
			if is_alpha_overlay:
				var mat := std.duplicate() as StandardMaterial3D
				mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
				mat.roughness = maxf(mat.roughness, 0.65)
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.emission_enabled = false
				mesh_instance.set_surface_override_material(i, mat)
			else:
				var sm: ShaderMaterial = make_toon_material_from_standard(std)
				if sm != null:
					if is_outfit and accent_tint != Color.WHITE:
						sm.set_shader_parameter("tint_color", std.albedo_color * accent_tint)
					elif lname.contains("skin") or lname.contains("face") or lname.contains("body"):
						sm.set_shader_parameter("tint_color", std.albedo_color * Color(0.90, 0.77, 0.69, 1.0))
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
