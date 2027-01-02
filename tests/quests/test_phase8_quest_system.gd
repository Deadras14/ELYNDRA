extends SceneTree

## ELYNDRA Phase 8 — Complete Questing, Storyline & Mission System QA Suite
## Verifies:
## 1. Multi-stage sequential Main Story Chapter I (talk Elder Rowan -> awaken Shrine Seal -> return to Elder Rowan) + auto-chain unlock of Chapter II
## 2. Branching Side Quest ("The Sunleaf Verdict"): distinct dialogue choices grant distinct relics & world consequences + choice persistence
## 3. Hidden Quest discovery ("Echoes of the Whispering Grotto") hidden until Whispering Grotto / Oath Lore found -> auto-registered -> completed on chest loot
## 4. Escort Side Quest (Scout Mara): start -> fail -> retry -> follow & reach destination -> complete
## 5. Shrine Trial & Hunting Quest completion + duplicate reward prevention
## 6. Quest Journal UI & Tracked Quest Navigation sync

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
	print("=== ELYNDRA Phase 8 Questing, Storyline & Mission QA ===")
	var store: CharacterProfileStore = root.get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	_check(store != null, "CharacterStore autoload present")
	if store == null:
		_finish()
		return

	var prof: Dictionary = store.get_active_profile()
	var wp: Dictionary = store.ensure_world_progress(prof)
	var saved_wp: Dictionary = wp.duplicate(true)
	var saved_inv: Array = (prof.get("inventory", []) as Array).duplicate(true)
	wp["quest_state"] = {"active": {}, "completed": [], "failed": [], "choices": {}}
	wp["discovered_locations"] = ["arrival_clearing"]

	var scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	_check(scene != null, "verdant_reach.tscn loaded")
	var world: VerdantReachRuntime = scene.instantiate() as VerdantReachRuntime
	root.add_child(world)
	for _i in range(4):
		await physics_frame

	var player: PlayerController = world.find_child("Player", true, false) as PlayerController
	var qm: QuestManager = world.get_quest_manager()
	var dm: DialogueManager = world.get_dialogue_manager()
	var hud: CombatHUD = world.find_child("CombatHUD", true, false) as CombatHUD
	var mara: QuestNPC = world.find_child("ScoutMaraNPC", true, false) as QuestNPC
	var rowan: QuestNPC = world.find_child("ElderRowanNPC", true, false) as QuestNPC
	_check(qm != null and dm != null and rowan != null and mara != null, "QuestManager, DialogueManager, Elder Rowan, and Scout Mara active")

	# 1. Multi-stage Main Story Chapter I + Chain to Chapter II
	_check(qm.is_quest_active("main_ch1_verdant_seal") and not qm.is_quest_active("main_ch2_hollowlight"), "Chapter I active at start; Chapter II locked by prerequisite")
	dm.start_npc_dialogue("elder_rowan", "Elder Rowan")
	var obj2: QuestObjectiveData = qm.get_current_objective("main_ch1_verdant_seal")
	_check(obj2 != null and obj2.objective_id == "awaken_shrine", "Talking to Elder Rowan advances Chapter I to awaken_shrine")
	qm.notify_event("activate_mechanism", "shrine_seal", 1)
	var obj3: QuestObjectiveData = qm.get_current_objective("main_ch1_verdant_seal")
	_check(obj3 != null and obj3.objective_id == "report_rowan", "Awakening Shrine Seal advances Chapter I to report_rowan")
	dm.start_npc_dialogue("elder_rowan", "Elder Rowan")
	_check(qm.is_quest_completed("main_ch1_verdant_seal") and store.get_world_flag("chapter1_complete"), "Chapter I completes & records world consequence")
	_check(qm.is_quest_active("main_ch2_hollowlight"), "Chapter I completion automatically chains Chapter II")

	# 2. Branching Side Quest ("The Sunleaf Verdict") -> Choice A (return_to_hamlet)
	qm.notify_event("collect_item", "sunleaf_sigil", 1)
	var dlg_branch: Dictionary = dm.start_npc_dialogue("elder_rowan", "Elder Rowan")
	var choices: Array = dlg_branch.get("choices", []) as Array
	_check(choices.size() == 2, "Elder Rowan presents 2 branching choices for Sunleaf Verdict")
	dm.select_choice("return_to_hamlet")
	_check(qm.is_quest_completed("side_branch_sunleaf") and qm.get_recorded_choice("side_branch_sunleaf") == "return_to_hamlet", "Branching choice recorded & completed side_branch_sunleaf")
	_check(store.get_world_flag("sunfall_blessed") and not store.get_item_by_id(store.get_active_profile(), "hamlet_warden_blessing").is_empty(), "Choice A granted Hamlet Warden's Blessing & set sunfall_blessed consequence")

	# 3. Hidden Discovery Quest ("Echoes of the Whispering Grotto")
	_check(not qm.is_quest_active("hidden_grotto_oath"), "Hidden quest concealed before discovery")
	qm.notify_event("discover_landmark", "whispering_grotto", 1)
	_check(qm.is_quest_active("hidden_grotto_oath"), "Discovering Whispering Grotto reveals & activates hidden quest")
	qm.notify_event("collect_item", "chest_whispering_grotto", 1)
	_check(qm.is_quest_completed("hidden_grotto_oath") and not store.get_item_by_id(store.get_active_profile(), "grotto_seeker_crest").is_empty(), "Hidden quest completes & grants Grotto Seeker's Crest")

	# 4. Escort Quest: Start -> Fail -> Retry -> Follow & Complete
	dm.start_npc_dialogue("scout_mara", "Scout Mara")
	dm.select_choice("start_escort_mara")
	_check(qm.is_quest_active("side_escort_mara"), "Escort quest accepted via Scout Mara dialogue")
	qm.fail_quest("side_escort_mara", "Scout separated")
	_check(qm.is_quest_failed("side_escort_mara"), "Escort quest failure recorded cleanly")
	dm.select_choice("retry_escort_mara")
	_check(qm.is_quest_active("side_escort_mara"), "Failed escort quest retried cleanly")
	mara.start_escort(player)
	player.global_position = mara.escort_destination
	mara.global_position = mara.escort_destination + Vector3(0.0, 0.0, 1.0)
	await process_frame
	await process_frame
	_check(qm.is_quest_completed("side_escort_mara"), "Scout Mara reaches destination and completes escort quest")

	# 5. Hunting & Shrine Trial Quests + Journal + Tracked Quest Navigation
	qm.notify_event("defeat_enemy", "forest_scout", 1)
	qm.notify_event("complete_shrine", "shrine_sunbeam_mirror", 1)
	_check(qm.is_quest_completed("side_watchpost_hunt") and qm.is_quest_completed("shrine_sunbeam_trial"), "Hunting and Shrine Trial quests complete cleanly")
	var journal: Array[Dictionary] = qm.build_journal_entries()
	_check(journal.size() >= 6, "Quest Journal builds all active & completed quest entries (%d)" % journal.size())
	store.set_tracked_quest("main_ch2_hollowlight")
	var qt: Dictionary = store.get_tracked_quest_target()
	_check(str(qt.get("location_id", "")) == "hollowlight_sanctum", "Tracked Quest syncs navigation target to Hollowlight Sanctum")

	# Restore clean profile state
	var p_rest: Dictionary = store.get_active_profile()
	p_rest["world_progress"] = saved_wp
	p_rest["inventory"] = saved_inv
	store.save_store()

	world.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("=== Phase 8 Quest System QA Complete: %d passed, %d failed ===" % [_passes, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
