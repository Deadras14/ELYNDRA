class_name CharacterProfileStore
extends Node

## Single authoritative source of truth for ELYNDRA character slots,
## active character selection, equipment, inventory, and player stats.
## Persists cleanly to user://elyndra_characters.json (offline single-player).

signal profiles_changed()
signal active_character_changed(profile: Dictionary)
signal equipment_changed(profile: Dictionary)
signal world_progress_changed(profile: Dictionary)
signal settings_changed()

const SAVE_PATH := "user://elyndra_characters.json"
const MAX_SLOTS: int = 4
const FOG_GRID_SIZE: int = 16
const WORLD_HALF_EXTENT: float = 48.0
const MAX_CUSTOM_MARKERS: int = 12
const CUSTOM_MARKER_CATEGORIES := ["General", "Treasure", "Cave", "Dungeon", "Danger", "Quest", "Resource", "Waypoint"]

const OUTFIT_TINTS := {
	"Classic": Color(1.0, 1.0, 1.0, 1.0),
	"Forest Emerald": Color(0.84, 1.04, 0.88, 1.0),
	"Royal Cobalt": Color(0.82, 0.90, 1.08, 1.0),
	"Crimson Dusk": Color(1.08, 0.84, 0.84, 1.0),
	"Gilded Ivory": Color(1.06, 1.02, 0.88, 1.0),
}

const RARITY_COLORS := {
	"Common": Color("#c8cdd2"),
	"Uncommon": Color("#4ce08a"),
	"Rare": Color("#5cb8ff"),
	"Relic": Color("#f5c85b"),
}

const VERDANT_LOCATIONS := {
	"arrival_clearing": {
		"name": "Arrival Clearing",
		"type": "waystone",
		"pos": Vector2(0.0, 22.0),
		"desc": "Sunlit southern clearing where travelers enter the Verdant Reach.",
		"waystone_id": "arrival_waystone",
	},
	"whispering_brook": {
		"name": "Whispering Brook",
		"type": "landmark",
		"pos": Vector2(-14.0, -4.0),
		"desc": "Shallow crystal stream crossed by mossy stepping stones.",
	},
	"mossy_hollow": {
		"name": "Mossy Hollow",
		"type": "landmark",
		"pos": Vector2(-24.0, -4.0),
		"desc": "Secluded western grove hiding the ancient Sunleaf Sigil.",
	},
	"sunken_watchpost": {
		"name": "Sunken Watchpost",
		"type": "encounter",
		"pos": Vector2(16.0, -2.0),
		"desc": "Ruined eastern outpost patrolled by a vigilant Forest Scout.",
	},
	"forgotten_shrine": {
		"name": "Forgotten Shrine",
		"type": "shrine",
		"pos": Vector2(0.0, -21.5),
		"desc": "Elevated northern terrace housing the dormant Shrine Seal.",
		"waystone_id": "shrine_waystone",
	},
	"sanctum_overlook": {
		"name": "Sanctum Overlook",
		"type": "shrine",
		"pos": Vector2(0.0, -34.0),
		"desc": "Quiet stone dais beyond the Ancient Gate overlooking the realm.",
	},
	"sunfall_hamlet": {
		"name": "Sunfall Hamlet",
		"type": "village",
		"pos": Vector2(-5.0, 17.0),
		"desc": "Riverside frontier village with a wooden watermill, cottages, and market stall.",
	},
	"wardens_overlook": {
		"name": "Warden's Overlook",
		"type": "landmark",
		"pos": Vector2(-21.0, 11.5),
		"desc": "Carved climbable cliff ridge offering an Aetherwing Mantle glide over Whispering Brook.",
	},
	"corrupted_boss_sanctum": {
		"name": "Corrupted Boss Sanctum",
		"type": "boss",
		"pos": Vector2(24.0, -23.0),
		"desc": "Crystal-ringed volcanic clearing ruled by the towering Infernal Demon Lord.",
	},
	"hollowlight_sanctum": {
		"name": "The Hollowlight Sanctum",
		"type": "dungeon",
		"pos": Vector2(-9.5, -24.5),
		"desc": "Ancient subterranean temple sealed behind resonance puzzles and arcane conduits.",
	},
	"crystal_pool": {
		"name": "Crystal Pool",
		"type": "landmark",
		"pos": Vector2(-15.5, -16.0),
		"desc": "Deep emerald basin along Whispering Brook ideal for swimming and diving.",
	},
	"frostfall_highlands": {
		"name": "Frostfall Highlands",
		"type": "landmark",
		"pos": Vector2(-28.0, -25.0),
		"desc": "Snow-dusted alpine ridge crowned with pale frost crystals overlooking the valley.",
	},
	"whispering_grotto": {
		"name": "Whispering Grotto",
		"type": "secret",
		"pos": Vector2(-22.5, -14.5),
		"desc": "Concealed stone-arch cavern tucked beside the Crystal Pool.",
	},
	"frostfall_alcove": {
		"name": "Frostfall Ice Alcove",
		"type": "secret",
		"pos": Vector2(-28.5, -24.5),
		"desc": "Hidden frost-rimmed expedition vault carved into the northern highland cliff.",
	},
	"ashen_camp": {
		"name": "Abandoned Ashen Camp",
		"type": "secret",
		"pos": Vector2(25.5, 9.5),
		"desc": "Forgotten explorer's camp sheltered behind mossy eastern ruins.",
	},
}

var profiles: Array[Dictionary] = []
var active_character_id: String = ""
var _has_save_file: bool = false

# Global user settings persisted alongside profiles
var camera_shake_enabled: bool = true
var audio_muted: bool = false
var high_quality_graphics: bool = true


func _ready() -> void:
	load_store()
	if not _has_save_file and profiles.is_empty():
		_seed_default_profiles()
		save_store()
	if profiles.is_empty():
		active_character_id = ""
	elif active_character_id.is_empty() or get_profile_by_id(active_character_id).is_empty():
		active_character_id = str(profiles[0].get("id", ""))


