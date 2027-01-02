extends SceneTree

const ARENA_SCENE_PATH: String = "res://scenes/combat/combat_test_arena.tscn"

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS: %s" % msg)
	else:
		print("  FAIL: %s" % msg)
		_failures += 1


func _init() -> void:
	call_deferred("_run")


func _step_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _run() -> void:
	print("=== FOREST SCOUT PHASE 4B-3 POLISH TEST ===")
	var arena_packed: PackedScene = load(ARENA_SCENE_PATH) as PackedScene
	_check(arena_packed != null, "combat_test_arena.tscn loads")
	if arena_packed == null:
		quit(1)
		return

	var arena: Node3D = arena_packed.instantiate() as Node3D
	root.add_child(arena)
	await _step_physics(4)

	var scout: EnemyBase = arena.find_child("ForestScout", true, false) as EnemyBase
	var player: Node3D = get_first_node_in_group("player") as Node3D
	_check(scout != null and player != null, "Found ForestScout and Player in arena")
	if scout == null or player == null:
		quit(1)
		return

	scout.set_target(player)
	scout.global_position = Vector3(0.0, 0.0, -6.0)
	player.global_position = Vector3(0.0, 0.0, 0.0)

	# 1. Debug visuals hidden by default, toggle cleanly
	_check(scout.get_node_or_null("DebugRanges") == null, "DebugRanges not allocated by default")
	scout.set_debug_visible(true)
	var dbg: Node3D = scout.get_node_or_null("DebugRanges") as Node3D
	_check(dbg != null and dbg.visible, "DebugRanges created and visible when enabled")
	scout.set_debug_visible(false)
	_check(dbg != null and not dbg.visible, "DebugRanges hidden when disabled")

	# 2. Invalid/zero/self damage rejected (no hurt)
	scout.state_machine.transition_to("chase", true)
	var hp_before: float = scout.health.current_health
	var zero_info: DamageInfo = DamageInfo.create(0.0, &"zero", player, &"light", Vector3.ZERO)
	scout.hurtbox.receive_hit(zero_info)
	var self_info: DamageInfo = DamageInfo.create(10.0, &"self", scout, &"light", Vector3.ZERO)
	scout.hurtbox.receive_hit(self_info)
	_check(is_equal_approx(scout.health.current_health, hp_before), "Zero/self damage dealt 0")
	_check(scout.get_current_state_name() == "chase", "Zero/self damage did not trigger hurt")

	# 3. Valid hit during chase triggers hurt + starts hurt cooldown
	var hit1: DamageInfo = DamageInfo.create(10.0, &"test_1", player, &"light", Vector3.ZERO)
	scout.hurtbox.receive_hit(hit1)
	_check(scout.get_current_state_name() == "hurt", "Valid hit during chase triggers hurt")
	_check(scout.is_hurt_on_cooldown(), "Hurt cooldown active after first stagger")

	# 4. Wait for hurt to finish, hit again while still on hurt_cooldown -> deals damage, no re-stagger
	await _step_physics(22) # ~0.37s > hurt_duration (0.30s), < hurt_cooldown (0.65s)
	_check(scout.get_current_state_name() == "chase", "Recovered from hurt to chase")
	_check(scout.is_hurt_on_cooldown(), "Still inside hurt_cooldown window")
	var hp_mid: float = scout.health.current_health
	var hit2: DamageInfo = DamageInfo.create(10.0, &"test_2", player, &"light", Vector3.ZERO)
	scout.hurtbox.receive_hit(hit2)
	_check(is_equal_approx(scout.health.current_health, hp_mid - 10.0), "Damage applies during hurt_cooldown")
	_check(scout.get_current_state_name() == "chase", "No stun-lock restart during hurt_cooldown")

	# 5. Wait out hurt_cooldown, hit during telegraph -> interrupts & disables hitbox
	await _step_physics(30)
	_check(not scout.is_hurt_on_cooldown(), "Hurt cooldown expired cleanly")
	scout.state_machine.transition_to("telegraph", true)
	var hit3: DamageInfo = DamageInfo.create(8.0, &"test_3", player, &"light", Vector3.ZERO)
	scout.hurtbox.receive_hit(hit3)
	_check(scout.get_current_state_name() == "hurt", "Hit during telegraph interrupts to hurt")
	_check(not scout.hitbox.monitoring, "Hitbox disabled on telegraph interrupt")

	# 6. Active attack hyper-armor (does not cancel mid-swing, still applies damage)
	await _step_physics(45)
	scout.state_machine.transition_to("attack", true)
	var hp_atk: float = scout.health.current_health
	var hit4: DamageInfo = DamageInfo.create(8.0, &"test_4", player, &"light", Vector3.ZERO)
	scout.hurtbox.receive_hit(hit4)
	_check(is_equal_approx(scout.health.current_health, hp_atk - 8.0), "Damage applies during attack hyper-armor")
	_check(scout.get_current_state_name() == "attack", "Attack has hyper-armor (not cancelled mid-swing)")

	# 7. Telegraph cancels safely when player leaves cancel distance
	scout.global_position = Vector3(0.0, 0.0, -2.0)
	player.global_position = Vector3(0.0, 0.0, 0.0)
	scout.state_machine.transition_to("telegraph", true)
	player.global_position = Vector3(0.0, 0.0, 6.0)
	await _step_physics(3)
	_check(scout.get_current_state_name() == "chase", "Telegraph cancels to chase when target leaves range")

	# 8. Facing tolerance blocks telegraph from 180° behind
	scout.global_position = Vector3(0.0, 0.0, 0.0)
	player.global_position = Vector3(0.0, 0.0, -1.8)
	var visual: Node3D = scout.get_node_or_null("VisualRoot") as Node3D
	if visual != null:
		visual.rotation.y = 0.0 # facing +Z, player is at -Z
	_check(not scout.is_facing_target(), "is_facing_target() false when target is behind")

	# 9. Chase stops at preferred_attack_distance (no capsule overlap)
	scout.global_position = Vector3(0.0, 0.0, -1.5)
	player.global_position = Vector3(0.0, 0.0, 0.0)
	if visual != null:
		visual.rotation.y = 0.0
	scout.start_attack_cooldown()
	scout.state_machine.transition_to("chase", true)
	await _step_physics(16)
	var stop_spd: float = Vector2(scout.velocity.x, scout.velocity.z).length()
	_check(stop_spd < 0.15, "Scout stops at preferred_attack_distance while waiting cooldown (speed=%.3f m/s)" % stop_spd)

	# 10. Lightweight 120-frame headless performance check
	var t0: int = Time.get_ticks_usec()
	await _step_physics(120)
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var avg_ms: float = elapsed_ms / 120.0
	print("  INFO: 120 physics frames elapsed=%.2f ms (avg=%.3f ms/frame, headless CPU)" % [elapsed_ms, avg_ms])

	# 11. Defeated state locks permanently and ignores hurt
	var lethal: DamageInfo = DamageInfo.create(999.0, &"kill", player, &"heavy", Vector3.ZERO)
	scout.hurtbox.receive_hit(lethal)
	_check(scout.get_current_state_name() == "defeated", "Scout enters defeated on lethal hit")
	_check(scout.state_machine.is_locked(), "StateMachine locked after defeat")
	scout.hurtbox.receive_hit(hit1)
	_check(scout.get_current_state_name() == "defeated", "Defeated cannot be overwritten by hurt")

	arena.queue_free()
	await process_frame

	if _failures == 0:
		print("PHASE4B3_POLISH_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("PHASE4B3_POLISH_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)
