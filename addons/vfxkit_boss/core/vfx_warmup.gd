extends RefCounted
## Owned by the manager (VFXBoss.warm_up). Every asked attack is loaded and drawn once in a small viewport with a
## world of its own that never goes on screen, so files, meshes and shaders are ready before the first cast.

const EFFECTS := "res://addons/vfxkit_boss/effects"
const SLICE_US := 3500
const MAX_BATCH := 6
const FAR := AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
# The warm-up camera sees layer 1 only. A part that waits its turn is put on layer 2: the lights still reach it, so
# Godot 4.5 to 4.7 can take it off their lists (with no layer at all they print an error line). Godot 4.3 has no
# such fault and cannot keep layer 2 out of the shadows, so there the part gets no layer, as before.
const SHOWN := 1
var _hidden := 2 if Engine.get_version_info().hex >= 0x040400 else 0

var _ready := {}   # [id, viewport settings] -> true
var _busy := false
var _jobs := {}
var _closing := false
# Materials the attacks make in code, kept after the warm-up: Godot drops the shader of a material with its last user.
var _kept := {}
# The tree's process_frame, passed on: finish_read() can end every wait without it.
signal _frame

class Job extends RefCounted:
	signal done
	# The bound job keeps itself alive until the frame comes.
	func wake(_keep: RefCounted) -> void:
		done.emit()

## Every attack that has a folder in effects/.
static func installed() -> Array[StringName]:
	var out: Array[StringName] = []
	for d in DirAccess.get_directories_at(EFFECTS):
		if not VfxBossRegistry.path_of(StringName(d)).is_empty():
			out.append(StringName(d))
	out.sort()
	return out

## Called when the manager leaves the tree, for example when the game closes. Every waiting warm-up ends now, so
## nothing of it is left at exit. A caller that awaits is told at the next frame: a game that goes on has one, so
## the caller goes on; a game that closes has none, so it is not woken.
func finish_read() -> void:
	var waiting := _jobs.keys()
	_closing = true
	_frame.emit()
	_jobs.clear()
	_busy = false
	_closing = false
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for job: Job in waiting:
			tree.process_frame.connect(job.wake.bind(job), CONNECT_ONE_SHOT)

func _tick() -> void:
	_frame.emit()

# The next frame, or at once while closing.
func _next(tree: SceneTree) -> void:
	if _closing:
		return
	if not tree.process_frame.is_connected(_tick):
		tree.process_frame.connect(_tick)
	await _frame

# A node of the warm-up. While closing, the tree is busy and frees it itself.
func _drop(node: Variant) -> void:      # not typed: it may already be freed
	if is_instance_valid(node):
		if _closing:
			node.queue_free()
		else:
			node.free()

## Await the result: nothing when the work is already done, else the signal that tells its end.
func run(scenes: Dictionary, ids: Array, progress: Callable) -> Variant:
	var job := Job.new()
	_jobs[job] = true
	_work(job, scenes, ids, progress)
	return job.done if _jobs.has(job) else null

func _work(job: Job, scenes: Dictionary, ids: Array, progress: Callable) -> void:
	await _run(scenes, ids, progress)
	if _jobs.erase(job) and not _closing:
		job.done.emit()

func _run(scenes: Dictionary, ids: Array, progress: Callable) -> void:
	if _closing:
		return
	var tree := Engine.get_main_loop() as SceneTree
	var root := tree.root
	var want: Array[StringName] = []
	# The ids may be strings or StringNames.
	var asked: Array = ids
	if asked.is_empty():
		asked = installed()
	for a: Variant in asked:
		var asked_id := StringName(str(a))
		if not want.has(asked_id):
			want.append(asked_id)
	# Two calls at the same time share the work.
	var waited := 0
	while _busy and waited < 3600:
		waited += 1
		await _next(tree)
		if _closing:
			return
	_busy = true
	var camera := root.get_camera_3d()
	var env: Environment = camera.environment if camera and camera.environment else (root.find_world_3d().environment if root.find_world_3d() else null)
	var config := [root.msaa_3d, root.use_hdr_2d, root.scaling_3d_mode, root.scaling_3d_scale, root.use_taa, root.screen_space_aa, env.get_instance_id() if env else 0]
	# Ready means: for this viewport setup, this scene and these kinds of lights. Another level is warmed again.
	var level := _level_key(tree, _light_kinds(root))
	var todo: Array[StringName] = []
	for id in want:
		if not _ready.has([id, config, level]):
			todo.append(id)
	var total := want.size()
	var done := total - todo.size()
	_tell(progress, done, total)
	if not todo.is_empty():
		# A call from _ready() can find the root still adding the main scene.
		await _next(tree)
		if _closing:
			return
		var kinds := _light_kinds(root)
		level = _level_key(tree, kinds)
		var stage := _viewport(root, env, kinds)
		# The attacks switch small lights on. The level's own surfaces get their lit shaders now, not at the first strike.
		var lamp := _lamp(root)
		camera = root.get_camera_3d()
		if camera:
			lamp.global_position = camera.global_position - camera.global_basis.z * 5.0
		await _next(tree)
		_drop(lamp)
		var seen := {}
		for id in todo:
			if _closing or not is_instance_valid(stage) or not stage.is_inside_tree():
				break
			var path := VfxBossRegistry.path_of(id)
			if path.is_empty():
				push_error(VfxBossManager.unknown_id(id) + " warm_up() skips it.")
			else:
				var scene: PackedScene = scenes.get(id)
				if scene == null:
					scene = await _read(path, tree)
				if scene != null and not _closing:
					scenes[id] = scene
					if await _draw(stage, id, scene, seen, tree):
						_ready[[id, config, level]] = true
			if _closing:
				break
			done += 1
			_tell(progress, done, total)
		_drop(stage)
		if _closing:
			return
	_busy = false

