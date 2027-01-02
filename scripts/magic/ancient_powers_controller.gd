class_name AncientPowersController
extends Node

## ELYNDRA Phase 6 — Modular Ancient Powers Controller (Child of PlayerController)
## Implements 5 original gameplay powers:
## 1. Ether Grip  — Remote Phase 5 physics manipulation (real PhysicsPropBody, collision-safe)
## 2. Echo Pulse  — Expanding environmental scan for "echo_detectable" targets
## 3. Chrono Seal — Localized per-object time suspension (never touches Engine.time_scale!)
## 4. Rift Step   — Collision- & boundary-validated short-range spatial dash
## 5. Aether Sight — Mystical perception revealing "aether_hidden" runes & secret pathways

signal power_selected_changed(power_id: String, data: AncientPowerData)
signal power_activated(power_id: String, target: Node)
signal power_deactivated(power_id: String)
signal power_cooldown_updated(power_id: String, remaining: float, total: float)
signal echo_pulse_detected(targets: Array[Node3D])

const POWER_ORDER := ["ether_grip", "echo_pulse", "chrono_seal", "rift_step", "aether_sight"]

var _player: PlayerController
var _visual_root: Node3D
var _energy: AetherEnergyComponent

var _catalog: Dictionary = {}
var _cooldowns: Dictionary = {}
var _selected_power_id: String = "ether_grip"

# Ether Grip state
var _grip_target: PhysicsPropBody = null
var _grip_distance: float = 4.2
var _grip_beam: MeshInstance3D = null
var _grip_aura: MeshInstance3D = null

# Echo Pulse state
var _echo_markers: Array[Node3D] = []
var _echo_timer: float = 0.0

# Chrono Seal state (localized per-object freeze)
var _chrono_entries: Array[Dictionary] = []

# Aether Sight state
var _aether_sight_active: bool = false
var _aether_sight_timer: float = 0.0
var _aether_overlay_layer: CanvasLayer = null
var _aether_overlay_rect: ColorRect = null


func _ready() -> void:
	_init_catalog()


func setup(player: PlayerController, visual_root: Node3D, energy_comp: AetherEnergyComponent) -> void:
	_player = player
	_visual_root = visual_root
	_energy = energy_comp
	if _catalog.is_empty():
		_init_catalog()
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("get_selected_ancient_power"):
		var saved_sel: String = str(store.get_selected_ancient_power())
		if _catalog.has(saved_sel) and is_power_unlocked(saved_sel):
			_selected_power_id = saved_sel
	power_selected_changed.emit(_selected_power_id, get_power_data(_selected_power_id))


func _init_catalog() -> void:
	_catalog = {
		"ether_grip": AncientPowerData.make_power(
			"ether_grip", "Ether Grip", "Telekinesis",
			"Lift, move, and rotate compatible physical objects from afar using cyan Aether streams.",
			12.0, 1.2, 12.0, 0.0, Color("#46ece0"), "cast_heavy"
		),
		"echo_pulse": AncientPowerData.make_power(
			"echo_pulse", "Echo Pulse", "Scan",
			"Emit an expanding Aether wave that highlights nearby hidden mechanisms and clues.",
			14.0, 4.0, 18.0, 6.0, Color("#7ae8dc"), "power_up"
		),
		"chrono_seal": AncientPowerData.make_power(
			"chrono_seal", "Chrono Seal", "Time",
			"Suspend a compatible object or mechanism in localized temporal stasis without freezing the world.",
			20.0, 5.0, 12.0, 5.0, Color("#5cb8ff"), "cast_fast"
		),
		"rift_step": AncientPowerData.make_power(
			"rift_step", "Rift Step", "Traversal",
			"Step through a short-range spatial rift across gaps while respecting solid obstacles.",
			18.0, 3.2, 6.5, 0.0, Color("#b07cff"), "cast_fast"
		),
		"aether_sight": AncientPowerData.make_power(
			"aether_sight", "Aether Sight", "Perception",
			"Attune your vision to perceive hidden ancient runes and concealed mystical pathways.",
			16.0, 4.5, 22.0, 10.0, Color("#9886ff"), "power_up"
		),
	}


func get_power_data(power_id: String) -> AncientPowerData:
	return _catalog.get(power_id, null) as AncientPowerData


