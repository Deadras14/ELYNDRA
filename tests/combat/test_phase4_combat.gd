extends SceneTree

var _failures: Array[String] = []
var _death_count: int = 0


func _init() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: %s" % msg)
	else:
		print("FAIL: %s" % msg)
		_failures.append(msg)


func _on_test_died() -> void:
	_death_count += 1


func _run_all() -> void:
	await _test_health_and_damage()
	await _test_hitboxes_and_hurtboxes()
	await _test_player_combat_both_heroes()
	await _test_training_dummy_and_hud()
	await _test_forest_scout_ai()
	await _test_multi_enemy_stress()

	print("\nPHASE4_COMBAT_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _test_health_and_damage() -> void:
	print("\n=== 1. Health & Damage ===")
	var hp := HealthComponent.new()
	hp.max_health = 100.0
	_death_count = 0
	hp.died.connect(_on_test_died)
	root.add_child(hp)
	await process_frame

	_check(is_equal_approx(hp.current_health, 100.0), "HP initializes to max_health (100.0)")
	var applied_zero: bool = hp.apply_damage(DamageInfo.create(0.0))
	var applied_neg: bool = hp.apply_damage(DamageInfo.create(-15.0))
	_check(not applied_zero and not applied_neg and is_equal_approx(hp.current_health, 100.0), "Zero and negative damage safely ignored")

	var applied_dmg: bool = hp.apply_damage(DamageInfo.create(30.0))
	_check(applied_dmg and is_equal_approx(hp.current_health, 70.0), "Valid damage reduces HP (100 -> 70)")

	hp.heal(999.0)
	_check(is_equal_approx(hp.current_health, 100.0), "Heal clamped at max_health (100.0)")

	hp.set_invulnerable_for(0.5)
	var blocked_invuln: bool = hp.apply_damage(DamageInfo.create(50.0))
	_check(not blocked_invuln and is_equal_approx(hp.current_health, 100.0), "Invulnerability blocks damage")
	hp.is_invulnerable = false

	hp.apply_damage(DamageInfo.create(150.0))
	hp.apply_damage(DamageInfo.create(50.0))
	_check(hp.is_dead and is_equal_approx(hp.current_health, 0.0), "HP reaches 0 and marks is_dead")
	_check(_death_count == 1, "died signal emitted exactly once (count=%d)" % _death_count)

	hp.queue_free()
	await process_frame


func _test_hitboxes_and_hurtboxes() -> void:
	print("\n=== 2. Hitboxes & Hurtboxes ===")
	var arena_scene: PackedScene = load("res://scenes/combat/combat_test_arena.tscn") as PackedScene
	var arena: Node = arena_scene.instantiate()
	root.add_child(arena)
	await _step_physics(6)

	var player: PlayerController = arena.get_node_or_null("Player") as PlayerController
	var scout: EnemyBase = arena.get_node_or_null("ForestScout") as EnemyBase
	var p_combat: PlayerCombatController = player.get_combat_controller()

	_check(not p_combat.hitbox.is_active() and not p_combat.hitbox.monitoring, "Player hitbox inactive at idle")
	_check(p_combat.hitbox.collision_layer == (1 << 4), "Player hitbox on layer 5 (1<<4)")
	_check(p_combat.hitbox.collision_mask == (1 << 3), "Player hitbox masks enemy hurtbox (1<<3)")
	_check(scout.hurtbox.collision_layer == (1 << 3), "Enemy hurtbox on layer 4 (1<<3)")
	_check(player.get_node("PlayerHurtbox").collision_layer == (1 << 2), "Player hurtbox on layer 3 (1<<2)")

	# Self-hit must never apply
	var self_dmg: DamageInfo = DamageInfo.create(20.0, StringName("self"), player)
	var self_actual: float = p_combat.hurtbox.receive_hit(self_dmg)
	_check(is_equal_approx(self_actual, 0.0), "Hurtbox rejects self-hit from same owner")

	# Single swing hits enemy exactly once (no multi-hit across active frames)
	var p_hp_before: float = scout.health.current_health
	var p_fwd: Vector3 = (player.get_node("VisualRoot") as Node3D).global_basis.z.normalized()
	scout.global_position = player.global_position + p_fwd * 1.1
	await _step_physics(2)
	var info: DamageInfo = DamageInfo.create(15.0, StringName("single_swing"), player)
	p_combat.hitbox.activate(info)
	await _step_physics(5)
	p_combat.hitbox.deactivate()
	var dmg_dealt: float = p_hp_before - scout.health.current_health
	_check(is_equal_approx(dmg_dealt, 15.0), "Single swing hits enemy once (dealt=%.1f)" % dmg_dealt)
	_check(not p_combat.hitbox.is_active() and not p_combat.hitbox.monitoring, "Hitbox disabled after deactivate()")

	# Hitbox disabled on interruption
	p_combat.request_light_attack()
	await _step_physics(10)
	p_combat.interrupt()
	_check(not p_combat.hitbox.is_active() and p_combat.get_state_name() == "IDLE", "Interrupt deactivates hitbox and resets combat state")

	arena.queue_free()
	await process_frame


func _test_player_combat_both_heroes() -> void:
	print("\n=== 3. Player Combat (HERO_MALE & HERO_FEMALE) ===")
	var arena_scene: PackedScene = load("res://scenes/combat/combat_test_arena.tscn") as PackedScene
	var arena: Node = arena_scene.instantiate()
	root.add_child(arena)
	await _step_physics(6)

	var player: PlayerController = arena.get_node_or_null("Player") as PlayerController
	var combat: PlayerCombatController = player.get_combat_controller()

	for is_male in [true, false]:
		player.set_character(is_male)
		await _step_physics(4)
		var hero: String = player.get_active_hero_name()

		# 3-hit light combo chaining
		var started_1: bool = combat.request_light_attack()
		_check(started_1, "%s started light_1" % hero)
		await _step_physics(14) # inside combo window (0.18..0.46)
		var queued_2: bool = combat.request_light_attack()
		_check(queued_2, "%s queued light_2 inside window" % hero)
		await _step_physics(25)
		await _step_physics(5)
		var queued_3: bool = combat.request_light_attack()
		_check(queued_3 or combat.get_state_name() == "IDLE", "%s light combo advanced/reset cleanly" % hero)
		await _step_physics(90)
		_check(combat.get_state_name() == "IDLE", "%s returned to IDLE after combo" % hero)

		# Heavy attack cannot be spammed during active/recovery
		var heavy_ok: bool = combat.request_heavy_attack()
		var heavy_spam: bool = combat.request_heavy_attack()
		_check(heavy_ok and not heavy_spam, "%s heavy attack rejects spam during attack" % hero)
		await _step_physics(62)
		_check(combat.get_state_name() == "IDLE", "%s returned to IDLE after heavy attack" % hero)

		# Block reduces incoming damage and releases cleanly on focus loss
		combat.set_block_held(true)
		_check(combat.is_blocking(), "%s enters BLOCKING" % hero)
		var hp_before_block: float = combat.health.current_health
		var actual_blocked: float = combat.hurtbox.receive_hit(DamageInfo.create(20.0, StringName("enemy_hit"), null))
		_check(actual_blocked < 10.0 and combat.health.current_health > hp_before_block - 10.0, "%s block reduced damage (took %.1f of 20.0)" % [hero, actual_blocked])
		combat.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		_check(not combat.is_blocking(), "%s block released cleanly on focus loss" % hero)
		combat.health.reset()

		# Dodge cannot stack and returns cleanly to locomotion
		player.trigger_dodge()
		await physics_frame
		_check(player.get_current_state() == "dodge", "%s entered dodge" % hero)
		var v_start: float = Vector2(player.velocity.x, player.velocity.z).length()
		player.trigger_dodge()
		player.trigger_dodge()
		await physics_frame
		var v_spam: float = Vector2(player.velocity.x, player.velocity.z).length()
		_check(v_spam <= v_start + 0.01, "%s dodge does not stack velocity" % hero)
		await _step_physics(30)
		_check(player.get_current_state() == "idle" and combat.get_state_name() == "IDLE", "%s dodge returns cleanly to idle/IDLE" % hero)

	arena.queue_free()
	await process_frame


func _test_training_dummy_and_hud() -> void:
	print("\n=== 3B. Training Dummy & Player/Target Health HUD ===")
	var arena_scene: PackedScene = load("res://scenes/combat/combat_test_arena.tscn") as PackedScene
	var arena: Node = arena_scene.instantiate()
	root.add_child(arena)
	await _step_physics(4)

	var player: PlayerController = arena.get_node_or_null("Player") as PlayerController
	var dummy: TrainingDummy = arena.get_node_or_null("TrainingDummy") as TrainingDummy
	var hud: CombatHUD = arena.get_node_or_null("CombatHUD") as CombatHUD
	_check(dummy != null and hud != null, "Arena spawned TrainingDummy and CombatHUD")
	if dummy == null or hud == null:
		arena.queue_free()
		return

	var p_bar_panel: Control = hud.get_node_or_null("PlayerHealthPanel") as Control
	var e_bar_panel: Control = hud.get_node_or_null("EnemyHealthPanel") as Control
	_check(p_bar_panel != null and p_bar_panel.visible, "Player health HUD visible at arena start")
	_check(e_bar_panel != null and not e_bar_panel.visible, "Target health HUD hidden before engagement")

	# Real hurtbox damage updates dummy & shows target HUD
	var hp_before: float = dummy.health.current_health
	dummy.hurtbox.receive_hit(DamageInfo.create(20.0, StringName("dummy_test"), player))
	await process_frame
	_check(is_equal_approx(dummy.health.current_health, hp_before - 20.0), "TrainingDummy took real hurtbox damage (60 -> 40)")
	_check(e_bar_panel.visible, "Target health HUD visible after hitting TrainingDummy")

	# Defeat
	dummy.hurtbox.receive_hit(DamageInfo.create(100.0, StringName("dummy_finish"), player))
	await process_frame
	_check(dummy.is_defeated() and not dummy.hurtbox.monitorable, "TrainingDummy defeated and hurtbox disabled")

	# Reset
	dummy.reset_dummy()
	await process_frame
	_check(not dummy.is_defeated() and dummy.hurtbox.monitorable and is_equal_approx(dummy.health.current_health, dummy.max_health), "TrainingDummy resets cleanly to full HP and monitorable")
	_check(not e_bar_panel.visible, "Target health HUD hides on dummy reset")

	arena.queue_free()
	await process_frame


func _test_forest_scout_ai() -> void:
	print("\n=== 4. Forest Scout AI ===")
	var arena_scene: PackedScene = load("res://scenes/combat/combat_test_arena.tscn") as PackedScene
	var arena: Node = arena_scene.instantiate()
	root.add_child(arena)
	await _step_physics(6)

	var player: PlayerController = arena.get_node_or_null("Player") as PlayerController
	var scout: EnemyBase = arena.get_node_or_null("ForestScout") as EnemyBase

	_check(scout.get_current_state_name() == "patrol", "Scout starts patrolling")

	# Detect & chase
	player.global_position = Vector3(0.0, 0.05, 1.0)
	await _step_physics(5)
	_check(scout.get_current_state_name() == "detect" or scout.get_current_state_name() == "chase", "Scout detects player in range")

	# Disengage when player leaves lose_aggro_range (>16m)
	player.global_position = Vector3(0.0, 0.05, 16.0)
	await _step_physics(40)
	_check(not scout.is_engaged(), "Scout disengages when player leaves lose_aggro_range")

	# Approach -> Telegraph -> Attack -> Recovery
	player.global_position = scout.global_position + Vector3(0.0, 0.0, 1.6)
	var saw_tel: bool = false
	var saw_atk: bool = false
	for _i in range(120):
		await physics_frame
		var st: String = scout.get_current_state_name()
		if st == "telegraph": saw_tel = true
		if st == "attack": saw_atk = true
		if saw_tel and saw_atk: break
	_check(saw_tel and saw_atk, "Scout telegraphs before attacking")

	# Hurt & Defeated (hit during recovery — active attack has intentional hyper-armor)
	for _i in range(30):
		if scout.get_current_state_name() == "recovery":
			break
		await physics_frame
	scout.hurtbox.receive_hit(DamageInfo.create(20.0, StringName("slash"), player))
	await physics_frame
	_check(scout.get_current_state_name() == "hurt", "Scout reacts to damage with Hurt state")

	scout.hurtbox.receive_hit(DamageInfo.create(200.0, StringName("finisher"), player))
	await _step_physics(3)
	_check(scout.is_defeated() and scout.get_current_state_name() == "defeated", "Scout enters Defeated at 0 HP")
	_check(scout.state_machine.is_locked() and not scout.hurtbox.monitorable, "Defeated Scout locks AI and disables hurtbox")

	arena.queue_free()
	await process_frame


func _test_multi_enemy_stress() -> void:
	print("\n=== 5. Multi-Enemy Stress & Hit-Stop Recovery ===")
	var arena_scene: PackedScene = load("res://scenes/combat/combat_test_arena.tscn") as PackedScene
	var scout_scene: PackedScene = load("res://scenes/enemies/forest_scout.tscn") as PackedScene
	var arena: Node = arena_scene.instantiate()
	root.add_child(arena)
	await _step_physics(4)

	var player: PlayerController = arena.get_node_or_null("Player") as PlayerController
	var feedback: CombatFeedback = arena.get_node_or_null("CombatFeedback") as CombatFeedback
	_check(feedback != null, "CombatFeedback wired in combat_test_arena.tscn")

	# Spawn 3 extra scouts (4 total)
	for i in range(3):
		var extra: EnemyBase = scout_scene.instantiate() as EnemyBase
		extra.name = "ExtraScout_%d" % i
		extra.position = Vector3(-4.0 + float(i) * 4.0, 0.05, -4.0)
		arena.add_child(extra)
		extra.set_target(player)
		if feedback != null:
			feedback.bind_enemy(extra)

	# Trigger hit-stop and verify recovery
	if feedback != null:
		feedback.trigger_hit_stop(0.05)
		feedback.trigger_hit_stop(0.08) # overlapping call guarded

	await _step_physics(60)
	_check(is_equal_approx(Engine.time_scale, 1.0), "Engine.time_scale recovered to 1.0 after hit-stop (got %.2f)" % Engine.time_scale)

	arena.queue_free()
	await process_frame
	_check(is_equal_approx(Engine.time_scale, 1.0), "Engine.time_scale stays 1.0 after arena exit")


func _step_physics(count: int) -> void:
	for _i in range(count):
		await physics_frame