func _tell(progress: Callable, done: int, total: int) -> void:
	if progress.is_valid():
		progress.call(done, total)

## The level the work was done for: another scene, or other kinds of lights, needs its own lit shaders.
func _level_key(tree: SceneTree, kinds: Dictionary) -> Array:
	return [tree.current_scene.get_instance_id() if tree.current_scene else 0, kinds.sun, kinds.sun_shadow, kinds.spot]

## Which lights the level uses: the attacks' lit parts are drawn with the same kinds, so the same shaders are built.
func _light_kinds(root: Node) -> Dictionary:
	var kinds := {"sun": false, "sun_shadow": false, "spot": false}
	for l: Node in root.find_children("*", "Light3D", true, false):
		var light := l as Light3D
		if not light.is_visible_in_tree():
			continue
		if light is DirectionalLight3D:
			kinds.sun = true
			kinds.sun_shadow = kinds.sun_shadow or light.shadow_enabled
		elif light is SpotLight3D:
			kinds.spot = true
	return kinds

func _viewport(root: Window, env: Environment, kinds: Dictionary) -> SubViewport:
	var stage := SubViewport.new()
	stage.name = "VfxBossWarmup"
	stage.size = Vector2i(96, 96)
	stage.own_world_3d = true
	stage.msaa_3d = root.msaa_3d
	stage.use_hdr_2d = root.use_hdr_2d
	stage.scaling_3d_mode = root.scaling_3d_mode
	stage.scaling_3d_scale = root.scaling_3d_scale
	stage.use_taa = root.use_taa
	stage.screen_space_aa = root.screen_space_aa
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(stage)
	var camera := Camera3D.new()
	camera.environment = env
	camera.far = 200.0
	camera.cull_mask = SHOWN
	stage.add_child(camera)
	camera.look_at_from_position(Vector3(0.7, 9.0, 16.0), Vector3(0.0, 1.0, -4.0))
	if kinds.sun:
		var sun := DirectionalLight3D.new()
		sun.shadow_enabled = kinds.sun_shadow
		_shadow_of_shown(sun)
		stage.add_child(sun)
		sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	if kinds.spot:
		var spot := SpotLight3D.new()
		spot.light_energy = 0.00001
		spot.spot_range = 80.0
		_shadow_of_shown(spot)
		stage.add_child(spot)
		spot.look_at_from_position(Vector3(0.0, 30.0, 0.0), Vector3(0.0, 0.0, -4.0), Vector3.FORWARD)
	return stage

func _lamp(parent: Node) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_energy = 0.00001
	light.light_specular = 0.0
	light.omni_range = 80.0
	_shadow_of_shown(light)
	parent.add_child(light)
	return light

# Parts that wait on the hidden layer cast no shadow (the setting is there since Godot 4.4).
func _shadow_of_shown(light: Light3D) -> void:
	if &"shadow_caster_mask" in light:
		light.set(&"shadow_caster_mask", SHOWN)

## The scene file with everything it uses. One file a frame, on the main thread: nothing is left running when the
## game closes in the middle.
func _read(path: String, tree: SceneTree) -> PackedScene:
	await _next(tree)
	return null if _closing else ResourceLoader.load(path) as PackedScene