func get_selected_power_id() -> String:
	return _selected_power_id


func is_power_unlocked(power_id: String) -> bool:
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("is_ancient_power_unlocked"):
		return bool(store.is_ancient_power_unlocked(power_id))
	return _catalog.has(power_id)


func get_power_level(power_id: String) -> int:
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("get_ancient_power_level"):
		return int(store.get_ancient_power_level(power_id))
	return 1


func get_cooldown_remaining(power_id: String) -> float:
	return float(_cooldowns.get(power_id, 0.0))


func select_power(power_id: String) -> bool:
	if not _catalog.has(power_id) or not is_power_unlocked(power_id):
		return false
	if _selected_power_id != power_id:
		if _grip_target != null:
			release_ether_grip()
		_selected_power_id = power_id
		var store: Node = get_node_or_null("/root/CharacterStore")
		if store != null and store.has_method("set_selected_ancient_power"):
			store.set_selected_ancient_power(power_id)
		power_selected_changed.emit(power_id, get_power_data(power_id))
	return true


func cycle_selected_power() -> String:
	var unlocked: Array[String] = []
	for pid in POWER_ORDER:
		if is_power_unlocked(pid):
			unlocked.append(pid)
	if unlocked.is_empty():
		return _selected_power_id
	var idx: int = unlocked.find(_selected_power_id)
	var next_id: String = unlocked[(idx + 1) % unlocked.size()]
	select_power(next_id)
	return next_id


func is_ether_grip_active() -> bool:
	return _grip_target != null and is_instance_valid(_grip_target)


func is_aether_sight_active() -> bool:
	return _aether_sight_active


func get_chrono_sealed_count() -> int:
	return _chrono_entries.size()


func is_object_chrono_sealed(node: Node) -> bool:
	for entry in _chrono_entries:
		if entry.get("node", null) == node:
			return true
	return false


func activate_selected_power() -> bool:
	return activate_power(_selected_power_id)


func activate_power(power_id: String, explicit_target: Node3D = null) -> bool:
	if _player == null or _is_player_dead():
		return false
	if not _catalog.has(power_id) or not is_power_unlocked(power_id):
		return false

	# Toggle off active stateful powers without re-charging energy
	if power_id == "ether_grip" and is_ether_grip_active():
		release_ether_grip()
		return true
	if power_id == "aether_sight" and _aether_sight_active:
		deactivate_aether_sight()
		return true

	if get_cooldown_remaining(power_id) > 0.0:
		return false

	var data: AncientPowerData = get_power_data(power_id)
	var lvl: int = get_power_level(power_id)
	var cost: float = data.get_scaled_cost(lvl)
	if _energy != null and not _energy.can_consume(cost):
		return false

	var success: bool = false
	var acquired_target: Node = null
	match power_id:
		"ether_grip":
			var tgt: PhysicsPropBody = explicit_target as PhysicsPropBody if (explicit_target is PhysicsPropBody) else (_find_physics_target(data.get_scaled_range(lvl)) as PhysicsPropBody)
			if tgt != null and _begin_ether_grip(tgt):
				success = true
				acquired_target = tgt
		"echo_pulse":
			var found: Array[Node3D] = _execute_echo_pulse(data.get_scaled_range(lvl), data.get_scaled_duration(lvl))
			success = true
			echo_pulse_detected.emit(found)
		"chrono_seal":
			var ctgt: Node3D = explicit_target if explicit_target != null else _find_physics_target(data.get_scaled_range(lvl))
			if ctgt != null and _apply_chrono_seal(ctgt, data.get_scaled_duration(lvl)):
				success = true
				acquired_target = ctgt
		"rift_step":
			success = _execute_rift_step(data.get_scaled_range(lvl))
		"aether_sight":
			_activate_aether_sight(data.get_scaled_duration(lvl))
			success = true

	if not success:
		return false

	if _energy != null:
		_energy.consume(cost)
	_cooldowns[power_id] = data.cooldown
	power_cooldown_updated.emit(power_id, data.cooldown, data.cooldown)
	if _player.get_animation_controller() != null and not data.anim_key.is_empty():
		_player.get_animation_controller().trigger_combat_action(data.anim_key, 0.36, 1.35)
	power_activated.emit(power_id, acquired_target)
	return true


