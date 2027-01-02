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
	print("=== PHASE 5 ABILITIES & ELEMENTAL COMBAT TEST ===")
	var packed: PackedScene = load(ARENA_SCENE_PATH) as PackedScene
	_check(packed != null, "combat_test_arena.tscn loads")
	if packed == null:
		quit(1)
		return

	var arena: Node3D = packed.instantiate() as Node3D
	root.add_child(arena)
	await _step_physics(4)

	var player: PlayerController = arena.get_node_or_null("Player") as PlayerController
	var scout: EnemyBase = arena.get_node_or_null("ForestScout") as EnemyBase
	var hud: CombatHUD = arena.get_node_or_null("CombatHUD") as CombatHUD
	_check(player != null and scout != null and hud != null, "Arena has Player, ForestScout, CombatHUD")
	if player == null or scout == null:
		quit(1)
		return

	var ab: PlayerAbilityController = player.get_ability_controller()
	_check(ab != null, "PlayerAbilityController attached")
	if ab == null:
		quit(1)
		return

	_check(ab.get_abilities().size() == 3, "3 default abilities registered")
	for def in ab.get_abilities():
		_check(def.is_valid(), "AbilityDefinition valid: %s" % String(def.ability_id))
	_check(hud.get_node_or_null("AbilityBar") != null, "AbilityBar present in CombatHUD")

	# Test both HERO_MALE and HERO_FEMALE
	for is_male in [true, false]:
		player.set_character(is_male)
		await _step_physics(2)
		var label: String = "HERO_MALE" if is_male else "HERO_FEMALE"
		var ac: PlayerAnimationController = player.get_animation_controller()
		var clips: Dictionary = ac.get_resolved_clips()
		_check(clips.has("cast_fast") and clips.has("power_up"), "%s has cast_fast & power_up Mixamo clips" % label)

	player.set_character(true)
	await _step_physics(2)

	# 1. Ember Bolt projectile hits ForestScout once via real HurtboxComponent
	scout.health.reset()
	scout.patrol_waypoints = []
	scout.global_position = Vector3(0.0, 0.0, 1.8)
	player.global_position = Vector3(0.0, 0.0, 5.0)
	var visual: Node3D = player.get_node_or_null("VisualRoot") as Node3D
	if visual != null:
		visual.rotation.y = PI # face -Z toward scout
	var hp_before: float = scout.health.current_health
	var cast_ok: bool = ab.try_cast(&"ember_bolt")
	_check(cast_ok, "Ember Bolt cast started")
	_check(not ab.try_cast(&"ember_bolt"), "Spam cast blocked while casting/cooldown")
	_check(ab.get_cooldown_remaining(&"ember_bolt") > 0.0, "Ember Bolt cooldown started")
	await _step_physics(40)
	_check(scout.health.current_health <= hp_before - 20.0, "Ember Bolt hit ForestScout via hurtbox (hp %.1f -> %.1f)" % [hp_before, scout.health.current_health])
	_check(not ab.is_casting(), "Cast state ended cleanly after Ember Bolt")

	# 2. Frost Pulse radial damage + reversible slow
	scout.health.reset()
	scout.global_position = Vector3(0.0, 0.0, 2.5)
	player.global_position = Vector3(0.0, 0.0, 0.0)
	var fp_hp_before: float = scout.health.current_health
	_check(ab.try_cast(&"frost_pulse"), "Frost Pulse cast started")
	await _step_physics(28)
	_check(is_equal_approx(scout.health.current_health, fp_hp_before - 16.0), "Frost Pulse dealt 16.0 damage (hp %.1f -> %.1f)" % [fp_hp_before, scout.health.current_health])
	_check(scout.get_move_speed_multiplier() < 0.7, "Frost Pulse applied slow (mult=%.2f)" % scout.get_move_speed_multiplier())
	# Step past slow expiry (3.0s)
	await _step_physics(195)
	_check(is_equal_approx(scout.get_move_speed_multiplier(), 1.0), "Frost Pulse slow restored speed to 1.0x")

	# 3. Aegis Ward mitigation + clean expiry
	var p_combat: PlayerCombatController = player.get_combat_controller()
	p_combat.health.reset()
	_check(ab.try_cast(&"aegis_ward"), "Aegis Ward cast started")
	await _step_physics(20)
	_check(ab.is_ward_active(), "Aegis Ward active")
	_check(player.get_node_or_null("AegisWardFX") != null, "AegisWardFX spawned on player")
	var ward_hit: DamageInfo = DamageInfo.create(20.0, &"scout_test", scout, &"melee", Vector3.ZERO)
	var dealt: float = p_combat.hurtbox.receive_hit(ward_hit)
	_check(is_equal_approx(dealt, 9.0), "Aegis Ward mitigated 55%% damage (took %.1f of 20.0)" % dealt)
	_check(ab.get_cooldown_remaining(&"aegis_ward") >= 0.0, "Cooldown non-negative")

	arena.queue_free()
	await process_frame

	if _failures == 0:
		print("PHASE5_ABILITIES_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("PHASE5_ABILITIES_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)
