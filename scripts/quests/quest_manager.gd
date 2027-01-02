class_name QuestManager
extends Node

## ELYNDRA Phase 8 — Event-Driven Modular Quest Manager
## Manages Main, Side, Hidden, Dungeon, Shrine, WorldEvent, and Collection quests,
## sequential & optional objectives, branching choices, quest chains, failure/retry,
## world consequences, and full persistence via CharacterStore (zero duplicate save system).

signal quest_discovered(quest_id: String, def: QuestDefinition)
signal quest_accepted(quest_id: String, def: QuestDefinition)
signal objective_updated(quest_id: String, objective_id: String, current: int, required: int)
signal quest_completed(quest_id: String, def: QuestDefinition, reward: Dictionary)
signal quest_failed(quest_id: String, reason: String)
signal dialogue_choice_recorded(quest_id: String, choice_id: String)
signal world_consequence_triggered(flag_name: String)

var _registry: Dictionary = {} # quest_id -> QuestDefinition


func _ready() -> void:
	_register_default_quests()
	_ensure_auto_started_quests()


func _register_default_quests() -> void:
	_registry.clear()

	# 1. MAIN STORY CHAPTER I (Multi-Stage Sequential + Chain to Chapter II)
	var q1 := QuestDefinition.new()
	q1.quest_id = "main_ch1_verdant_seal"
	q1.title = "Chapter I: Awakening of the Verdant Seal"
	q1.description = "Speak with Elder Rowan in Sunfall Hamlet, awaken the Forgotten Shrine Seal on the northern ridge, and return with news of the ancient gate."
	q1.category = "Main"
	q1.quest_giver = "Elder Rowan"
	q1.location_label = "Sunfall Hamlet -> Forgotten Shrine"
	q1.auto_start = true
	q1.next_chain_quest_id = "main_ch2_hollowlight"
	q1.reward_exp = 80
	q1.world_consequence_flag = "chapter1_complete"
	q1.objectives = [
		QuestObjectiveData.make_obj("talk_rowan_1", "Speak with Elder Rowan in Sunfall Hamlet", "talk_npc", "elder_rowan", 1, false, "sunfall_hamlet"),
		QuestObjectiveData.make_obj("awaken_shrine", "Awaken the Forgotten Shrine Seal", "activate_mechanism", "shrine_seal", 1, false, "forgotten_shrine"),
		QuestObjectiveData.make_obj("report_rowan", "Return to Elder Rowan in Sunfall Hamlet", "talk_npc", "elder_rowan", 1, false, "sunfall_hamlet"),
	]
	_registry[q1.quest_id] = q1

	# 2. MAIN STORY / DUNGEON CHAPTER II (Chain Quest unlocked by Chapter I)
	var q2 := QuestDefinition.new()
	q2.quest_id = "main_ch2_hollowlight"
	q2.title = "Chapter II: Echoes of the Hollowlight"
	q2.description = "Descend into The Hollowlight Sanctum beneath the northern ridge and recover the Heart of Hollowlight."
	q2.category = "Dungeon"
	q2.quest_giver = "Elder Rowan"
	q2.location_label = "The Hollowlight Sanctum"
	q2.prerequisite_quest_ids = ["main_ch1_verdant_seal"]
	q2.reward_exp = 140
	q2.world_consequence_flag = "hollowlight_restored"
	q2.reward_item = {
		"id": "hollowlight_sovereign_crest",
		"name": "Hollowlight Sovereign Crest",
		"slot": "accessory",
		"rarity": "Relic",
		"atk": 7, "def": 7, "hp": 35, "crit": 8,
		"desc": "A radiant crest symbolizing mastery over the Hollowlight Sanctum.",
	}
	q2.objectives = [
		QuestObjectiveData.make_obj("enter_hollowlight", "Enter The Hollowlight Sanctum", "discover_landmark", "hollowlight_sanctum", 1, false, "hollowlight_sanctum"),
		QuestObjectiveData.make_obj("claim_heart", "Claim the Heart of Hollowlight", "complete_dungeon", "hollowlight_sanctum", 1, false, "hollowlight_sanctum"),
	]
	_registry[q2.quest_id] = q2

	# 3. BRANCHING SIDE QUEST (Real Branching Choice -> Distinct Rewards & World Consequences)
	var q3 := QuestDefinition.new()
	q3.quest_id = "side_branch_sunleaf"
	q3.title = "The Sunleaf Verdict"
	q3.description = "Recover the lost Sunleaf Sigil from Mossy Hollow, then decide whether to bless Sunfall Hamlet or empower the Ancient Sanctum."
	q3.category = "Side"
	q3.quest_giver = "Elder Rowan"
	q3.location_label = "Mossy Hollow -> Sunfall Hamlet"
	q3.auto_start = true
	q3.reward_exp = 60
	q3.branch_rewards = {
		"return_to_hamlet": {
			"exp": 60,
			"consequence_flag": "sunfall_blessed",
			"item": {
				"id": "hamlet_warden_blessing",
				"name": "Hamlet Warden's Blessing",
				"slot": "accessory",
				"rarity": "Relic",
				"atk": 3, "def": 7, "hp": 35, "crit": 4,
				"desc": "Bestowed by Elder Rowan after blessing Sunfall Hamlet with the Sunleaf Sigil.",
			},
		},
		"keep_for_sanctum": {
			"exp": 60,
			"consequence_flag": "sanctum_empowered",
			"item": {
				"id": "arcane_seeker_band",
				"name": "Arcane Seeker's Band",
				"slot": "accessory",
				"rarity": "Relic",
				"atk": 7, "def": 3, "hp": 15, "crit": 9,
				"desc": "Forged from Aether resonance after dedicating the Sunleaf Sigil to the Sanctum.",
			},
		},
	}
	q3.objectives = [
		QuestObjectiveData.make_obj("recover_sigil", "Recover the Sunleaf Sigil in Mossy Hollow", "collect_item", "sunleaf_sigil", 1, false, "mossy_hollow"),
		QuestObjectiveData.make_obj("decide_sigil", "Decide the Sunleaf Sigil's fate with Elder Rowan", "dialogue_choice", "sunleaf_verdict", 1, false, "sunfall_hamlet"),
	]
	_registry[q3.quest_id] = q3

	# 4. HUNTING SIDE QUEST
	var q4 := QuestDefinition.new()
	q4.quest_id = "side_watchpost_hunt"
	q4.title = "Sentinel of the Sunken Watchpost"
	q4.description = "Confront and defeat the Forest Scout patrolling the eastern Sunken Watchpost to make the eastern trail safe."
	q4.category = "Side"
	q4.quest_giver = "Elder Rowan"
	q4.location_label = "Sunken Watchpost"
	q4.auto_start = true
	q4.reward_exp = 45
	q4.world_consequence_flag = "watchpost_secured"
	q4.reward_item = {
		"id": "scout_trail_cloak",
		"name": "Scout's Trail Cloak",
		"slot": "armor",
		"rarity": "Rare",
		"atk": 2, "def": 6, "hp": 25, "crit": 4,
		"desc": "Lightweight forest cloak awarded for clearing the Sunken Watchpost.",
	}
	q4.objectives = [
		QuestObjectiveData.make_obj("defeat_scout", "Defeat the Watchpost Forest Scout", "defeat_enemy", "forest_scout", 1, false, "sunken_watchpost"),
	]
	_registry[q4.quest_id] = q4

	# 5. SHRINE TRIAL QUEST
	var q5 := QuestDefinition.new()
	q5.quest_id = "shrine_sunbeam_trial"
	q5.title = "Trial of the Sunbeam Mirror"
	q5.description = "Solve the optical mirror puzzle at the Sunbeam Mirror Sanctum on the eastern ridge and claim the altar's blessing."
	q5.category = "Shrine"
	q5.quest_giver = "Ancient Wardens"
	q5.location_label = "Sunbeam Mirror Sanctum"
	q5.auto_start = true
	q5.reward_exp = 55
	q5.objectives = [
		QuestObjectiveData.make_obj("complete_sunbeam", "Complete the Sunbeam Mirror Sanctum", "complete_shrine", "shrine_sunbeam_mirror", 1, false, "sunken_watchpost"),
	]
	_registry[q5.quest_id] = q5

	# 6. HIDDEN DISCOVERY QUEST (Not in journal until Whispering Grotto or Oath Lore is discovered!)
	var q6 := QuestDefinition.new()
	q6.quest_id = "hidden_grotto_oath"
	q6.title = "Echoes of the Whispering Grotto"
	q6.description = "You uncovered a concealed grotto beside the Crystal Pool. Claim the forgotten Warden's cache hidden inside."
	q6.category = "Hidden"
	q6.quest_giver = "Brook Wardens' Inscription"
	q6.location_label = "Whispering Grotto"
	q6.is_hidden = true
	q6.auto_start = false
	q6.reward_exp = 60
	q6.reward_item = {
		"id": "grotto_seeker_crest",
		"name": "Grotto Seeker's Crest",
		"slot": "accessory",
		"rarity": "Relic",
		"atk": 4, "def": 6, "hp": 25, "crit": 5,
		"desc": "Awarded to explorers who uncover the secret of the Whispering Grotto.",
	}
	q6.objectives = [
		QuestObjectiveData.make_obj("loot_grotto", "Open the Forgotten Warden's Chest in Whispering Grotto", "collect_item", "chest_whispering_grotto", 1, false, "whispering_grotto"),
	]
	_registry[q6.quest_id] = q6

	# 7. ESCORT SIDE QUEST
	var q7 := QuestDefinition.new()
	q7.quest_id = "side_escort_mara"
	q7.title = "Safe Passage to the Shrine Trail"
	q7.description = "Escort Scout Mara safely from Sunfall Hamlet to the northern Stone Trailhead."
	q7.category = "Side"
	q7.quest_giver = "Scout Mara"
	q7.location_label = "Sunfall Hamlet -> North Trailhead"
	q7.auto_start = false
	q7.reward_exp = 50
	q7.objectives = [
		QuestObjectiveData.make_obj("escort_mara", "Escort Scout Mara to the Northern Trailhead", "escort_npc", "scout_mara", 1, false, "forgotten_shrine"),
	]
	_registry[q7.quest_id] = q7


