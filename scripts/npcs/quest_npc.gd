class_name QuestNPC
extends InteractableProp

## ELYNDRA Phase 8 + Phase 9 — Intelligent Living World & Quest-Giver NPC
## Supports daily routines via WorldTimeManager, explicit behavior state machine,
## patrol/travel waypoints, occupation activities, social cooldowns, weather/emergency
## reactions, merchant operating hours, distance-based AI throttling, escort following,
## and persistent relationship/memory integration via CharacterStore.

signal npc_talked(npc_id: String, npc_name: String)
signal escort_reached_destination(npc_id: String)
signal npc_state_changed(npc_id: String, new_state: String)
signal npc_social_interaction(npc_id: String, partner_id: String)

@export var npc_id: String = "elder_rowan"
@export var npc_name: String = "Elder Rowan"
@export var cloak_color: Color = Color("#3a5a4e")
@export var profile: NPCProfileData
@export var can_escort: bool = false
@export var escort_destination: Vector3 = Vector3(0.0, 0.0, -6.0)
@export var escort_speed: float = 3.2
@export var full_sim_radius: float = 26.0
@export var social_cooldown: float = 16.0

var behavior_state: String = "NPC_IDLE"
var is_escorting: bool = false
var _escort_player: Node3D = null
var _player_ref: Node3D = null
var _time_mgr: WorldTimeManager = null
var _height_sampler: Callable
var _body_pivot: Node3D
var _quest_beacon: MeshInstance3D
var _clock: float = 0.0

var _move_target_xz: Vector2 = Vector2.ZERO
var _has_move_target: bool = false
var _scheduled_arrival_state: String = "NPC_IDLE"
var _patrol_index: int = 0
var _patrol_pause: float = 0.0
var _social_cd_timer: float = 0.0
var _weather_override: bool = false
var _emergency_override: bool = false


func _ready() -> void:
	if profile != null:
		npc_id = profile.npc_id
		npc_name = profile.npc_name
		cloak_color = profile.cloak_color
	category = Category.INSPECTABLE
	interact_priority = 4
	prompt_text = "Talk to %s [E]" % npc_name
	super._ready()
	add_to_group("quest_npc")
	add_to_group("living_npc")
	_build_npc_visual()


func bind_living_world(time_mgr: WorldTimeManager, player: Node3D, height_sampler: Callable) -> void:
	_time_mgr = time_mgr
	_player_ref = player
	_height_sampler = height_sampler
	if _time_mgr != null:
		if not _time_mgr.hour_changed.is_connected(_on_hour_changed):
			_time_mgr.hour_changed.connect(_on_hour_changed)
		if not _time_mgr.weather_changed.is_connected(_on_weather_changed):
			_time_mgr.weather_changed.connect(_on_weather_changed)
		if not _time_mgr.emergency_state_changed.is_connected(_on_emergency_changed):
			_time_mgr.emergency_state_changed.connect(_on_emergency_changed)
		evaluate_schedule(_time_mgr.current_hour)


func setup_escort_terrain(height_sampler: Callable) -> void:
	_height_sampler = height_sampler


func start_escort(player: Node3D) -> void:
	if not can_escort:
		return
	_escort_player = player
	is_escorting = true
	_set_state("NPC_ESCORTING")
	prompt_text = "Escorting %s" % npc_name


func stop_escort() -> void:
	is_escorting = false
	_escort_player = null
	prompt_text = "Talk to %s [E]" % npc_name
	if _time_mgr != null:
		evaluate_schedule(_time_mgr.current_hour)
	else:
		_set_state("NPC_IDLE")


func is_shop_open() -> bool:
	if profile == null or profile.occupation != "Merchant":
		return false
	if _emergency_override or _weather_override:
		return false
	var h: int = _time_mgr.current_hour if _time_mgr != null else 10
	return h >= profile.business_open_hour and h < profile.business_close_hour


func get_debug_info() -> Dictionary:
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	return {
		"npc_id": npc_id,
		"name": npc_name,
		"occupation": profile.occupation if profile != null else "Villager",
		"personality": profile.personality if profile != null else "FRIENDLY",
		"state": behavior_state,
		"target_xz": _move_target_xz,
		"shop_open": is_shop_open(),
		"relationship": store.get_npc_relationship_tier(npc_id) if store != null else "STRANGER",
	}


