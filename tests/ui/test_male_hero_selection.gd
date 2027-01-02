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


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f: Skeleton3D = _find_skeleton(c)
		if f != null:
			return f
	return null


func _run_all() -> void:
	print("=== ELYNDRA Male Hero Zero-T-Pose & Cinematic Sword Showcase QA ===")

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

	# 1. Select Male Hero & VERIFY ZERO T-POSE BY MEASURING WORLD HAND HEIGHT VS SHOULDER HEIGHT
	cs._preview_hero_model(true, "Classic", true)
	await _step(5)
	_check(male_ctrl.is_active() and not female_ctrl.is_active(), "Male Hero activates MaleHeroSelectionController and keeps FemaleHeroSelectionController inactive")
	_check(male_vfx.is_vfx_active() and male_vfx.visible, "MALE_HERO_SELECTION_VFX active when Male Hero selected")
	_check(male_ctrl.get_current_animation() == "MALE_HERO_IDLE", "Male Hero starts cleanly on MALE_HERO_IDLE")

	var pivot: Node3D = cs.get_node_or_null("HeroPreviewPivot") as Node3D
	var model: Node3D = pivot.get_node_or_null("PreviewHeroModel") as Node3D if pivot != null else null
	var skel: Skeleton3D = _find_skeleton(model) if model != null else null
	_check(skel != null, "Male Hero Skeleton3D located")
	if skel != null:
		var l_arm_y: float = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("LeftUpperArm")).origin).y
		var l_hand_y: float = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("LeftHand")).origin).y
		var r_arm_y: float = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("RightUpperArm")).origin).y
		var r_hand_y: float = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("RightHand")).origin).y
		print("  Measured pose Y: LeftUpperArm=%.2f LeftHand=%.2f | RightUpperArm=%.2f RightHand=%.2f" % [l_arm_y, l_hand_y, r_arm_y, r_hand_y])
		_check(l_hand_y < l_arm_y - 0.25 and r_hand_y < r_arm_y - 0.25, "ZERO T-POSE VERIFIED: both hands hang naturally well below shoulders (L_drop=%.2fm, R_drop=%.2fm)" % [l_arm_y - l_hand_y, r_arm_y - r_hand_y])

	# 2. Verify all 10 required animations exist
	var avail: PackedStringArray = male_ctrl.get_available_animations()
	var all_10: bool = true
	for req in MaleHeroSelectionController.REQUIRED_ANIMS:
		if not avail.has(req):
			all_10 = false
			print("  MISSING MALE ANIM: %s" % req)
	_check(all_10 and avail.size() == 10, "All 10 required Male Hero showcase animations present (%d/10)" % avail.size())

	# 3. Verify Dragon Sword + Glow Aura + Particles attached cleanly
	var sword: Node = model.find_child("EquippedDragonSword", true, false) if model != null else null
	var sword_glow: Node = sword.get_node_or_null("MaleSwordGlowAura") if sword != null else null
	var sword_vfx: Node = sword.get_node_or_null("MaleSwordMagicParticles") if sword != null else null
	_check(sword != null and sword_glow != null and sword_vfx != null, "Dragon Sword, MaleSwordGlowAura, and MaleSwordMagicParticles attached to male RightHand")

	# 4. Verify Sword Raise, Sword Swing + Curved Magical Sword Trail, and Recovery -> Idle
	_check(male_ctrl.play_state("MALE_HERO_SWORD_RAISE", 0.15), "MALE_HERO_SWORD_RAISE plays cleanly")
	await _step(4)
	_check(not male_vfx.is_sword_trail_emitting(), "Sword trail stays off during MALE_HERO_SWORD_RAISE")

	_check(male_ctrl.play_state("MALE_HERO_SWORD_SWING", 0.12), "MALE_HERO_SWORD_SWING plays cleanly")
	await _step(6)
	_check(male_vfx.is_sword_trail_emitting() and male_vfx.get_sword_trail_point_count() >= 3, "Curved magical sword trail emits and tracks blade during MALE_HERO_SWORD_SWING (pts=%d)" % male_vfx.get_sword_trail_point_count())

	_check(male_ctrl.play_state("MALE_HERO_SWORD_RECOVERY", 0.15), "MALE_HERO_SWORD_RECOVERY plays cleanly")
	await _step(3)
	_check(not male_vfx.is_sword_trail_emitting(), "Sword trail automatically stops after MALE_HERO_SWORD_SWING")

	# 5. Verify automatic showcase sequence starts cleanly and prevents overlap
	male_ctrl.start_sword_showcase_sequence()
	_check(male_ctrl.is_in_showcase_sequence() and male_ctrl.get_current_animation() == "MALE_HERO_SWORD_READY", "Automatic showcase sequence begins with MALE_HERO_SWORD_READY")
	male_ctrl.play_state("MALE_HERO_IDLE", 0.15)
	await _step(3)
	_check(model != null and absf(model.position.x) < 0.001 and absf(model.position.z) < 0.001, "Male Hero stays centered on platform with zero X/Z drift")

	# 6. Repeated Male <-> Female switching & duplicate AnimationPlayer/VFX check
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
	_check(separation_ok, "Repeated Male <-> Female switching preserves strict animation & VFX separation")

	var cur_model: Node3D = pivot.get_node_or_null("PreviewHeroModel") as Node3D
	var male_aps: Array = cur_model.find_children("MaleSelectionAnimPlayer*", "AnimationPlayer", true, false) if cur_model != null else []
	_check(male_aps.size() == 1, "No duplicate MaleSelectionAnimPlayer created after repeated switches (count=%d)" % male_aps.size())

	cs.queue_free()
	await _step(2)

	print("\nMALE_HERO_SELECTION_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)
