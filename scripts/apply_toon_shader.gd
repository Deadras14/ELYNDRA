extends Node3D

## Preserves VRM StandardMaterial3D textures, transparency, alpha-scissor
## settings, and normal maps while switching lighting to stylized cel shading.


func _ready() -> void:
	apply_to_node(self)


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
			var mat := (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
			mat.roughness = maxf(mat.roughness, 0.75)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh_instance.set_surface_override_material(i, mat)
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
