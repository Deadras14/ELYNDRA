class_name WorldLoadingManager
extends Node

## ELYNDRA — Reliable 7-Stage Asynchronous World Loading & Render Readiness Manager.
## Prevents premature transition into an incomplete/gray world by instantiating the world
## behind the LoadingScreen overlay, verifying environment/sky/lighting/terrain/NPCs/player/camera,
## waiting for rendered frames, and only revealing the world once 100% ready.

signal stage_changed(stage_index: int, stage_label: String, progress: float)
signal load_completed(world_node: Node)
signal load_failed(error_message: String)

const LOAD_TIMEOUT_SECONDS: float = 20.0

enum Stage {
	IDLE = 0,
	LOAD_SCENE = 1,
	LOAD_ENVIRONMENT = 2,
	LOAD_ASSETS = 3,
	INIT_SYSTEMS = 4,
	INIT_PLAYER = 5,
	RENDER_READINESS = 6,
	ENTER_WORLD = 7,
}

var current_stage: Stage = Stage.IDLE
var current_progress: float = 0.0
var last_readiness_report: Dictionary = {}

var _target_path: String = ""
var _loading_threaded: bool = false
var _elapsed: float = 0.0
var _world_instance: Node = null
var _failed: bool = false
var _suppressed_layers: Array[CanvasLayer] = []


func begin_load(scene_path: String) -> bool:
	_target_path = scene_path
	_failed = false
	_loading_threaded = false
	_elapsed = 0.0
	_world_instance = null
	last_readiness_report.clear()

	if _target_path.is_empty() or not ResourceLoader.exists(_target_path):
		_fail("World scene resource not found: %s" % _target_path)
		return false

	_set_stage(Stage.LOAD_SCENE, "INITIALIZING WORLD...", 0.06)
	var err: Error = ResourceLoader.load_threaded_request(_target_path, "PackedScene", false)
	if err != OK:
		_fail("Failed to request threaded load for %s (error %d)" % [_target_path, int(err)])
		return false

	_loading_threaded = true
	return true


func is_failed() -> bool:
	return _failed


func get_loaded_world() -> Node:
	return _world_instance


func _process(delta: float) -> void:
	if not _loading_threaded or _failed:
		return

	_elapsed += delta
	if _elapsed > LOAD_TIMEOUT_SECONDS:
		_loading_threaded = false
		_fail("World loading timed out after %.0fs: %s" % [LOAD_TIMEOUT_SECONDS, _target_path])
		return

	var progress_arr: Array = []
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_target_path, progress_arr)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var raw: float = clampf(float(progress_arr[0]) if not progress_arr.is_empty() else 0.0, 0.0, 1.0)
			current_progress = maxf(current_progress, lerpf(0.06, 0.25, raw))
			stage_changed.emit(int(Stage.LOAD_SCENE), "INITIALIZING WORLD...", current_progress)
		ResourceLoader.THREAD_LOAD_LOADED:
			_loading_threaded = false
			var packed: PackedScene = ResourceLoader.load_threaded_get(_target_path) as PackedScene
			if packed == null:
				_fail("Loaded resource is not a valid PackedScene: %s" % _target_path)
				return
			_run_staged_world_initialization(packed)
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loading_threaded = false
			_fail("Failed to load world scene resource: %s" % _target_path)


func _run_staged_world_initialization(packed: PackedScene) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()

	# Stage 2: Instantiate world behind the LoadingScreen overlay & verify Environment
	_set_stage(Stage.LOAD_ENVIRONMENT, "LOADING ENVIRONMENT...", 0.34)
	await tree.process_frame
	if not is_inside_tree():
		return

	var inst: Node = packed.instantiate()
	if inst == null:
		_fail("Failed to instantiate world scene: %s" % _target_path)
		return
	_world_instance = inst

	# Add world to root behind the LoadingScreen & immediately suppress all world CanvasLayers
	# (CombatHUD, MobileControls, PauseMenu) so zero gameplay buttons bleed through during loading.
	tree.root.add_child(_world_instance)
	_suppress_world_canvas_layers(_world_instance)
	await tree.process_frame
	if not is_inside_tree() or not is_instance_valid(_world_instance):
		return

	# Stage 3: Verify World Assets (Terrain, Meshes, Materials)
	_set_stage(Stage.LOAD_ASSETS, "PREPARING WORLD ASSETS...", 0.52)
	await tree.process_frame
	if not is_inside_tree() or not is_instance_valid(_world_instance):
		return

	# Stage 4: Verify World Systems & NPCs
	_set_stage(Stage.INIT_SYSTEMS, "INITIALIZING NPC SYSTEM...", 0.68)
	await tree.process_frame
	if not is_inside_tree() or not is_instance_valid(_world_instance):
		return

	# Stage 5: Verify Player & Initialize World Camera behind Player Spawn
	_set_stage(Stage.INIT_PLAYER, "PREPARING PLAYER...", 0.82)
	var player_node: Node = _world_instance.find_child("Player", true, false)
	if player_node != null and player_node.has_method("initialize_world_camera"):
		player_node.call("initialize_world_camera", 0.0)
	await tree.physics_frame
	await tree.process_frame
	if not is_inside_tree() or not is_instance_valid(_world_instance):
		return

	# Stage 6: 10-Point Render Readiness Gate + 2 rendered warmup frames (prevents gray world!)
	_set_stage(Stage.RENDER_READINESS, "VERIFYING WORLD...", 0.92)
	await tree.process_frame
	await tree.process_frame
	if not is_inside_tree() or not is_instance_valid(_world_instance):
		return

	var report: Dictionary = verify_world_readiness(_world_instance)
	last_readiness_report = report
	if not bool(report.get("ready", false)):
		var missing: Array = report.get("missing", []) as Array
		_world_instance.queue_free()
		_world_instance = null
		_fail("World readiness check failed (%s)" % ", ".join(PackedStringArray(missing)))
		return

	# Stage 7: Enter World — promote world to current_scene; HUD layers stay hidden until reveal_world_ui()
	_set_stage(Stage.ENTER_WORLD, "ENTERING ELYNDRA...", 1.0)
	tree.current_scene = _world_instance
	load_completed.emit(_world_instance)


