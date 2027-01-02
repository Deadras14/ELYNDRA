extends SceneTree

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS: %s" % msg)
	else:
		print("  FAIL: %s" % msg)
		_failures += 1


func _init() -> void:
	call_deferred("_run")


func _step(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _run() -> void:
	print("=== PHASE 6 VERDANT REACH VERIFICATION ===")
	var packed: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	_check(packed != null, "verdant_reach.tscn loads cleanly")
	if packed == null:
		quit(1)
		return

	var world: VerdantReachRuntime = packed.instantiate() as VerdantReachRuntime
	root.add_child(world)
	await _step(6)

	var player: PlayerController = world.get_node_or_null("Player") as PlayerController
	var hud: CombatHUD = world.get_node_or_null("CombatHUD") as CombatHUD
	var mobile: MobileControls = world.get_node_or_null("MobileControls") as MobileControls
	var scout: EnemyBase = world.get_node_or_null("WatchpostForestScout") as EnemyBase
	var nav: NavigationRegion3D = world.get_node_or_null("WatchpostNavRegion") as NavigationRegion3D

	_check(player != null, "Player spawned in Arrival Clearing")
	_check(hud != null and mobile != null, "CombatHUD and MobileControls present")
	_check(world.get_node_or_null("VerdantTerrain") != null and world.get_node_or_null("TerrainCollision") != null, "Terrain mesh and collision present")
	_check(world.get_node_or_null("WhisperingBrookWater") != null, "Whispering Brook water present")
	_check(world.get_node_or_null("VerdantStylizedGrass") != null, "Stylized wind grass MultiMesh present")
	_check(world.get_node_or_null("AmbientPollenMotes") != null, "Ambient pollen motes present")
	_check(nav != null and nav.navigation_mesh != null, "Watchpost NavigationRegion3D present")
	_check(scout != null and scout.patrol_waypoints.size() >= 3, "Forest Scout encounter present with patrol waypoints")

	# Both protagonists movement, jump, dodge, combat & Phase 5 ability check
	for is_male in [true, false]:
		player.set_character(is_male)
		await _step(3)
		var hero_name: String = player.get_active_hero_name()
		player.set_touch_move(Vector2(0.0, -1.0))
		await _step(6)
		var move_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
		_check(move_spd > 1.5, "%s moves cleanly in Verdant Reach (speed=%.2f)" % [hero_name, move_spd])
		player.set_touch_move(Vector2.ZERO)
		player.trigger_jump()
		await _step(3)
		_check(player.velocity.y > 2.0 or not player.is_on_floor(), "%s jumps cleanly" % hero_name)
		player.release_jump()
		await _step(40)
		player.trigger_dodge()
		_check(player.get_current_state() == "dodge", "%s dodges cleanly" % hero_name)
		await _step(45)
		var ab: PlayerAbilityController = player.get_ability_controller()
		if ab != null:
			ab.try_cast(&"ember_bolt")
			_check(ab.get_cooldown_remaining(&"ember_bolt") > 0.0, "%s casts Ember Bolt in Verdant Reach" % hero_name)
			await _step(30)

	# 1. Ancient Lore Tablet
	var lore_tablet: LoreTabletInteractable = world.get_node_or_null("AncientLoreTablet") as LoreTabletInteractable
	_check(lore_tablet != null, "AncientLoreTablet present")
	if lore_tablet != null:
		lore_tablet.interact(player)
		_check(hud.is_lore_panel_open(), "Lore Tablet opens readable Lore Panel")
		hud.hide_lore_panel()
		_check(not hud.is_lore_panel_open(), "Lore Panel closes cleanly")

	# 2. Ancient Gate (locked before Shrine Seal)
	var gate: AncientGateInteractable = world.get_node_or_null("AncientShrineGate") as AncientGateInteractable
	var blocker: CollisionShape3D = world.find_child("GateBlockerShape", true, false) as CollisionShape3D
	_check(gate != null and blocker != null, "AncientShrineGate and GateBlockerShape present")
	if gate != null:
		var locked_msg: String = gate.interact(player)
		_check(not gate.is_open() and not blocker.disabled, "Ancient Gate stays sealed before Shrine activation (msg=%s)" % locked_msg)

	# 3. Ancient Shrine Seal (activates once & opens gate)
	var shrine: ShrineMechanismInteractable = world.get_node_or_null("AncientShrineSeal") as ShrineMechanismInteractable
	_check(shrine != null, "AncientShrineSeal present")
	var shrine_counts: Array[int] = [0]
	if shrine != null:
		shrine.mechanism_activated.connect(func() -> void: shrine_counts[0] += 1)
		shrine.interact(player)
		shrine.interact(player) # Second call must not re-fire
		_check(shrine.is_activated() and shrine_counts[0] == 1, "Shrine Seal activates exactly once (signals=%d)" % shrine_counts[0])
		_check(world.shrine_activated, "World session state recorded shrine_activated")

	# Wait for gate opening tween + blocker disable
	await _step(90)
	if gate != null and blocker != null:
		_check(gate.is_open() and blocker.disabled, "Ancient Gate opened and disabled blocker collision")
		gate.unlock_and_open() # Idempotent re-call must not corrupt
		_check(gate.is_open(), "Ancient Gate remains stable on repeat trigger")

	# 4. Collectible Relic (Sunleaf Sigil — single pickup)
	var relic: CollectibleRelicInteractable = world.get_node_or_null("SunleafSigilRelic") as CollectibleRelicInteractable
	_check(relic != null, "SunleafSigilRelic present")
	var relic_counts: Array[int] = [0]
	if relic != null:
		relic.relic_collected.connect(func(_id: StringName, _name: String) -> void: relic_counts[0] += 1)
		relic.interact(player)
		relic.interact(player) # Duplicate pickup prevented
		_check(relic.is_collected() and relic_counts[0] == 1, "Sunleaf Sigil collects once and prevents duplicate pickup")
		_check(world.collected_relics.has(&"sunleaf_sigil"), "Session state recorded sunleaf_sigil")

	# 5. Arrival Waystone Checkpoint (restores HP & anchors respawn)
	var cp: CheckpointInteractable = world.get_node_or_null("ArrivalWaystone") as CheckpointInteractable
	_check(cp != null, "ArrivalWaystone checkpoint present")
	if cp != null and player.get_combat_controller() != null and player.get_combat_controller().health != null:
		var hp: HealthComponent = player.get_combat_controller().health
		var dmg := DamageInfo.new()
		dmg.amount = 30.0
		hp.apply_damage(dmg)
		var hp_before: float = hp.current_health
		cp.interact(player)
		_check(hp.current_health > hp_before and is_equal_approx(hp.current_health, hp.max_health), "Waystone restores full HP (%.0f -> %.0f)" % [hp_before, hp.current_health])

	# 6. Forest Scout engagement check in Watchpost
	if scout != null:
		player.global_position = scout.global_position + Vector3(0.0, 0.0, 5.0)
		await _step(20)
		_check(scout.is_engaged() or scout.get_current_state_name() in ["detect", "chase", "telegraph", "attack"], "Forest Scout detects/engages player in Watchpost (state=%s)" % scout.get_current_state_name())

	# 7. Lightweight frame timing observation (60 physics frames)
	var t0: int = Time.get_ticks_usec()
	await _step(60)
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("  PERF: 60 frames in %.2f ms (avg=%.3f ms/frame, headless macOS)" % [elapsed_ms, elapsed_ms / 60.0])

	world.queue_free()
	await process_frame

	if _failures == 0:
		print("PHASE6_VERDANT_REACH_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("PHASE6_VERDANT_REACH_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)
