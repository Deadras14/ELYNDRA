extends Node3D

const TOON_SHADER_PATH := "res://assets/shaders/toon_character.gdshader"

static var _cached_shader: Shader = null


func _ready() -> void:
	apply_to_node(self)


static func get_toon_shader() -> Shader:
	if _cached_shader == null:
		_cached_shader = load(TOON_SHADER_PATH) as Shader
	return _cached_shader


static func apply_to_node(root_node: Node) -> int:
	var shader := get_toon_shader()
	if shader == null or root_node == null:
		push_warning("apply_toon_shader: could not load shader at %s" % TOON_SHADER_PATH)
		return 0
	return _apply_recursive(root_node, shader)


static func _apply_recursive(node: Node, shader: Shader) -> int:
	var applied := 0
	if node is MeshInstance3D:
		applied += _apply_to_mesh_instance(node as MeshInstance3D, shader)
	for child in node.get_children():
		applied += _apply_recursive(child, shader)
	return applied


static func _apply_to_mesh_instance(mesh_instance: MeshInstance3D, shader: Shader) -> int:
	if mesh_instance.mesh == null:
		return 0
	var count := 0
	var surface_count := mesh_instance.mesh.get_surface_count()
	for i in range(surface_count):
		var src_mat := mesh_instance.get_active_material(i)
		var shader_mat := ShaderMaterial.new()
		shader_mat.shader = shader

		if src_mat is BaseMaterial3D:
			var base_mat := src_mat as BaseMaterial3D
			shader_mat.set_shader_parameter("albedo_color", base_mat.albedo_color)
			if base_mat.albedo_texture != null:
				shader_mat.set_shader_parameter("albedo_texture", base_mat.albedo_texture)
				shader_mat.set_shader_parameter("use_albedo_texture", true)
			else:
				shader_mat.set_shader_parameter("use_albedo_texture", false)
		else:
			shader_mat.set_shader_parameter("albedo_color", Color.WHITE)
			shader_mat.set_shader_parameter("use_albedo_texture", false)

		mesh_instance.set_surface_override_material(i, shader_mat)
		count += 1
	return count
