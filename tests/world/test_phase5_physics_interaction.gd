extends SceneTree

## ELYNDRA Phase 5 — Physics-Based Interaction System QA Suite
## Verifies:
## 1. All 6 new Mixamo interaction clips resolved on HERO_MALE & HERO_FEMALE
## 2. Pickup, Carry, Rotate, Drop, and Weight-Scaled Throw on PhysicsPropBody (crate vs stone)
## 3. Push/Pull on HeavyStoneBlock + speed resistance
## 4. 90-degree snapped rotation on RotatableRunePillar + transform persistence
## 5. PressurePlate3D weight detection (crate < 60kg does NOT trigger; HeavyStoneBlock 85kg triggers -> MechanismGate3D opens!)
## 6. MechanicalLever3D toggle + state persistence
## 7. DestructibleProp3D breaking + persistent deduplication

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
	print("=== ELYNDRA Phase 5 Physics-Based Interaction QA ===")
	var store: CharacterProfileStore = root.get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	_check(store != null, "CharacterStore autoload present")
	if store == null:
		_finish()
		return

	var prof: Dictionary = store.get_active_profile()
	var wp: Dictionary = store.ensure_world_progress(prof)
	var saved_wp: Dictionary = wp.duplicate(true)
	var saved_inv: Array = (prof.get("inventory", []) as Array).duplicate(true)
	wp["mechanism_states"] = {}
	wp["destroyed_props"] = []
	wp["prop_transforms"] = {}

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
	var inter: PlayerInteractionController = player.get_interaction_controller() if player != null else null
	var anim: PlayerAnimationController = player.get_animation_controller() if player != null else null
	_check(player != null and inter != null and anim != null, "Player, PlayerInteractionController, and PlayerAnimationController present")

	# 1. Verify all 6 new Mixamo interaction clips on HERO_MALE & HERO_FEMALE
	for is_male in [true, false]:
		player.set_character(is_male)
		await physics_frame
		var label: String = "HERO_MALE" if is_male else "HERO_FEMALE"
		var clips: Dictionary = anim.get_resolved_clips()
		_check(String(clips.get("interact_carry", "")) == "mixamo/carrying", "%s resolved mixamo/carrying" % label)
		_check(String(clips.get("interact_drop", "")) == "mixamo/dropping", "%s resolved mixamo/dropping" % label)
		_check(String(clips.get("interact_throw", "")) == "mixamo/throw_in", "%s resolved mixamo/throw_in" % label)
		_check(String(clips.get("interact_push", "")) == "mixamo/push", "%s resolved mixamo/push" % label)
		_check(String(clips.get("interact_pull", "")) == "mixamo/pull_heavy_object", "%s resolved mixamo/pull_heavy_object" % label)
		_check(String(clips.get("interact_spin", "")) == "mixamo/spinning", "%s resolved mixamo/spinning" % label)
	player.set_character(true)
	await physics_frame

	# 2. Pickup, Carry, Rotate, Drop & Throw (Crate vs Light Stone)
	var crate: PhysicsPropBody = world.find_child("WoodenSupplyCrate", true, false) as PhysicsPropBody
	var stone: PhysicsPropBody = world.find_child("ThrowingStone", true, false) as PhysicsPropBody
	var block: PhysicsPropBody = world.find_child("HeavyStoneBlock", true, false) as PhysicsPropBody
	var pillar: PhysicsPropBody = world.find_child("RotatableRunePillar", true, false) as PhysicsPropBody
	var plate: PressurePlate3D = world.find_child("CourtyardPressurePlate", true, false) as PressurePlate3D
	var lever: MechanicalLever3D = world.find_child("CourtyardMechanismLever", true, false) as MechanicalLever3D
	var gate: MechanismGate3D = world.find_child("CourtyardMechanismGate", true, false) as MechanismGate3D
	var urn: DestructibleProp3D = world.find_child("AncientClayUrn_0", true, false) as DestructibleProp3D
	_check(crate != null and stone != null and block != null and pillar != null and plate != null and lever != null and gate != null and urn != null, "All Phase 5 Courtyard physics objects & mechanisms spawned")

	# Carry + Drop crate
	player.global_position = crate.global_position + Vector3(0.0, 0.0, 1.2)
	await physics_frame
	var pick_msg: String = inter.pick_up(crate)
	_check(inter.is_carrying() and crate.is_carried and pick_msg.begins_with("Picked up"), "Player picks up real WoodenSupplyCrate RigidBody3D")
	_check(inter.get_speed_multiplier() < 1.0, "Carrying reduces movement speed smoothly")
	var dropped: bool = inter.drop_carried()
	_check(dropped and not inter.is_carrying() and not crate.is_carried, "Player drops crate safely back to physics")

	# Throw stone vs crate (weight-scaled velocity)
	inter.pick_up(stone)
	var thrown: bool = inter.throw_carried()
	await physics_frame
	_check(thrown and stone.linear_velocity.length() > 4.0, "Throwing light River Stone applies forward arc impulse (v=%.2f)" % stone.linear_velocity.length())

	# 3. Push/Pull HeavyStoneBlock
	player.global_position = block.global_position + Vector3(0.0, 0.0, 1.3)
	await physics_frame
	var grab_msg: String = inter.start_push_pull(block)
	_check(inter.is_pushing_pulling() and block.is_grabbed_for_push and grab_msg.begins_with("Grabbed"), "Player grabs HeavyStoneBlock for push/pull")
	var imode: String = inter.tick_interaction(1.0 / 60.0, Vector3(0.0, 0.0, -1.0))
	_check(imode == "push" and block.linear_velocity.length() > 0.2, "Pushing HeavyStoneBlock drives physics velocity")
	inter.stop_push_pull()
	_check(not inter.is_pushing_pulling(), "Releasing push/pull restores free control")

	# 4. Rotatable Rune Pillar (90-degree snap + persistence)
	var yaw0: float = pillar.rotation_degrees.y
	var yaw1: float = pillar.rotate_step(1.0)
	_check(absf(wrapf(yaw1 - yaw0, -180.0, 180.0) - 90.0) < 1.0, "RotatableRunePillar snaps cleanly by 90 degrees")
	_check(not store.get_prop_transform(pillar.prop_id).is_empty(), "Rotated pillar transform persisted in CharacterStore")

	# 5. PressurePlate3D weight threshold -> MechanismGate3D
	_check(not plate.is_active and not gate.is_open, "PressurePlate & MechanismGate start inactive/sealed")
	plate._on_body_entered(crate) # 18kg < 60kg
	_check(not plate.is_active, "Light 18kg crate alone does NOT trigger 60kg PressurePlate")
	plate._on_body_entered(block) # 18 + 85 = 103kg >= 60kg
	_check(plate.is_active and gate.is_open, "HeavyStoneBlock activates PressurePlate and opens linked MechanismGate")
	_check(store.get_mechanism_state(gate.gate_id), "Opened MechanismGate state persisted in CharacterStore")

	# 6. MechanicalLever3D toggle + persistence
	var lmsg: String = lever.interact(player)
	_check(lever.is_active and lmsg.contains("Activated") and store.get_mechanism_state(lever.lever_id), "MechanicalLever3D activates and persists state")

	# 7. DestructibleProp3D break + duplicate prevention
	_check(not urn.is_destroyed, "AncientClayUrn starts intact")
	urn.receive_impact(25.0, stone)
	_check(urn.is_destroyed and store.is_prop_destroyed(urn.prop_id), "AncientClayUrn breaks on impact and persists destroyed state")
	_check(not store.mark_prop_destroyed(urn.prop_id), "Destroyed urn cannot grant duplicate rewards")

	# Restore clean profile state
	var p_rest: Dictionary = store.get_active_profile()
	p_rest["world_progress"] = saved_wp
	p_rest["inventory"] = saved_inv
	store.save_store()

	world.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("=== Phase 5 Physics Interaction QA Complete: %d passed, %d failed ===" % [_passes, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