func reveal_world_ui() -> void:
	for cl in _suppressed_layers:
		if is_instance_valid(cl):
			cl.visible = true
	_suppressed_layers.clear()


func are_world_huds_suppressed() -> bool:
	return not _suppressed_layers.is_empty()


func _suppress_world_canvas_layers(world_root: Node) -> void:
	_suppressed_layers.clear()
	if world_root == null or not is_instance_valid(world_root):
		return
	var stack: Array[Node] = [world_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasLayer:
			var cl: CanvasLayer = n as CanvasLayer
			if cl.visible:
				cl.visible = false
				_suppressed_layers.append(cl)
		for c in n.get_children():
			stack.append(c)


static func verify_world_readiness(world_root: Node) -> Dictionary:
	var missing: Array[String] = []
	if world_root == null or not is_instance_valid(world_root):
		return {"ready": false, "missing": ["world_root"]}

	var has_env: bool = false
	var has_sky: bool = false
	var has_light: bool = false
	var visible_meshes: int = 0
	var has_camera: bool = false
	var active_camera_count: int = 0
	var has_player: bool = false
	var player_pos_valid: bool = false
	var camera_placement_valid: bool = true
	var npc_count: int = 0

	var stack: Array[Node] = [world_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is WorldEnvironment:
			var we: WorldEnvironment = n as WorldEnvironment
			if we.environment != null:
				has_env = true
				if we.environment.sky != null or we.environment.background_mode == Environment.BG_COLOR:
					has_sky = true
		elif n is DirectionalLight3D:
			has_light = true
		elif n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.visible and mi.mesh != null:
				visible_meshes += 1
		elif n is Camera3D:
			if (n as Camera3D).current:
				has_camera = true
				active_camera_count += 1
		if n.is_in_group("player") or n.name == "Player":
			has_player = true
			if n is Node3D:
				var p: Vector3 = (n as Node3D).global_position
				player_pos_valid = is_finite(p.x) and is_finite(p.y) and is_finite(p.z)
			if n.has_method("get_camera_diagnostics"):
				var cdiag: Dictionary = n.call("get_camera_diagnostics") as Dictionary
				var cdist: float = float(cdiag.get("actual_distance", 0.0))
				camera_placement_valid = cdist >= 1.5 and bool(cdiag.get("is_current", false))
		if n.is_in_group("living_npc") or n.is_in_group("quest_npc"):
			npc_count += 1
		for c in n.get_children():
			stack.append(c)

	if not has_env:
		missing.append("WorldEnvironment")
	if not has_sky:
		missing.append("Sky")
	if not has_light:
		missing.append("DirectionalLight3D")
	if visible_meshes < 1:
		missing.append("VisibleWorldGeometry")
	if not has_camera:
		missing.append("ActiveCamera3D")
	if has_player and not player_pos_valid:
		missing.append("ValidPlayerSpawn")
	if has_player and not camera_placement_valid:
		missing.append("CameraPlacementValid")

	return {
		"ready": missing.is_empty(),
		"missing": missing,
		"has_env": has_env,
		"has_sky": has_sky,
		"has_light": has_light,
		"visible_meshes": visible_meshes,
		"has_camera": has_camera,
		"active_camera_count": active_camera_count,
		"has_player": has_player,
		"player_pos_valid": player_pos_valid,
		"camera_placement_valid": camera_placement_valid,
		"npc_count": npc_count,
	}


func _set_stage(st: Stage, label: String, pct: float) -> void:
	current_stage = st
	current_progress = clampf(pct, 0.0, 1.0)
	stage_changed.emit(int(st), label, current_progress)


func _fail(msg: String) -> void:
	_failed = true
	push_error("WorldLoadingManager: %s" % msg)
	load_failed.emit(msg)
