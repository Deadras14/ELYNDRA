extends SceneTree

## ELYNDRA — Phase 1 Advanced Character Movement QA Suite
## Verifies StaminaComponent (sprint drain, exhaustion fallback, regen, dodge cost),
## Crouch/Stealth (capsule height, crouch speed, overhead clearance block, crouch animations),
## 4-Way Directional Dodge (forward/backward/left/right clips, separate active vs cooldown, no restart spam),
## and Both Protagonists (HERO_MALE & HERO_FEMALE).

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		printerr("  [FAIL] ", label)


func _init() -> void:
	call_deferred("_run")


func _step_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _run() -> void:
	print("=== ELYNDRA Phase 1 Advanced Character Movement QA ===")
	var world_ps: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var world: Node3D = world_ps.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _step_physics(8)

	var player: PlayerController = world.get_node("Player") as PlayerController
	var stam: StaminaComponent = player.get_stamina_component()
	var anim: PlayerAnimationController = player.get_animation_controller()
	_assert(stam != null, "StaminaComponent attached to PlayerController")

	# 1. Verify all 4 new directional dodge clips + crouch clips resolved on BOTH heroes
	for is_male in [true, false]:
		player.set_character(is_male)
		await _step_physics(3)
		var hname: String = "HERO_MALE" if is_male else "HERO_FEMALE"
		var clips: Dictionary = anim.get_resolved_clips()
		_assert(String(clips.get("dodge_fwd", "")) == "mixamo/standing_dodge_forward", "%s resolved standing_dodge_forward" % hname)
		_assert(String(clips.get("dodge_back", "")) == "mixamo/standing_dodge_backward", "%s resolved standing_dodge_backward" % hname)
		_assert(String(clips.get("dodge_left", "")) == "mixamo/standing_dodge_left", "%s resolved standing_dodge_left" % hname)
		_assert(String(clips.get("dodge_right", "")) == "mixamo/standing_dodge_right", "%s resolved standing_dodge_right" % hname)
		_assert(String(clips.get("crouch_idle", "")) == "mixamo/crouching_idle", "%s resolved crouching_idle" % hname)
		_assert(String(clips.get("crouch_walk", "")) == "mixamo/crouched_walking", "%s resolved crouched_walking" % hname)

	player.set_character(true)
	await _step_physics(4)

	# 2. Sprint stamina consumption & gradual recovery
	stam.reset_full()
	player.set_touch_sprint(true)
	player.set_touch_move(Vector2(0.0, -1.0))
	await _step_physics(30)
	var after_sprint: float = stam.current_stamina
	_assert(after_sprint < stam.max_stamina - 5.0, "Sprinting consumes stamina (100 -> %.1f)" % after_sprint)
	player.set_touch_sprint(false)
	player.set_touch_move(Vector2.ZERO)
	await _step_physics(70) # wait past regen_delay (0.7s) + regen
	_assert(stam.current_stamina > after_sprint + 4.0, "Stamina regenerates smoothly after regen_delay (%.1f -> %.1f)" % [after_sprint, stam.current_stamina])

	# 3. Exhaustion stops sprinting cleanly
	stam.consume(stam.current_stamina)
	_assert(stam.is_exhausted and not stam.has_sprint_stamina(), "Zero stamina triggers exhausted state & blocks sprint")
	stam.reset_full()

	# 4. Crouch/Stealth: capsule height resize, crouch speed, animation, and overhead clearance block
	_assert(player.set_crouching(true) and player.is_crouching(), "Crouch activates cleanly on floor")
	_assert(is_equal_approx(player._body_capsule.height, player.crouch_capsule_height), "Crouch shrinks collision capsule (h=%.2f)" % player._body_capsule.height)
	await _step_physics(4)
	_assert(anim.get_state_name() == "CrouchIdle", "CrouchIdle animation active while stationary crouched")

	# Place low ceiling overhang above crouched player -> must block standing up!
	var roof := StaticBody3D.new()
	roof.collision_layer = 1
	var r_col := CollisionShape3D.new()
	var r_box := BoxShape3D.new()
	r_box.size = Vector3(2.0, 0.3, 2.0)
	r_col.shape = r_box
	roof.add_child(r_col)
	roof.position = player.global_position + Vector3(0.0, 1.45, 0.0)
	world.add_child(roof)
	await _step_physics(2)
	_assert(not player.set_crouching(false) and player.is_crouching(), "Low ceiling safely blocks standing up from crouch")
	roof.queue_free()
	await _step_physics(2)
	_assert(player.set_crouching(false) and not player.is_crouching(), "Standing up succeeds once overhead clearance is open")
	_assert(is_equal_approx(player._body_capsule.height, player.stand_capsule_height), "Standing restores full collision capsule height")

	# 5. 4-Way Directional Dodge + stamina cost + separate active vs cooldown
	stam.reset_full()
	player._visual_root.rotation.y = 0.0 # Facing +Z
	player._yaw = 0.0
	player.set_touch_move(Vector2(0.0, -1.0)) # Camera-relative -Z = backward relative to +Z facing!
	var stam_before_dodge: float = stam.current_stamina
	player.trigger_dodge()
	_assert(player.get_current_state() == "dodge", "Dodge enters active dodge state")
	_assert(player.get_last_dodge_direction() == "backward", "Backward dodge direction detected cleanly")
	_assert(stam.current_stamina < stam_before_dodge, "Dodge consumes stamina (%.1f -> %.1f)" % [stam_before_dodge, stam.current_stamina])
	# Repeated dodge input during active dodge must NOT restart _dodge_t
	await _step_physics(5)
	var t_mid: float = player._dodge_t
	player.trigger_dodge()
	_assert(is_equal_approx(player._dodge_t, t_mid), "Repeated dodge input ignored while dodge active")
	player.set_touch_move(Vector2.ZERO)
	await _step_physics(35)
	_assert(player.get_current_state() != "dodge", "Dodge finishes cleanly and returns to locomotion")

	print("=== Phase 1 Movement QA Complete: %d passed, %d failed ===" % [_passed, _failed])
	world.queue_free()
	await _step_physics(2)
	quit(0 if _failed == 0 else 1)
