extends SceneTree

func _init() -> void:
	for path in [
		"res://assets/characters/male/HERO_MALE.glb",
		"res://assets/characters/female/HERO_FEMALE.glb",
		"res://blender/characters/male/HERO_MALE.glb",
		"res://blender/characters/female/HERO_FEMALE.glb",
	]:
		print("=== %s ===" % path)
		var scene := load(path) as PackedScene
		if scene == null:
			print("  FAILED TO LOAD")
			continue
		var inst := scene.instantiate()
		_dump_node(inst, 1)
		inst.free()
	quit()

func _dump_node(node: Node, depth: int) -> void:
	var pad := "  ".repeat(depth)
	var extra := ""
	if node is Skeleton3D:
		var skel := node as Skeleton3D
		extra = " (bones=%d)" % skel.get_bone_count()
		print("%s%s [%s]%s" % [pad, node.name, node.get_class(), extra])
		var sample := []
		for i in range(min(skel.get_bone_count(), 12)):
			sample.append(skel.get_bone_name(i))
		print("%s  sample bones: %s" % [pad, str(sample)])
	elif node is AnimationPlayer:
		var ap := node as AnimationPlayer
		print("%s%s [%s] anims=%s" % [pad, node.name, node.get_class(), str(ap.get_animation_list())])
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var sc := mi.mesh.get_surface_count() if mi.mesh != null else 0
		print("%s%s [%s] surfaces=%d" % [pad, node.name, node.get_class(), sc])
	else:
		if depth <= 3:
			print("%s%s [%s]" % [pad, node.name, node.get_class()])
	for child in node.get_children():
		_dump_node(child, depth + 1)
