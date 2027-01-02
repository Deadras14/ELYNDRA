extends SceneTree

## ELYNDRA — Phase 6 Complete VFX, Boss & Monster Integration QA Suite
## Validates all 7 addons (KromaFX3D, Arcflux merged, Glyphlux, Vulnalux, Cinelux,
## Vefects, VFXKit Boss guillotine_crown) and all 4 new monsters in The Verdant Reach.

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
	print("=== ELYNDRA VFX, Boss & Monster Integration QA ===")

	# 1. Verify all 12 KromaFX3D effects + merged Arcflux + Glyphlux + Vulnalux + Cinelux + Vefects
	var required_scenes: Array[String] = [
		ElyndraVFXHub.KROMA_SWORD_SLASH,
		ElyndraVFXHub.KROMA_ICE_SPIKE,
		ElyndraVFXHub.KROMA_ROCK_BURST,
		ElyndraVFXHub.KROMA_EXPLOSION,
		ElyndraVFXHub.KROMA_LIGHTNING,
		ElyndraVFXHub.KROMA_HEALING_WAVE,
		ElyndraVFXHub.KROMA_GREEN_AURA,
		ElyndraVFXHub.KROMA_MAGIC_PROJ,
		ElyndraVFXHub.KROMA_CAMPFIRE,
		ElyndraVFXHub.KROMA_SMOKE_PLUME,
		ElyndraVFXHub.KROMA_TORNADO,
		ElyndraVFXHub.KROMA_WATER_SPLASH,
		ElyndraVFXHub.ARCFLUX_BOLT,
		ElyndraVFXHub.ARCFLUX_EMP_SMALL,
		ElyndraVFXHub.ARCFLUX_LASER,
		"res://addons/arcflux_fx/presets/3d/emp_pulse_massive.tscn",
		"res://addons/arcflux_fx/presets/3d/emp_pulse_wave.tscn",
		ElyndraVFXHub.GLYPHLUX_HOLY,
		ElyndraVFXHub.GLYPHLUX_WARD,
		ElyndraVFXHub.GLYPHLUX_DARK,
		ElyndraVFXHub.VULNALUX_WHITE,
		ElyndraVFXHub.VULNALUX_DAMAGE,
		ElyndraVFXHub.CINELUX_CINDER,
		ElyndraVFXHub.VEFECTS_SHOCKWAVE_SMALL,
	]
	var all_loaded: bool = true
	for p in required_scenes:
		var ps: PackedScene = load(p) as PackedScene
		if ps == null:
			all_loaded = false
			printerr("    Missing/broken VFX scene: ", p)
	_assert(all_loaded, "All 24 addon VFX presets load cleanly (12 KromaFX3D + 5 Arcflux + 3 Glyphlux + 2 Vulnalux + Cinelux + Vefects)")

	# 2. Load The Verdant Reach
	var world_ps: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	_assert(world_ps != null, "Load verdant_reach.tscn")
	var world: Node3D = world_ps.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _step_physics(6)

	var player: PlayerController = world.get_node_or_null("Player") as PlayerController
	var fb: CombatFeedback = world.get_node_or_null("CombatFeedback") as CombatFeedback
	var hub: ElyndraVFXHub = fb.get_vfx_hub() if fb != null else null
	_assert(player != null and fb != null and hub != null, "Player, CombatFeedback, and ElyndraVFXHub initialized")

	# 3. Verify DragonSword meshes excluded from Vulnalux flash
	var sword: DragonSword = player.get_equipped_weapon()
	var sword_excluded: bool = false
	if sword != null:
		for c in sword.find_children("*", "MeshInstance3D", true, false):
			if c.is_in_group(&"vulnalux_no_flash"):
				sword_excluded = true
				break
	_assert(sword_excluded, "DragonSword meshes tagged vulnalux_no_flash (excluded from body hit-flash)")

	# 4. Verify all 4 newly integrated monsters exist & animate cleanly
	var slime: BlueSlimeEnemy = world.get_node_or_null("BrookAzureSlime") as BlueSlimeEnemy
	var goblin: GoblinSkirmisherEnemy = world.get_node_or_null("HollowGoblinSkirmisher") as GoblinSkirmisherEnemy
	var sentinel: StoneSentinelEnemy = world.get_node_or_null("ShrineStoneSentinel") as StoneSentinelEnemy
	var boss: InfernalDemonLordBoss = world.get_node_or_null("SanctumInfernalDemonLord") as InfernalDemonLordBoss
	_assert(slime != null, "BrookAzureSlime spawned in Verdant Reach")
	_assert(goblin != null, "HollowGoblinSkirmisher spawned in Verdant Reach")
	_assert(sentinel != null, "ShrineStoneSentinel spawned in Verdant Reach")
	_assert(boss != null, "SanctumInfernalDemonLord Boss spawned in Verdant Reach")

	for m in [slime, goblin, sentinel, boss]:
		if m != null:
			m.play_anim("ANIM_IDLE")
			m.play_anim("ANIM_ATTACK")
			_assert(m.health != null and m.hurtbox != null and m.hitbox != null, "%s has Health/Hurtbox/Hitbox" % m.enemy_name)

	# 5. Test real damage + Vulnalux hit flash + Cinelux dissolve on Slime defeat
	var hp_before: float = slime.health.current_health
	var kill_dmg: DamageInfo = DamageInfo.create(120.0, &"test_kill", player)
	var dealt: float = slime.hurtbox.receive_hit(kill_dmg)
	await _step_physics(4)
	_assert(dealt > 0.0 and slime.health.is_dead, "Azure Slime takes real hurtbox damage and defeats (%.0f -> 0)" % hp_before)
	var dis_node: Node = slime.find_child("CineluxDeathDissolve", true, false)
	_assert(dis_node != null, "CineluxDeathDissolve triggered on defeated enemy's skinned mesh")

	# 6. Test Infernal Demon Lord VFXKit Boss guillotine_crown API + real player damage resolution
	var p_hp_before: float = player.get_combat_controller().health.current_health
	player.global_position = boss.global_position + Vector3(0.0, 0.0, 4.5)
	player.velocity = Vector3.ZERO
	await _step_physics(2)
	var fx: VfxBossAttack = boss.cast_guillotine_crown(player)
	_assert(fx != null, "InfernalDemonLordBoss casts VFXBoss guillotine_crown")
	if fx != null:
		fx.time_scale = 4.0
		var res_state: Dictionary = {"resolved": false, "outcome": -1}
		boss.boss_attack_resolved.connect(func(_id: StringName, outcome: int, _pos: Vector3) -> void:
			res_state["resolved"] = true
			res_state["outcome"] = outcome
		)
		var wait_start: int = Time.get_ticks_msec()
		while not bool(res_state["resolved"]) and (Time.get_ticks_msec() - wait_start) < 3500:
			await process_frame
		_assert(bool(res_state["resolved"]), "guillotine_crown resolved signal fired")
		_assert(int(res_state["outcome"]) == VfxBossAttack.Outcome.HIT, "Standing inside guillotine_crown resolves as HIT")
		var p_hp_after: float = player.get_combat_controller().health.current_health
		_assert(p_hp_after < p_hp_before, "guillotine_crown HIT dealt real damage to player (%.0f -> %.0f)" % [p_hp_before, p_hp_after])

	# 7. Test Arcflux Bolt + EMP + Vefects Shockwave instantiation
	var bolt: ArcfluxBolt3D = hub.spawn_arcflux_bolt(world, player.global_position + Vector3(0.0, 2.0, 0.0), player.global_position + Vector3(3.0, 0.5, 0.0))
	var emp: ArcfluxEMP3D = hub.spawn_arcflux_emp(world, player.global_position, 3.5)
	var sw: Node3D = hub.spawn_vefects_shockwave(world, player.global_position, 0.8)
	_assert(bolt != null and emp != null and sw != null, "Arcflux Bolt, Arcflux EMP, and Vefects Shockwave spawn cleanly")

	# 8. Measure 60-frame headless frame time
	var t0: int = Time.get_ticks_usec()
	await _step_physics(60)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("  [PERF] 60 physics frames with all VFX & 5 enemies: %.2f ms (avg %.2f ms/frame)" % [ms, ms / 60.0])

	print("=== Phase 6 VFX & Monsters QA Complete: %d passed, %d failed ===" % [_passed, _failed])
	world.queue_free()
	await _step_physics(2)
	quit(0 if _failed == 0 else 1)