## Times at which the attack is looked at: the list its demo notes give (the moments where new parts appear), or an
## even spread.
func _times(id: StringName, fx: VfxBossEffect) -> Array:
	var out: Array = []
	var notes := "%s/%s/%s_demo.gd" % [EFFECTS, id, id]
	if ResourceLoader.exists(notes):
		var script := load(notes) as Script
		if script != null:
			out = (script.get_script_constant_map().get("WARM_TIMES", []) as Array).duplicate()
	if out.is_empty():
		for i in 14:
			out.append(fx.duration * (float(i) + 0.5) / 14.0)
	out.append(fx.t_impact + 0.05)
	return out

func _draw(stage: SubViewport, id: StringName, scene: PackedScene, seen: Dictionary, tree: SceneTree) -> bool:
	var fx := scene.instantiate() as VfxBossEffect
	if fx == null:
		return false
	# It is never played: no signal leaves it, no player is read, nothing is judged.
	fx.autoplay = false
	fx.process_mode = Node.PROCESS_MODE_DISABLED
	fx.set_block_signals(true)
	stage.add_child(fx)
	await _next(tree)
	if _closing or not is_instance_valid(fx):
		return false
	var lamp := _lamp(stage)
	# Compatibility builds one shader with and one without a light near the surface (no RenderingDevice there).
	var compatibility: bool = not RenderingServer.has_method(&"get_rendering_device") or RenderingServer.call(&"get_rendering_device") == null
	var both: bool = compatibility or Engine.get_version_info().hex < 0x040400
	var times := _times(id, fx)
	for step in times.size() + 1:
		var todo: Array[GeometryInstance3D] = []
		var parts := fx.find_children("*", "GeometryInstance3D", true, false)
		if step < times.size():
			fx.scrub(float(times[step]))
		else:
			# Last: the parts that were not on at any of the times (short flashes, parts of another ending).
			for n: Node3D in fx.find_children("*", "Node3D", true, false):
				n.visible = not n is Light3D
			# Pieces that were at none of the times: one of them is enough for the shader.
			for p: Node in parts:
				var mm := (p as MultiMeshInstance3D).multimesh if p is MultiMeshInstance3D else null
				if mm != null and mm.visible_instance_count == 0 and mm.instance_count > 0:
					mm.visible_instance_count = 1
		for p: Node in parts:
			var g := p as GeometryInstance3D
			if g.is_visible_in_tree():
				var key := _pipeline(g)
				if not key.is_empty() and not seen.has(key):
					seen[key] = true
					todo.append(g)
					_keep(g)
		if todo.is_empty():
			continue
		for p: Node in parts:
			(p as GeometryInstance3D).layers = _hidden
		while not todo.is_empty():
			var batch: Array[GeometryInstance3D] = []
			var until := Time.get_ticks_usec() + SLICE_US
			while not todo.is_empty() and batch.size() < (1 if compatibility else MAX_BATCH) and (batch.is_empty() or Time.get_ticks_usec() < until):
				var g: GeometryInstance3D = todo.pop_back()
				g.layers = SHOWN
				g.custom_aabb = FAR
				batch.append(g)
			for i in (2 if both else 1):
				lamp.visible = not both or i == 1
				stage.render_target_update_mode = SubViewport.UPDATE_ONCE
				await _next(tree)
				if _closing or not is_instance_valid(fx) or not is_instance_valid(lamp):
					return false
			for g in batch:
				g.layers = _hidden
		for p: Node in parts:
			(p as GeometryInstance3D).layers = SHOWN
	lamp.free()
	fx.free()
	return true

func _keep(g: GeometryInstance3D) -> void:
	var m := g.material_override
	while m != null:
		if m.resource_path.is_empty():
			_kept[m.get_rid()] = m
		m = m.next_pass

## What decides which shader the renderer builds for a part: its mesh, whether it is a MultiMesh (and what each
## piece carries), whether it is mirrored, whether it casts a shadow, its materials. Empty: nothing of it is drawn now.
func _pipeline(g: GeometryInstance3D) -> Array:
	var mesh: Mesh
	var pieces := 0
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		var mm := (g as MultiMeshInstance3D).multimesh
		# The renderer skips a MultiMesh that shows no piece, so it is not ready yet.
		if mm.instance_count == 0 or mm.visible_instance_count == 0:
			return []
		mesh = mm.mesh
		pieces = 1 + (2 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	if mesh == null:
		return []
	var key := [mesh.get_rid(), pieces, g.global_transform.basis.determinant() < 0.0, g.cast_shadow]
	var m := g.material_override
	if m == null and mesh.get_surface_count() > 0:
		m = mesh.surface_get_material(0)
	while m != null:
		if m is ShaderMaterial and (m as ShaderMaterial).shader:
			key.append((m as ShaderMaterial).shader.get_rid())
		else:
			key.append(m.get_rid())
		m = m.next_pass
	return key
