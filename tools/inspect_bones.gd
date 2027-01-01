extends SceneTree

func _init() -> void:
	for path in [
		"res://blender/characters/male/HERO_MALE.glb",
		"res://blender/characters/female/HERO_FEMALE.glb",
	]:
		print("=== %s ===" % path)
		var scene := load(path) as PackedScene
		var inst := scene.instantiate()
		var skel := _find_skeleton(inst)
		if skel != null:
			var core := []
			for i in range(skel.get_bone_count()):
				var bn := skel.get_bone_name(i)
				if bn.begins_with("J_Bip_") or bn == "Root":
					core.append(bn)
			print("  core bones (%d): %s" % [core.size(), str(core)])
		inst.free()
	quit()

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null
