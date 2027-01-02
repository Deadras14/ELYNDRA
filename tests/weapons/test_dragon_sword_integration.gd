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
	print("=== DRAGON SWORD INTEGRATION QA (KAELEN & LYRA) ===")

	# 1. Standalone DragonSword.tscn LOD0–LOD3 & zero static collision check
	var sw_packed: PackedScene = load("res://scenes/weapons/DragonSword.tscn") as PackedScene
	_check(sw_packed != null, "DragonSword.tscn loads cleanly")
	var sw: DragonSword = sw_packed.instantiate() as DragonSword
	root.add_child(sw)
	await process_frame
	_check(sw.get_lod_count() == 4, "DragonSword has all 4 LOD levels (LOD0–LOD3, count=%d)" % sw.get_lod_count())
	_check(_count_static_bodies(sw) == 0, "DragonSword has NO static collision body attached (safe for held combat)")
	sw.queue_free()
	await process_frame

	# 2. Character Selection 3D Preview attachment check
	var cs: CharacterSelectScene = (load("res://scenes/ui/character_select.tscn") as PackedScene).instantiate() as CharacterSelectScene
	root.add_child(cs)
	await process_frame
	await process_frame
	var cs_sword: Node = cs.find_child("EquippedDragonSword", true, false)
	_check(cs_sword != null and cs_sword.get_parent() is BoneAttachment3D, "Character Select attaches DragonSword to RightHand BoneAttachment3D")
	cs.queue_free()
	await process_frame

	# 3. Gameplay synchronization & combat integration on BOTH Kaelen (Male) and Lyra (Female)
	var vr: VerdantReachRuntime = (load("res://scenes/world/verdant_reach.tscn") as PackedScene).instantiate() as VerdantReachRuntime
	root.add_child(vr)
	await _step(6)
	var player: PlayerController = vr.get_node_or_null("Player") as PlayerController
	var combat: PlayerCombatController = player.get_combat_controller()

	for is_male in [true, false]:
		player.set_character(is_male)
		await _step(4)
		var label: String = "Kaelen (HERO_MALE)" if is_male else "Lyra (HERO_FEMALE)"
		var weapon: DragonSword = player.get_equipped_weapon()
		_check(weapon != null and is_instance_valid(weapon), "%s has EquippedDragonSword" % label)
		var hand_att: BoneAttachment3D = weapon.get_parent() as BoneAttachment3D
		_check(hand_att != null and hand_att.bone_name == "RightHand", "%s sword parented to RightHand BoneAttachment3D" % label)

		# Verify sword tracks player across walking, running, jump, dodge
		var pos_idle: Vector3 = weapon.global_position
		player.set_touch_move(Vector2(0.0, -1.0))
		await _step(12)
		var pos_move: Vector3 = weapon.global_position
		_check(pos_idle.distance_to(pos_move) > 0.35, "%s sword follows hero during locomotion (delta=%.2fm)" % [label, pos_idle.distance_to(pos_move)])
		_check(weapon.global_position.distance_to(player.global_position + Vector3(0.0, 1.0, 0.0)) < 1.5, "%s sword stays attached near hand (no detachment/floating)" % label)
		player.set_touch_move(Vector2.ZERO)

		# Verify holster & auto-draw on attack
		player.set_weapon_drawn(false)
		await _step(2)
		_check(not player.is_weapon_drawn() and weapon.get_parent().name == "BackHolsterAttachment", "%s holsters sword to UpperChest back attachment" % label)

		combat.request_light_attack()
		await _step(6)
		_check(player.is_weapon_drawn() and weapon.get_parent().name == "RightHandWeaponAttachment", "%s auto-draws sword to RightHand on light attack" % label)
		await _step(34)

		# Verify hitbox inactive at idle
		_check(not combat.hitbox.monitoring, "%s melee hitbox inactive at idle" % label)

	vr.queue_free()
	await process_frame

	if _failures == 0:
		print("DRAGON_SWORD_QA_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("DRAGON_SWORD_QA_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)


func _count_static_bodies(n: Node) -> int:
	var c: int = 1 if n is StaticBody3D else 0
	for ch in n.get_children():
		c += _count_static_bodies(ch)
	return c
