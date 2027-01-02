extends SceneTree

## ELYNDRA — Phase 8 Epic Boss Adventure, Camera Fix, HealthComponent.reset_full & Loading Screen QA

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		printerr("  [FAIL] ", label)


func _init() -> void:
	call_deferred("_run")


func _step_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _run() -> void:
	print("=== ELYNDRA Phase 8 QA Suite ===")

	# 1. HealthComponent.reset_full() unit check (single signal, clears is_dead, restores max_health)
	var hc := HealthComponent.new()
	hc.max_health = 120.0
	root.add_child(hc)
	var sig_counter: Dictionary = {"count": 0}
	hc.health_changed.connect(func(_c: float, _m: float) -> void:
		sig_counter["count"] = int(sig_counter["count"]) + 1
	)
	var fatal := DamageInfo.create(200.0, &"qa_fatal", null)
	hc.apply_damage(fatal)
	_assert(hc.is_dead and hc.current_health == 0.0, "HealthComponent marks is_dead at 0 HP")
	sig_counter["count"] = 0
	hc.reset_full()
	_assert(not hc.is_dead and is_equal_approx(hc.current_health, 120.0), "HealthComponent.reset_full() restores full HP & clears is_dead")
	_assert(int(sig_counter["count"]) == 1, "HealthComponent.reset_full() emits health_changed exactly once (no duplicate heal)")
	hc.queue_free()

	# 2. Load The Verdant Reach and test player respawn, camera stability, Boss HUD & World Map
	var world_ps: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var world: Node3D = world_ps.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _step_physics(8)

	var player: PlayerController = world.get_node("Player") as PlayerController
	var hud: CombatHUD = world.get_node("CombatHUD") as CombatHUD
	var boss: InfernalDemonLordBoss = world.get_node("SanctumInfernalDemonLord") as InfernalDemonLordBoss
	var vanguard: Node = world.get_node_or_null("ApproachGoblinVanguard")
	_assert(vanguard != null, "Boss Approach Vanguard spawned at Corrupted Sanctum entrance")

	# 2A. Player death -> respawn uses reset_full() cleanly
	var p_hc: HealthComponent = player.get_combat_controller().health
	p_hc.apply_damage(DamageInfo.create(999.0, &"qa_kill_player", null))
	_assert(p_hc.is_dead, "Player health reaches dead state")
	world.call("_respawn_player_at_checkpoint")
	await _step_physics(3)
	_assert(not p_hc.is_dead and is_equal_approx(p_hc.current_health, p_hc.max_health), "Player respawn restores full HP via reset_full() with zero error")
	_assert(player.get_animation_controller().get_state_name() != "Death", "Player animation cleanly exits Death state on respawn (state=%s)" % player.get_animation_controller().get_state_name())

	# 2B. Camera stability during normal attack, heavy attack, hit-shake, and skills (NEVER snaps to head/hair z=0!)
	var cam: Camera3D = player.get_node("CameraPivot/SpringArm3D/PlayerCamera") as Camera3D
	var arm: SpringArm3D = player.get_node("CameraPivot/SpringArm3D") as SpringArm3D
	var fb: CombatFeedback = world.get_node("CombatFeedback") as CombatFeedback
	player.get_combat_controller().request_light_attack()
	fb.add_trauma(0.5)
	await _step_physics(10)
	_assert(cam.position.z >= 4.0, "Camera stays at full SpringArm distance during attack + hit-shake (z=%.2f, never snaps to head/hair)" % cam.position.z)
	_assert(absf(cam.fov - PlayerController.DEFAULT_CAMERA_FOV) < 0.05, "Normal attack preserves exact camera FOV (%.2f)" % cam.fov)
	_assert(absf(arm.spring_length - PlayerController.DEFAULT_SPRING_LENGTH) < 0.05, "Normal attack preserves exact camera distance (%.2f)" % arm.spring_length)

	player.get_ability_controller().try_cast(&"ember_bolt")
	fb.add_trauma(0.4)
	await _step_physics(10)
	_assert(cam.position.z >= 4.0, "Camera stays at full SpringArm distance during skill cast + shake (z=%.2f)" % cam.position.z)
	_assert(absf(cam.fov - PlayerController.DEFAULT_CAMERA_FOV) < 0.05, "Skill cast preserves exact camera FOV (%.2f)" % cam.fov)

	# 2C. Temporary camera effect cancels overlap (no accumulation) and restores cleanly
	player.request_camera_effect(3.5, 0.85, 0.25)
	player.request_camera_effect(3.5, 0.85, 0.25)
	await _step_physics(30)
	_assert(absf(cam.fov - PlayerController.DEFAULT_CAMERA_FOV) < 0.15, "Temporary camera effect restores default FOV cleanly (%.2f)" % cam.fov)
	_assert(absf(arm.spring_length - PlayerController.DEFAULT_SPRING_LENGTH) < 0.15, "Temporary camera effect restores default spring length (%.2f)" % arm.spring_length)

	# 2D. Boss intro dynamically binds Boss Health Bar in CombatHUD
	player.global_position = boss.global_position + Vector3(0.0, 0.0, 8.0)
	await _step_physics(4)
	_assert(boss.get_boss_phase_name() == "intro", "Boss intro triggered on arena entry")
	_assert(hud._enemy == boss and hud._enemy_bar_panel.visible, "CombatHUD dynamically binds and displays Boss Health Bar")

	# 2E. World Map coordinates synced with Sunfall Hamlet, Warden's Overlook & Corrupted Boss Sanctum
	var locs: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS
	_assert(locs.has("sunfall_hamlet") and locs.has("wardens_overlook") and locs.has("corrupted_boss_sanctum"), "World Map includes Sunfall Hamlet, Warden's Overlook & Corrupted Boss Sanctum")

	world.queue_free()
	await _step_physics(2)

	# 3. Threaded LoadingScreen: error handling + real threaded scene load
	var ls_ps: PackedScene = load("res://scenes/ui/loading_screen.tscn") as PackedScene
	_assert(ls_ps != null, "LoadingScreen scene loads cleanly")
	var ls: LoadingScreen = ls_ps.instantiate() as LoadingScreen
	LoadingScreen.pending_target_path = "res://scenes/does_not_exist_qa.tscn"
	root.add_child(ls)
	await _step_physics(2)
	_assert(ls.is_loading_failed(), "LoadingScreen handles missing resource gracefully without crash")

	var started: bool = ls.start_threaded_load("res://scenes/ui/main_menu.tscn", "Title Screen")
	_assert(started and not ls.is_loading_failed(), "LoadingScreen starts real ResourceLoader threaded load cleanly")
	ls.queue_free()
	await _step_physics(2)

	print("=== Phase 8 QA Complete: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
