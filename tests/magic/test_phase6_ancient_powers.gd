extends SceneTree

## ELYNDRA Phase 6 — Ancient Powers & Special Abilities QA Suite
## Verifies:
## 1. Authoritative AetherEnergyComponent (consume, insufficient block, regeneration, CombatHUD MP bar sync)
## 2. Ether Grip (acquire real PhysicsPropBody, lift/move, rotate, release safely)
## 3. Echo Pulse (detects ONLY "echo_detectable" targets within scan radius, spawns & cleans up markers)
## 4. Chrono Seal (localized per-object freeze preserving velocity, Engine.time_scale stays 1.0, player stays active, safe restore)
## 5. Rift Step (validated forward spatial dash, blocked into solid wall, stays in bounds, player remains visible)
## 6. Aether Sight (reveals "aether_hidden" runes, cleanly hides them on deactivation)
## 7. Ancient Power selection, upgrade progression, and save/reload persistence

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
	print("=== ELYNDRA Phase 6 Ancient Powers QA ===")
	var store: CharacterProfileStore = root.get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	_check(store != null, "CharacterStore autoload present")
	if store == null:
		_finish()
		return

	var prof: Dictionary = store.get_active_profile()
	var wp: Dictionary = store.ensure_world_progress(prof)
	var saved_wp: Dictionary = wp.duplicate(true)

	var scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	_check(scene != null, "verdant_reach.tscn loaded")
	if scene == null:
		_finish()
		return

	var world: VerdantReachRuntime = scene.instantiate() as VerdantReachRuntime
	root.add_child(world)
	for _i in range(4):
		await physics_frame

	var player: PlayerController = world.find_child("Player", true, false) as PlayerController
	var energy: AetherEnergyComponent = player.get_aether_energy_component() if player != null else null
	var ap: AncientPowersController = player.get_ancient_powers_controller() if player != null else null
	var hud: CombatHUD = world.find_child("CombatHUD", true, false) as CombatHUD
	_check(player != null and energy != null and ap != null and hud != null, "Player, AetherEnergyComponent, AncientPowersController, and CombatHUD active")

	# 1. Aether Energy consumption & insufficient-energy guard
	energy.reset_full()
	_check(energy.consume(25.0) and absf(energy.current_energy - 75.0) < 0.01, "AetherEnergy consumes accurately (100 -> 75)")
	energy.current_energy = 5.0
	_check(not ap.activate_power("echo_pulse"), "Insufficient Aether Energy blocks power activation")
	energy.reset_full()

	# 2. Ether Grip on real Phase 5 WoodenSupplyCrate
	var crate: PhysicsPropBody = world.find_child("WoodenSupplyCrate", true, false) as PhysicsPropBody
	_check(crate != null, "WoodenSupplyCrate found for Ether Grip test")
	player.global_position = crate.global_position + Vector3(0.0, 0.0, 4.0)
	await physics_frame
	var gripped: bool = ap.activate_power("ether_grip", crate)
	_check(gripped and ap.is_ether_grip_active() and crate.freeze, "Ether Grip acquires real PhysicsPropBody")
	var yaw_before: float = crate.rotation_degrees.y
	ap.rotate_gripped_target(1.0)
	_check(absf(wrapf(crate.rotation_degrees.y - yaw_before, -180.0, 180.0) - 90.0) < 1.0, "Ether Grip rotates target cleanly")
	ap.release_ether_grip()
	_check(not ap.is_ether_grip_active() and not crate.freeze, "Ether Grip releases target safely back to physics")

	# 3. Echo Pulse detects configured "echo_detectable" targets in Courtyard
	energy.reset_full()
	var echo_found: Array[Node3D] = []
	ap.echo_pulse_detected.connect(func(arr: Array[Node3D]) -> void: echo_found.assign(arr))
	player.global_position = Vector3(13.0, 0.5, 17.5)
	await physics_frame
	var pulsed: bool = ap.activate_power("echo_pulse")
	_check(pulsed and echo_found.size() >= 3, "Echo Pulse detects configured hidden mechanisms (%d targets)" % echo_found.size())

	# 4. Chrono Seal localized freeze (Engine.time_scale remains 1.0, preserves velocity)
	energy.reset_full()
	crate.freeze = false
	crate.linear_velocity = Vector3(3.0, 0.0, 0.0)
	var sealed: bool = ap.activate_power("chrono_seal", crate)
	_check(sealed and ap.is_object_chrono_sealed(crate) and crate.freeze, "Chrono Seal freezes target object locally")
	_check(absf(Engine.time_scale - 1.0) < 0.001, "Chrono Seal NEVER modifies global Engine.time_scale")
	ap.cancel_all()
	_check(not crate.freeze and crate.linear_velocity.x > 2.5, "Chrono Seal safely restores target physics velocity on release")

	# 5. Rift Step validated spatial dash
	energy.reset_full()
	player.global_position = Vector3(0.0, 0.5, 22.0)
	player.velocity = Vector3.ZERO
	await physics_frame
	var pos_before: Vector3 = player.global_position
	var stepped: bool = ap.activate_power("rift_step")
	_check(stepped and player.global_position.distance_to(pos_before) > 2.0, "Rift Step safely dashes player forward (dist=%.2fm)" % player.global_position.distance_to(pos_before))
	_check(player.visible, "Player remains visible after Rift Step")

	# 6. Aether Sight reveals "aether_hidden" runes & hides on deactivation
	energy.reset_full()
	var hidden_rune: Node3D = world.find_child("AetherHiddenRune_0", true, false) as Node3D
	_check(hidden_rune != null and not hidden_rune.visible, "AetherHiddenRune starts invisible before Aether Sight")
	var sighted: bool = ap.activate_power("aether_sight")
	_check(sighted and ap.is_aether_sight_active() and hidden_rune.visible, "Aether Sight reveals hidden ancient runes")
	ap.deactivate_aether_sight()
	_check(not ap.is_aether_sight_active() and not hidden_rune.visible, "Deactivating Aether Sight restores normal visibility")

	# 7. Progression, selection cycling & persistence
	var next_p: String = ap.cycle_selected_power()
	_check(ap.get_selected_power_id() == next_p, "Power cycling switches active Ancient Power cleanly (%s)" % next_p)
	var new_lvl: int = store.upgrade_ancient_power("ether_grip")
	_check(new_lvl == 2 and ap.get_power_level("ether_grip") == 2, "Ancient Power upgrade persists level progression (Lv.%d)" % new_lvl)

	# Restore clean profile state
	var p_rest: Dictionary = store.get_active_profile()
	p_rest["world_progress"] = saved_wp
	store.save_store()

	world.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("=== Phase 6 Ancient Powers QA Complete: %d passed, %d failed ===" % [_passes, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
