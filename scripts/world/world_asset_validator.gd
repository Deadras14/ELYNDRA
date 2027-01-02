class_name WorldAssetValidator
extends RefCounted

## Phase 8 — World Asset, Material & NPC Integrity Validator.
## Audits a live world scene to ensure zero missing textures/materials on major structures,
## zero bright glaring unshaded floating rectangles, valid environment/lighting, and valid NPC rigs.


static func validate_world(world_root: Node) -> Dictionary:
	var issues: Array[String] = []
	var untextured_gray_structures: Array[String] = []
	var glaring_floating_blocks: Array[String] = []
	var broken_npcs: Array[String] = []

	if world_root == null or not is_instance_valid(world_root):
		return {"valid": false, "issues": ["world_root is null"]}

	var has_env: bool = false
	var has_light: bool = false
	var checked_meshes: int = 0
	var checked_npcs: int = 0

	var stack: Array[Node] = [world_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is WorldEnvironment and (n as WorldEnvironment).environment != null:
			has_env = true
		elif n is DirectionalLight3D:
			has_light = true
		elif n is QuestNPC:
			checked_npcs += 1
			var qnpc: QuestNPC = n as QuestNPC
			var info: Dictionary = qnpc.get_debug_info()
			var min_anims: int = 4 if qnpc.model_path.contains("SK_Knight") else 11
			if not bool(info.get("model_loaded", false)) or not bool(info.get("has_skeleton", false)) or int(info.get("animation_count", 0)) < min_anims:
				broken_npcs.append(qnpc.npc_id)
		elif n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.visible and mi.mesh != null:
				checked_meshes += 1
				var aabb: AABB = mi.mesh.get_aabb()
				var max_dim: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
				var mat: Material = mi.material_override
				if mat == null and mi.mesh.get_surface_count() > 0:
					mat = mi.get_active_material(0)
				if mat is StandardMaterial3D:
					var sm: StandardMaterial3D = mat as StandardMaterial3D
					# Flag large untextured flat gray placeholder structures (walls/buildings > 3.5m)
					if max_dim > 3.5 and sm.albedo_texture == null and _is_flat_gray(sm.albedo_color):
						untextured_gray_structures.append(str(mi.get_path()))
					# Flag glaring unshaded emissive rectangles/prisms (emission > 2.0)
					if sm.emission_enabled and sm.emission_energy_multiplier > 2.0 and (mi.mesh is BoxMesh or mi.mesh is PrismMesh):
						glaring_floating_blocks.append(str(mi.get_path()))
		for c in n.get_children():
			stack.append(c)

	if not has_env:
		issues.append("Missing WorldEnvironment")
	if not has_light:
		issues.append("Missing DirectionalLight3D")
	if not untextured_gray_structures.is_empty():
		issues.append("Untextured gray structures: %s" % ", ".join(PackedStringArray(untextured_gray_structures)))
	if not glaring_floating_blocks.is_empty():
		issues.append("Glaring emissive floating blocks: %s" % ", ".join(PackedStringArray(glaring_floating_blocks)))
	if not broken_npcs.is_empty():
		issues.append("Broken NPCs: %s" % ", ".join(PackedStringArray(broken_npcs)))

	return {
		"valid": issues.is_empty(),
		"issues": issues,
		"checked_meshes": checked_meshes,
		"checked_npcs": checked_npcs,
		"untextured_gray_structures": untextured_gray_structures,
		"glaring_floating_blocks": glaring_floating_blocks,
		"broken_npcs": broken_npcs,
	}


static func _is_flat_gray(c: Color) -> bool:
	var spread: float = maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
	return spread < 0.08 and c.r > 0.25 and c.r < 0.78
