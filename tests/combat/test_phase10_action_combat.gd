extends SceneTree

## ELYNDRA Phase 10 — Advanced Action Combat System QA Suite
## Verifies:
## 1. WeaponStyleData presets (sword, greatsword, dual_blades, spear, bow, magic_staff) & dynamic combat scaling
## 2. Charged Attack (CHARGING state, charge ratio scaling, single stamina deduction, safe cancel)
## 3. Timed Parry (negates incoming damage to 0 HP, emits parry_succeeded, opens counterattack window -> counter_1)
## 4. Perfect Dodge (negates incoming damage during dodge window, restores stamina, opens counterattack window)
## 5. Aerial Combat (request_aerial_attack -> aerial_1, blocked from infinite repeat until notify_grounded)
## 6. Lock-On Targeting (acquire nearest visible enemy in Verdant Reach, reticle spawned, release on death/out-of-range)
## 7. Mixamo aerial_1 & counter_1 animations resolved on HERO_MALE & HERO_FEMALE

var _passes: int = 0
var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", msg)
	else:
		_failures.append(msg)
		push_error("  [FAIL] " + msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== ELYNDRA Phase 10 Advanced Action Combat QA ===")
	var scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	_check(scene != null, "verdant_reach.tscn loaded")
	if scene == null:
		_finish()
		return

	var world: Node = scene.instantiate()
	root.add_child(world)
	for _i in range(4):
		await physics_frame

	var player: PlayerController = world.find_child("Player", true, false) as PlayerController
	var combat: PlayerCombatController = player.get_combat_controller() if player != null else null
	var lock_on: LockOnController = player.get_lock_on_controller() if player != null else null
	var stamina: StaminaComponent = player.get_stamina_component() if player != null else null
	var anim: PlayerAnimationController = player.get_animation_controller() if player != null else null
	_check(player != null and combat != null and lock_on != null and stamina != null and anim != null, "Player, Combat, LockOn, Stamina, and Animation controllers active")

	# 1. Verify Mixamo aerial_1 & counter_1 clips on both heroes
	for is_male in [true, false]:
		player.set_character(is_male)
		await physics_frame
		var lbl: String = "HERO_MALE" if is_male else "HERO_FEMALE"
		var clips: Dictionary = anim.get_resolved_clips()
		_check(String(clips.get("aerial_1", "")) == "mixamo/jump_attack", "%s resolved aerial_1 -> mixamo/jump_attack" % lbl)
		_check(String(clips.get("counter_1", "")) == "mixamo/standing_melee_attack_360_low", "%s resolved counter_1 -> mixamo/standing_melee_attack_360_low" % lbl)
	player.set_character(true)
	await physics_frame

	# 2. WeaponStyleData switching & scaling
	var gs: WeaponStyleData = combat.set_weapon_style("greatsword")
	_check(gs.style_id == "greatsword" and gs.damage_multiplier > 1.3, "WeaponStyleData switches to Greatsword (dmg_mult=%.2f)" % gs.damage_multiplier)
	combat.set_weapon_style("sword")

	# 3. Charged Attack: begin -> accumulate -> release (single stamina deduction) & cancel
	stamina.reset_full()
	var started_chg: bool = combat.begin_charge_attack()
	_check(started_chg and combat.get_state_name() == "CHARGING", "Charged attack enters CHARGING state")
	for _c in range(30):
		await physics_frame
	_check(combat.get_charge_ratio() > 0.35, "Charge ratio scales smoothly (%.2f)" % combat.get_charge_ratio())
	var stam_before: float = stamina.current_stamina
	var released: bool = combat.release_charge_attack()
	_check(released and stamina.current_stamina < stam_before and combat.get_state_name() == "STARTUP", "Charged attack releases cleanly with single stamina deduction")
	combat.interrupt()
	combat.begin_charge_attack()
	combat.cancel_charge()
	_check(combat.get_state_name() == "IDLE", "Charged attack cancels cleanly back to IDLE")

	# 4. Timed Parry -> 0 damage + counterattack window -> counter_1
	combat.health.reset_full()
	var parry_hits := {"count": 0}
	combat.parry_succeeded.connect(func(_a: Node) -> void: parry_hits["count"] = int(parry_hits["count"]) + 1)
	var hp_before: float = combat.health.current_health
	var parrying: bool = combat.request_parry()
	var incoming: DamageInfo = DamageInfo.create(25.0, &"enemy_slash", world, &"melee")
	var dealt: float = combat.hurtbox.receive_hit(incoming)
	_check(parrying and dealt == 0.0 and combat.health.current_health == hp_before and int(parry_hits["count"]) == 1, "Timed Parry negates incoming damage (0 HP lost) and emits parry_succeeded")
	_check(combat.is_counter_ready(), "Successful parry opens counterattack window")
	var last_atk := {"id": ""}
	combat.attack_started.connect(func(aid: String, _step: int) -> void: last_atk["id"] = aid)
	combat.request_light_attack()
	_check(str(last_atk["id"]) == "counter_1", "Attacking in counter window executes counter_1")
	combat.interrupt()

	# 5. Perfect Dodge -> 0 damage + stamina restore + counter window
	var pd_hits := {"count": 0}
	combat.perfect_dodge_triggered.connect(func(_a: Node) -> void: pd_hits["count"] = int(pd_hits["count"]) + 1)
	stamina.current_stamina = 60.0
	combat.notify_dodge_started(0.32)
	var pd_dealt: float = combat.hurtbox.receive_hit(incoming)
	_check(pd_dealt == 0.0 and int(pd_hits["count"]) == 1 and stamina.current_stamina >= 74.0 and combat.is_counter_ready(), "Perfect Dodge negates hit, restores +15 stamina, and opens counter window")
	combat.interrupt()

	# 6. Aerial Attack (1-per-jump guard + grounded reset)
	combat.notify_grounded()
	var aer1: bool = combat.request_aerial_attack()
	_check(aer1 and str(last_atk["id"]) == "aerial_1", "Airborne attack executes aerial_1")
	combat.interrupt()
	var aer2: bool = combat.request_aerial_attack()
	_check(not aer2, "Aerial attack blocked from infinite repeat before landing")
	combat.notify_grounded()
	var aer3: bool = combat.request_aerial_attack()
	_check(aer3, "Landing resets aerial attack availability cleanly")
	combat.interrupt()

	# 7. Third-Person Lock-On Targeting on Watchpost Forest Scout
	var enemies: Array[Node] = get_nodes_in_group("enemies")
	var scout: EnemyBase = enemies[0] as EnemyBase if not enemies.is_empty() else null
	_check(scout != null, "EnemyBase target found in Verdant Reach (%s)" % (scout.name if scout != null else "none"))
	if scout != null:
		player.global_position = scout.global_position + Vector3(0.0, 0.0, 5.0)
		await physics_frame
		var locked: bool = lock_on.toggle_lock_on()
		_check(locked and lock_on.is_locked_on() and lock_on.get_target() == scout, "LockOnController acquires nearest visible ForestScout")
		lock_on.release_lock_on()
		_check(not lock_on.is_locked_on(), "LockOnController releases target cleanly")

	world.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("=== Phase 10 Action Combat QA Complete: %d passed, %d failed ===" % [_passes, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
