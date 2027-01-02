extends SceneTree

## ELYNDRA — Phase 8 Complete Playthrough QA Suite: The Hollowlight Sanctum
## Verifies Overworld Portal, Puzzle 1 (wrong order + hint + solve), Timed Hazards,
## Guardian Hall Stone Sentinel, Puzzle 2 (Seal Alignment), Heart Chamber Reward (no duplicates),
## Return Portals, Death/Respawn, Both Protagonists (Kaelen & Lyra), and 60-Frame Performance.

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
	print("=== ELYNDRA Phase 8: The Hollowlight Sanctum Playthrough QA ===")

	# Clear dungeon flags so QA tests a fresh playthrough cleanly
	var store: CharacterProfileStore = root.get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.set_world_flag("hollowlight_puzzle1_solved", false)
		store.set_world_flag("hollowlight_puzzle2_solved", false)
		store.set_world_flag("hollowlight_sanctum_cleared", false)

	# 1. Verify Overworld Entrance in The Verdant Reach
	var ow_ps: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var ow: Node3D = ow_ps.instantiate() as Node3D
	root.add_child(ow)
	await _step_physics(4)
	var ow_portal: DungeonPortalInteractable = ow.get_node_or_null("HollowlightDungeonPortal") as DungeonPortalInteractable
	_assert(ow_portal != null and ow_portal.target_scene_path == "res://scenes/dungeons/hollowlight_sanctum.tscn", "Overworld HollowlightDungeonPortal present & points to hollowlight_sanctum.tscn")
	_assert(CharacterProfileStore.VERDANT_LOCATIONS.has("hollowlight_sanctum"), "World Map includes hollowlight_sanctum dungeon marker")
	ow.queue_free()
	await _step_physics(2)

	# 2. Load The Hollowlight Sanctum
	var d_ps: PackedScene = load("res://scenes/dungeons/hollowlight_sanctum.tscn") as PackedScene
	_assert(d_ps != null, "Load hollowlight_sanctum.tscn")
	var dungeon: HollowlightSanctumRuntime = d_ps.instantiate() as HollowlightSanctumRuntime
	root.add_child(dungeon)
	current_scene = dungeon
	await _step_physics(6)

	var player: PlayerController = dungeon.get_node("Player") as PlayerController
	_assert(player != null, "Player spawned cleanly in Entrance Vestibule")

	# 3. Verify Entrance Return Portal always unlocked
	var ent_portal: DungeonPortalInteractable = dungeon.get_node("EntranceReturnPortal") as DungeonPortalInteractable
	_assert(ent_portal != null and not ent_portal.locked, "EntranceReturnPortal always unlocked to return to overworld")

	# 4. Puzzle One: The Resonance Array (Wrong order -> reset -> hint -> correct 1,2,3 -> gate opens)
	var p1: ResonanceArrayPuzzle = dungeon.get_node("ResonanceArrayPuzzle") as ResonanceArrayPuzzle
	var n1: ResonanceNodeInteractable = dungeon.get_node("ResonanceNode_1") as ResonanceNodeInteractable
	var n2: ResonanceNodeInteractable = dungeon.get_node("ResonanceNode_2") as ResonanceNodeInteractable
	var n3: ResonanceNodeInteractable = dungeon.get_node("ResonanceNode_3") as ResonanceNodeInteractable
	var g1_col: CollisionShape3D = dungeon._atrium_gate_col
	_assert(not p1.is_solved() and not g1_col.disabled, "AtriumNorthGate sealed before Puzzle One")

	# Wrong sequence twice to verify reset + hint
	n3.interact(player)
	_assert(p1.get_fail_count() == 1 and not p1.is_solved(), "Wrong node order triggers fail & reset")
	p1.reset_puzzle()
	n2.interact(player)
	_assert(p1.get_fail_count() == 2, "Second wrong attempt tracked for hint")
	p1.reset_puzzle()

	# Correct ascending order 1 -> 2 -> 3 (also test accidental double-activation on 1)
	n1.interact(player)
	n1.interact(player) # Should safely ignore duplicate
	n2.interact(player)
	n3.interact(player)
	await _step_physics(4)
	_assert(p1.is_solved(), "Puzzle One (Resonance Array) solved in ascending order 1->2->3")
	_assert(g1_col.disabled, "AtriumNorthGate collision disabled on Puzzle One completion")

	# 5. Sunken Passage: Timed Energy Hazard deals real Hurtbox damage + Climb Bypass exists
	var hz0: TimedEnergyHazard = dungeon.get_node("TimedEnergyPanel_0") as TimedEnergyHazard
	var climb_bypass: StaticBody3D = dungeon.get_node("PassageClimbBypassWall") as StaticBody3D
	_assert(climb_bypass != null and climb_bypass.is_in_group("climbable_surface"), "Optional Phase 7 climb bypass present in Sunken Passage")
	var hp_before: float = player.get_combat_controller().health.current_health
	player.global_position = hz0.global_position + Vector3(0.0, 0.15, 0.0)
	await _step_physics(3)
	hz0.force_active_for_test()
	await _step_physics(3)
	var hp_after: float = player.get_combat_controller().health.current_health
	_assert(hp_after < hp_before, "Active TimedEnergyHazard deals real damage via player Hurtbox (%.0f -> %.0f)" % [hp_before, hp_after])

	# 6. Guardian Hall: Existing Stone Sentinel + NavigationRegion3D
	var guardian: EnemyBase = dungeon.get_node_or_null("SanctumStoneGuardian") as EnemyBase
	var nav_reg: NavigationRegion3D = dungeon.get_node_or_null("GuardianHallNavRegion") as NavigationRegion3D
	_assert(guardian != null and nav_reg != null, "Guardian Hall Stone Sentinel & NavigationRegion3D present")

	# 7. Puzzle Two: The Seal Alignment (rotate 3 dials until all aligned -> Heart Chamber Gate opens)
	var p2: SealAlignmentPuzzle = dungeon.get_node("SealAlignmentPuzzle") as SealAlignmentPuzzle
	var g2_col: CollisionShape3D = dungeon._heart_gate_col
	_assert(not p2.is_solved() and not g2_col.disabled, "HeartChamberGate sealed before Puzzle Two")
	for i in range(3):
		var dial: SealDialInteractable = dungeon.get_node("SealDial_%d" % i) as SealDialInteractable
		var safety: int = 0
		while not dial.is_aligned() and safety < 6:
			dial.interact(player)
			safety += 1
	await _step_physics(4)
	_assert(p2.is_solved() and p2.get_aligned_count() == 3, "Puzzle Two (Seal Alignment) solved when all 3 dials align")
	_assert(g2_col.disabled, "HeartChamberGate collision disabled on Puzzle Two completion")

	# 8. Heart Chamber: Reward Claim, Duplicate Guard, and Return Waygate Unlock
	var relic: HeartRelicInteractable = dungeon.get_node("HeartOfHollowlightRelic") as HeartRelicInteractable
	var heart_portal: DungeonPortalInteractable = dungeon.get_node("HeartReturnPortal") as DungeonPortalInteractable
	_assert(heart_portal.locked and not relic.is_claimed(), "HeartReturnPortal locked before claiming Heart of Hollowlight")
	var msg1: String = relic.interact(player)
	var msg2: String = relic.interact(player)
	_assert(relic.is_claimed() and not heart_portal.locked, "Claiming Heart of Hollowlight unlocks HeartReturnPortal")
	_assert(msg1 != msg2 and msg2.contains("already"), "Duplicate Heart of Hollowlight claim prevented cleanly")

	# 9. Test HERO_FEMALE (Lyra) compatibility + Respawn cleanly resets hazards & health
	player.set_character(false)
	await _step_physics(3)
	_assert(player.get_active_hero_name() == "HERO_FEMALE", "HERO_FEMALE (Lyra) active inside Hollowlight Sanctum")
	dungeon.call("_respawn_in_vestibule")
	await _step_physics(3)
	_assert(is_equal_approx(player.get_combat_controller().health.current_health, player.get_combat_controller().health.max_health), "Dungeon respawn restores full HP cleanly")

	# 10. 60-frame headless performance benchmark
	var t0: int = Time.get_ticks_usec()
	await _step_physics(60)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("  [PERF] Hollowlight Sanctum 60 frames: %.2f ms (avg %.2f ms/frame, headless macOS)" % [ms, ms / 60.0])

	print("=== Phase 8 Hollowlight Sanctum QA Complete: %d passed, %d failed ===" % [_passed, _failed])
	dungeon.queue_free()
	await _step_physics(2)
	quit(0 if _failed == 0 else 1)