func rotate_gripped_target(direction: float = 1.0) -> bool:
	if not is_ether_grip_active():
		return false
	if _grip_target.can_rotate:
		_grip_target.rotate_step(direction)
		return true
	return false


func adjust_grip_distance(delta_m: float) -> void:
	if is_ether_grip_active():
		var max_r: float = get_power_data("ether_grip").get_scaled_range(get_power_level("ether_grip"))
		_grip_distance = clampf(_grip_distance + delta_m, 2.2, max_r)


func release_ether_grip() -> void:
	if _grip_target != null and is_instance_valid(_grip_target):
		_grip_target.set_remote_held(false)
		_grip_target.linear_velocity = _grip_target.linear_velocity.limit_length(4.0)
	_grip_target = null
	if _grip_beam != null and is_instance_valid(_grip_beam):
		_grip_beam.queue_free()
		_grip_beam = null
	if _grip_aura != null and is_instance_valid(_grip_aura):
		_grip_aura.queue_free()
		_grip_aura = null
	power_deactivated.emit("ether_grip")


func deactivate_aether_sight() -> void:
	if not _aether_sight_active:
		return
	_aether_sight_active = false
	_aether_sight_timer = 0.0
	_set_aether_hidden_visibility(false)
	if _aether_overlay_rect != null and is_instance_valid(_aether_overlay_rect):
		_aether_overlay_rect.visible = false
	power_deactivated.emit("aether_sight")


func cancel_all() -> void:
	if is_ether_grip_active():
		release_ether_grip()
	if _aether_sight_active:
		deactivate_aether_sight()
	_clear_echo_markers()
	_release_all_chrono_seals()


func _exit_tree() -> void:
	cancel_all()


func _physics_process(delta: float) -> void:
	# 1. Cooldowns
	for pid in _cooldowns.keys():
		var rem: float = float(_cooldowns[pid])
		if rem > 0.0:
			rem = maxf(rem - delta, 0.0)
			_cooldowns[pid] = rem
			var data: AncientPowerData = get_power_data(String(pid))
			power_cooldown_updated.emit(String(pid), rem, data.cooldown if data != null else 1.0)

	# 2. Ether Grip smooth collision-safe positioning
	if is_ether_grip_active():
		if _player == null or _is_player_dead():
			release_ether_grip()
		else:
			_tick_ether_grip(delta)

	# 3. Echo Pulse temporary marker cleanup
	if _echo_timer > 0.0:
		_echo_timer = maxf(_echo_timer - delta, 0.0)
		if _echo_timer <= 0.0:
			_clear_echo_markers()

	# 4. Localized Chrono Seal timers
	if not _chrono_entries.is_empty():
		var remaining: Array[Dictionary] = []
		for entry in _chrono_entries:
			var t: float = float(entry["timer"]) - delta
			entry["timer"] = t
			if t <= 0.0:
				_restore_chrono_entry(entry)
			else:
				remaining.append(entry)
		_chrono_entries = remaining

	# 5. Aether Sight timer
	if _aether_sight_active:
		_aether_sight_timer = maxf(_aether_sight_timer - delta, 0.0)
		if _aether_sight_timer <= 0.0:
			deactivate_aether_sight()


# === SHARED TARGETING (RANGE + LINE OF SIGHT) ===
func _find_physics_target(max_range: float) -> Node3D:
	if _player == null or not _player.is_inside_tree():
		return null
	var fwd: Vector3 = _get_aim_dir()
	var origin: Vector3 = _player.global_position + Vector3(0.0, 1.15, 0.0)
	var best: Node3D = null
	var best_score: float = -1e+9

	for n in get_tree().get_nodes_in_group("physics_prop"):
		if not (n is PhysicsPropBody):
			continue
		var prop: PhysicsPropBody = n as PhysicsPropBody
		if prop.is_broken or prop.is_carried:
			continue
		var to_p: Vector3 = prop.global_position - origin
		var dist: float = to_p.length()
		if dist > max_range or dist < 0.4:
			continue
		var align: float = fwd.dot(to_p.normalized())
		if align < 0.25:
			continue
		if not _has_clear_los(origin, prop.global_position, [prop.get_rid()]):
			continue
		var score: float = align * 10.0 - dist * 0.45
		if score > best_score:
			best_score = score
			best = prop
	return best


