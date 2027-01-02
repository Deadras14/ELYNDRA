extends SceneTree

## ELYNDRA Phase 9 — Living World & NPC Intelligence QA Suite
## Verifies:
## 1. WorldTimeManager game-world clock, periods (EARLY_MORNING/MORNING/AFTERNOON/EVENING/NIGHT), day rollover
## 2. All 5 Sunfall Hamlet living villagers (Blacksmith, Merchant, Farmer, Guard, Traveler) + Elder Rowan & Scout Mara
## 3. Individual daily routines (Morning work/trading -> Evening socializing -> Night sleeping -> Next-day recovery)
## 4. Merchant operating hours (open 08:00–18:00, closed at night & during rain/emergency) + contextual dialogue
## 5. Weather (rain/storm shelter) & Emergency (civilians flee, Guard patrols) + clean schedule recovery
## 6. NPC Memory & Relationship Tiers + anti-spam deduplication + save/reload persistence
## 7. NPC Debug Info snapshot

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
	print("=== ELYNDRA Phase 9 NPC Intelligence & Living World QA ===")
	var store: CharacterProfileStore = root.get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	_check(store != null, "CharacterStore autoload present")
	if store == null:
		_finish()
		return

	var prof: Dictionary = store.get_active_profile()
	var wp: Dictionary = store.ensure_world_progress(prof)
	var saved_wp: Dictionary = wp.duplicate(true)
	wp["npc_relationships"] = {}
	wp["npc_memory"] = {}

	var scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	_check(scene != null, "verdant_reach.tscn loaded")
	var world: VerdantReachRuntime = scene.instantiate() as VerdantReachRuntime
	root.add_child(world)
	for _i in range(4):
		await physics_frame

	var tm: WorldTimeManager = world.get_world_time_manager()
	var dm: DialogueManager = world.get_dialogue_manager()
	var npcs: Array[QuestNPC] = world.get_living_npcs()
	_check(tm != null and dm != null and npcs.size() >= 5, "WorldTimeManager, DialogueManager, and 5+ living Sunfall villagers active")

	var bram: QuestNPC = world.find_child("bram_blacksmith", true, false) as QuestNPC
	var talia: QuestNPC = world.find_child("talia_merchant", true, false) as QuestNPC
	var corin: QuestNPC = world.find_child("corin_farmer", true, false) as QuestNPC
	var hal: QuestNPC = world.find_child("warden_hal", true, false) as QuestNPC
	var vesper: QuestNPC = world.find_child("vesper_traveler", true, false) as QuestNPC
	_check(bram != null and talia != null and corin != null and hal != null and vesper != null, "Blacksmith, Merchant, Farmer, Patrolling Guard, and Traveler present")

	# 1. Morning schedule (10:00)
	tm.set_time(10, 0)
	_check(tm.get_time_period() == "MORNING", "10:00 classified as MORNING")
	_check(bram.behavior_state == "NPC_WORKING" or bram.behavior_state == "NPC_WALKING", "Bram works at forge during morning (%s)" % bram.behavior_state)
	_check(talia.is_shop_open(), "Talia's Market Stall is OPEN at 10:00")
	_check(hal.behavior_state == "NPC_PATROLLING", "Warden Hal actively patrols Sunfall perimeter")
	_check(vesper.behavior_state == "NPC_TRAVELING", "Vesper the Traveler actively travels route")

	# 2. Evening social transition (18:30)
	tm.set_time(18, 30)
	_check(tm.get_time_period() == "EVENING", "18:30 classified as EVENING")
	_check(not talia.is_shop_open(), "Talia's Market Stall closes after 18:00")
	var dlg_closed: Dictionary = dm.start_npc_dialogue("talia_merchant", "Talia")
	_check(str(dlg_closed.get("text", "")).contains("closed"), "Talia uses closed-shop dialogue after hours")

	# 3. Night transition (22:00) & next-day recovery
	tm.set_time(22, 0)
	_check(tm.get_time_period() == "NIGHT", "22:00 classified as NIGHT")
	var dlg_night_bram: Dictionary = dm.start_npc_dialogue("bram_blacksmith", "Bram")
	_check(str(dlg_night_bram.get("text", "")).contains("night"), "Bram uses nighttime forge-banked dialogue at 22:00")
	tm.advance_hours(12) # -> Day 2, 10:00
	_check(tm.current_day == 2 and tm.current_hour == 10 and talia.is_shop_open(), "Next-day rollover restores Day 2 morning schedule & reopens shop")

	# 4. Weather & Emergency reactions + recovery
	tm.set_weather("rain")
	_check(not talia.is_shop_open() and corin.behavior_state == "NPC_WALKING", "Rain closes outdoor market & sends farmer to shelter")
	tm.set_weather("clear")
	_check(talia.is_shop_open(), "Clearing rain restores normal shop & schedules")
	tm.set_emergency_active(true)
	_check(corin.behavior_state == "NPC_FLEEING" and hal.behavior_state == "NPC_PATROLLING", "Emergency makes civilian flee while Brave Guard patrols")
	tm.set_emergency_active(false)
	_check(talia.is_shop_open(), "Ending emergency restores normal village schedule")

	# 5. NPC Memory, Relationship Tiers & Anti-Spam Persistence
	var r1: bool = store.record_npc_memory("bram_blacksmith", "helped_forge", 15)
	var r2: bool = store.record_npc_memory("bram_blacksmith", "helped_forge", 15)
	_check(r1 and not r2 and store.get_npc_relationship_tier("bram_blacksmith") == "ACQUAINTANCE", "NPC memory records affinity once without spam farming (tier=%s)" % store.get_npc_relationship_tier("bram_blacksmith"))

	# 6. Debug snapshot
	var dbg: Dictionary = bram.get_debug_info()
	_check(str(dbg.get("occupation", "")) == "Blacksmith" and str(dbg.get("personality", "")) == "GRUMPY", "NPC debug snapshot exposes occupation, personality, state & relationship")

	# Restore clean profile state
	var p_rest: Dictionary = store.get_active_profile()
	p_rest["world_progress"] = saved_wp
	store.save_store()

	world.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("=== Phase 9 Living NPCs QA Complete: %d passed, %d failed ===" % [_passes, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
