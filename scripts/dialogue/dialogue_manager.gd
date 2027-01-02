class_name DialogueManager
extends Node

## ELYNDRA Phase 8 — Contextual & Branching NPC Dialogue Manager
## Connects QuestNPC interactions to QuestManager states, player decisions, and CombatHUD dialogue UI.

signal dialogue_started(npc_id: String, speaker: String, text: String, choices: Array)
signal dialogue_ended(npc_id: String)

var _quest_manager: QuestManager
var _active_npc_id: String = ""
var _active_choices: Array = []


func setup(qm: QuestManager) -> void:
	_quest_manager = qm


func start_npc_dialogue(npc_id: String, speaker_name: String) -> Dictionary:
	_active_npc_id = npc_id
	var payload: Dictionary = _build_dialogue_for_npc(npc_id, speaker_name)
	_active_choices = payload.get("choices", []) as Array
	if _quest_manager != null:
		_quest_manager.notify_event("talk_npc", npc_id, 1)
	dialogue_started.emit(npc_id, str(payload.get("speaker", speaker_name)), str(payload.get("text", "")), _active_choices)
	return payload


func select_choice(choice_id: String) -> String:
	var result_msg: String = ""
	if _quest_manager != null:
		if choice_id == "return_to_hamlet" or choice_id == "keep_for_sanctum":
			_quest_manager.record_choice("side_branch_sunleaf", choice_id)
			result_msg = "Sunfall Hamlet receives the Sunleaf Blessing!" if choice_id == "return_to_hamlet" else "The Sunleaf Sigil empowers the Ancient Sanctum!"
		elif choice_id == "start_escort_mara":
			_quest_manager.start_quest("side_escort_mara")
			result_msg = "Escort started: Guide Scout Mara to the Northern Trailhead!"
		elif choice_id == "retry_escort_mara":
			_quest_manager.retry_quest("side_escort_mara")
			result_msg = "Escort restarted: Guide Scout Mara safely north!"
	var ended_id: String = _active_npc_id
	_active_npc_id = ""
	_active_choices.clear()
	dialogue_ended.emit(ended_id)
	return result_msg


func _build_dialogue_for_npc(npc_id: String, speaker_name: String) -> Dictionary:
	if npc_id == "elder_rowan":
		# Branching decision ready when player has recovered the Sunleaf Sigil
		if _quest_manager != null and _quest_manager.is_quest_active("side_branch_sunleaf"):
			var cur_obj: QuestObjectiveData = _quest_manager.get_current_objective("side_branch_sunleaf")
			if cur_obj != null and cur_obj.objective_id == "decide_sigil":
				return {
					"speaker": "Elder Rowan",
					"text": "You found the Sunleaf Sigil! Its warmth could shield Sunfall Hamlet from the eastern corruption—or awaken deeper arcane power at the Sanctum. What is your verdict?",
					"choices": [
						{"id": "return_to_hamlet", "label": "Bless Sunfall Hamlet (Warden's Blessing · +DEF/+HP)"},
						{"id": "keep_for_sanctum", "label": "Empower the Sanctum (Arcane Band · +ATK/+CRIT)"},
					],
				}
		if _quest_manager != null and _quest_manager.is_quest_completed("main_ch1_verdant_seal"):
			return {
				"speaker": "Elder Rowan",
				"text": "The northern seal shines once more! The entrance to The Hollowlight Sanctum awaits beyond the ridge. May the Wardens watch over you.",
				"choices": [{"id": "close", "label": "I will investigate the Sanctum."}],
			}
		return {
			"speaker": "Elder Rowan",
			"text": "Welcome to Sunfall Hamlet, traveler. The Forgotten Shrine north of the clearing has fallen dormant—awaken its Seal and return to me.",
			"choices": [{"id": "close", "label": "I will awaken the Shrine Seal."}],
		}

	if npc_id == "scout_mara":
		if _quest_manager != null and _quest_manager.is_quest_completed("side_escort_mara"):
			return {
				"speaker": "Scout Mara",
				"text": "Thanks to you, I made it to the northern trailhead safely. Watch your step near the eastern ruins!",
				"choices": [{"id": "close", "label": "Stay safe, Mara."}],
			}
		if _quest_manager != null and _quest_manager.is_quest_failed("side_escort_mara"):
			return {
				"speaker": "Scout Mara",
				"text": "That was too close! Ready to try escorting me north again?",
				"choices": [
					{"id": "retry_escort_mara", "label": "Let's try again."},
					{"id": "close", "label": "Not right now."},
				],
			}
		if _quest_manager != null and _quest_manager.is_quest_active("side_escort_mara"):
			return {
				"speaker": "Scout Mara",
				"text": "Lead the way north toward the Forgotten Shrine trailhead—I'm right behind you!",
				"choices": [{"id": "close", "label": "Follow me."}],
			}
		return {
			"speaker": "Scout Mara",
			"text": "I need to deliver supply reports to the northern Stone Trailhead, but Forest Scouts are prowling the ridge. Can you escort me?",
			"choices": [
				{"id": "start_escort_mara", "label": "Accept Escort: Follow me north."},
				{"id": "close", "label": "Maybe later."},
			],
		}

	return {
		"speaker": speaker_name,
		"text": "Safe travels through the Verdant Reach.",
		"choices": [{"id": "close", "label": "Farewell."}],
	}
