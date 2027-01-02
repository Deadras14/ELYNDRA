extends SceneTree

var _failures: Array[String] = []
var _camp_cleared_count: int = 0
var _camp_alerted_count: int = 0


func _init() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: %s" % msg)
	else:
		print("FAIL: %s" % msg)
		_failures.append(msg)


func _on_camp_cleared(_cid: String, _cname: String) -> void:
	_camp_cleared_count += 1


func _on_camp_alerted(_cid: String, _pos: Vector3) -> void:
	_camp_alerted_count += 1


func _run_all() -> void:
	await _test_profile_and_difficulty_tiers()
	await _test_perception_fov_stealth_and_los()
	await _test_sound_investigation_and_search_recovery()
	await _test_tactical_guard_and_low_hp_retreat()
	await _test_group_alert_camp_and_persistence()
	await _test_verdant_reach_live_camp()

	print("\nPHASE11_ENEMY_AI_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _step_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _make_floor() -> StaticBody3D:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 120.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(col)
	return floor_body


func _make_dummy_target(pos: Vector3, crouching: bool = false) -> Node3D:
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar _crouch: bool = false\nfunc is_crouching() -> bool:\n\treturn _crouch\n"
	s.reload()
	var n: Node3D = s.new() as Node3D
	n.position = pos
	n.set("_crouch", crouching)
	return n


func _test_profile_and_difficulty_tiers() -> void:
	print("\n=== 1. EnemyProfileData & Difficulty Tiers ===")
	var scout_std := EnemyBase.new()
	scout_std.model_path = ""
	root.add_child(scout_std)
	await _step_physics(2)
	scout_std.apply_profile(EnemyProfileData.create_preset("forest_scout", EnemyProfileData.TIER_STANDARD))

	var scout_vet := EnemyBase.new()
	scout_vet.model_path = ""
	root.add_child(scout_vet)
	await _step_physics(2)
	scout_vet.apply_profile(EnemyProfileData.create_preset("forest_scout", EnemyProfileData.TIER_VETERAN))

	var scout_champ := EnemyBase.new()
	scout_champ.model_path = ""
	root.add_child(scout_champ)
	await _step_physics(2)
	scout_champ.apply_profile(EnemyProfileData.create_preset("forest_scout", EnemyProfileData.TIER_CHAMPION))

	_check(scout_vet.max_health > scout_std.max_health, "Veteran HP (%.0f) > Standard HP (%.0f)" % [scout_vet.max_health, scout_std.max_health])
	_check(scout_champ.max_health > scout_vet.max_health, "Champion HP (%.0f) > Veteran HP (%.0f)" % [scout_champ.max_health, scout_vet.max_health])
	_check(scout_champ.attack_damage > scout_std.attack_damage, "Champion damage (%.0f) > Standard (%.0f)" % [scout_champ.attack_damage, scout_std.attack_damage])
	_check(scout_champ.block_chance > scout_std.block_chance, "Champion block chance (%.2f) > Standard (%.2f)" % [scout_champ.block_chance, scout_std.block_chance])

	var dbg: Dictionary = scout_vet.get_ai_debug_info()
	_check(dbg.get("difficulty_tier", "") == "Veteran" and dbg.has("alert_level") and dbg.has("state"), "get_ai_debug_info() returns structured AI telemetry")

	scout_std.queue_free()
	scout_vet.queue_free()
	scout_champ.queue_free()
	await process_frame


func _test_perception_fov_stealth_and_los() -> void:
	print("\n=== 2. Perception: Vision Cone, Crouch Stealth & LOS Wall ===")
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(_make_floor())

	var enemy := EnemyBase.new()
	enemy.model_path = ""
	enemy.position = Vector3(0.0, 0.05, 0.0)
	world.add_child(enemy)
	await _step_physics(2)
	enemy.apply_profile(EnemyProfileData.create_preset("forest_scout", EnemyProfileData.TIER_STANDARD))
	# Enemy visual faces +Z by default
	var target_behind: Node3D = _make_dummy_target(Vector3(0.0, 0.05, -6.5), false)
	world.add_child(target_behind)
	enemy.set_target(target_behind)
	await _step_physics(2)
	_check(not enemy.can_see_target(enemy.detection_range), "Target 6.5m behind enemy outside FOV cone is NOT detected")

	# Move target in front (+Z) at 8.0m while crouching (detection_range 11 * 0.55 = 6.05m)
	target_behind.position = Vector3(0.0, 0.05, 8.0)
	target_behind.set("_crouch", true)
	await _step_physics(2)
	_check(not enemy.can_see_target(enemy.detection_range), "Crouching target at 8.0m is concealed by crouch stealth modifier")

	# Stand up at 8.0m in front -> detected
	target_behind.set("_crouch", false)
	await _step_physics(2)
	_check(enemy.can_see_target(enemy.detection_range), "Standing target at 8.0m in front FOV is detected")

	# Place solid wall at z = 4.0 -> LOS blocked
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wcol := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(6.0, 4.0, 0.6)
	wcol.shape = wbox
	wcol.position = Vector3(0.0, 2.0, 4.0)
	wall.add_child(wcol)
	world.add_child(wall)
	await _step_physics(3)
	_check(not enemy.can_see_target(enemy.detection_range), "Solid wall blocks enemy line of sight")

	world.queue_free()
	await process_frame


func _test_sound_investigation_and_search_recovery() -> void:
	print("\n=== 3. Sound Disturbance -> Investigate -> Search -> Patrol Recovery ===")
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(_make_floor())

	var enemy := EnemyBase.new()
	enemy.model_path = ""
	enemy.position = Vector3(0.0, 0.05, 0.0)
	enemy.patrol_waypoints = [Vector3(-4.0, 0.05, 0.0), Vector3(4.0, 0.05, 0.0)]
	world.add_child(enemy)
	await _step_physics(2)
	enemy.apply_profile(EnemyProfileData.create_preset("forest_scout", EnemyProfileData.TIER_STANDARD))
	enemy.memory_duration = 1.0
	enemy.search_duration = 1.5

	# Far sound ignored
	var heard_far: bool = enemy.notify_sound_disturbance(Vector3(35.0, 0.05, 0.0), 8.0)
	_check(not heard_far and enemy.get_current_state_name() == "patrol", "Sound beyond hearing radius is ignored")

	# Nearby sound triggers investigate
	var heard_near: bool = enemy.notify_sound_disturbance(Vector3(2.2, 0.05, 0.0), 8.0)
	await _step_physics(2)
	_check(heard_near and enemy.get_current_state_name() == "investigate", "Nearby sound transitions enemy to investigate state")
	_check(enemy.alert_level >= 0.5, "Alert level elevated on sound disturbance (%.2f)" % enemy.alert_level)

	# Reach disturbance -> search -> return to patrol
	var saw_search: bool = false
	var returned_patrol: bool = false
	for _i in range(240):
		await physics_frame
		var st: String = enemy.get_current_state_name()
		if st == "search":
			saw_search = true
		if saw_search and (st == "patrol" or st == "idle"):
			returned_patrol = true
			break
	_check(saw_search, "Enemy transitions from investigate to search state")
	_check(returned_patrol and is_equal_approx(enemy.alert_level, 0.0), "Enemy clears memory and recovers to patrol after search timeout")

	world.queue_free()
	await process_frame


func _test_tactical_guard_and_low_hp_retreat() -> void:
	print("\n=== 4. Tactical Guard/Block & Low-HP Retreat ===")
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(_make_floor())

	var enemy := EnemyBase.new()
	enemy.model_path = ""
	enemy.position = Vector3(0.0, 0.05, 0.0)
	world.add_child(enemy)
	await _step_physics(2)
	enemy.apply_profile(EnemyProfileData.create_preset("goblin_skirmisher", EnemyProfileData.TIER_STANDARD))

	# Tactical guard reduces damage
	enemy.trigger_guard(0.5)
	_check(enemy.is_guarding() and enemy.hurtbox.is_blocking, "trigger_guard activates hurtbox.is_blocking")
	var dmg_guarded: float = enemy.hurtbox.receive_hit(DamageInfo.create(20.0, StringName("test_hit"), null))
	_check(dmg_guarded < 10.0, "Guarding enemy reduces incoming damage (took %.1f of 20.0)" % dmg_guarded)

	# Guard clears automatically after duration
	await _step_physics(40)
	_check(not enemy.is_guarding() and not enemy.hurtbox.is_blocking, "Guard stance expires cleanly after duration")

	# Low-HP retreat (HP below 24%)
	var target: Node3D = _make_dummy_target(Vector3(0.0, 0.05, 2.0), false)
	world.add_child(target)
	enemy.set_target(target)
	var drop_dmg: float = enemy.health.current_health - (enemy.max_health * 0.15)
	enemy.hurtbox.receive_hit(DamageInfo.create(drop_dmg, StringName("heavy_blow"), target))
	await _step_physics(2)
	_check(enemy.get_current_state_name() == "retreat", "Low-HP skirmisher triggers tactical retreat state")

	world.queue_free()
	await process_frame


func _test_group_alert_camp_and_persistence() -> void:
	print("\n=== 5. Group Alert Propagation, EnemyCampController & Persistence ===")
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(_make_floor())

	var test_camp_id: String = "test_camp_phase11_qa"
	var test_unique_id: String = "test_unique_captain_phase11"

	var camp := EnemyCampController.new()
	camp.camp_id = test_camp_id
	camp.camp_name = "QA Raider Camp"
	camp.group_alert_radius = 12.0
	_camp_cleared_count = 0
	_camp_alerted_count = 0
	camp.camp_cleared.connect(_on_camp_cleared)
	camp.camp_alerted.connect(_on_camp_alerted)
	world.add_child(camp)

	var e1 := EnemyBase.new()
	e1.model_path = ""
	e1.position = Vector3(0.0, 0.05, 0.0)
	e1.unique_id = test_unique_id
	world.add_child(e1)

	var e2 := EnemyBase.new()
	e2.model_path = ""
	e2.position = Vector3(6.0, 0.05, 0.0)
	world.add_child(e2)

	var e_far := EnemyBase.new()
	e_far.model_path = ""
	e_far.position = Vector3(32.0, 0.05, 0.0)
	world.add_child(e_far)

	await _step_physics(3)
	camp.register_enemy(e1)
	camp.register_enemy(e2)

	var target: Node3D = _make_dummy_target(Vector3(0.0, 0.05, 2.5), false)
	world.add_child(target)
	e1.set_target(target)
	e2.set_target(target)
	e_far.set_target(target)

	# Engage e1 -> e2 within 12m is alerted; e_far at 32m is NOT alerted
	e1.set_engaged(true)
	await _step_physics(2)
	_check(e2.alert_level >= 0.8 and (e2.get_current_state_name() == "investigate" or e2.get_current_state_name() == "detect"), "Nearby camp ally alerted when comrade engages")
	_check(is_equal_approx(e_far.alert_level, 0.0), "Distant enemy outside group_alert_radius is NOT omnisciently alerted")
	_check(_camp_alerted_count >= 1, "EnemyCampController emitted camp_alerted")

	# Defeat both camp members -> camp clears once
	e1.hurtbox.receive_hit(DamageInfo.create(999.0, StringName("finisher"), target))
	await _step_physics(2)
	_check(not camp.is_cleared() and camp.get_alive_count() == 1, "Camp stays active with 1 member alive")

	e2.hurtbox.receive_hit(DamageInfo.create(999.0, StringName("finisher"), target))
	await _step_physics(3)
	_check(camp.is_cleared() and camp.get_alive_count() == 0, "Camp marks cleared when all members defeated")
	_check(_camp_cleared_count == 1, "camp_cleared emitted exactly once (count=%d)" % _camp_cleared_count)

	# Persistence check (if CharacterStore autoload is present)
	var store: Node = root.get_node_or_null("CharacterStore")
	if store != null:
		_check(bool(store.call("is_camp_cleared", test_camp_id)), "CharacterStore persisted cleared camp")
		_check(bool(store.call("is_unique_enemy_defeated", test_unique_id)), "CharacterStore persisted defeated unique enemy")
		var dup_camp: bool = bool(store.call("mark_camp_cleared", test_camp_id))
		_check(not dup_camp, "Duplicate camp clear returns false (no duplicate rewards)")
		# Clean up QA test keys so user save stays clean
		var p: Dictionary = store.call("get_active_profile")
		if not p.is_empty():
			var wp: Dictionary = store.call("ensure_world_progress", p)
			(wp.get("cleared_camps", []) as Array).erase(test_camp_id)
			(wp.get("defeated_unique_enemies", []) as Array).erase(test_unique_id)
			store.call("save_store")

	world.queue_free()
	await process_frame


func _test_verdant_reach_live_camp() -> void:
	print("\n=== 6. Verdant Reach Live Sunleaf Raider Camp Verification ===")
	var world_scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var world: Node = world_scene.instantiate()
	root.add_child(world)
	await _step_physics(6)

	var camp: EnemyCampController = world.get_node_or_null("SunleafRaiderCamp") as EnemyCampController
	_check(camp != null, "SunleafRaiderCamp exists in verdant_reach.tscn")
	if camp != null:
		var info: Dictionary = camp.get_camp_debug_info()
		_check(info.get("camp_id", "") == "camp_sunleaf_raiders", "SunleafRaiderCamp has expected camp_id")
		_check(camp.is_cleared() or int(info.get("total_members", 0)) >= 2, "SunleafRaiderCamp populated with coordinated members (members=%d)" % int(info.get("total_members", 0)))

	world.queue_free()
	await process_frame