func _has_clear_los(origin: Vector3, dest: Vector3, extra_exclude: Array[RID] = []) -> bool:
	if _player == null or _player.get_world_3d() == null:
		return true
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, dest, 1)
	var excl: Array[RID] = [_player.get_rid()]
	excl.append_array(extra_exclude)
	q.exclude = excl
	return space.intersect_ray(q).is_empty()


# === 1. ETHER GRIP ===
func _begin_ether_grip(prop: PhysicsPropBody) -> bool:
	if prop == null or prop.is_broken or prop.is_carried:
		return false
	if not prop.can_pickup and not prop.can_push_pull and not prop.can_rotate:
		return false
	_grip_target = prop
	_grip_distance = clampf(_player.global_position.distance_to(prop.global_position), 2.8, 7.5)
	_grip_target.set_remote_held(true)

	# Visual cyan energy beam + target aura
	_grip_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.04
	cyl.bottom_radius = 0.04
	cyl.height = 1.0
	_grip_beam.mesh = cyl
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#46ece0")
	bmat.emission_enabled = true
	bmat.emission = Color("#46ece0")
	bmat.emission_energy_multiplier = 2.2
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color.a = 0.72
	_grip_beam.material_override = bmat
	_player.get_parent().add_child(_grip_beam)

	_grip_aura = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.72
	sph.height = 1.44
	_grip_aura.mesh = sph
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.28, 0.92, 0.88, 0.22)
	amat.emission_enabled = true
	amat.emission = Color("#46ece0")
	amat.emission_energy_multiplier = 1.5
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grip_aura.material_override = amat
	_grip_target.add_child(_grip_aura)
	return true


func _tick_ether_grip(delta: float) -> void:
	var max_r: float = get_power_data("ether_grip").get_scaled_range(get_power_level("ether_grip"))
	var origin: Vector3 = _player.global_position + Vector3(0.0, 1.25, 0.0)
	var fwd: Vector3 = _get_aim_dir()
	var desired: Vector3 = origin + fwd * _grip_distance + Vector3(0.0, 0.35, 0.0)

	# Respect solid walls/terrain so object never clips through world geometry
	if _player.get_world_3d() != null:
		var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(origin, desired, 1)
		q.exclude = [_player.get_rid(), _grip_target.get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			desired = (hit["position"] as Vector3) - fwd * 0.65

	var mass_damp: float = clampf(9.0 / maxf(_grip_target.mass_kg * 0.08, 1.0), 3.0, 10.0)
	_grip_target.global_position = _grip_target.global_position.lerp(desired, clampf(mass_damp * delta, 0.0, 1.0))

	if _player.global_position.distance_to(_grip_target.global_position) > max_r + 2.5:
		release_ether_grip()
		return

	if _grip_beam != null and is_instance_valid(_grip_beam):
		var start_p: Vector3 = _player.global_position + Vector3(0.0, 1.25, 0.0)
		var end_p: Vector3 = _grip_target.global_position
		var dist: float = maxf(start_p.distance_to(end_p), 0.1)
		_grip_beam.global_position = (start_p + end_p) * 0.5
		_grip_beam.scale = Vector3(1.0, dist, 1.0)
		var dir: Vector3 = (end_p - start_p).normalized()
		if absf(dir.dot(Vector3.UP)) < 0.99:
			_grip_beam.look_at(end_p, Vector3.UP)
			_grip_beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)