func _get_state_dict() -> Dictionary:
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store == null:
		return {}
	return store.ensure_quest_state()


func _save_state() -> void:
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.save_store()
		store.world_progress_changed.emit(store.get_active_profile())


func _ensure_auto_started_quests() -> void:
	var qs: Dictionary = _get_state_dict()
	if qs.is_empty():
		return
	var active: Dictionary = qs["active"] as Dictionary
	var completed: Array = qs["completed"] as Array
	for qid in _registry.keys():
		var def: QuestDefinition = _registry[qid] as QuestDefinition
		if def.auto_start and not active.has(qid) and not completed.has(qid):
			start_quest(String(qid))


func get_definition(quest_id: String) -> QuestDefinition:
	return _registry.get(quest_id, null) as QuestDefinition


func get_all_definitions() -> Array[QuestDefinition]:
	var out: Array[QuestDefinition] = []
	for d in _registry.values():
		out.append(d as QuestDefinition)
	return out


func is_quest_active(quest_id: String) -> bool:
	var qs: Dictionary = _get_state_dict()
	return (qs.get("active", {}) as Dictionary).has(quest_id)


func is_quest_completed(quest_id: String) -> bool:
	var qs: Dictionary = _get_state_dict()
	return (qs.get("completed", []) as Array).has(quest_id)


