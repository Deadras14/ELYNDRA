extends SceneTree

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: %s" % msg)
	else:
		print("FAIL: %s" % msg)
		_failures.append(msg)


func _step(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _run_all() -> void:
	print("=== ELYNDRA Male Hero Character Selection QA ===")

	var scene: PackedScene = load("res://scenes/ui/character_select.tscn") as PackedScene
	_check(scene != null, "character_select.tscn loads cleanly")
	var cs: CharacterSelectScene = scene.instantiate() as CharacterSelectScene
	root.add_child(cs)
	await _step(5)

	var male_ctrl: MaleHeroSelectionController = cs.get_male_selection_controller()
	var female_ctrl: FemaleHeroSelectionController = cs.get_female_selection_controller()
	var male_vfx: MaleHeroSelectionVFX = cs.get_male_selection_vfx()
	var cam: Camera3D = cs.get_node_or_null("CharacterStageCamera") as Camera3D
	_check(male_ctrl != null and female_ctrl != null and male_vfx != null, "Independent MaleHeroSelectionController, FemaleHeroSelectionController, and MALE_HERO_SELECTION_VFX exist")
	_check(cam != null and cam.current, "CharacterStageCamera is active")

	# 1. Select Male Hero explicitly
	cs._preview_hero_model(true, "Classic", true)
	await _step(4)
	_check(male_ctrl.is_active() and not female_ctrl.is_active(), "Male Hero activates MaleHeroSelectionController and keeps FemaleHeroSelectionController inactive")
	_check(male_vfx.is_vfx_active() and male_vfx.visible, "MALE_HERO_SELECTION_VFX active when Male Hero selected")

	# Verify all 8 required male animations exist
	var avail: PackedStringArray = male_ctrl.get_available_animations()
	var all_8: bool = true
	for req in MaleHeroSelectionController.REQUIRED_ANIMS:
		if not avail.has(req):
			all_8 = false
			print("  MISSING MALE ANIM: %s" % req)
	_check(all_8 and avail.size() == 8, "All 8 required Male Hero selection animations present (%d/8)" % avail.size())

	# Verify intro plays MALE_SELECT_WEAPON_READY
	_check(male_ctrl.get_current_animation() == "MALE_SELECT_WEAPON_READY", "Male selection intro plays MALE_SELECT_WEAPON_READY")

	# Verify Dragon Sword & sword particles attached
	var pivot: Node3D = cs.get_node_or_null("HeroPreviewPivot") as Node3D
	var model: Node3D = pivot.get_node_or_null("PreviewHeroModel") as Node3D if pivot != null else null
	var sword: Node = model.find_child("EquippedDragonSword", true, false) if model != null else null
	var sword_vfx: Node = sword.get_node_or_null("MaleSwordMagicParticles") if sword != null else null
	_check(sword != null and sword_vfx != null, "Dragon Sword and MaleSwordMagicParticles attached to male RightHand")

	# Verify all 8 states play smoothly without X/Z drift or restarting every frame
	var all_play_ok: bool = true
	for anim_name in MaleHeroSelectionController.REQUIRED_ANIMS:
		if not male_ctrl.play_state(anim_name, 0.15):
			all_play_ok = false
		await _step(3)
		if model != null and (absf(model.position.x) > 0.001 or absf(model.position.z) > 0.001):
			all_play_ok = false
	_check(all_play_ok, "All 8 Male Hero animations play cleanly with zero X/Z drift")

	# Verify calling play_state with same animation does not restart playback position
	male_ctrl.play_state("MALE_SELECT_IDLE", 0.0)
	await _step(8)
	var ap: AnimationPlayer = male_ctrl.get_animation_player()
	var pos_before: float = ap.current_animation_position if ap != null else 0.0
	male_ctrl.play_state("MALE_SELECT_IDLE", 0.2)
	var pos_after: float = ap.current_animation_position if ap != null else 0.0
	_check(pos_before > 0.0 and pos_after >= pos_before, "MALE_SELECT_IDLE does not restart when already playing")

	# 2. Switch repeatedly between Male and Female (3 full cycles)
	var separation_ok: bool = true
	for _cycle in range(3):
		cs._preview_hero_model(false, "Classic", true)
		await _step(3)
		if male_ctrl.is_active() or not female_ctrl.is_active() or male_vfx.is_vfx_active():
			separation_ok = false
		cs._preview_hero_model(true, "Classic", true)
		await _step(3)
		if not male_ctrl.is_active() or female_ctrl.is_active() or not male_vfx.is_vfx_active():
			separation_ok = false
	_check(separation_ok, "Repeated Male <-> Female switching preserves strict animation and VFX separation")

	# 3. Verify Character Creation UI still opens and switches cleanly
	cs._open_create_mode()
	await _step(2)
	_check(male_ctrl.is_active() and male_vfx.is_vfx_active(), "Character Creation opens with Male Hero preview & MALE_HERO_SELECTION_VFX")
	cs._close_create_mode()
	await _step(2)

	cs.queue_free()
	await _step(2)

	print("\nMALE_HERO_SELECTION_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)
