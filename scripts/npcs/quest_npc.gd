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
@export var model_path: String = ""
@export var model_scale: float = 1.0
@export var profile: NPCProfileData
@export var can_escort: bool = false
@export var escort_destination: Vector3 = Vector3(0.0, 0.0, -6.0)
@export var escort_speed: float = 3.2
@export var full_sim_radius: float = 26.0
@export var anim_cull_distance: float = 28.0
@export var lod_visibility_distance: float = 52.0
@export var social_cooldown: float = 16.0
@export var wander_radius: float = -1.0 # <0 auto-selects role-appropriate wander radius
@export var residence_locked: bool = false # True for Queen, King, and Royal Guards (blocks ordinary village wandering)

const WALK_SPEED_THRESHOLD: float = 0.12
const RUN_SPEED_THRESHOLD: float = 2.85

const NPC_ANIM_CLIPS: Array[String] = [
	"Idle", "Walking", "Running", "Talking", "Greeting",
	"Waving", "Pointing", "Sitting", "Standing", "Working", "Interacting",
	"Attack", "Death"
]
const NON_LOOPING_NPC_ANIMS: Array[String] = [
	"Greeting", "Waving", "Pointing", "Standing", "Interacting", "Attack", "Death"
]

var behavior_state: String = "NPC_IDLE"
var is_escorting: bool = false
var _escort_player: Node3D = null
var _player_ref: Node3D = null
var _time_mgr: WorldTimeManager = null
var _height_sampler: Callable
var _body_pivot: Node3D
var _model_instance: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _anim_tree: AnimationTree = null
var _anim_playback: AnimationNodeStateMachinePlayback = null
var _nav_agent: NavigationAgent3D = null
var _body_collider: StaticBody3D = null
var _quest_beacon: MeshInstance3D
var _clock: float = 0.0
var _current_anim: String = "Idle"
var _gesture_timer: float = 0.0
var _greet_cooldown: float = 0.0
var _last_nav_goal: Vector3 = Vector3(1e+6, 1e+6, 1e+6)
var _spawn_anchor_xz: Vector2 = Vector2.ZERO
var _wander_wait_timer: float = 0.0
var _current_horiz_speed: float = 0.0
var _prev_xz: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()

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
		if not profile.model_path.is_empty():
			model_path = profile.model_path
		if not is_equal_approx(profile.model_scale, 1.0):
			model_scale = profile.model_scale
	category = Category.INSPECTABLE
	interact_priority = 4
	prompt_text = "Talk to %s [E]" % npc_name
	super._ready()
	add_to_group("quest_npc")
	add_to_group("living_npc")
	_rng.randomize()
	_spawn_anchor_xz = Vector2(global_position.x, global_position.z)
	_prev_xz = _spawn_anchor_xz
	if wander_radius < 0.0:
		wander_radius = _default_wander_radius_for_role()
	_wander_wait_timer = _rng.randf_range(2.5, 5.5)
	_build_navigation()
	_build_npc_visual()
	_sync_animation_for_state(behavior_state)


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
		"category": profile.npc_category if profile != null else "Villager",
		"personality": profile.personality if profile != null else "FRIENDLY",
		"state": behavior_state,
		"target_xz": _move_target_xz,
		"shop_open": is_shop_open(),
		"relationship": store.get_npc_relationship_tier(npc_id) if store != null else "STRANGER",
		"model_loaded": _model_instance != null,
		"model_path": model_path,
		"has_skeleton": _skeleton != null,
		"bone_count": _skeleton.get_bone_count() if _skeleton != null else 0,
		"animation_count": _anim_player.get_animation_list().size() if _anim_player != null else 0,
		"has_animation_tree": _anim_tree != null,
		"has_nav_agent": _nav_agent != null,
		"current_anim": _current_anim,
		"horiz_speed": _current_horiz_speed,
		"wander_radius": wander_radius,
	}


func get_horizontal_speed() -> float:
	return _current_horiz_speed


