extends SceneTree

## ELYNDRA — Master QA Suite: 3D Glider Trails/Boost/States, 5 New Retargeted Mixamo Clips, and 3D AAA Loading Screen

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
	print("=== ELYNDRA Glider, Animations & 3D Loading Screen Master QA ===")

	var world_ps: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var world: Node3D = world_ps.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _step_physics(6)

	var player: PlayerController = world.get_node("Player") as PlayerController
	var trav: PlayerTraversalController = player.get_traversal_controller()
	var anim: PlayerAnimationController = player.get_animation_controller()

	# 1. Verify all 5 newly extracted Mixamo clips resolved on BOTH HERO_MALE and HERO_FEMALE
	for is_male in [true, false]:
		player.set_character(is_male)
		await _step_physics(3)
		var clips: Dictionary = anim.get_resolved_clips()
		var hname: String = "HERO_MALE" if is_male else "HERO_FEMALE"
		_assert(String(clips.get("climb_up", "")) == "mixamo/climbing_up_wall", "%s uses retargeted mixamo/climbing_up_wall" % hname)
		_assert(String(clips.get("climb_down", "")) == "mixamo/climbing_down_wall", "%s uses retargeted mixamo/climbing_down_wall" % hname)
		_assert(String(clips.get("climb_top", "")) == "mixamo/climbing_to_top", "%s uses retargeted mixamo/climbing_to_top" % hname)
		_assert(String(clips.get("swim_fwd", "")) == "mixamo/swimming_to_edge", "%s uses retargeted mixamo/swimming_to_edge" % hname)
		_assert(String(clips.get("special_pull", "")) == "mixamo/sumo_high_pull", "%s uses retargeted mixamo/sumo_high_pull" % hname)

	# 2. Verify 3D Glider trails, Shift boost, grounded prevention & glider states
	player.set_character(true)
	await _step_physics(3)
	var glider: AetherwingMantle = trav.get_glider_node()
	_assert(glider != null, "AetherwingMantle attached on hero")
	var tl: GPUParticles3D = glider.find_child("WingTrailLeft", true, false) as GPUParticles3D
	var tr: GPUParticles3D = glider.find_child("WingTrailRight", true, false) as GPUParticles3D
	_assert(tl != null and tr != null, "Dual wingtip GPUParticles3D trails present on 3D glider")
	_assert(not trav.try_toggle_glide(), "Grounded glider deployment strictly prevented")

	# Airborne deploy + boost test
	player.global_position = Vector3(-16.0, 9.5, 11.5)
	player.velocity = Vector3(2.0, -0.5, 0.0)
	await _step_physics(2)
	_assert(trav.try_toggle_glide() and trav.is_gliding(), "Airborne 3D glider deploys cleanly")
	_assert(trav.get_glider_substate() == "GLIDER_DEPLOY", "Initial glider substate is GLIDER_DEPLOY")

	# Enable boost via touch sprint steering straight ahead (+X)
	player.set_touch_sprint(true)
	player.set_touch_move(Vector2(1.0, 0.0))
	await _step_physics(48)
	_assert(trav.is_glide_boosting(), "Shift/Sprint boost activates while gliding")
	_assert(trav.get_glider_substate() in ["GLIDER_DESCEND", "GLIDER_TURN_LEFT", "GLIDER_TURN_RIGHT"], "Boosted glide reports active flight substate (%s)" % trav.get_glider_substate())
	_assert(tl.emitting and tr.emitting, "Wingtip particle trails emit during flight")
	var horiz_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	_assert(horiz_spd > trav.glide_forward_speed, "Glide boost exceeds normal glide speed (%.2f > %.2f)" % [horiz_spd, trav.glide_forward_speed])

	player.set_touch_sprint(false)
	player.set_touch_move(Vector2.ZERO)
	trav.stop_glide(true)
	await _step_physics(2)
	_assert(trav.get_glider_substate() == "GLIDER_LANDING", "Landing transitions cleanly to GLIDER_LANDING")
	_assert(not tl.emitting and not tr.emitting, "Wingtip particle trails stop cleanly on landing")

	world.queue_free()
	await _step_physics(2)

	# 3. Verify Redesigned 3D AAA Loading Screen
	var ls_ps: PackedScene = load("res://scenes/ui/loading_screen.tscn") as PackedScene
	var ls: LoadingScreen = ls_ps.instantiate() as LoadingScreen
	LoadingScreen.pending_target_path = ""
	root.add_child(ls)
	await _step_physics(2)
	var sv: SubViewport = ls.find_child("SanctuarySubViewport", true, false) as SubViewport
	_assert(sv != null, "LoadingScreen renders live 3D SanctuarySubViewport backdrop")
	ls._update_progress(0.55)
	_assert(ls._status_label.text == "Loading Animations..." and ls._pct_label.text == "55%", "LoadingScreen updates contextual status & percentage accurately")
	_assert(ls.start_threaded_load("res://scenes/ui/main_menu.tscn", "Title Screen"), "LoadingScreen starts real threaded ResourceLoader load")
	ls.queue_free()
	await _step_physics(2)

	print("=== Master QA Complete: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