func is_quest_failed(quest_id: String) -> bool:
	var qs: Dictionary = _get_state_dict()
	return (qs.get("failed", []) as Array).has(quest_id)


func can_start_quest(quest_id: String) -> bool:
	if not _registry.has(quest_id):
		return false
	if is_quest_active(quest_id) or is_quest_completed(quest_id):
		return false
	var def: QuestDefinition = _registry[quest_id] as QuestDefinition
	for pre in def.prerequisite_quest_ids:
		if not is_quest_completed(pre):
			return false
	return true


func discover_hidden_quest(quest_id: String) -> bool:
	if not _registry.has(quest_id) or is_quest_active(quest_id) or is_quest_completed(quest_id):
		return false
	var def: QuestDefinition = _registry[quest_id] as QuestDefinition
	quest_discovered.emit(quest_id, def)
	return start_quest(quest_id)


func start_quest(quest_id: String) -> bool:
	if not can_start_quest(quest_id):
		return false
	var qs: Dictionary = _get_state_dict()
	if qs.is_empty():
		return false
	var def: QuestDefinition = _registry[quest_id] as QuestDefinition
	var failed: Array = qs["failed"] as Array
	if failed.has(quest_id):
		failed.erase(quest_id)
	var prog: Dictionary = {}
	for obj in def.objectives:
		prog[obj.objective_id] = 0
	(qs["active"] as Dictionary)[quest_id] = {
		"step_index": 0,
		"progress": prog,
		"choice": "",
	}
	_save_state()
	quest_accepted.emit(quest_id, def)
	return true