func _default_wander_radius_for_role() -> float:
	if residence_locked:
		return 0.0
	var occ: String = profile.occupation if profile != null else "Quest Giver"
	match occ:
		"Villager":
			return 4.2
		"Farmer":
			return 3.2
		"Healer":
			return 1.6
		"Royal", "Queen", "King", "Royal Guard", "ROYAL_GUARD":
			return 0.0 # Strictly controlled by QueenResidenceController / RoyalGuardController
		"Merchant":
			return 0.9 # Stays right near shop counter, never wanders into forest
		"Blacksmith":
			return 1.2 # Stays inside blacksmith workshop near anvil/forge
		"Guard", "Traveler":
			return 0.0
		_:
			return 1.4


func _exit_tree() -> void:
	NPCDestinationReservationManager.release(npc_id)


func _pick_wander_destination() -> Vector2:
	var anchor: Vector2 = profile.work_pos if profile != null else _spawn_anchor_xz
	var cur := Vector2(global_position.x, global_position.z)
	for _attempt in range(6):
		var ang: float = _rng.randf_range(0.0, TAU)
		var r: float = _rng.randf_range(maxf(wander_radius * 0.4, 0.7), maxf(wander_radius, 0.9))
		var cand: Vector2 = anchor + Vector2(cos(ang) * r, sin(ang) * r)
		var reserved: Vector2 = NPCDestinationReservationManager.reserve_position(npc_id, cand)
		if not _is_segment_blocked_by_solid(cur, reserved):
			return reserved
	return NPCDestinationReservationManager.reserve_position(npc_id, anchor)


func get_shop_items() -> Array[Dictionary]:
	if profile == null or not is_shop_open():
		return []
	return profile.shop_inventory


func purchase_shop_item(item_id: String) -> Dictionary:
	if not is_shop_open() or profile == null:
		return {"ok": false, "reason": "shop_closed"}
	var target_item: Dictionary = {}
	for item in profile.shop_inventory:
		if str(item.get("id", "")) == item_id:
			target_item = item
			break
	if target_item.is_empty():
		return {"ok": false, "reason": "item_not_found"}
	var price: int = int(target_item.get("price", 0))
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store == null:
		return {"ok": false, "reason": "no_store"}
	var p: Dictionary = store.get_active_profile()
	if p.is_empty():
		return {"ok": false, "reason": "no_profile"}
	var gold: int = int(p.get("gold", 0))
	if gold < price:
		return {"ok": false, "reason": "insufficient_gold", "gold": gold, "price": price}
	p["gold"] = gold - price
	var inv: Array = p.get("inventory", []) as Array
	var stacked: bool = false
	for entry in inv:
		if entry is Dictionary and str((entry as Dictionary).get("id", "")) == item_id:
			(entry as Dictionary)["qty"] = int((entry as Dictionary).get("qty", 1)) + 1
			stacked = true
			break
	if not stacked:
		inv.append({
			"id": item_id,
			"name": str(target_item.get("name", item_id)),
			"qty": 1,
			"category": "consumable",
		})
	p["inventory"] = inv
	store.save_store()
	play_gesture("Interacting")
	return {"ok": true, "item_id": item_id, "remaining_gold": int(p["gold"])}


func play_gesture(anim_name: String, duration: float = 1.4) -> void:
	if _anim_player == null or not _anim_player.has_animation(StringName(anim_name)):
		return
	_gesture_timer = maxf(duration, 0.5)
	_travel_animation(anim_name)


func set_quest_beacon_visible(show: bool) -> void:
	if _quest_beacon != null:
		_quest_beacon.visible = show


func interact(player: Node) -> String:
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.record_npc_memory(npc_id, "first_greeting", 10)
	if player is Node3D:
		var p3: Vector3 = (player as Node3D).global_position
		var to_p := Vector2(p3.x - global_position.x, p3.z - global_position.z)
		if to_p.length() > 0.05:
			rotation.y = atan2(to_p.x, to_p.y)
	if not is_escorting:
		_set_state("NPC_TALKING")
		play_gesture("Greeting", 1.2)
	npc_talked.emit(npc_id, npc_name)
	var msg: String = "Speaking with %s" % npc_name
	activated.emit(player, msg)
	return msg


