extends SceneTree

var _failures: Array[String] = []
var _stages_seen: Array[String] = []
var _loaded_world: Node = null
var _failed_msg: String = ""


func _init() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: %s" % msg)
	else:
		print("FAIL: %s" % msg)
		_failures.append(msg)


func _step(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _on_stage(_idx: int, label: String, _pct: float) -> void:
	if not _stages_seen.has(label):
		_stages_seen.append(label)


func _on_completed(w: Node) -> void:
	_loaded_world = w


func _on_failed(msg: String) -> void:
	_failed_msg = msg


func _run_all() -> void:
	print("=== ELYNDRA NPC Animation/Movement + WorldLoadingManager QA ===")

	# 1. Gray-World Readiness Gate rejects incomplete empty Node3D
	var empty_world := Node3D.new()
	var bad_report: Dictionary = WorldLoadingManager.verify_world_readiness(empty_world)
	_check(not bool(bad_report.get("ready", true)), "Readiness gate blocks incomplete/gray world missing environment, sky, light & camera")
	empty_world.queue_free()

	# 2. Failed resource load triggers clean error & prevents gray world transition
	var fail_mgr := WorldLoadingManager.new()
	_failed_msg = ""
	fail_mgr.load_failed.connect(_on_failed)
	root.add_child(fail_mgr)
	var started_bad: bool = fail_mgr.begin_load("res://scenes/world/does_not_exist.tscn")
	_check(not started_bad and fail_mgr.is_failed() and not _failed_msg.is_empty(), "Missing world scene triggers clean load_failed error instead of gray world")
	fail_mgr.queue_free()
	await _step(2)

	# 3. Full 7-stage LoadingScreen + WorldLoadingManager transition into verdant_reach.tscn
	LoadingScreen.pending_target_path = "res://scenes/world/verdant_reach.tscn"
	LoadingScreen.pending_title = "THE VERDANT REACH"
	var ls_scene: PackedScene = load("res://scenes/ui/loading_screen.tscn") as PackedScene
	var ls: LoadingScreen = ls_scene.instantiate() as LoadingScreen
	root.add_child(ls)
	var mgr: WorldLoadingManager = ls.get_loading_manager()
	_check(mgr != null, "LoadingScreen creates WorldLoadingManager")
	_stages_seen.clear()
	_loaded_world = null
	if mgr != null:
		mgr.stage_changed.connect(_on_stage)
		mgr.load_completed.connect(_on_completed)

	for _i in range(120):
		await process_frame
		if _loaded_world != null:
			break

	_check(_loaded_world != null, "WorldLoadingManager loaded & verified verdant_reach.tscn asynchronously")
	_check(_stages_seen.size() >= 6, "All staged loading phases progressed cleanly (%d stages: %s)" % [_stages_seen.size(), ", ".join(PackedStringArray(_stages_seen))])

	if mgr != null:
		var rep: Dictionary = mgr.last_readiness_report
		_check(bool(rep.get("ready", false)), "10-point Render Readiness Gate passed (0 missing)")
		_check(bool(rep.get("has_env", false)) and bool(rep.get("has_sky", false)) and bool(rep.get("has_light", false)), "WorldEnvironment, Sky, and DirectionalLight3D verified before world entry")
		_check(int(rep.get("visible_meshes", 0)) >= 20, "Terrain & world meshes visible before entry (meshes=%d)" % int(rep.get("visible_meshes", 0)))
		_check(bool(rep.get("has_camera", false)) and bool(rep.get("has_player", false)) and bool(rep.get("player_pos_valid", false)), "Active Camera3D and valid Player spawn verified before entry")
		_check(int(rep.get("npc_count", 0)) == 10, "All 10 realistic 3D NPCs initialized before entry (count=%d)" % int(rep.get("npc_count", 0)))

		# Verify LoadingScreen renders on CanvasLayer 128 and world HUD/mobile buttons stay hidden until reveal!
		var top_layer: CanvasLayer = ls.get_node_or_null("LoadingScreenTopLayer") as CanvasLayer
		_check(top_layer != null and top_layer.layer >= 100, "LoadingScreen renders on top CanvasLayer (layer=%d)" % (top_layer.layer if top_layer != null else -1))
		var any_world_hud_visible: bool = false
		if _loaded_world != null:
			for cl_n in _loaded_world.find_children("*", "CanvasLayer", true, false):
				if (cl_n as CanvasLayer).visible:
					any_world_hud_visible = true
		_check(not any_world_hud_visible and mgr.are_world_huds_suppressed(), "All world HUD & mobile buttons suppressed during loading (zero bleed-through)")
		mgr.reveal_world_ui()
		_check(not mgr.are_world_huds_suppressed(), "World HUD & mobile buttons cleanly revealed on world entry")

	# 4. Verify NPC movement, wandering, velocity-animation sync & SOLID OBSTACLE BLOCKING (no ghosting!)
	if _loaded_world != null:
		var hal: QuestNPC = _loaded_world.find_child("warden_hal", true, false) as QuestNPC
		var maren: QuestNPC = _loaded_world.find_child("maren_villager", true, false) as QuestNPC
		var talia: QuestNPC = _loaded_world.find_child("talia_merchant", true, false) as QuestNPC
		var hal_start: Vector3 = hal.global_position if hal != null else Vector3.ZERO
		await _step(18)
		if hal != null:
			var moved: float = hal.global_position.distance_to(hal_start)
			var hinfo: Dictionary = hal.get_debug_info()
			_check(moved > 0.05, "Patrolling Guard (Warden Hal) actively moves along route (moved=%.2fm)" % moved)
			_check(str(hinfo.get("current_anim", "")) == "Walking", "Moving Guard plays Walking synchronized to horizontal velocity (spd=%.2f)" % float(hinfo.get("horiz_speed", 0.0)))
			_check(hal.get_node_or_null("NPCBodyCollider") is StaticBody3D, "NPC has solid StaticBody3D collider (NPCBodyCollider)")
		if maren != null:
			_check(maren.wander_radius >= 4.0, "Villager (Maren) configured for town wandering (radius=%.1fm)" % maren.wander_radius)
		if talia != null:
			var tinfo: Dictionary = talia.get_debug_info()
			var t_spd: float = float(tinfo.get("horiz_speed", 0.0))
			var t_anim: String = str(tinfo.get("current_anim", ""))
			_check(t_spd <= 0.12 and t_anim != "Walking" and t_anim != "Running", "Stationary Merchant does NOT walk in place (spd=%.2f, anim=%s)" % [t_spd, t_anim])

	# 5. Isolated Solid Wall Blocking Test: NPC must NEVER ghost through a solid wall
	var wall_test_root := Node3D.new()
	root.add_child(wall_test_root)
	var wall := StaticBody3D.new()
	wall.name = "SolidStoneWall"
	wall.collision_layer = 1
	var wcol := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(12.0, 4.0, 0.8)
	wcol.shape = wbox
	wcol.position = Vector3(0.0, 2.0, 2.0)
	wall.add_child(wcol)
	wall_test_root.add_child(wall)

	var test_npc := QuestNPC.new()
	test_npc.npc_id = "wall_test_npc"
	test_npc.npc_name = "Wall Test Villager"
	test_npc.wander_radius = 0.0
	test_npc.position = Vector3(0.0, 0.0, 0.0)
	wall_test_root.add_child(test_npc)
	await _step(4)
	# Try to walk straight through the solid wall at z = 2.0 toward z = 6.0
	for _i in range(40):
		test_npc._step_toward_xz(Vector2(0.0, 6.0), 3.0, 0.05)
		await physics_frame
	_check(test_npc.global_position.z < 1.65, "NPC blocked by solid wall and NEVER ghosts through (final_z=%.2f < wall_z=2.0)" % test_npc.global_position.z)
	wall_test_root.queue_free()

	if is_instance_valid(ls):
		ls.queue_free()
	if _loaded_world != null and is_instance_valid(_loaded_world):
		_loaded_world.queue_free()
	await _step(3)

	print("\nNPC_AND_WORLD_LOADING_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)
