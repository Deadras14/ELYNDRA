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
	print("=== ELYNDRA Male Hero Grounded Foot-Locking & Premium 3D Showcase QA ===")

	var scene: PackedScene = load("res://scenes/ui/character_select.tscn") as PackedScene
	_check(scene != null, "character_select.tscn loads cleanly")
	var cs: CharacterSelectScene = scene.instantiate() as CharacterSelectScene
	root.add_child(cs)
	await _step(5)

	var male_ctrl: MaleHeroSelectionController = cs.get_male_selection_controller()
	var female_ctrl: FemaleHeroSelectionController = cs.get_female_selection_controller()
	var male_vfx: MaleHeroSelectionVFX = cs.get_male_selection_vfx()
	var male_pres: MaleHeroSelectionPresentation = cs.get_male_selection_presentation()
	var cam: Camera3D = cs.get_node_or_null("CharacterStageCamera") as Camera3D
	_check(male_ctrl != null and female_ctrl != null and male_vfx != null and male_pres != null, "Independent MaleHeroSelectionPresentation, Controllers, and MALE_HERO_SELECTION_VFX exist")
	_check(cam != null and cam.current, "CharacterStageCamera is active")

	# 1. Activate Male Hero
	cs._preview_hero_model(true, "Classic", true)
	await _step(5)
	_check(male_pres.is_active() and male_ctrl.is_active() and not female_ctrl.is_active(), "MaleHeroSelectionPresentation active and isolated from FemaleHeroSelectionController")
	_check(male_vfx.is_vfx_active() and male_vfx.visible, "MALE_HERO_SELECTION_VFX active when Male Hero selected")
	_check(male_ctrl.get_current_animation() == "MALE_SELECTION_IDLE", "Male Hero starts cleanly on MALE_SELECTION_IDLE")

	# 2. Verify all 8 dedicated grounded Male Selection animations exist
	var avail: PackedStringArray = male_ctrl.get_available_animations()
	var all_8: bool = true
	for req in MaleHeroSelectionController.REQUIRED_ANIMS:
		if not avail.has(req):
			all_8 = false
			print("  MISSING ANIM: %s" % req)
	_check(all_8 and avail.size() == 8, "All 8 dedicated Male Selection animations present (%d/8)" % avail.size())

	# 3. Verify ZERO T-POSE AND ZERO FOOT SLIDING (<5mm drift across ALL states!)
	var pivot: Node3D = cs.get_node_or_null("HeroPreviewPivot") as Node3D
	var model: Node3D = pivot.get_node_or_null("PreviewHeroModel") as Node3D if pivot != null else null
	var skel: Skeleton3D = _find_skeleton(model) if model != null else null
	_check(skel != null, "Male Hero Skeleton3D located")
	if skel != null:
		var l_arm_y: float = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("LeftUpperArm")).origin).y
		var l_hand_y: float = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("LeftHand")).origin).y
		var r_arm_y: float = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("RightUpperArm")).origin).y
		var r_hand_y: float = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("RightHand")).origin).y
		_check(l_hand_y < l_arm_y - 0.25 and r_hand_y < r_arm_y - 0.25, "ZERO T-POSE VERIFIED (L_drop=%.2fm, R_drop=%.2fm)" % [l_arm_y - l_hand_y, r_arm_y - r_hand_y])

		var lf_idx: int = skel.find_bone("LeftFoot")
		var rf_idx: int = skel.find_bone("RightFoot")
		var max_foot_drift: float = 0.0
		var ref_l: Vector3 = skel.global_transform * skel.get_bone_global_pose(lf_idx).origin
		var ref_r: Vector3 = skel.global_transform * skel.get_bone_global_pose(rf_idx).origin
		for test_anim in ["MALE_SELECTION_IDLE", "MALE_SELECTION_BREATHING", "MALE_SELECTION_WEIGHT_SHIFT", "MALE_SELECTION_HEAD_TURN", "MALE_SELECTION_SWORD_READY", "MALE_SELECTION_SWORD_SWING", "MALE_SELECTION_SWORD_RECOVERY"]:
			male_ctrl.play_state(test_anim, 0.0)
			for _f in range(25):
				male_ctrl.get_animation_player().advance(0.06)
				await process_frame
				var lp: Vector3 = skel.global_transform * skel.get_bone_global_pose(lf_idx).origin
				var rp: Vector3 = skel.global_transform * skel.get_bone_global_pose(rf_idx).origin
				max_foot_drift = maxf(max_foot_drift, lp.distance_to(ref_l))
				max_foot_drift = maxf(max_foot_drift, rp.distance_to(ref_r))
		print("  Measured max foot drift across all 7 showcase states: %.4fm" % max_foot_drift)
		_check(max_foot_drift < 0.005, "ZERO FOOT SLIDING VERIFIED across all states (max_drift=%.4fm < 0.005m)" % max_foot_drift)

	# 4. Verify Platform Runes, Contact Shadow, Ground Emerald Light, Sword Glow & Curved Trail
	var runes: Node = male_vfx.get_node_or_null("MalePlatformRunes")
	var shadow: Node = male_vfx.get_node_or_null("MaleFootContactShadow")
	var g_light: Node = male_vfx.get_node_or_null("MaleGroundEmeraldLight")
	var fill_l: Node = cs.get_node_or_null("CharacterFillLight")
	_check(runes != null and shadow != null and g_light != null and fill_l != null, "Platform runes, boot contact shadow, emerald ground light, and studio fill light present")

	male_ctrl.play_state("MALE_SELECTION_SWORD_SWING", 0.10)
	await _step(6)
	_check(male_vfx.is_sword_trail_emitting() and male_vfx.get_sword_trail_point_count() >= 3, "Curved magical sword trail emits and tracks blade during MALE_SELECTION_SWORD_SWING (pts=%d)" % male_vfx.get_sword_trail_point_count())
	male_ctrl.play_state("MALE_SELECTION_SWORD_RECOVERY", 0.15)
	await _step(3)
	_check(not male_vfx.is_sword_trail_emitting(), "Sword trail stops cleanly during recovery")

	# 5. Repeated Male <-> Female switching separation
	var separation_ok: bool = true
	for _cycle in range(3):
		cs._preview_hero_model(false, "Classic", true)
		await _step(3)
		if male_pres.is_active() or not female_ctrl.is_active() or male_vfx.is_vfx_active():
			separation_ok = false
		cs._preview_hero_model(true, "Classic", true)
		await _step(3)
		if not male_pres.is_active() or female_ctrl.is_active() or not male_vfx.is_vfx_active():
			separation_ok = false
	_check(separation_ok, "Repeated Male <-> Female switching preserves strict animation & VFX separation")

	cs.queue_free()
	await _step(2)

	print("\nMALE_HERO_SELECTION_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)