func evaluate_schedule(hour: int) -> void:
	if profile == null or is_escorting or residence_locked:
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
		var cur_xz := Vector2(global_position.x, global_position.z)
		var wp: Vector2 = profile.patrol_waypoints[_patrol_index % profile.patrol_waypoints.size()]
		if cur_xz.distance_to(wp) <= 0.55 and profile.patrol_waypoints.size() > 1:
			_patrol_index = (_patrol_index + 1) % profile.patrol_waypoints.size()
			wp = profile.patrol_waypoints[_patrol_index]
		_move_target_xz = wp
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
		_sync_animation_for_state(behavior_state)
		npc_state_changed.emit(npc_id, behavior_state)


func _build_navigation() -> void:
	_nav_agent = NavigationAgent3D.new()
	_nav_agent.name = "NavigationAgent3D"
	_nav_agent.path_desired_distance = 0.55
	_nav_agent.target_desired_distance = 0.65
	_nav_agent.radius = 0.42
	add_child(_nav_agent)


func _build_npc_visual() -> void:
	_body_pivot = Node3D.new()
	_body_pivot.name = "VisualPivot"
	add_child(_body_pivot)

	var loaded_3d: bool = _load_realistic_3d_model()
	if not loaded_3d:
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
	bm.size = Vector3(0.11, 0.17, 0.11)
	_quest_beacon.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.96, 0.84, 0.44, 0.82)
	bmat.emission_enabled = true
	bmat.emission = Color("#e8c864")
	bmat.emission_energy_multiplier = 0.95
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_quest_beacon.material_override = bmat
	_quest_beacon.position = Vector3(0.0, 2.22, 0.0)
	_quest_beacon.visible = (npc_id == "elder_rowan" or npc_id == "scout_mara")
	_body_pivot.add_child(_quest_beacon)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.4
	col.shape = sph
	add_child(col)

	# Solid physical body collider so player/props cannot ghost through NPCs
	_body_collider = StaticBody3D.new()
	_body_collider.name = "NPCBodyCollider"
	_body_collider.collision_layer = 1
	_body_collider.collision_mask = 0
	var bcol := CollisionShape3D.new()
	var bcap := CapsuleShape3D.new()
	bcap.radius = 0.34
	bcap.height = 1.72
	bcol.shape = bcap
	bcol.position = Vector3(0.0, 0.86, 0.0)
	_body_collider.add_child(bcol)
	add_child(_body_collider)


func _load_realistic_3d_model() -> bool:
	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		return false
	var ps: PackedScene = load(model_path) as PackedScene
	if ps == null:
		return false
	var inst: Node3D = ps.instantiate() as Node3D
	if inst == null:
		return false
	inst.name = "RealisticNPCModel"
	if not is_equal_approx(model_scale, 1.0):
		inst.scale = Vector3.ONE * model_scale
	_body_pivot.add_child(inst)
	_model_instance = inst
	# Ensure feet sit flush on ground for characters whose GLB pivot is centered (e.g. SK_Knight)
	var min_y: float = _compute_model_min_y(inst, Transform3D.IDENTITY)
	if is_finite(min_y) and absf(min_y) > 0.05:
		inst.position.y = -min_y

	_configure_npc_meshes_and_lod(inst)
	_skeleton = _find_skeleton(inst)
	_anim_player = _find_animation_player(inst)
	if _anim_player != null:
		_configure_animation_loops(_anim_player)
		_build_animation_tree(_anim_player)
	return true