func set_quest_beacon_visible(show: bool) -> void:
	if _quest_beacon != null:
		_quest_beacon.visible = show


func interact(player: Node) -> String:
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.record_npc_memory(npc_id, "first_greeting", 10)
	if not is_escorting:
		_set_state("NPC_TALKING")
	npc_talked.emit(npc_id, npc_name)
	var msg: String = "Speaking with %s" % npc_name
	activated.emit(player, msg)
	return msg


func evaluate_schedule(hour: int) -> void:
	if profile == null or is_escorting:
		return
	if _emergency_override:
		_apply_emergency_behavior()
		return
	if _weather_override:
		_apply_weather_shelter()
		return
	var entry: Dictionary = profile.get_scheduled_entry(hour)
	var target_state: String = str(entry.get("state", "NPC_IDLE"))
	var target_key: String = str(entry.get("target", "home"))
	_scheduled_arrival_state = target_state

	if (target_state == "NPC_PATROLLING" or target_state == "NPC_TRAVELING") and not profile.patrol_waypoints.is_empty():
		_move_target_xz = profile.patrol_waypoints[_patrol_index % profile.patrol_waypoints.size()]
		_has_move_target = true
		_set_state(target_state)
		return

	var dest: Vector2 = profile.get_target_position(target_key)
	var cur := Vector2(global_position.x, global_position.z)
	if cur.distance_to(dest) > 0.65:
		_move_target_xz = dest
		_has_move_target = true
		_set_state("NPC_WALKING")
	else:
		_has_move_target = false
		_set_state(target_state)


func _on_hour_changed(hour: int, _day: int) -> void:
	evaluate_schedule(hour)


func _on_weather_changed(weather: String) -> void:
	var is_bad: bool = weather == "rain" or weather == "storm"
	if profile != null and profile.occupation == "Guard":
		is_bad = weather == "storm"
	_weather_override = is_bad
	if _weather_override:
		_apply_weather_shelter()
	elif _time_mgr != null:
		evaluate_schedule(_time_mgr.current_hour)


func _on_emergency_changed(active: bool) -> void:
	_emergency_override = active
	if _emergency_override:
		_apply_emergency_behavior()
	elif _time_mgr != null:
		evaluate_schedule(_time_mgr.current_hour)


func _apply_weather_shelter() -> void:
	if profile == null or is_escorting:
		return
	_move_target_xz = profile.home_pos
	_has_move_target = true
	_scheduled_arrival_state = "NPC_RESTING"
	_set_state("NPC_WALKING")


func _apply_emergency_behavior() -> void:
	if profile == null or is_escorting:
		return
	if profile.personality == "BRAVE" or profile.occupation == "Guard":
		_set_state("NPC_PATROLLING")
	else:
		_move_target_xz = profile.home_pos
		_has_move_target = true
		_scheduled_arrival_state = "NPC_RESTING"
		_set_state("NPC_FLEEING")


func _set_state(next_s: String) -> void:
	if behavior_state != next_s:
		behavior_state = next_s
		npc_state_changed.emit(npc_id, behavior_state)


func _build_npc_visual() -> void:
	_body_pivot = Node3D.new()
	add_child(_body_pivot)

	var cloak_mat := StandardMaterial3D.new()
	cloak_mat.albedo_color = cloak_color
	cloak_mat.roughness = 0.82

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color("#e8c8a8")
	skin_mat.roughness = 0.72

	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.28
	tm.height = 1.25
	torso.mesh = tm
	torso.material_override = cloak_mat
	torso.position = Vector3(0.0, 0.75, 0.0)
	_body_pivot.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.21
	hm.height = 0.42
	head.mesh = hm
	head.material_override = skin_mat
	head.position = Vector3(0.0, 1.56, 0.0)
	_body_pivot.add_child(head)

	_quest_beacon = MeshInstance3D.new()
	var bm := PrismMesh.new()
	bm.size = Vector3(0.22, 0.32, 0.22)
	_quest_beacon.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#ffd54f")
	bmat.emission_enabled = true
	bmat.emission = Color("#ffd54f")
	bmat.emission_energy_multiplier = 2.2
	_quest_beacon.material_override = bmat
	_quest_beacon.position = Vector3(0.0, 2.18, 0.0)
	_quest_beacon.visible = (npc_id == "elder_rowan" or npc_id == "scout_mara")
	_body_pivot.add_child(_quest_beacon)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.4
	col.shape = sph
	add_child(col)


