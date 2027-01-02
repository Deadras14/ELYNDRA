class_name ExplorationManager
extends Node

## ELYNDRA Phase 3 — Modular Open-World Exploration Manager
## Owns regional boundaries & smooth atmospheric transitions, discoverable landmarks,
## hidden locations, persistent lore entries, treasure event routing, and exploration milestones.
## Reuses CharacterStore for persistence and future Phase 4 World Map synchronization.

signal landmark_discovered(landmark_id: String, data: Dictionary)
signal hidden_location_found(location_id: String, data: Dictionary)
signal treasure_collected(chest_id: String, reward: Dictionary)
signal lore_discovered(lore_id: String, title: String, body: String)
signal region_entered(region_id: String, region_data: Dictionary)
signal exploration_milestone_reached(milestone_id: String, discovered_count: int, total_count: int)

const REGIONS := {
	"verdant_wilds": {
		"name": "The Verdant Wilds",
		"subtitle": "Sunlit timberlands, ancient trails, and Sunfall Hamlet",
		"sun_color": Color("#fff2d6"),
		"sun_energy": 1.12,
		"fog_color": Color("#b9d8d4"),
		"fog_density": 0.0045,
		"accent": Color("#56d98a"),
	},
	"whispering_marshes": {
		"name": "The Whispering Marshes",
		"subtitle": "Crystal Pool, mossy hollows, and mist-veiled streams",
		"sun_color": Color("#dff4ee"),
		"sun_energy": 1.04,
		"fog_color": Color("#9ec8c8"),
		"fog_density": 0.0068,
		"accent": Color("#46ece0"),
	},
	"frostfall_highlands": {
		"name": "The Frostfall Highlands",
		"subtitle": "Snow-dusted alpine ridge and ancient frostbound vaults",
		"sun_color": Color("#dceeff"),
		"sun_energy": 1.18,
		"fog_color": Color("#c8dff2"),
		"fog_density": 0.0062,
		"accent": Color("#8fd8ff"),
	},
	"ashen_wastelands": {
		"name": "The Ashen Wastelands",
		"subtitle": "Scorched eastern ruins and the Corrupted Boss Sanctum",
		"sun_color": Color("#ffd0a8"),
		"sun_energy": 1.06,
		"fog_color": Color("#9e7a72"),
		"fog_density": 0.0072,
		"accent": Color("#ff7a45"),
	},
	"forgotten_kingdom": {
		"name": "The Forgotten Kingdom",
		"subtitle": "Northern shrine terraces and the Hollowlight Sanctum",
		"sun_color": Color("#f4e4c2"),
		"sun_energy": 1.08,
		"fog_color": Color("#a9b8c8"),
		"fog_density": 0.0056,
		"accent": Color("#e8c86a"),
	},
}

const DISCOVERY_RADII := {
	"arrival_clearing": 10.5,
	"sunfall_hamlet": 10.5,
	"whispering_brook": 9.5,
	"crystal_pool": 8.0,
	"mossy_hollow": 8.5,
	"wardens_overlook": 8.5,
	"sunken_watchpost": 10.0,
	"forgotten_shrine": 10.0,
	"sanctum_overlook": 9.0,
	"corrupted_boss_sanctum": 12.0,
	"hollowlight_sanctum": 7.5,
	"frostfall_highlands": 9.5,
	"whispering_grotto": 4.8,
	"frostfall_alcove": 4.8,
	"ashen_camp": 5.2,
}

const MILESTONES := [
	{"id": "explorer_novice", "count": 5, "title": "Pathfinder of the Reach", "exp": 35},
	{"id": "realm_cartographer", "count": 10, "title": "Cartographer of Elyndra", "exp": 65},
]

var _player: Node3D
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _current_region_id: String = "verdant_wilds"
var _poll_timer: float = 0.0
var _target_sun_color: Color = Color("#fff2d6")
var _target_sun_energy: float = 1.12
var _target_fog_color: Color = Color("#b9d8d4")
var _target_fog_density: float = 0.0045


func setup(player: Node3D, sun: DirectionalLight3D, world_env: WorldEnvironment) -> void:
	_player = player
	_sun = sun
	_world_env = world_env
	_current_region_id = "verdant_wilds"
	_apply_region_targets(_current_region_id, true)


func get_current_region_id() -> String:
	return _current_region_id


func get_current_region_name() -> String:
	var info: Dictionary = REGIONS.get(_current_region_id, {}) as Dictionary
	return str(info.get("name", "The Verdant Wilds"))


func sample_region_at(world_pos: Vector3) -> String:
	var x: float = world_pos.x
	var z: float = world_pos.z
	if x <= -20.5 and z <= -18.5:
		return "frostfall_highlands"
	if x >= 12.5 and z <= 13.0:
		return "ashen_wastelands"
	if z <= -17.5 and x > -20.5 and x < 12.5:
		return "forgotten_kingdom"
	if x <= -9.5:
		return "whispering_marshes"
	return "verdant_wilds"