func _configure_npc_meshes_and_lod(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = lod_visibility_distance
		mi.visibility_range_end_margin = 6.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for child in node.get_children():
		_configure_npc_meshes_and_lod(child)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null


func _compute_model_min_y(node: Node, parent_xform: Transform3D) -> float:
	var cur: Transform3D = parent_xform
	if node is Node3D:
		cur = parent_xform * (node as Node3D).transform
	var best: float = 1e+64
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var aabb: AABB = mi.mesh.get_aabb()
			for ix in [0.0, 1.0]:
				for iy in [0.0, 1.0]:
					for iz in [0.0, 1.0]:
						var pt: Vector3 = aabb.position + Vector3(aabb.size.x * ix, aabb.size.y * iy, aabb.size.z * iz)
						best = minf(best, (cur * pt).y)
	for c in node.get_children():
		best = minf(best, _compute_model_min_y(c, cur))
	return best


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null


func _configure_animation_loops(ap: AnimationPlayer) -> void:
	for aname in ap.get_animation_list():
		var anim: Animation = ap.get_animation(aname)
		if anim == null:
			continue
		var sname: String = String(aname)
		anim.loop_mode = Animation.LOOP_NONE if NON_LOOPING_NPC_ANIMS.has(sname) else Animation.LOOP_LINEAR


func _build_animation_tree(ap: AnimationPlayer) -> void:
	var sm := AnimationNodeStateMachine.new()
	var added_any: bool = false
	for clip in NPC_ANIM_CLIPS:
		if ap.has_animation(StringName(clip)):
			var node := AnimationNodeAnimation.new()
			node.animation = StringName(clip)
			sm.add_node(StringName(clip), node)
			added_any = true
	if not added_any:
		return
	var start_clip: String = "Idle" if ap.has_animation(&"Idle") else String(ap.get_animation_list()[0])
	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", StringName(start_clip), start_tr)

	_anim_tree = AnimationTree.new()
	_anim_tree.name = "NPCAnimationTree"
	_anim_tree.tree_root = sm
	add_child(_anim_tree)
	_anim_tree.anim_player = _anim_tree.get_path_to(ap)
	_anim_tree.active = true
	_anim_playback = _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if _anim_playback != null:
		_anim_playback.start(StringName(start_clip))
	_current_anim = start_clip


func _map_state_to_anim(st: String) -> String:
	match st:
		"NPC_WALKING", "NPC_WANDERING", "NPC_RETURNING_HOME", "NPC_PATROLLING", "NPC_TRAVELING", "NPC_ESCORTING":
			return "Walking"
		"NPC_FLEEING", "NPC_RUNNING":
			return "Running"
		"NPC_TALKING", "NPC_SOCIALIZING", "NPC_TRADING":
			return "Talking"
		"NPC_GREETING":
			return "Greeting"
		"NPC_WAVING":
			return "Waving"
		"NPC_POINTING":
			return "Pointing"
		"NPC_RESTING", "NPC_SLEEPING", "NPC_SITTING":
			return "Sitting"
		"NPC_STANDING":
			return "Standing"
		"NPC_WORKING":
			return "Working"
		"NPC_INTERACTING":
			return "Interacting"
		_:
			return "Idle"


func _sync_animation_to_velocity(horiz_speed: float) -> void:
	if _gesture_timer > 0.0:
		return
	var desired_clip: String = "Idle"
	if horiz_speed >= RUN_SPEED_THRESHOLD:
		desired_clip = "Running"
	elif horiz_speed > WALK_SPEED_THRESHOLD:
		desired_clip = "Walking"
	else:
		match behavior_state:
			"NPC_TALKING", "NPC_SOCIALIZING", "NPC_TRADING":
				desired_clip = "Talking"
			"NPC_WORKING":
				desired_clip = "Working"
			"NPC_INTERACTING":
				desired_clip = "Interacting"
			"NPC_RESTING", "NPC_SLEEPING", "NPC_SITTING":
				desired_clip = "Sitting"
			_:
				desired_clip = "Idle"

	if _anim_player != null:
		if desired_clip == "Walking":
			_anim_player.speed_scale = clampf(horiz_speed / 2.0, 0.72, 1.35)
		elif desired_clip == "Running":
			_anim_player.speed_scale = clampf(horiz_speed / 3.4, 0.85, 1.35)
		else:
			_anim_player.speed_scale = 1.0

	if desired_clip != _current_anim:
		_travel_animation(desired_clip)


func _sync_animation_for_state(st: String) -> void:
	if _gesture_timer > 0.0:
		return
	_travel_animation(_map_state_to_anim(st))


func _travel_animation(clip_name: String) -> void:
	if _anim_player == null or not _anim_player.has_animation(StringName(clip_name)):
		return
	_current_anim = clip_name
	if _anim_playback != null and _anim_tree != null and _anim_tree.active:
		_anim_playback.travel(StringName(clip_name))
	elif _anim_player.current_animation != clip_name:
		_anim_player.play(StringName(clip_name), 0.18)


func _process(delta: float) -> void:
	_clock += delta
	if _social_cd_timer > 0.0:
		_social_cd_timer = maxf(_social_cd_timer - delta, 0.0)
	if _greet_cooldown > 0.0:
		_greet_cooldown = maxf(_greet_cooldown - delta, 0.0)
	if _gesture_timer > 0.0:
		_gesture_timer = maxf(_gesture_timer - delta, 0.0)
		if _gesture_timer <= 0.0:
			_sync_animation_for_state(behavior_state)

	# Distance-based AI & AnimationTree culling for mobile Android/iOS performance
	var dist_to_player: float = 0.0
	if _player_ref != null and is_instance_valid(_player_ref):
		dist_to_player = global_position.distance_to(_player_ref.global_position)
	var full_sim: bool = dist_to_player <= full_sim_radius
	if _anim_tree != null:
		var should_anim: bool = dist_to_player <= anim_cull_distance
		if _anim_tree.active != should_anim:
			_anim_tree.active = should_anim

	# Friendly approach reaction (wave/greet when player walks close)
	if full_sim and _player_ref != null and is_instance_valid(_player_ref) and _greet_cooldown <= 0.0 and dist_to_player <= 4.8 and (behavior_state == "NPC_IDLE" or behavior_state == "NPC_TRADING"):
		_greet_cooldown = 22.0
		play_gesture("Waving" if (profile != null and profile.personality == "FRIENDLY") else "Greeting", 1.3)

	# Only apply synthetic bob if using fallback capsule; realistic 3D models animate via Skeleton3D
	if full_sim and _body_pivot != null and _model_instance == null:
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

	# Schedule / Patrol / Travel / Wander / Return-Home / Flee movement
	var prev_pos_xz := Vector2(global_position.x, global_position.z)
	if _has_move_target:
		if _patrol_pause > 0.0:
			_patrol_pause = maxf(_patrol_pause - delta, 0.0)
		else:
			var spd: float = (profile.walk_speed if profile != null else 2.1) * (1.55 if (behavior_state == "NPC_FLEEING" or behavior_state == "NPC_RUNNING") else 1.0)
			var cur_p := Vector2(global_position.x, global_position.z)
			if cur_p.distance_to(_move_target_xz) <= 0.45:
				if (behavior_state == "NPC_PATROLLING" or behavior_state == "NPC_TRAVELING") and profile != null and not profile.patrol_waypoints.is_empty():
					_patrol_index = (_patrol_index + 1) % profile.patrol_waypoints.size()
					_move_target_xz = profile.patrol_waypoints[_patrol_index]
					_patrol_pause = 2.5
				elif behavior_state == "NPC_WANDERING":
					_has_move_target = false
					_wander_wait_timer = _rng.randf_range(3.5, 6.5)
					_set_state("NPC_WAITING")
				else:
					_has_move_target = false
					_set_state(_scheduled_arrival_state)
			else:
				_step_toward_xz(_move_target_xz, spd, delta)
	elif not residence_locked and wander_radius > 0.5 and (behavior_state == "NPC_IDLE" or behavior_state == "NPC_WAITING"):
		_wander_wait_timer = maxf(_wander_wait_timer - delta, 0.0)
		if _wander_wait_timer <= 0.0:
			_move_target_xz = _pick_wander_destination()
			_has_move_target = true
			_scheduled_arrival_state = "NPC_IDLE"
			_set_state("NPC_WANDERING")

	# Velocity-synchronized animation (prevents walking-in-place and idle-sliding)
	var new_pos_xz := Vector2(global_position.x, global_position.z)
	_current_horiz_speed = new_pos_xz.distance_to(prev_pos_xz) / maxf(delta, 0.001)
	_prev_xz = new_pos_xz
	_sync_animation_to_velocity(_current_horiz_speed)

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
	var steer_xz: Vector2 = target_xz
	if _nav_agent != null and is_inside_tree():
		var map_rid: RID = _nav_agent.get_navigation_map()
		if map_rid.is_valid() and NavigationServer3D.map_get_iteration_id(map_rid) > 0:
			var goal_y: float = float(_height_sampler.call(target_xz.x, target_xz.y)) if _height_sampler.is_valid() else global_position.y
			var goal_3d := Vector3(target_xz.x, goal_y, target_xz.y)
			if _last_nav_goal.distance_squared_to(goal_3d) > 0.25:
				_last_nav_goal = goal_3d
				_nav_agent.target_position = goal_3d
			if not _nav_agent.is_navigation_finished():
				var next_pt: Vector3 = _nav_agent.get_next_path_position()
				steer_xz = Vector2(next_pt.x, next_pt.z)
	var next_xz: Vector2 = cur.move_toward(steer_xz, speed * delta)
	# Soft NPC-to-NPC collision avoidance to prevent overcrowding & bumping
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("living_npc"):
			if n == self or not (n is Node3D):
				continue
			var other_p: Vector3 = (n as Node3D).global_position
			var diff := Vector2(next_xz.x - other_p.x, next_xz.y - other_p.z)
			var dist: float = diff.length()
			if dist > 0.001 and dist < 1.15:
				next_xz += diff.normalized() * (1.15 - dist) * 0.35

	# Solid obstacle collision check: NPCs must NEVER pass through walls, buildings, rocks, or trees like ghosts
	var step_vec: Vector2 = next_xz - cur
	var step_len: float = step_vec.length()
	if step_len > 0.0005:
		var dir2: Vector2 = step_vec / step_len
		var look_dist: float = maxf(step_len + 0.58, 0.72)
		if _is_segment_blocked_by_solid(cur, cur + dir2 * look_dist):
			# Attempt smooth tangent detour around the solid obstacle
			var found_detour: bool = false
			for ang_deg in [50.0, -50.0, 88.0, -88.0]:
				var alt_dir: Vector2 = dir2.rotated(deg_to_rad(ang_deg))
				if not _is_segment_blocked_by_solid(cur, cur + alt_dir * look_dist):
					next_xz = cur + alt_dir * step_len
					found_detour = true
					break
			if not found_detour:
				# Completely blocked by solid obstacle — stop cleanly rather than ghosting through
				if behavior_state == "NPC_WANDERING":
					_has_move_target = false
					_wander_wait_timer = 1.6
					_set_state("NPC_WAITING")
				return

	var move_d: Vector2 = next_xz - cur
	if move_d.length() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(move_d.x, move_d.y), clampf(delta * 8.0, 0.0, 1.0))
	var gy: float = float(_height_sampler.call(next_xz.x, next_xz.y)) if _height_sampler.is_valid() else global_position.y
	global_position = Vector3(next_xz.x, gy, next_xz.y)


func _is_segment_blocked_by_solid(from_xz: Vector2, to_xz: Vector2) -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return false
	var excludes: Array[RID] = [get_rid()]
	if _body_collider != null and is_instance_valid(_body_collider):
		excludes.append(_body_collider.get_rid())
	if _player_ref != null and is_instance_valid(_player_ref) and _player_ref is CollisionObject3D:
		excludes.append((_player_ref as CollisionObject3D).get_rid())
	var y_base: float = global_position.y
	for h_off in [0.50, 1.15]:
		var p_from := Vector3(from_xz.x, y_base + h_off, from_xz.y)
		var p_to := Vector3(to_xz.x, y_base + h_off, to_xz.y)
		if p_from.distance_squared_to(p_to) < 0.0004:
			continue
		var q := PhysicsRayQueryParameters3D.create(p_from, p_to, 1, excludes)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			var col_obj: Object = hit.get("collider", null)
			if col_obj != null and col_obj is Node and (col_obj as Node).name == "TerrainCollision":
				continue
			return true
	return false