func fail_quest(quest_id: String, reason: String = "Objective failed") -> bool:
	if not is_quest_active(quest_id):
		return false
	var qs: Dictionary = _get_state_dict()
	(qs["active"] as Dictionary).erase(quest_id)
	var failed: Array = qs["failed"] as Array
	if not failed.has(quest_id):
		failed.append(quest_id)
	_save_state()
	quest_failed.emit(quest_id, reason)
	return true


func retry_quest(quest_id: String) -> bool:
	if not is_quest_failed(quest_id):
		return false
	return start_quest(quest_id)


func get_current_objective(quest_id: String) -> QuestObjectiveData:
	if not is_quest_active(quest_id):
		return null
	var def: QuestDefinition = _registry[quest_id] as QuestDefinition
	var qs: Dictionary = _get_state_dict()
	var entry: Dictionary = (qs["active"] as Dictionary).get(quest_id, {}) as Dictionary
	var step: int = int(entry.get("step_index", 0))
	if step >= 0 and step < def.objectives.size():
		return def.objectives[step]
	return null


func record_choice(quest_id: String, choice_id: String) -> bool:
	if not is_quest_active(quest_id):
		return false
	var qs: Dictionary = _get_state_dict()
	var entry: Dictionary = (qs["active"] as Dictionary).get(quest_id, {}) as Dictionary
	entry["choice"] = choice_id
	(qs["choices"] as Dictionary)[quest_id] = choice_id
	_save_state()
	dialogue_choice_recorded.emit(quest_id, choice_id)
	return notify_event("dialogue_choice", "sunleaf_verdict", 1)


func get_recorded_choice(quest_id: String) -> String:
	var qs: Dictionary = _get_state_dict()
	return str((qs.get("choices", {}) as Dictionary).get(quest_id, ""))


func notify_event(event_type: String, target_id: String, amount: int = 1) -> bool:
	# Check hidden quest discovery triggers first
	if (event_type == "discover_landmark" and target_id == "whispering_grotto") or (event_type == "lore_discovered" and target_id == "lore_grotto_oath"):
		discover_hidden_quest("hidden_grotto_oath")

	var qs: Dictionary = _get_state_dict()
	if qs.is_empty():
		return false
	var active: Dictionary = qs["active"] as Dictionary
	var any_updated: bool = false
	var to_complete: Array[String] = []

	for qid_v in active.keys():
		var qid: String = String(qid_v)
		if not _registry.has(qid):
			continue
		var def: QuestDefinition = _registry[qid] as QuestDefinition
		var entry: Dictionary = active[qid] as Dictionary
		var step: int = int(entry.get("step_index", 0))
		if step < 0 or step >= def.objectives.size():
			continue
		var cur_obj: QuestObjectiveData = def.objectives[step]
		if cur_obj.objective_type != event_type or cur_obj.target_id != target_id:
			continue
		var prog: Dictionary = entry.get("progress", {}) as Dictionary
		var cur_val: int = mini(int(prog.get(cur_obj.objective_id, 0)) + maxi(amount, 1), cur_obj.required_count)
		prog[cur_obj.objective_id] = cur_val
		entry["progress"] = prog
		any_updated = true
		objective_updated.emit(qid, cur_obj.objective_id, cur_val, cur_obj.required_count)

		if cur_val >= cur_obj.required_count:
			step += 1
			# Skip optional trailing objectives if needed; advance sequentially
			entry["step_index"] = step
			if step >= def.objectives.size():
				to_complete.append(qid)

	if any_updated:
		_save_state()

	for cq in to_complete:
		_complete_quest(cq)

	return any_updated


