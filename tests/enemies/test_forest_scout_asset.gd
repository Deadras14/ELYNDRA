extends SceneTree

const GLB_PATH: String = "res://assets/enemies/forest_scout/FOREST_SCOUT.glb"
const PREVIEW_SCENE_PATH: String = "res://scenes/enemies/forest_scout_preview.tscn"
const REQUIRED_CLIPS: Array[String] = [
	"ANIM_IDLE",
	"ANIM_PATROL",
	"ANIM_CHASE",
	"ANIM_ALERT",
	"ANIM_TELEGRAPH",
	"ANIM_ATTACK",
	"ANIM_HURT",
	"ANIM_DEFEATED",
]
const NON_LOOPING_CLIPS: Array[String] = [
	"ANIM_ALERT",
	"ANIM_TELEGRAPH",
	"ANIM_ATTACK",
	"ANIM_HURT",
	"ANIM_DEFEATED",
]

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS: %s" % msg)
	else:
		print("  FAIL: %s" % msg)
		_failures += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== FOREST SCOUT PHASE 4B-1 ASSET TEST ===")
	var packed: PackedScene = load(GLB_PATH) as PackedScene
	_check(packed != null, "GLB loads as PackedScene")
	if packed == null:
		quit(1)
		return

	var inst: Node3D = packed.instantiate() as Node3D
	root.add_child(inst)
	await process_frame

	var skel: Skeleton3D = _find_node_of_type(inst, "Skeleton3D") as Skeleton3D
	_check(skel != null, "Skeleton3D present")
	if skel != null:
		_check(skel.get_bone_count() == 13, "Bone count == 13 (actual=%d)" % skel.get_bone_count())
		for bname in ["Root", "Hips", "Spine", "Head", "UpperArm.L", "LowerArm.L", "UpperArm.R", "LowerArm.R", "UpperLeg.L", "LowerLeg.L", "UpperLeg.R", "LowerLeg.R", "Weapon"]:
			_check(skel.find_bone(bname) >= 0, "Bone exists: %s" % bname)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(inst, meshes)
	var min_y: float = 1e+6
	var max_y: float = -1e+6
	var mat_names: Dictionary = {}
	var textured_mats: int = 0
	var tri_total: int = 0
	for mi in meshes:
		if mi.mesh == null:
			continue
		var aabb: AABB = mi.global_transform * mi.mesh.get_aabb()
		min_y = minf(min_y, aabb.position.y)
		max_y = maxf(max_y, aabb.end.y)
		for s in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(s)
			if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
				tri_total += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var mat: Material = mi.get_active_material(s)
			if mat is StandardMaterial3D and not mat_names.has(mat.resource_name):
				mat_names[mat.resource_name] = true
				var sm: StandardMaterial3D = mat as StandardMaterial3D
				if sm.albedo_texture != null:
					textured_mats += 1

	_check(tri_total > 500 and tri_total <= 5000, "Triangle budget 500-5000 (actual=%d)" % tri_total)
	_check(mat_names.size() <= 6, "Material slot count <= 6 (actual=%d %s)" % [mat_names.size(), str(mat_names.keys())])
	_check(textured_mats >= 3, "Textured materials >= 3 (actual=%d)" % textured_mats)
	_check(absf(min_y) <= 0.03, "Grounded boot min_y ~= 0.0 (actual=%.4f)" % min_y)
	_check(max_y >= 1.75 and max_y <= 2.15, "Height in 1.75-2.15m (actual=%.3f)" % max_y)

	var ap: AnimationPlayer = _find_node_of_type(inst, "AnimationPlayer") as AnimationPlayer
	_check(ap != null, "AnimationPlayer present")
	if ap != null:
		for clip in REQUIRED_CLIPS:
			var has_clip: bool = ap.has_animation(StringName(clip))
			_check(has_clip, "Clip exists: %s" % clip)
			if has_clip:
				var anim: Animation = ap.get_animation(StringName(clip))
				_check(anim.length > 0.25, "Clip %s duration=%.2fs" % [clip, anim.length])
				var root_idx: int = skel.find_bone("Root") if skel != null else -1
				if root_idx >= 0:
					ap.play(StringName(clip), 0.0)
					var max_drift: float = 0.0
					for step in range(5):
						var t: float = (float(step) / 4.0) * anim.length
						ap.seek(t, true)
						await process_frame
						var rp: Vector3 = skel.get_bone_global_pose(root_idx).origin
						max_drift = maxf(max_drift, Vector2(rp.x, rp.z).length())
					_check(max_drift <= 0.005, "Clip %s in-place Root XZ drift=%.4fm" % [clip, max_drift])

	inst.queue_free()
	await process_frame

	# Verify dedicated preview scene loads & plays every clip without AI
	var preview_packed: PackedScene = load(PREVIEW_SCENE_PATH) as PackedScene
	_check(preview_packed != null, "Preview scene loads")
	if preview_packed != null:
		var preview: Node3D = preview_packed.instantiate() as Node3D
		root.add_child(preview)
		await process_frame
		for clip in REQUIRED_CLIPS:
			var ok: bool = bool(preview.call("play_clip", clip))
			_check(ok, "Preview plays %s" % clip)
			await process_frame
		preview.queue_free()
		await process_frame

	if _failures == 0:
		print("FOREST_SCOUT_ASSET_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("FOREST_SCOUT_ASSET_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect_meshes(c, out)


func _find_node_of_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for c in node.get_children():
		var f: Node = _find_node_of_type(c, type_name)
		if f != null:
			return f
	return null