# === 2. ECHO PULSE ===
func _execute_echo_pulse(scan_radius: float, reveal_dur: float) -> Array[Node3D]:
	_clear_echo_markers()
	var origin: Vector3 = _player.global_position
	var detected: Array[Node3D] = []

	# Expanding ring wave visual
	if _player.get_parent() != null:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.85
		tm.outer_radius = 1.0
		ring.mesh = tm
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.42, 0.95, 0.90, 0.72)
		rmat.emission_enabled = true
		rmat.emission = Color("#46ece0")
		rmat.emission_energy_multiplier = 2.4
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = rmat
		_player.get_parent().add_child(ring)
		ring.global_position = origin + Vector3(0.0, 0.35, 0.0)
		var tw: Tween = ring.create_tween()
		tw.set_parallel(true)
		tw.tween_property(ring, "scale", Vector3(scan_radius, 1.0, scan_radius), 1.0).set_ease(Tween.EASE_OUT)
		tw.tween_property(rmat, "albedo_color:a", 0.0, 1.0)
		tw.chain().tween_callback(ring.queue_free)

	# Detect ONLY configured "echo_detectable" nodes within scan_radius
	for n in get_tree().get_nodes_in_group("echo_detectable"):
		if not (n is Node3D):
			continue
		var n3: Node3D = n as Node3D
		if not n3.visible:
			continue
		if origin.distance_to(n3.global_position) <= scan_radius:
			detected.append(n3)
			var marker := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.32, 0.45, 0.32)
			marker.mesh = pm
			var mmat := StandardMaterial3D.new()
			mmat.albedo_color = Color("#ffe082")
			mmat.emission_enabled = true
			mmat.emission = Color("#46ece0")
			mmat.emission_energy_multiplier = 2.6
			marker.material_override = mmat
			marker.position = Vector3(0.0, 1.65, 0.0)
			n3.add_child(marker)
			_echo_markers.append(marker)

	_echo_timer = reveal_dur
	return detected


func _clear_echo_markers() -> void:
	for m in _echo_markers:
		if m != null and is_instance_valid(m):
			m.queue_free()
	_echo_markers.clear()
	_echo_timer = 0.0


# === 3. CHRONO SEAL (LOCALIZED TIME SUSPENSION) ===
func _apply_chrono_seal(target: Node3D, duration: float) -> bool:
	if target == null or not is_instance_valid(target) or is_object_chrono_sealed(target):
		return false
	if not (target is PhysicsPropBody):
		return false
	var prop: PhysicsPropBody = target as PhysicsPropBody
	if prop.is_carried or prop.is_broken:
		return false

	var entry := {
		"node": prop,
		"lin_vel": prop.linear_velocity,
		"ang_vel": prop.angular_velocity,
		"was_frozen": prop.freeze,
		"was_sleeping": prop.sleeping,
		"timer": duration,
		"aura": null,
	}
	prop.freeze = true
	prop.linear_velocity = Vector3.ZERO
	prop.angular_velocity = Vector3.ZERO

	var aura := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.78
	sph.height = 1.56
	aura.mesh = sph
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.32, 0.68, 1.0, 0.28)
	amat.emission_enabled = true
	amat.emission = Color("#5cb8ff")
	amat.emission_energy_multiplier = 2.2
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura.material_override = amat
	prop.add_child(aura)
	entry["aura"] = aura

	_chrono_entries.append(entry)
	return true


func _restore_chrono_entry(entry: Dictionary) -> void:
	var prop: PhysicsPropBody = entry.get("node", null) as PhysicsPropBody
	var aura: Node = entry.get("aura", null) as Node
	if aura != null and is_instance_valid(aura):
		aura.queue_free()
	if prop != null and is_instance_valid(prop) and not prop.is_carried:
		prop.freeze = bool(entry.get("was_frozen", false))
		prop.sleeping = bool(entry.get("was_sleeping", false))
		if not prop.freeze:
			prop.linear_velocity = (entry.get("lin_vel", Vector3.ZERO) as Vector3).limit_length(12.0)
			prop.angular_velocity = (entry.get("ang_vel", Vector3.ZERO) as Vector3).limit_length(8.0)
	power_deactivated.emit("chrono_seal")


func _release_all_chrono_seals() -> void:
	for entry in _chrono_entries:
		_restore_chrono_entry(entry)
	_chrono_entries.clear()