func has_valid_active_character() -> bool:
	return not active_character_id.is_empty() and not get_profile_by_id(active_character_id).is_empty()


func _seed_default_profiles() -> void:
	profiles.clear()
	profiles.append(_make_kaelen_profile())
	profiles.append(_make_lyra_profile())
	active_character_id = "char_kaelen"


func _make_kaelen_profile() -> Dictionary:
	var p: Dictionary = _make_default_profile("char_kaelen", "Kaelen", true, "Classic")
	p["base_hp"] = 110
	p["base_mp"] = 100
	p["base_attack"] = 16
	p["base_defense"] = 10
	p["base_crit"] = 10
	p["equipped"] = {
		"weapon": "dragon_sword",
		"armor": "mossguard_brigandine",
		"accessory": "amber_charm",
	}
	return p


func _make_lyra_profile() -> Dictionary:
	var p: Dictionary = _make_default_profile("char_lyra", "Lyra", false, "Forest Emerald")
	p["base_hp"] = 95
	p["base_mp"] = 120
	p["base_attack"] = 18
	p["base_defense"] = 7
	p["base_crit"] = 15
	p["equipped"] = {
		"weapon": "oakhaven_longsword",
		"armor": "verdant_tunic",
		"accessory": "whispering_ring",
	}
	return p


func _make_default_profile(char_id: String, char_name: String, is_male: bool, tint_name: String) -> Dictionary:
	return {
		"id": char_id,
		"name": char_name,
		"is_male": is_male,
		"archetype": "Warden",
		"outfit_tint": tint_name if OUTFIT_TINTS.has(tint_name) else "Classic",
		"level": 1,
		"exp": 20,
		"exp_max": 100,
		"base_hp": 100,
		"base_mp": 100,
		"base_attack": 16,
		"base_defense": 8,
		"base_crit": 10,
		"equipped": {
			"weapon": "warden_blade",
			"armor": "verdant_tunic",
			"accessory": "amber_charm",
		},
		"inventory": _default_starter_inventory(),
		"world_progress": _default_world_progress(),
	}


func _default_world_progress() -> Dictionary:
	return {
		"region": "The Verdant Wilds",
		"discovered_locations": ["arrival_clearing"],
		"discovered_regions": ["verdant_wilds"],
		"discovered_lore": [],
		"opened_chests": [],
		"exploration_milestones": [],
		"explored_cells": [],
		"custom_markers": [],
		"tracked_destination": {},
		"tracked_quest_id": "main_shrine",
		"map_prefs": {"rotate_minimap": false, "minimap_zoom": 1.0},
		"mechanism_states": {},
		"destroyed_props": [],
		"prop_transforms": {},
		"ancient_powers": {
			"unlocked": ["ether_grip", "echo_pulse", "chrono_seal", "rift_step", "aether_sight"],
			"levels": {"ether_grip": 1, "echo_pulse": 1, "chrono_seal": 1, "rift_step": 1, "aether_sight": 1},
			"selected": "ether_grip",
		},
		"completed_shrines": [],
		"solved_puzzles": [],
		"dungeon_keys": [],
		"unlocked_doors": [],
		"quest_state": {"active": {}, "completed": [], "failed": [], "choices": {}},
		"npc_relationships": {},
		"npc_memory": {},
		"unlocked_waystones": ["arrival_waystone"],
		"shrine_activated": false,
		"relic_collected": false,
		"scout_defeated": false,
	}


func ensure_world_progress(profile: Dictionary) -> Dictionary:
	if profile.is_empty():
		return _default_world_progress()
	if not profile.has("world_progress") or not (profile["world_progress"] is Dictionary):
		profile["world_progress"] = _default_world_progress()
	var wp: Dictionary = profile["world_progress"] as Dictionary
	for k in ["discovered_locations", "discovered_regions", "discovered_lore", "opened_chests", "exploration_milestones", "explored_cells", "custom_markers", "destroyed_props", "completed_shrines", "solved_puzzles", "dungeon_keys", "unlocked_doors", "unlocked_waystones", "cleared_camps", "defeated_unique_enemies"]:
		if not wp.has(k) or not (wp[k] is Array):
			wp[k] = []
	if not wp.has("mechanism_states") or not (wp["mechanism_states"] is Dictionary):
		wp["mechanism_states"] = {}
	if not wp.has("prop_transforms") or not (wp["prop_transforms"] is Dictionary):
		wp["prop_transforms"] = {}
	if not wp.has("ancient_powers") or not (wp["ancient_powers"] is Dictionary):
		wp["ancient_powers"] = {
			"unlocked": ["ether_grip", "echo_pulse", "chrono_seal", "rift_step", "aether_sight"],
			"levels": {"ether_grip": 1, "echo_pulse": 1, "chrono_seal": 1, "rift_step": 1, "aether_sight": 1},
			"selected": "ether_grip",
		}
	if not wp.has("tracked_destination") or not (wp["tracked_destination"] is Dictionary):
		wp["tracked_destination"] = {}
	if not wp.has("quest_state") or not (wp["quest_state"] is Dictionary):
		wp["quest_state"] = {"active": {}, "completed": [], "failed": [], "choices": {}}
	if not wp.has("npc_relationships") or not (wp["npc_relationships"] is Dictionary):
		wp["npc_relationships"] = {}
	if not wp.has("npc_memory") or not (wp["npc_memory"] is Dictionary):
		wp["npc_memory"] = {}
	if not wp.has("npc_states") or not (wp["npc_states"] is Dictionary):
		wp["npc_states"] = {}
	return wp


