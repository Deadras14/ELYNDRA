extends SceneTree

func _init() -> void:
	for path in [
		"res://assets/characters/male/HERO_MALE_ANIMATED.glb",
		"res://assets/characters/female/HERO_FEMALE_ANIMATED.glb",
	]:
		print("=== %s ===" % path)
		var scene := load(path) as PackedScene
		if scene == null:
			print("  FAILED TO LOAD")
			continue
		var inst := scene.instantiate()
		var skel := _find_type(inst, "Skeleton3D") as Skeleton3D
		var ap := _find_type(inst, "AnimationPlayer") as AnimationPlayer
		print("  Skeleton3D bones=%d" % (skel.get_bone_count() if skel else 0))
		if ap != null:
			var anims := ap.get_animation_list()
			print("  AnimationPlayer clips (%d): %s" % [anims.size(), str(anims)])
			for a_name in anims:
				var a := ap.get_animation(a_name)
				print("    - %s: length=%.2fs tracks=%d" % [a_name, a.length, a.get_track_count()])
		else:
			print("  NO AnimationPlayer FOUND")
		inst.free()
	quit()

func _find_type(node: Node, cls: String) -> Node:
	if node.is_class(cls):
		return node
	for c in node.get_children():
		var f := _find_type(c, cls)
		if f != null:
			return f
	return null