func _process(delta: float) -> void:
	_blend_atmosphere(delta)
	if _player == null or not is_instance_valid(_player):
		return
	_poll_timer += delta
	if _poll_timer >= 0.30:
		_poll_timer = 0.0
		evaluate_player_position(_player.global_position)


func evaluate_player_position(world_pos: Vector3) -> void:
	# 1. Region boundary detection & atmospheric transition
	var next_region: String = sample_region_at(world_pos)
	if next_region != _current_region_id:
		_current_region_id = next_region
		_apply_region_targets(_current_region_id, false)
		var rdata: Dictionary = (REGIONS.get(_current_region_id, {}) as Dictionary).duplicate(true)
		rdata["id"] = _current_region_id
		var store: Node = get_node_or_null("/root/CharacterStore")
		if store != null:
			var is_new: bool = store.record_region_discovered(_current_region_id, str(rdata.get("name", "")))
			rdata["is_new"] = is_new
			if is_new:
				store.add_exploration_exp(20)
		region_entered.emit(_current_region_id, rdata)

	# 2. Persistent Fog-of-War grid reveal (terrain only; does NOT auto-reveal hidden locations)
	var store_node: Node = get_node_or_null("/root/CharacterStore")
	if store_node == null:
		return
	var p2 := Vector2(world_pos.x, world_pos.z)
	store_node.reveal_fog_at(p2, 11.5)

	# 3. Landmark & hidden location proximity discovery
	for loc_id in CharacterProfileStore.VERDANT_LOCATIONS.keys():
		var lid: String = String(loc_id)
		var info: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS[lid] as Dictionary
		var pos2: Vector2 = info.get("pos", Vector2.ZERO) as Vector2
		var radius: float = float(DISCOVERY_RADII.get(lid, 9.0))
		if p2.distance_to(pos2) <= radius:
			discover_landmark(lid)


func discover_landmark(loc_id: String) -> bool:
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store == null or not CharacterProfileStore.VERDANT_LOCATIONS.has(loc_id):
		return false
	if not store.discover_location(loc_id):
		return false
	var info: Dictionary = (CharacterProfileStore.VERDANT_LOCATIONS[loc_id] as Dictionary).duplicate(true)
	info["id"] = loc_id
	var loc_type: String = str(info.get("type", "landmark"))
	var exp_reward: int = 30 if loc_type == "secret" else 15
	store.add_exploration_exp(exp_reward)
	info["exp_reward"] = exp_reward
	if loc_type == "secret":
		hidden_location_found.emit(loc_id, info)
	else:
		landmark_discovered.emit(loc_id, info)
	_check_milestones()
	return true


func notify_treasure_collected(chest_id: String, reward: Dictionary) -> void:
	treasure_collected.emit(chest_id, reward)
	_check_milestones()


func record_lore_entry(lore_id: String, title: String, body: String) -> bool:
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store == null:
		return false
	var is_new: bool = store.discover_lore(lore_id, title, body)
	if is_new:
		store.add_exploration_exp(10)
		lore_discovered.emit(lore_id, title, body)
	return is_new


func _check_milestones() -> void:
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store == null:
		return
	var prof: Dictionary = store.get_active_profile()
	if prof.is_empty():
		return
	var wp: Dictionary = store.ensure_world_progress(prof)
	var disc: Array = wp.get("discovered_locations", []) as Array
	var total: int = CharacterProfileStore.VERDANT_LOCATIONS.size()
	for m in MILESTONES:
		var mid: String = str(m["id"])
		var req: int = int(m["count"])
		if disc.size() >= req and store.record_exploration_milestone(mid):
			store.add_exploration_exp(int(m["exp"]))
			exploration_milestone_reached.emit(mid, disc.size(), total)


func _apply_region_targets(region_id: String, instant: bool) -> void:
	var info: Dictionary = REGIONS.get(region_id, REGIONS["verdant_wilds"]) as Dictionary
	_target_sun_color = info.get("sun_color", Color("#fff2d6")) as Color
	_target_sun_energy = float(info.get("sun_energy", 1.12))
	_target_fog_color = info.get("fog_color", Color("#b9d8d4")) as Color
	_target_fog_density = float(info.get("fog_density", 0.0045))
	if instant:
		if _sun != null:
			_sun.light_color = _target_sun_color
			_sun.light_energy = _target_sun_energy
		if _world_env != null and _world_env.environment != null:
			_world_env.environment.fog_light_color = _target_fog_color
			_world_env.environment.fog_density = _target_fog_density


func _blend_atmosphere(delta: float) -> void:
	var t: float = clampf(delta * 1.8, 0.0, 1.0)
	if _sun != null:
		_sun.light_color = _sun.light_color.lerp(_target_sun_color, t)
	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		env.fog_light_color = env.fog_light_color.lerp(_target_fog_color, t)
		env.fog_density = lerpf(env.fog_density, _target_fog_density, t)