func ensure_quest_state(profile: Dictionary = {}) -> Dictionary:
	var p: Dictionary = profile if not profile.is_empty() else get_active_profile()
	var wp: Dictionary = ensure_world_progress(p)
	var qs: Dictionary = wp.get("quest_state", {}) as Dictionary
	if not qs.has("active") or not (qs["active"] is Dictionary):
		qs["active"] = {}
	if not qs.has("completed") or not (qs["completed"] is Array):
		qs["completed"] = []
	if not qs.has("failed") or not (qs["failed"] is Array):
		qs["failed"] = []
	if not qs.has("choices") or not (qs["choices"] is Dictionary):
		qs["choices"] = {}
	wp["quest_state"] = qs
	return qs
	if not wp.has("tracked_quest_id") or str(wp["tracked_quest_id"]).is_empty():
		wp["tracked_quest_id"] = "main_shrine"
	if not wp.has("map_prefs") or not (wp["map_prefs"] is Dictionary):
		wp["map_prefs"] = {"rotate_minimap": false, "minimap_zoom": 1.0}
	return wp


func discover_location(loc_id: String) -> bool:
	if not VERDANT_LOCATIONS.has(loc_id):
		return false
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var disc: Array = wp.get("discovered_locations", []) as Array
	if disc.has(loc_id):
		return false
	disc.append(loc_id)
	wp["discovered_locations"] = disc
	save_store()
	world_progress_changed.emit(p)
	return true