func _process(delta: float) -> void:
	_clock += delta
	if _social_cd_timer > 0.0:
		_social_cd_timer = maxf(_social_cd_timer - delta, 0.0)

	# Distance-based AI culling for distant NPCs (keeps state updated without heavy visual bob/social scans)
	var dist_to_player: float = 0.0
	if _player_ref != null and is_instance_valid(_player_ref):
		dist_to_player = global_position.distance_to(_player_ref.global_position)
	var full_sim: bool = dist_to_player <= full_sim_radius

	if full_sim and _body_pivot != null:
		var bob_amp: float = 0.06 if behavior_state == "NPC_WORKING" else (0.01 if behavior_state == "NPC_SLEEPING" else 0.025)
		_body_pivot.position.y = sin(_clock * (5.5 if behavior_state == "NPC_WORKING" else 2.2)) * bob_amp
	if _quest_beacon != null and _quest_beacon.visible:
		_quest_beacon.rotation.y += delta * 1.6

	# Escort following (highest priority)
	if is_escorting and _escort_player != null and is_instance_valid(_escort_player):
		var cur_xz := Vector2(global_position.x, global_position.z)
		var dest_xz := Vector2(escort_destination.x, escort_destination.z)
		var player_xz := Vector2(_escort_player.global_position.x, _escort_player.global_position.z)
		if cur_xz.distance_to(dest_xz) <= 2.6:
			is_escorting = false
			prompt_text = "Talk to %s [E]" % npc_name
			_set_state("NPC_IDLE")
			escort_reached_destination.emit(npc_id)
			return
		if cur_xz.distance_to(player_xz) <= 12.0:
			var target_xz: Vector2 = dest_xz if player_xz.distance_to(dest_xz) < cur_xz.distance_to(dest_xz) + 3.0 else player_xz
			if cur_xz.distance_to(target_xz) > 1.8:
				_step_toward_xz(target_xz, escort_speed, delta)
		return

	# Schedule / Patrol / Travel / Flee movement
	if _has_move_target:
		if _patrol_pause > 0.0:
			_patrol_pause = maxf(_patrol_pause - delta, 0.0)
			return
		var spd: float = (profile.walk_speed if profile != null else 2.1) * (1.55 if behavior_state == "NPC_FLEEING" else 1.0)
		var cur_p := Vector2(global_position.x, global_position.z)
		if cur_p.distance_to(_move_target_xz) <= 0.45:
			if (behavior_state == "NPC_PATROLLING" or behavior_state == "NPC_TRAVELING") and profile != null and not profile.patrol_waypoints.is_empty():
				_patrol_index = (_patrol_index + 1) % profile.patrol_waypoints.size()
				_move_target_xz = profile.patrol_waypoints[_patrol_index]
				_patrol_pause = 2.5
			else:
				_has_move_target = false
				_set_state(_scheduled_arrival_state)
		else:
			_step_toward_xz(_move_target_xz, spd, delta)

	# Lightweight social interaction check when socializing in community area
	if full_sim and behavior_state == "NPC_SOCIALIZING" and _social_cd_timer <= 0.0:
		for n in get_tree().get_nodes_in_group("living_npc"):
			if n == self or not (n is QuestNPC):
				continue
			var other: QuestNPC = n as QuestNPC
			if global_position.distance_to(other.global_position) <= 4.5:
				_social_cd_timer = social_cooldown
				npc_social_interaction.emit(npc_id, other.npc_id)
				break


func _step_toward_xz(target_xz: Vector2, speed: float, delta: float) -> void:
	var cur := Vector2(global_position.x, global_position.z)
	var next_xz: Vector2 = cur.move_toward(target_xz, speed * delta)
	var move_d: Vector2 = next_xz - cur
	if move_d.length() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(move_d.x, move_d.y), clampf(delta * 8.0, 0.0, 1.0))
	var gy: float = float(_height_sampler.call(next_xz.x, next_xz.y)) if _height_sampler.is_valid() else global_position.y
	global_position = Vector3(next_xz.x, gy, next_xz.y)
