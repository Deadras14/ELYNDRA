extends SceneTree

## ELYNDRA Phase 7 — Ancient Shrines, Dungeons & Advanced Puzzles QA Suite
## Verifies:
## 1. Sunbeam Mirror Sanctum: real geometric reflection (misaligned -> rotate twice -> hits receiver -> solves -> altar reward + duplicate prevention)
## 2. Brook Sluice Trial: hydraulic sluice valve fills reservoir -> solves -> altar reward + persistence
## 3. 3-Level Gradual Hint Stone progression (Level 1 -> 2 -> 3 without auto-solving)
## 4. Hollowlight Sanctum: SanctumBronzeKey pickup -> LockedDungeonDoor rejects without key, unlocks with key & consumes key -> Vault Chest reward + persistence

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
	print("=== ELYNDRA Phase 7 Shrines, Dungeons & Puzzles QA ===")
	var store: CharacterProfileStore = root.get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	_check(store != null, "CharacterStore autoload present")
	if store == null:
		_finish()
		return

	var prof: Dictionary = store.get_active_profile()
	var wp: Dictionary = store.ensure_world_progress(prof)
	var saved_wp: Dictionary = wp.duplicate(true)
	var saved_inv: Array = (prof.get("inventory", []) as Array).duplicate(true)
	wp["completed_shrines"] = []
	wp["solved_puzzles"] = []
	wp["dungeon_keys"] = []
	wp["unlocked_doors"] = []
	wp["opened_chests"] = []

	# === PART A: VERDANT REACH ANCIENT SHRINES ===
	var world_scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	_check(world_scene != null, "verdant_reach.tscn loaded")
	var world: Node = world_scene.instantiate()
	root.add_child(world)
	for _i in range(4):
		await physics_frame

	var player: PlayerController = world.find_child("Player", true, false) as PlayerController
	var mirror_puz: MirrorBeamPuzzle = world.find_child("SunbeamMirrorPuzzle", true, false) as MirrorBeamPuzzle
	var mirror_shrine: ShrineTrialController = world.find_child("SunbeamMirrorShrine", true, false) as ShrineTrialController
	var mirror_hint: PuzzleHintStone = world.find_child("SunbeamHintStone", true, false) as PuzzleHintStone
	var water_puz: WaterRoutingPuzzle = world.find_child("BrookSluicePuzzle", true, false) as WaterRoutingPuzzle
	var sluice_shrine: ShrineTrialController = world.find_child("BrookSluiceShrine", true, false) as ShrineTrialController
	_check(mirror_puz != null and mirror_shrine != null and mirror_hint != null and water_puz != null and sluice_shrine != null, "Both Phase 7 Shrines, Puzzles, and Hint Stones spawned in Verdant Reach")

	# 1. 3-level gradual hint progression (does NOT auto-solve puzzle)
	var h1: String = mirror_hint.interact(player)
	var h2: String = mirror_hint.interact(player)
	var h3: String = mirror_hint.interact(player)
	_check(h1.contains("Hint 1/3") and h2.contains("Hint 2/3") and h3.contains("Hint 3/3") and not mirror_puz.is_solved, "HintStone delivers progressive Level 1/2/3 hints without auto-solving")

	# 2. Geometric Mirror Beam Puzzle + Shrine Altar reward & duplicate prevention
	_check(not mirror_puz.is_solved and not mirror_shrine.trial_solved, "Sunbeam Mirror starts misaligned and unsolved")
	var early_claim: String = mirror_shrine.claim_reward(player)
	_check(early_claim.contains("Complete the"), "Shrine altar rejects reward claim before trial is solved")
	mirror_puz.rotate_mirror(0, 45.0) # 45 -> 90 (still misaligned)
	_check(not mirror_puz.is_solved, "Single 45-deg mirror turn does not prematurely solve beam puzzle")
	mirror_puz.rotate_mirror(0, 45.0) # 90 -> 135 (reflects +X -> -Z directly into Receiver!)
	_check(mirror_puz.is_solved and mirror_shrine.trial_solved, "Aligned mirror beam strikes receiver and awakens Shrine Altar")
	var claim1: String = mirror_shrine.claim_reward(player)
	_check(claim1.begins_with("Shrine Completed!") and store.is_shrine_completed("shrine_sunbeam_mirror"), "Shrine reward claimed and persisted")
	var claim2: String = mirror_shrine.claim_reward(player)
	_check(claim2.contains("already bestowed"), "Duplicate shrine reward strictly prevented")

	# 3. Water Routing Puzzle + Shrine Altar
	_check(not water_puz.is_solved, "Brook Sluice Reservoir starts dry")
	var routed: bool = water_puz.activate_sluice()
	_check(routed and water_puz.is_solved and sluice_shrine.trial_solved, "Sluice valve routes brook water, fills reservoir, and awakens Shrine")
	var s_claim: String = sluice_shrine.claim_reward(player)
	_check(s_claim.begins_with("Shrine Completed!") and store.is_shrine_completed("shrine_brook_sluice"), "Brook Sluice Shrine completed and persisted")

	world.queue_free()
	await process_frame

	# === PART B: HOLLOWLIGHT SANCTUM KEY, LOCKED VAULT DOOR & HINT STONE ===
	var dung_scene: PackedScene = load("res://scenes/dungeons/hollowlight_sanctum.tscn") as PackedScene
	_check(dung_scene != null, "hollowlight_sanctum.tscn loaded")
	var dung: Node = dung_scene.instantiate()
	root.add_child(dung)
	for _j in range(4):
		await physics_frame

	var d_player: PlayerController = dung.find_child("Player", true, false) as PlayerController
	var key_node: DungeonKeyInteractable = dung.find_child("SanctumBronzeKey", true, false) as DungeonKeyInteractable
	var door_node: LockedDungeonDoor = dung.find_child("HollowlightSideVaultDoor", true, false) as LockedDungeonDoor
	var vault_chest: TreasureChestInteractable = dung.find_child("HollowlightVaultChest", true, false) as TreasureChestInteractable
	_check(key_node != null and door_node != null and vault_chest != null, "Hollowlight Sanctum Bronze Key, Locked Vault Door, and Vault Chest spawned")

	var locked_msg: String = door_node.try_unlock(d_player)
	_check(not door_node.is_unlocked and locked_msg.contains("Requires Sanctum Bronze Key"), "LockedDungeonDoor refuses to open without required key")
	var k_msg: String = key_node.interact(d_player)
	_check(key_node.is_collected and k_msg.contains("Obtained") and store.has_dungeon_key("hollowlight_bronze_key"), "SanctumBronzeKey collected and stored in CharacterStore")
	var unlock_msg: String = door_node.try_unlock(d_player)
	_check(door_node.is_unlocked and unlock_msg.contains("Unlocked") and store.is_door_unlocked("hollowlight_vault_door") and not store.has_dungeon_key("hollowlight_bronze_key"), "LockedDungeonDoor unlocks, consumes key, and persists unlocked state")
	var v_msg: String = vault_chest.interact(d_player)
	_check(vault_chest.is_opened and v_msg.begins_with("Found "), "Hollowlight Vault Chest grants relic reward cleanly")

	# Restore clean profile state
	var p_rest: Dictionary = store.get_active_profile()
	p_rest["world_progress"] = saved_wp
	p_rest["inventory"] = saved_inv
	store.save_store()

	dung.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("=== Phase 7 Shrines & Puzzles QA Complete: %d passed, %d failed ===" % [_passes, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
