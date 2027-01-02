class_name DialogueManager
extends Node

## ELYNDRA Phase 8 — Contextual & Branching NPC Dialogue Manager
## Connects QuestNPC interactions to QuestManager states, player decisions, and CombatHUD dialogue UI.

signal dialogue_started(npc_id: String, speaker: String, text: String, choices: Array)
signal dialogue_ended(npc_id: String)

var _quest_manager: QuestManager
var _time_manager: WorldTimeManager
var _active_npc_id: String = ""
var _active_choices: Array = []


func setup(qm: QuestManager, tm: WorldTimeManager = null) -> void:
	_quest_manager = qm
	_time_manager = tm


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

	var period: String = _time_manager.get_time_period() if _time_manager != null else "MORNING"
	var hour: int = _time_manager.current_hour if _time_manager != null else 9
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	var tier: String = store.get_npc_relationship_tier(npc_id) if store != null else "STRANGER"

	if npc_id == "bram_blacksmith":
		if period == "NIGHT":
			return {"speaker": "Bram the Blacksmith", "text": "The forge coals are banked for the night. Come back after 7:00 AM if you want steel.", "choices": [{"id": "close", "label": "Rest well, Bram."}]}
		return {"speaker": "Bram the Blacksmith", "text": "Hmph. Keep that Dragon Sword sharp—the eastern ruins eat dull blades alive. (%s)" % tier.capitalize(), "choices": [{"id": "close", "label": "Will do, Bram."}]}

	if npc_id == "talia_merchant":
		var open_now: bool = hour >= 8 and hour < 18 and (_time_manager == null or (not _time_manager.emergency_active and _time_manager.weather_state == "clear"))
		if not open_now:
			return {"speaker": "Talia the Merchant", "text": "Sunfall Market Stall is closed right now (open 08:00–18:00 in clear weather). Check back during business hours!", "choices": [{"id": "close", "label": "I'll return later."}]}
		return {
			"speaker": "Talia the Merchant",
			"text": "Welcome to Sunfall Market! Fine provisions and trail supplies—especially for a %s of the hamlet!" % tier.capitalize(),
			"choices": [
				{"id": "buy_sunleaf_tonic", "label": "Buy Sunleaf Tonic (15 Gold)"},
				{"id": "buy_aether_draught", "label": "Buy Aether Draught (25 Gold)"},
				{"id": "close", "label": "Thanks, Talia."},
			],
		}

	if npc_id == "corin_farmer":
		if period == "NIGHT":
			return {"speaker": "Corin the Farmer", "text": "Long day by Whispering Brook. Even the crops need quiet under the stars.", "choices": [{"id": "close", "label": "Goodnight, Corin."}]}
		return {"speaker": "Corin the Farmer", "text": "The brook waters keep our fields green! If you explore west, watch for the Crystal Pool.", "choices": [{"id": "close", "label": "Safe harvest, Corin."}]}

	if npc_id == "warden_hal":
		return {"speaker": "Warden Hal", "text": "All quiet along the Sunfall perimeter (%s shift). Report any Forest Scouts near the eastern ridge." % period.replace("_", " ").to_lower(), "choices": [{"id": "close", "label": "Stay vigilant, Hal."}]}

	if npc_id == "vesper_traveler":
		return {"speaker": "Vesper the Traveler", "text": "I've charted ruins from Frostfall Highlands to the Whispering Grotto. Have you tried Echo Pulse near ancient stones?", "choices": [{"id": "close", "label": "Safe roads, Vesper."}]}

	if npc_id == "maren_villager":
		if period == "NIGHT":
			return {"speaker": "Maren the Villager", "text": "The lanterns of Sunfall Hamlet keep the forest mist at bay. Rest well, traveler.", "choices": [{"id": "close", "label": "Goodnight, Maren."}]}
		return {"speaker": "Maren the Villager", "text": "It warms my heart to see a guardian walking Sunfall Square again. Talia's stall and Lyris's sanctuary are just nearby.", "choices": [{"id": "close", "label": "Stay safe, Maren."}]}

	if npc_id == "lyris_healer":
		return {
			"speaker": "Lyris the Healer",
			"text": "Peace upon your path, %s. The Verdant light still answers my call—would you receive a restorative blessing?" % tier.capitalize(),
			"choices": [
				{"id": "heal_blessing", "label": "Receive Healing Blessing (Restore HP)"},
				{"id": "close", "label": "I am well, thank you."},
			],
		}

	if npc_id == "lady_seraphina":
		var zone_hint: String = "the Royal Throne Room" if period == "MORNING" else ("the Royal Audience Chamber" if period == "MIDDAY" else ("the Royal Council & Gardens" if period == "AFTERNOON" else "the Private Royal Chambers"))
		return {
			"speaker": "Queen Seraphina",
			"text": "Welcome to the Royal Castle of Elyndra, %s. Here in %s, the Crown watches over the Forgotten Realm. Awaken the ancient shrines of Verdant Reach and report our realm's defense to Elder Rowan." % [tier.capitalize(), zone_hint],
			"choices": [
				{"id": "royal_blessing", "label": "Pledge Loyalty to the Crown (Royal Quest Progress)"},
				{"id": "close", "label": "By your grace, Your Majesty."},
			],
		}

	if npc_id == "king_aldric":
		return {
			"speaker": "King Aldric",
			"text": "Stand proud inside the Citadel, %s. The Royal Guard holds these walls while champions like you push back the corruption beyond Sunfall Hamlet." % tier.capitalize(),
			"choices": [{"id": "close", "label": "For Elyndra, Your Majesty."}],
		}

	if npc_id == "royal_guard_west" or npc_id == "royal_guard_east":
		return {
			"speaker": speaker_name,
			"text": "Halt—you stand before the Royal Castle of Elyndra. Queen Seraphina and King Aldric are safely within the Citadel. Behave with honor inside these walls.",
			"choices": [{"id": "close", "label": "Understood, Guard."}],
		}

	return {
		"speaker": speaker_name,
		"text": "Safe travels through the Verdant Reach.",
		"choices": [{"id": "close", "label": "Farewell."}],
	}
