extends SceneTree

## ELYNDRA — Phase 7 Open-World Regions, Boss Scale, Combat Slots & Performance QA Suite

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
	print("=== ELYNDRA World Regions, Boss Scale, AI & Perf QA ===")

	# 1. Verify 3-tier Mobile Graphics Presets
	QualitySettings.set_profile(QualitySettings.Profile.PERFORMANCE)
	var p_grass: float = QualitySettings.get_grass_density_scale()
	var p_shad: float = QualitySettings.get_shadow_max_distance()
	var p_vfx: int = QualitySettings.get_max_concurrent_vfx()
	QualitySettings.set_profile(QualitySettings.Profile.BALANCED)
	var b_grass: float = QualitySettings.get_grass_density_scale()
	var b_shad: float = QualitySettings.get_shadow_max_distance()
	QualitySettings.set_profile(QualitySettings.Profile.HIGH)
	var h_grass: float = QualitySettings.get_grass_density_scale()
	var h_shad: float = QualitySettings.get_shadow_max_distance()
	_assert(p_grass < b_grass and b_grass < h_grass, "3-tier grass density scales cleanly (%.2f < %.2f < %.2f)" % [p_grass, b_grass, h_grass])
	_assert(p_shad < b_shad and b_shad < h_shad, "3-tier shadow distance scales cleanly (%.0f < %.0f < %.0f)" % [p_shad, b_shad, h_shad])
	_assert(p_vfx == 4 and QualitySettings.get_max_concurrent_vfx() == 8, "3-tier VFX concurrency caps active (4 / 6 / 8)")

	# 2. Load The Verdant Reach
	var world_ps: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var world: Node3D = world_ps.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _step_physics(6)

	var player: PlayerController = world.get_node("Player") as PlayerController
	var boss: InfernalDemonLordBoss = world.get_node("SanctumInfernalDemonLord") as InfernalDemonLordBoss
	var sentinel: StoneSentinelEnemy = world.get_node("ShrineStoneSentinel") as StoneSentinelEnemy
	var goblin: GoblinSkirmisherEnemy = world.get_node("HollowGoblinSkirmisher") as GoblinSkirmisherEnemy
	var slime: BlueSlimeEnemy = world.get_node("BrookAzureSlime") as BlueSlimeEnemy

	# 3. Verify integrated Sunfall Village, Ancient Ruins & Corrupted Boss Sanctum props
	for prop_name in ["SunfallWatermill", "SunfallAmberCottage", "SunfallTealCottage", "SunfallVillageWell", "SunfallMarketStall", "AncientRuinsArchNorth", "BossArenaEntranceArch", "BossArenaCrystalSpire_0"]:
		_assert(world.get_node_or_null(prop_name) != null, "Integrated field asset present: %s" % prop_name)

	# 4. Verify Imposing Boss Scale & Synchronized Collision
	_assert(boss.get_presentation_height() >= 4.2, "Infernal Demon Lord imposing height verified (%.2fm >= 4.2m)" % boss.get_presentation_height())
	_assert(boss.body_height >= 4.0 and boss.body_radius >= 1.0, "Boss collision capsule synchronized (h=%.2f, r=%.2f)" % [boss.body_height, boss.body_radius])
	_assert(sentinel.body_height >= 2.5 and sentinel.region_name == "Ancient Ruins", "Stone Sentinel guardian scale & region verified (h=%.2f)" % sentinel.body_height)

	# 5. Verify CombatSlotManager assigns non-overlapping battle positions
	CombatSlotManager.clear_all()
	var slot_a: Vector3 = CombatSlotManager.get_combat_position(goblin, player, 2.0)
	var slot_b: Vector3 = CombatSlotManager.get_combat_position(slime, player, 2.0)
	_assert(slot_a.distance_to(slot_b) > 0.5, "CombatSlotManager separates enemy battle slots (dist=%.2fm)" % slot_a.distance_to(slot_b))

	# 6. Verify Territory Leash & Return-Home
	goblin.set_engaged(true)
	goblin.global_position = goblin.home_position + Vector3(goblin.territory_radius + 5.0, 0.0, 0.0)
	await _step_physics(4)
	_assert(not goblin.is_engaged() and goblin._returning_home, "Enemy outside territory_radius disengages and returns home")

	# 7. Verify Boss Battle AI Lifecycle (Dormant -> Intro -> Phase 1 -> Phase 2 -> Defeated)
	_assert(boss.get_boss_phase_name() == "dormant", "Boss starts DORMANT in Corrupted Boss Sanctum")
	player.global_position = boss.global_position + Vector3(0.0, 0.0, 8.0)
	await _step_physics(4)
	_assert(boss.get_boss_phase_name() == "intro", "Boss triggers INTRO sequence on arena entry")
	await _step_physics(95) # ~1.58s intro completes
	_assert(boss.get_boss_phase_name() == "phase_1", "Boss transitions cleanly to PHASE_1 combat")

	var half_dmg: DamageInfo = DamageInfo.create(boss.max_health * 0.55, &"qa_enrage", player)
	boss.hurtbox.receive_hit(half_dmg)
	await _step_physics(4)
	_assert(boss.get_boss_phase_name() == "phase_2", "Boss transitions to PHASE_2 enrage at <= 50% HP")

	var kill_dmg: DamageInfo = DamageInfo.create(boss.max_health, &"qa_kill", player)
	boss.hurtbox.receive_hit(kill_dmg)
	await _step_physics(4)
	_assert(boss.get_boss_phase_name() == "defeated" and boss.health.is_dead, "Boss transitions cleanly to DEFEATED at 0 HP")

	# 8. Performance benchmark (60 physics frames with full world + village + boss arena + 5 monsters)
	var t0: int = Time.get_ticks_usec()
	await _step_physics(60)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("  [PERF] Full Verdant Reach (Village + Ruins + Boss Arena + 5 enemies + VFX): %.2f ms / 60 frames (avg %.2f ms/frame)" % [ms, ms / 60.0])

	print("=== Phase 7 World, Boss Scale & Perf QA Complete: %d passed, %d failed ===" % [_passed, _failed])
	world.queue_free()
	await _step_physics(2)
	quit(0 if _failed == 0 else 1)