func _complete_quest(quest_id: String) -> void:
	if is_quest_completed(quest_id) or not _registry.has(quest_id):
		return
	var qs: Dictionary = _get_state_dict()
	var active: Dictionary = qs["active"] as Dictionary
	var entry: Dictionary = active.get(quest_id, {}) as Dictionary
	var choice_id: String = str(entry.get("choice", ""))
	active.erase(quest_id)
	var completed: Array = qs["completed"] as Array
	completed.append(quest_id)

	var def: QuestDefinition = _registry[quest_id] as QuestDefinition
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	var reward_exp: int = def.reward_exp
	var reward_item: Dictionary = def.reward_item.duplicate(true)
	var consequence: String = def.world_consequence_flag

	if not choice_id.is_empty() and def.branch_rewards.has(choice_id):
		var br: Dictionary = def.branch_rewards[choice_id] as Dictionary
		reward_exp = int(br.get("exp", reward_exp))
		if br.has("item") and br["item"] is Dictionary:
			reward_item = (br["item"] as Dictionary).duplicate(true)
		consequence = str(br.get("consequence_flag", consequence))

	if store != null:
		if reward_exp > 0:
			store.add_exploration_exp(reward_exp)
		if not reward_item.is_empty():
			store.add_item_to_active_inventory(reward_item)
		if not consequence.is_empty():
			store.set_world_flag(consequence, true)
			world_consequence_triggered.emit(consequence)

	_save_state()
	quest_completed.emit(quest_id, def, {"exp": reward_exp, "item": reward_item, "consequence": consequence, "choice": choice_id})

	# Automatically trigger quest chain continuation if prerequisites are satisfied
	if not def.next_chain_quest_id.is_empty():
		start_quest(def.next_chain_quest_id)


func build_journal_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var qs: Dictionary = _get_state_dict()
	var active: Dictionary = qs.get("active", {}) as Dictionary
	var completed: Array = qs.get("completed", []) as Array

	for qid_v in _registry.keys():
		var qid: String = String(qid_v)
		var def: QuestDefinition = _registry[qid] as QuestDefinition
		var is_act: bool = active.has(qid)
		var is_done: bool = completed.has(qid)
		if def.is_hidden and not is_act and not is_done:
			continue
		if not is_act and not is_done:
			continue
		var obj_text: String = "Completed"
		var target_loc: String = ""
		if is_act:
			var cur: QuestObjectiveData = get_current_objective(qid)
			if cur != null:
				var entry: Dictionary = active[qid] as Dictionary
				var prog: Dictionary = entry.get("progress", {}) as Dictionary
				var cur_v: int = int(prog.get(cur.objective_id, 0))
				obj_text = "%s (%d/%d)" % [cur.description, cur_v, cur.required_count]
				target_loc = cur.target_location_id
		out.append({
			"id": qid,
			"category": "Completed" if is_done else def.category,
			"raw_category": def.category,
			"title": def.title,
			"giver": def.quest_giver,
			"location": def.location_label,
			"desc": def.description,
			"objective": obj_text,
			"reward": def.get_reward_summary(),
			"completed": is_done,
			"target_location_id": target_loc,
		})
	return out