func unlock_waystone(ws_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var unlocked: Array = wp.get("unlocked_waystones", []) as Array
	if unlocked.has(ws_id):
		return false
	unlocked.append(ws_id)
	wp["unlocked_waystones"] = unlocked
	save_store()
	world_progress_changed.emit(p)
	return true


func is_waystone_unlocked(ws_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var unlocked: Array = wp.get("unlocked_waystones", []) as Array
	return unlocked.has(ws_id)


func set_world_flag(flag_name: String, val: bool) -> void:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return
	var wp: Dictionary = ensure_world_progress(p)
	if wp.get(flag_name, false) == val:
		return
	wp[flag_name] = val
	save_store()
	world_progress_changed.emit(p)


func get_world_flag(flag_name: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	return bool(wp.get(flag_name, false))


func is_chest_opened(chest_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var opened: Array = wp.get("opened_chests", []) as Array
	return opened.has(chest_id)


func mark_chest_opened(chest_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var opened: Array = wp.get("opened_chests", []) as Array
	if opened.has(chest_id):
		return false
	opened.append(chest_id)
	wp["opened_chests"] = opened
	save_store()
	world_progress_changed.emit(p)
	return true


func is_camp_cleared(camp_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var cleared: Array = wp.get("cleared_camps", []) as Array
	return cleared.has(camp_id)


func mark_camp_cleared(camp_id: String) -> bool:
	if camp_id.is_empty():
		return false
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var cleared: Array = wp.get("cleared_camps", []) as Array
	if cleared.has(camp_id):
		return false
	cleared.append(camp_id)
	wp["cleared_camps"] = cleared
	save_store()
	world_progress_changed.emit(p)
	return true


func is_unique_enemy_defeated(unique_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var defeated_list: Array = wp.get("defeated_unique_enemies", []) as Array
	return defeated_list.has(unique_id)


func save_npc_state(npc_id: String, state_data: Dictionary) -> void:
	if npc_id.is_empty():
		return
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return
	var wp: Dictionary = ensure_world_progress(p)
	var states: Dictionary = wp.get("npc_states", {}) as Dictionary
	states[npc_id] = state_data.duplicate(true)
	wp["npc_states"] = states
	save_store()


func get_npc_state(npc_id: String) -> Dictionary:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return {}
	var wp: Dictionary = ensure_world_progress(p)
	var states: Dictionary = wp.get("npc_states", {}) as Dictionary
	var entry: Variant = states.get(npc_id, {})
	return (entry as Dictionary).duplicate(true) if entry is Dictionary else {}


func mark_unique_enemy_defeated(unique_id: String) -> bool:
	if unique_id.is_empty():
		return false
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var defeated_list: Array = wp.get("defeated_unique_enemies", []) as Array
	if defeated_list.has(unique_id):
		return false
	defeated_list.append(unique_id)
	wp["defeated_unique_enemies"] = defeated_list
	save_store()
	world_progress_changed.emit(p)
	return true


func discover_lore(lore_id: String, title: String, body: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var lore_list: Array = wp.get("discovered_lore", []) as Array
	for entry in lore_list:
		if entry is Dictionary and str((entry as Dictionary).get("id", "")) == lore_id:
			return false
	lore_list.append({"id": lore_id, "title": title, "body": body})
	wp["discovered_lore"] = lore_list
	save_store()
	world_progress_changed.emit(p)
	return true


func get_discovered_lore(profile: Dictionary = {}) -> Array:
	var p: Dictionary = profile if not profile.is_empty() else get_active_profile()
	if p.is_empty():
		return []
	var wp: Dictionary = ensure_world_progress(p)
	return (wp.get("discovered_lore", []) as Array).duplicate(true)


func record_region_discovered(region_id: String, region_name: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	wp["region"] = region_name
	var regions: Array = wp.get("discovered_regions", []) as Array
	var is_new: bool = not regions.has(region_id)
	if is_new:
		regions.append(region_id)
		wp["discovered_regions"] = regions
	save_store()
	world_progress_changed.emit(p)
	return is_new


func record_exploration_milestone(milestone_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var ms: Array = wp.get("exploration_milestones", []) as Array
	if ms.has(milestone_id):
		return false
	ms.append(milestone_id)
	wp["exploration_milestones"] = ms
	save_store()
	world_progress_changed.emit(p)
	return true


func reveal_fog_at(world_xz: Vector2, radius_m: float = 11.0) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var cells: Array = wp.get("explored_cells", []) as Array
	var cell_size: float = (WORLD_HALF_EXTENT * 2.0) / float(FOG_GRID_SIZE)
	var changed: bool = false
	for cz in range(FOG_GRID_SIZE):
		for cx in range(FOG_GRID_SIZE):
			var center_x: float = -WORLD_HALF_EXTENT + (float(cx) + 0.5) * cell_size
			var center_z: float = -WORLD_HALF_EXTENT + (float(cz) + 0.5) * cell_size
			if Vector2(center_x, center_z).distance_to(world_xz) <= radius_m:
				var idx: int = cz * FOG_GRID_SIZE + cx
				if not cells.has(idx):
					cells.append(idx)
					changed = true
	if changed:
		wp["explored_cells"] = cells
		save_store()
		world_progress_changed.emit(p)
	return changed


func is_fog_cell_explored(cx: int, cz: int) -> bool:
	if cx < 0 or cz < 0 or cx >= FOG_GRID_SIZE or cz >= FOG_GRID_SIZE:
		return false
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var cells: Array = wp.get("explored_cells", []) as Array
	var idx: int = cz * FOG_GRID_SIZE + cx
	return cells.has(idx) or cells.has(float(idx))


func get_explored_fog_ratio() -> float:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return 0.0
	var wp: Dictionary = ensure_world_progress(p)
	var cells: Array = wp.get("explored_cells", []) as Array
	return clampf(float(cells.size()) / float(FOG_GRID_SIZE * FOG_GRID_SIZE), 0.0, 1.0)


func add_custom_marker(world_xz: Vector2, category: String = "General", label: String = "") -> Dictionary:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return {}
	if absf(world_xz.x) > WORLD_HALF_EXTENT or absf(world_xz.y) > WORLD_HALF_EXTENT:
		return {}
	var wp: Dictionary = ensure_world_progress(p)
	var markers: Array = wp.get("custom_markers", []) as Array
	if markers.size() >= MAX_CUSTOM_MARKERS:
		return {}
	var cat: String = category if CUSTOM_MARKER_CATEGORIES.has(category) else "General"
	for existing in markers:
		if existing is Dictionary:
			var ed: Dictionary = existing as Dictionary
			var ex: float = float(ed.get("x", 0.0))
			var ez: float = float(ed.get("z", 0.0))
			if Vector2(ex, ez).distance_to(world_xz) < 2.5:
				return {}
	var mid: String = "pin_%d_%d" % [Time.get_ticks_msec(), markers.size()]
	var mlabel: String = label.strip_edges()
	if mlabel.is_empty():
		mlabel = "%s Pin" % cat
	var entry := {
		"id": mid,
		"category": cat,
		"label": mlabel,
		"x": snappedf(world_xz.x, 0.1),
		"z": snappedf(world_xz.y, 0.1),
	}
	markers.append(entry)
	wp["custom_markers"] = markers
	save_store()
	world_progress_changed.emit(p)
	return entry


func remove_custom_marker(marker_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var markers: Array = wp.get("custom_markers", []) as Array
	for i in range(markers.size()):
		if markers[i] is Dictionary and str((markers[i] as Dictionary).get("id", "")) == marker_id:
			markers.remove_at(i)
			wp["custom_markers"] = markers
			var td: Dictionary = wp.get("tracked_destination", {}) as Dictionary
			if str(td.get("id", "")) == marker_id:
				wp["tracked_destination"] = {}
			save_store()
			world_progress_changed.emit(p)
			return true
	return false


func get_custom_markers() -> Array:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return []
	var wp: Dictionary = ensure_world_progress(p)
	return (wp.get("custom_markers", []) as Array).duplicate(true)


func set_tracked_destination(target_id: String, target_name: String, world_xz: Vector2, target_type: String = "landmark") -> void:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return
	var wp: Dictionary = ensure_world_progress(p)
	wp["tracked_destination"] = {
		"id": target_id,
		"name": target_name,
		"type": target_type,
		"x": clampf(world_xz.x, -WORLD_HALF_EXTENT, WORLD_HALF_EXTENT),
		"z": clampf(world_xz.y, -WORLD_HALF_EXTENT, WORLD_HALF_EXTENT),
	}
	save_store()
	world_progress_changed.emit(p)


func clear_tracked_destination() -> void:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return
	var wp: Dictionary = ensure_world_progress(p)
	wp["tracked_destination"] = {}
	save_store()
	world_progress_changed.emit(p)


func get_tracked_destination() -> Dictionary:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return {}
	var wp: Dictionary = ensure_world_progress(p)
	var td: Dictionary = wp.get("tracked_destination", {}) as Dictionary
	return td.duplicate(true)


func set_tracked_quest(quest_id: String) -> void:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return
	var wp: Dictionary = ensure_world_progress(p)
	wp["tracked_quest_id"] = quest_id
	save_store()
	world_progress_changed.emit(p)


func get_tracked_quest_id() -> String:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return "main_shrine"
	var wp: Dictionary = ensure_world_progress(p)
	return str(wp.get("tracked_quest_id", "main_shrine"))


func get_tracked_quest_target() -> Dictionary:
	var qid: String = get_tracked_quest_id()
	var loc_map := {
		"main_shrine": "forgotten_shrine",
		"main_ch1_verdant_seal": "forgotten_shrine",
		"main_ch2_hollowlight": "hollowlight_sanctum",
		"side_relic": "mossy_hollow",
		"side_branch_sunleaf": "mossy_hollow",
		"side_scout": "sunken_watchpost",
		"side_watchpost_hunt": "sunken_watchpost",
		"shrine_sunbeam_trial": "sunken_watchpost",
		"hidden_grotto_oath": "whispering_grotto",
		"side_escort_mara": "forgotten_shrine",
	}
	var loc_id: String = str(loc_map.get(qid, "forgotten_shrine"))
	if not VERDANT_LOCATIONS.has(loc_id):
		return {}
	var info: Dictionary = VERDANT_LOCATIONS[loc_id] as Dictionary
	var pos2: Vector2 = info.get("pos", Vector2.ZERO) as Vector2
	return {
		"quest_id": qid,
		"location_id": loc_id,
		"name": str(info.get("name", "Quest Objective")),
		"pos": pos2,
	}


func set_map_preferences(rotate_minimap: bool, minimap_zoom: float) -> void:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return
	var wp: Dictionary = ensure_world_progress(p)
	wp["map_prefs"] = {
		"rotate_minimap": rotate_minimap,
		"minimap_zoom": clampf(minimap_zoom, 0.75, 2.0),
	}
	save_store()


func get_map_preferences() -> Dictionary:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return {"rotate_minimap": false, "minimap_zoom": 1.0}
	var wp: Dictionary = ensure_world_progress(p)
	var prefs: Dictionary = wp.get("map_prefs", {}) as Dictionary
	return {
		"rotate_minimap": bool(prefs.get("rotate_minimap", false)),
		"minimap_zoom": clampf(float(prefs.get("minimap_zoom", 1.0)), 0.75, 2.0),
	}


func get_mechanism_state(mech_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var states: Dictionary = wp.get("mechanism_states", {}) as Dictionary
	return bool(states.get(mech_id, false))


func set_mechanism_state(mech_id: String, active: bool) -> void:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or mech_id.is_empty():
		return
	var wp: Dictionary = ensure_world_progress(p)
	var states: Dictionary = wp.get("mechanism_states", {}) as Dictionary
	states[mech_id] = active
	wp["mechanism_states"] = states
	save_store()
	world_progress_changed.emit(p)


func is_prop_destroyed(prop_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var arr: Array = wp.get("destroyed_props", []) as Array
	return arr.has(prop_id)


func mark_prop_destroyed(prop_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or prop_id.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var arr: Array = wp.get("destroyed_props", []) as Array
	if arr.has(prop_id):
		return false
	arr.append(prop_id)
	wp["destroyed_props"] = arr
	save_store()
	world_progress_changed.emit(p)
	return true


func save_prop_transform(prop_id: String, world_pos: Vector3, yaw_deg: float) -> void:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or prop_id.is_empty():
		return
	var wp: Dictionary = ensure_world_progress(p)
	var pts: Dictionary = wp.get("prop_transforms", {}) as Dictionary
	pts[prop_id] = {
		"x": snappedf(world_pos.x, 0.05),
		"y": snappedf(world_pos.y, 0.05),
		"z": snappedf(world_pos.z, 0.05),
		"yaw": snappedf(yaw_deg, 1.0),
	}
	wp["prop_transforms"] = pts
	save_store()


func get_prop_transform(prop_id: String) -> Dictionary:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return {}
	var wp: Dictionary = ensure_world_progress(p)
	var pts: Dictionary = wp.get("prop_transforms", {}) as Dictionary
	if pts.has(prop_id) and pts[prop_id] is Dictionary:
		return (pts[prop_id] as Dictionary).duplicate(true)
	return {}


func is_ancient_power_unlocked(power_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return true
	var wp: Dictionary = ensure_world_progress(p)
	var ap: Dictionary = wp.get("ancient_powers", {}) as Dictionary
	var unlocked: Array = ap.get("unlocked", []) as Array
	return unlocked.has(power_id)


func unlock_ancient_power(power_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or power_id.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var ap: Dictionary = wp.get("ancient_powers", {}) as Dictionary
	var unlocked: Array = ap.get("unlocked", []) as Array
	if unlocked.has(power_id):
		return false
	unlocked.append(power_id)
	ap["unlocked"] = unlocked
	var levels: Dictionary = ap.get("levels", {}) as Dictionary
	if not levels.has(power_id):
		levels[power_id] = 1
	ap["levels"] = levels
	wp["ancient_powers"] = ap
	save_store()
	world_progress_changed.emit(p)
	return true


func get_ancient_power_level(power_id: String) -> int:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return 1
	var wp: Dictionary = ensure_world_progress(p)
	var ap: Dictionary = wp.get("ancient_powers", {}) as Dictionary
	var levels: Dictionary = ap.get("levels", {}) as Dictionary
	return clampi(int(levels.get(power_id, 1)), 1, 3)


func upgrade_ancient_power(power_id: String) -> int:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or not is_ancient_power_unlocked(power_id):
		return 0
	var wp: Dictionary = ensure_world_progress(p)
	var ap: Dictionary = wp.get("ancient_powers", {}) as Dictionary
	var levels: Dictionary = ap.get("levels", {}) as Dictionary
	var next_lvl: int = mini(int(levels.get(power_id, 1)) + 1, 3)
	levels[power_id] = next_lvl
	ap["levels"] = levels
	wp["ancient_powers"] = ap
	save_store()
	world_progress_changed.emit(p)
	return next_lvl


func get_selected_ancient_power() -> String:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return "ether_grip"
	var wp: Dictionary = ensure_world_progress(p)
	var ap: Dictionary = wp.get("ancient_powers", {}) as Dictionary
	return str(ap.get("selected", "ether_grip"))


func set_selected_ancient_power(power_id: String) -> void:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or power_id.is_empty():
		return
	var wp: Dictionary = ensure_world_progress(p)
	var ap: Dictionary = wp.get("ancient_powers", {}) as Dictionary
	ap["selected"] = power_id
	wp["ancient_powers"] = ap
	save_store()


func is_shrine_completed(shrine_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	return (wp.get("completed_shrines", []) as Array).has(shrine_id)


func mark_shrine_completed(shrine_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or shrine_id.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var arr: Array = wp.get("completed_shrines", []) as Array
	if arr.has(shrine_id):
		return false
	arr.append(shrine_id)
	wp["completed_shrines"] = arr
	save_store()
	world_progress_changed.emit(p)
	return true


func is_puzzle_solved(puzzle_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	return (wp.get("solved_puzzles", []) as Array).has(puzzle_id)


func mark_puzzle_solved(puzzle_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or puzzle_id.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var arr: Array = wp.get("solved_puzzles", []) as Array
	if arr.has(puzzle_id):
		return false
	arr.append(puzzle_id)
	wp["solved_puzzles"] = arr
	save_store()
	world_progress_changed.emit(p)
	return true


func has_dungeon_key(key_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	return (wp.get("dungeon_keys", []) as Array).has(key_id)


func add_dungeon_key(key_id: String, key_name: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or key_id.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var arr: Array = wp.get("dungeon_keys", []) as Array
	if arr.has(key_id):
		return false
	arr.append(key_id)
	wp["dungeon_keys"] = arr
	add_item_to_active_inventory({
		"id": key_id,
		"name": key_name,
		"slot": "key",
		"rarity": "Uncommon",
		"atk": 0, "def": 0, "hp": 0, "crit": 0,
		"desc": "An ancient dungeon key that unlocks sealed sanctum doors.",
	})
	save_store()
	world_progress_changed.emit(p)
	return true


func consume_dungeon_key(key_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var arr: Array = wp.get("dungeon_keys", []) as Array
	if not arr.has(key_id):
		return false
	arr.erase(key_id)
	wp["dungeon_keys"] = arr
	save_store()
	world_progress_changed.emit(p)
	return true


func is_door_unlocked(door_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	return (wp.get("unlocked_doors", []) as Array).has(door_id)


func mark_door_unlocked(door_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or door_id.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var arr: Array = wp.get("unlocked_doors", []) as Array
	if arr.has(door_id):
		return false
	arr.append(door_id)
	wp["unlocked_doors"] = arr
	save_store()
	world_progress_changed.emit(p)
	return true


func get_npc_relationship_score(npc_id: String) -> int:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return 0
	var wp: Dictionary = ensure_world_progress(p)
	var rels: Dictionary = wp.get("npc_relationships", {}) as Dictionary
	return int(rels.get(npc_id, 0))


func get_npc_relationship_tier(npc_id: String) -> String:
	var s: int = get_npc_relationship_score(npc_id)
	if s >= 80:
		return "SPECIAL_RELATIONSHIP"
	if s >= 50:
		return "TRUSTED"
	if s >= 25:
		return "FRIENDLY"
	if s >= 10:
		return "ACQUAINTANCE"
	return "STRANGER"


func record_npc_memory(npc_id: String, event_key: String, delta_affinity: int = 10) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty() or npc_id.is_empty() or event_key.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var mem: Dictionary = wp.get("npc_memory", {}) as Dictionary
	var npc_events: Array = mem.get(npc_id, []) as Array
	# Prevent infinite relationship farming from repeating the same event
	if npc_events.has(event_key):
		return false
	npc_events.append(event_key)
	mem[npc_id] = npc_events
	wp["npc_memory"] = mem
	var rels: Dictionary = wp.get("npc_relationships", {}) as Dictionary
	rels[npc_id] = clampi(int(rels.get(npc_id, 0)) + delta_affinity, 0, 100)
	wp["npc_relationships"] = rels
	save_store()
	world_progress_changed.emit(p)
	return true


func has_npc_memory(npc_id: String, event_key: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var wp: Dictionary = ensure_world_progress(p)
	var mem: Dictionary = wp.get("npc_memory", {}) as Dictionary
	var npc_events: Array = mem.get(npc_id, []) as Array
	return npc_events.has(event_key)


func add_exploration_exp(amount: int) -> int:
	if amount <= 0:
		return 0
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return 0
	var exp_val: int = int(p.get("exp", 0)) + amount
	var lvl: int = maxi(int(p.get("level", 1)), 1)
	var next_req: int = lvl * 100
	while exp_val >= next_req:
		exp_val -= next_req
		lvl += 1
		next_req = lvl * 100
	p["exp"] = exp_val
	p["level"] = lvl
	save_store()
	world_progress_changed.emit(p)
	return lvl


func add_item_to_active_inventory(item_data: Dictionary) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var item_id: String = str(item_data.get("id", ""))
	if item_id.is_empty() or not get_item_by_id(p, item_id).is_empty():
		return false
	var inv: Array = p.get("inventory", []) as Array
	inv.append(item_data.duplicate(true))
	p["inventory"] = inv
	save_store()
	equipment_changed.emit(p)
	return true


func get_quests(profile: Dictionary = {}) -> Array[Dictionary]:
	var p: Dictionary = profile if not profile.is_empty() else get_active_profile()
	var wp: Dictionary = ensure_world_progress(p)
	var shrine_done: bool = bool(wp.get("shrine_activated", false))
	var relic_done: bool = bool(wp.get("relic_collected", false))
	var scout_done: bool = bool(wp.get("scout_defeated", false))
	return [
		{
			"id": "main_shrine",
			"category": "Completed" if shrine_done else "Main",
			"title": "Echoes of the Forgotten Shrine",
			"location": "Forgotten Shrine (North Ridge)",
			"desc": "Follow the Ancient Stone Trail north to awaken the dormant Shrine Seal and unseal the Ancient Gate.",
			"objective": "Awaken the Forgotten Shrine Seal (%d/1)" % (1 if shrine_done else 0),
			"reward": "+60 EXP · Sanctum Overlook Access",
			"completed": shrine_done,
		},
		{
			"id": "side_relic",
			"category": "Completed" if relic_done else "Side",
			"title": "The Lost Sunleaf Sigil",
			"location": "Mossy Hollow (West of Whispering Brook)",
			"desc": "Cross the shallow stepping-stone ford and follow the golden motes to recover the Warden's Sunleaf Sigil.",
			"objective": "Collect the Sunleaf Sigil (%d/1)" % (1 if relic_done else 0),
			"reward": "Sunleaf Sigil (Relic Accessory)",
			"completed": relic_done,
		},
		{
			"id": "side_scout",
			"category": "Completed" if scout_done else "Side",
			"title": "Sentinel of the Sunken Watchpost",
			"location": "Sunken Watchpost (East Ruin)",
			"desc": "Confront and defeat the Forest Scout patrolling the eastern ruins of the Verdant Reach.",
			"objective": "Defeat the Watchpost Forest Scout (%d/1)" % (1 if scout_done else 0),
			"reward": "+40 EXP · Safe Eastern Return Trail",
			"completed": scout_done,
		},
	]


func get_saved_progress_summary(profile: Dictionary = {}) -> String:
	var p: Dictionary = profile if not profile.is_empty() else get_active_profile()
	if p.is_empty():
		return "No saved progress"
	var wp: Dictionary = ensure_world_progress(p)
	var disc: Array = wp.get("discovered_locations", []) as Array
	var quests: Array[Dictionary] = get_quests(p)
	var done_q: int = 0
	for q in quests:
		if bool(q.get("completed", false)):
			done_q += 1
	return "%s · %d/%d Discovered · %d/%d Quests" % [
		str(wp.get("region", "The Verdant Reach")),
		disc.size(),
		VERDANT_LOCATIONS.size(),
		done_q,
		quests.size(),
	]


func _default_starter_inventory() -> Array[Dictionary]:
	return [
		{
			"id": "dragon_sword",
			"name": "Dragonfang Greatsword",
			"slot": "weapon",
			"rarity": "Relic",
			"atk": 18,
			"def": 3,
			"hp": 10,
			"crit": 8,
			"desc": "Ancient runed blade forged with a sculpted dragon guard — channels elemental strikes cleanly.",
		},
		{
			"id": "warden_blade",
			"name": "Warden's Iron Blade",
			"slot": "weapon",
			"rarity": "Common",
			"atk": 6,
			"def": 0,
			"hp": 0,
			"crit": 2,
			"desc": "Balanced steel sword carried by frontier wardens of the Verdant Reach.",
		},
		{
			"id": "oakhaven_longsword",
			"name": "Oakhaven Runed Blade",
			"slot": "weapon",
			"rarity": "Rare",
			"atk": 12,
			"def": 2,
			"hp": 0,
			"crit": 6,
			"desc": "Etched with teal runes that hum when channeling Ember Bolt or Frost Pulse.",
		},
		{
			"id": "verdant_tunic",
			"name": "Verdant Scout Coat",
			"slot": "armor",
			"rarity": "Common",
			"atk": 0,
			"def": 5,
			"hp": 10,
			"crit": 0,
			"desc": "Layered dark-cloth mantle trimmed with gilded warden piping.",
		},
		{
			"id": "mossguard_brigandine",
			"name": "Mossguard Brigandine",
			"slot": "armor",
			"rarity": "Uncommon",
			"atk": 0,
			"def": 10,
			"hp": 25,
			"crit": 0,
			"desc": "Reinforced leather plates woven for enduring ancient forest patrols.",
		},
		{
			"id": "amber_charm",
			"name": "Amber Hearth Charm",
			"slot": "accessory",
			"rarity": "Uncommon",
			"atk": 2,
			"def": 2,
			"hp": 10,
			"crit": 4,
			"desc": "Warm resin talisman granting steady focus in combat.",
		},
		{
			"id": "whispering_ring",
			"name": "Ring of Whispering Brook",
			"slot": "accessory",
			"rarity": "Rare",
			"atk": 4,
			"def": 4,
			"hp": 15,
			"crit": 8,
			"desc": "Carved river-jade band pulsing with calm restorative energy.",
		},
	]


func get_active_profile() -> Dictionary:
	var p: Dictionary = get_profile_by_id(active_character_id)
	if not p.is_empty():
		return p
	if profiles.size() > 0:
		active_character_id = str(profiles[0].get("id", ""))
		return profiles[0]
	return {}


func get_profile_by_id(char_id: String) -> Dictionary:
	for p in profiles:
		if str(p.get("id", "")) == char_id:
			return p
	return {}


func get_outfit_tint_color(tint_name: String) -> Color:
	if OUTFIT_TINTS.has(tint_name):
		return OUTFIT_TINTS[tint_name] as Color
	return Color.WHITE


func get_rarity_color(rarity: String) -> Color:
	if RARITY_COLORS.has(rarity):
		return RARITY_COLORS[rarity] as Color
	return Color("#c8cdd2")


func select_character(char_id: String) -> bool:
	var p: Dictionary = get_profile_by_id(char_id)
	if p.is_empty():
		return false
	active_character_id = char_id
	save_store()
	active_character_changed.emit(p)
	return true


func create_character(char_name: String, is_male: bool, tint_name: String = "Classic") -> Dictionary:
	if profiles.size() >= MAX_SLOTS:
		return {}
	var clean_name: String = char_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Warden %d" % (profiles.size() + 1)
	if clean_name.length() > 18:
		clean_name = clean_name.substr(0, 18)
	var new_id: String = "char_%d_%d" % [Time.get_unix_time_from_system(), profiles.size()]
	var profile: Dictionary = _make_default_profile(new_id, clean_name, is_male, tint_name)
	profiles.append(profile)
	active_character_id = new_id
	save_store()
	profiles_changed.emit()
	active_character_changed.emit(profile)
	return profile


func delete_character(char_id: String) -> bool:
	if char_id.is_empty():
		return false
	for i in range(profiles.size()):
		if str(profiles[i].get("id", "")) == char_id:
			profiles.remove_at(i)
			if profiles.is_empty():
				active_character_id = ""
				active_character_changed.emit({})
			elif active_character_id == char_id:
				active_character_id = str(profiles[0].get("id", ""))
				active_character_changed.emit(profiles[0])
			save_store()
			profiles_changed.emit()
			return true
	return false


func get_item_by_id(profile: Dictionary, item_id: String) -> Dictionary:
	var inv: Array = profile.get("inventory", []) as Array
	for entry in inv:
		if entry is Dictionary and str((entry as Dictionary).get("id", "")) == item_id:
			return entry as Dictionary
	return {}


func equip_item(item_id: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var item: Dictionary = get_item_by_id(p, item_id)
	if item.is_empty():
		return false
	var slot_name: String = str(item.get("slot", ""))
	if slot_name != "weapon" and slot_name != "armor" and slot_name != "accessory":
		return false
	var eq: Dictionary = p.get("equipped", {}) as Dictionary
	eq[slot_name] = item_id
	p["equipped"] = eq
	save_store()
	equipment_changed.emit(p)
	return true


func unequip_slot(slot_name: String) -> bool:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return false
	var eq: Dictionary = p.get("equipped", {}) as Dictionary
	if not eq.has(slot_name) or str(eq.get(slot_name, "")).is_empty():
		return false
	eq[slot_name] = ""
	p["equipped"] = eq
	save_store()
	equipment_changed.emit(p)
	return true


func add_relic_to_active_inventory(relic_id: String, relic_name: String, relic_desc: String) -> void:
	var p: Dictionary = get_active_profile()
	if p.is_empty():
		return
	if not get_item_by_id(p, relic_id).is_empty():
		return
	var inv: Array = p.get("inventory", []) as Array
	inv.append({
		"id": relic_id,
		"name": relic_name,
		"slot": "accessory",
		"rarity": "Relic",
		"atk": 6,
		"def": 6,
		"hp": 25,
		"crit": 10,
		"desc": relic_desc,
	})
	p["inventory"] = inv
	save_store()
	equipment_changed.emit(p)


func get_total_stats(profile: Dictionary = {}) -> Dictionary:
	var p: Dictionary = profile if not profile.is_empty() else get_active_profile()
	if p.is_empty():
		return {"hp": 100, "mp": 100, "atk": 16, "def": 8, "crit": 10, "bonus_hp": 0, "bonus_atk": 0, "bonus_def": 0, "bonus_crit": 0}
	var b_hp: int = 0
	var b_atk: int = 0
	var b_def: int = 0
	var b_crit: int = 0
	var eq: Dictionary = p.get("equipped", {}) as Dictionary
	for slot_name in ["weapon", "armor", "accessory"]:
		var iid: String = str(eq.get(slot_name, ""))
		if not iid.is_empty():
			var item: Dictionary = get_item_by_id(p, iid)
			if not item.is_empty():
				b_hp += int(item.get("hp", 0))
				b_atk += int(item.get("atk", 0))
				b_def += int(item.get("def", 0))
				b_crit += int(item.get("crit", 0))
	return {
		"hp": int(p.get("base_hp", 100)) + b_hp,
		"mp": int(p.get("base_mp", 100)),
		"atk": int(p.get("base_attack", 16)) + b_atk,
		"def": int(p.get("base_defense", 8)) + b_def,
		"crit": int(p.get("base_crit", 10)) + b_crit,
		"bonus_hp": b_hp,
		"bonus_atk": b_atk,
		"bonus_def": b_def,
		"bonus_crit": b_crit,
	}


func apply_settings(shake: bool, muted: bool, high_q: bool) -> void:
	camera_shake_enabled = shake
	audio_muted = muted
	high_quality_graphics = high_q
	save_store()
	settings_changed.emit()


func save_store() -> void:
	var payload := {
		"version": 1,
		"active_character_id": active_character_id,
		"profiles": profiles,
		"settings": {
			"camera_shake_enabled": camera_shake_enabled,
			"audio_muted": audio_muted,
			"high_quality_graphics": high_quality_graphics,
		},
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	_has_save_file = true


func load_store() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_has_save_file = false
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	_has_save_file = true
	var data: Dictionary = parsed as Dictionary
	var loaded_profiles: Variant = data.get("profiles", [])
	profiles.clear()
	if loaded_profiles is Array:
		for entry in (loaded_profiles as Array):
			if entry is Dictionary:
				profiles.append(entry as Dictionary)
	active_character_id = str(data.get("active_character_id", ""))
	if profiles.is_empty():
		active_character_id = ""
	elif get_profile_by_id(active_character_id).is_empty():
		active_character_id = str(profiles[0].get("id", ""))
	var st: Variant = data.get("settings", {})
	if st is Dictionary:
		var sd: Dictionary = st as Dictionary
		camera_shake_enabled = bool(sd.get("camera_shake_enabled", true))
		audio_muted = bool(sd.get("audio_muted", false))
		high_quality_graphics = bool(sd.get("high_quality_graphics", true))
	_migrate_identical_default_heroes()


func _migrate_identical_default_heroes() -> void:
	# If an earlier save seeded Kaelen and Lyra with identical Lv.1 stats & gear,
	# differentiate them cleanly without touching any user-created characters.
	var kaelen: Dictionary = get_profile_by_id("char_kaelen")
	var lyra: Dictionary = get_profile_by_id("char_lyra")
	if kaelen.is_empty() or lyra.is_empty():
		return
	var k_eq: Dictionary = kaelen.get("equipped", {}) as Dictionary
	var l_eq: Dictionary = lyra.get("equipped", {}) as Dictionary
	if int(lyra.get("level", 1)) == 1 and int(lyra.get("base_attack", 16)) == 16 and str(l_eq.get("weapon", "")) == str(k_eq.get("weapon", "")):
		lyra["base_hp"] = 95
		lyra["base_mp"] = 120
		lyra["base_attack"] = 18
		lyra["base_defense"] = 7
		lyra["base_crit"] = 15
		lyra["equipped"] = {
			"weapon": "oakhaven_longsword",
			"armor": "verdant_tunic",
			"accessory": "whispering_ring",
		}
		kaelen["base_hp"] = 110
		kaelen["base_defense"] = 10
		kaelen["equipped"] = {
			"weapon": "warden_blade",
			"armor": "mossguard_brigandine",
			"accessory": "amber_charm",
		}
		save_store()