# === 4. RIFT STEP (COLLISION-VALIDATED SPATIAL DASH) ===
func _execute_rift_step(max_dist: float) -> bool:
	if _player == null or _player.get_world_3d() == null:
		return false
	var trav: PlayerTraversalController = _player.get_traversal_controller()
	if trav != null and (trav.is_climbing() or trav.is_ledge_hanging() or trav.is_mantling()):
		return false
	var inter: PlayerInteractionController = _player.get_interaction_controller()
	if inter != null and inter.is_busy():
		return false

	var dir: Vector3 = _get_aim_dir()
	dir.y = 0.0
	if dir.length() < 0.05:
		return false
	dir = dir.normalized()

	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var start_origin: Vector3 = _player.global_position + Vector3(0.0, 0.95, 0.0)
	var desired_end: Vector3 = start_origin + dir * max_dist

	# Check solid walls/obstacles along path
	var wall_q := PhysicsRayQueryParameters3D.create(start_origin, desired_end, 1)
	wall_q.exclude = [_player.get_rid()]
	var wall_hit: Dictionary = space.intersect_ray(wall_q)
	var safe_xz := Vector3(desired_end.x, _player.global_position.y, desired_end.z)
	if not wall_hit.is_empty():
		var hit_pos: Vector3 = wall_hit["position"] as Vector3
		var travel_d: float = maxf(start_origin.distance_to(hit_pos) - 0.65, 0.0)
		if travel_d < 0.6:
			return false
		safe_xz = _player.global_position + dir * travel_d

	# Clamp inside playable world boundaries [-45..+45]
	safe_xz.x = clampf(safe_xz.x, -45.0, 45.0)
	safe_xz.z = clampf(safe_xz.z, -45.0, 45.0)

	# Ground validation raycast at destination so player never teleports into void or inside floor
	var down_q := PhysicsRayQueryParameters3D.create(safe_xz + Vector3(0.0, 2.5, 0.0), safe_xz - Vector3(0.0, 4.5, 0.0), 1)
	down_q.exclude = [_player.get_rid()]
	var ground_hit: Dictionary = space.intersect_ray(down_q)
	if ground_hit.is_empty():
		return false
	var final_pos: Vector3 = (ground_hit["position"] as Vector3) + Vector3(0.0, 0.08, 0.0)

	# Headroom clearance check at destination
	var head_q := PhysicsRayQueryParameters3D.create(final_pos + Vector3(0.0, 0.25, 0.0), final_pos + Vector3(0.0, 1.70, 0.0), 1)
	head_q.exclude = [_player.get_rid()]
	if not space.intersect_ray(head_q).is_empty():
		return false

	_spawn_rift_burst(_player.global_position + Vector3(0.0, 0.9, 0.0))
	_player.global_position = final_pos
	_player.velocity = dir * 2.5
	_spawn_rift_burst(final_pos + Vector3(0.0, 0.9, 0.0))
	return true


func _spawn_rift_burst(pos: Vector3) -> void:
	if _player == null or _player.get_parent() == null:
		return
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	orb.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.70, 0.48, 1.0, 0.65)
	mat.emission_enabled = true
	mat.emission = Color("#b07cff")
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	orb.material_override = mat
	_player.get_parent().add_child(orb)
	orb.global_position = pos
	var tw: Tween = orb.create_tween()
	tw.set_parallel(true)
	tw.tween_property(orb, "scale", Vector3(2.0, 2.0, 2.0), 0.32)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.32)
	tw.chain().tween_callback(orb.queue_free)


# === 5. AETHER SIGHT (MYSTICAL PERCEPTION) ===
func _activate_aether_sight(duration: float) -> void:
	_aether_sight_active = true
	_aether_sight_timer = duration
	_set_aether_hidden_visibility(true)
	if _aether_overlay_layer == null and is_inside_tree():
		_aether_overlay_layer = CanvasLayer.new()
		_aether_overlay_layer.name = "AetherSightOverlay"
		_aether_overlay_layer.layer = 6
		add_child(_aether_overlay_layer)
		_aether_overlay_rect = ColorRect.new()
		_aether_overlay_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_aether_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_aether_overlay_rect.color = Color(0.18, 0.14, 0.42, 0.18)
		_aether_overlay_layer.add_child(_aether_overlay_rect)
	if _aether_overlay_rect != null:
		_aether_overlay_rect.visible = true


func _set_aether_hidden_visibility(show: bool) -> void:
	if not is_inside_tree():
		return
	for n in get_tree().get_nodes_in_group("aether_hidden"):
		if n is Node3D:
			(n as Node3D).visible = show


func _get_aim_dir() -> Vector3:
	if _visual_root != null and _visual_root.is_inside_tree():
		var f: Vector3 = _visual_root.global_basis.z
		f.y = 0.0
		if f.length() > 0.01:
			return f.normalized()
	return Vector3.FORWARD


func _is_player_dead() -> bool:
	if _player == null:
		return true
	var combat: PlayerCombatController = _player.get_combat_controller()
	return combat != null and combat.health != null and combat.health.is_dead
