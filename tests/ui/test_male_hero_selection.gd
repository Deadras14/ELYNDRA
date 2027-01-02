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
	print("=== ELYNDRA Dual-Hero (Male + Female) Character Selection QA ===")

	var scene: PackedScene = load("res://scenes/ui/character_select.tscn") as PackedScene
	_check(scene != null, "character_select.tscn loads cleanly")
	var cs: CharacterSelectScene = scene.instantiate() as CharacterSelectScene
	root.add_child(cs)
	await _step(5)

	var male_ctrl: MaleHeroSelectionController = cs.get_male_selection_controller()
	var female_ctrl: FemaleHeroSelectionController = cs.get_female_selection_controller()
	var male_vfx: MaleHeroSelectionVFX = cs.get_male_selection_vfx()
	var female_vfx: FemaleHeroSelectionVFX = cs.get_female_selection_vfx()
	var male_pres: MaleHeroSelectionPresentation = cs.get_male_selection_presentation()
	var cam: Camera3D = cs.get_node_or_null("CharacterStageCamera") as Camera3D
	_check(male_ctrl != null and female_ctrl != null and male_vfx != null and female_vfx != null and male_pres != null, "All independent Male & Female controllers and VFX nodes exist")
	_check(cam != null and cam.current, "CharacterStageCamera is active")

	var pivot: Node3D = cs.get_node_or_null("HeroPreviewPivot") as Node3D

	# === MALE HERO TEST ===
	print("\n--- MALE HERO ---")
	cs._preview_hero_model(true, "Classic", true)
	await _step(5)
	_check(male_pres.is_active() and male_ctrl.is_active() and male_vfx.is_vfx_active(), "Male controller & MALE_HERO_SELECTION_VFX active")
	_check(not female_ctrl.is_active() and not female_vfx.is_vfx_active(), "Female controller & VFX strictly inactive during Male preview")
	_check(male_ctrl.get_available_animations().size() == 8, "Male Hero has all 8 dedicated grounded animations (8/8)")
	_check(male_ctrl.foot_contact != null, "MaleFootContactController active")

	var m_model: Node3D = pivot.get_node_or_null("PreviewHeroModel") as Node3D
	var m_skel: Skeleton3D = _find_skeleton(m_model)
	if m_skel != null:
		var ml_arm_y: float = (m_skel.global_transform * m_skel.get_bone_global_pose(m_skel.find_bone("LeftUpperArm")).origin).y
		var ml_hand_y: float = (m_skel.global_transform * m_skel.get_bone_global_pose(m_skel.find_bone("LeftHand")).origin).y
		var mr_arm_y: float = (m_skel.global_transform * m_skel.get_bone_global_pose(m_skel.find_bone("RightUpperArm")).origin).y
		var mr_hand_y: float = (m_skel.global_transform * m_skel.get_bone_global_pose(m_skel.find_bone("RightHand")).origin).y
		_check(ml_hand_y < ml_arm_y - 0.25 and mr_hand_y < mr_arm_y - 0.25, "MALE ZERO T-POSE (L_drop=%.2fm, R_drop=%.2fm)" % [ml_arm_y - ml_hand_y, mr_arm_y - mr_hand_y])

		var ref_m: Dictionary = male_ctrl.foot_contact.get_foot_world_positions()
		var m_drift: float = 0.0
		for a in ["MALE_SELECTION_IDLE", "MALE_SELECTION_BREATHING", "MALE_SELECTION_WEIGHT_SHIFT", "MALE_SELECTION_HEAD_TURN", "MALE_SELECTION_SWORD_READY", "MALE_SELECTION_SWORD_SWING", "MALE_SELECTION_SWORD_RECOVERY"]:
			male_ctrl.play_state(a, 0.0)
			for _f in range(15):
				male_ctrl.get_animation_player().advance(0.06)
				await process_frame
				var cur_m: Dictionary = male_ctrl.foot_contact.get_foot_world_positions()
				m_drift = maxf(m_drift, (cur_m["left"] as Vector3).distance_to(ref_m["left"] as Vector3))
				m_drift = maxf(m_drift, (cur_m["right"] as Vector3).distance_to(ref_m["right"] as Vector3))
		_check(m_drift < 0.005, "MALE ZERO FOOT SLIDING across all states (max_drift=%.4fm)" % m_drift)

	male_ctrl.play_state("MALE_SELECTION_SWORD_SWING", 0.10)
	await _step(6)
	_check(male_vfx.is_sword_trail_emitting() and male_vfx.get_sword_trail_point_count() >= 3, "Male sword swing trail emits and tracks blade (pts=%d)" % male_vfx.get_sword_trail_point_count())
	male_ctrl.play_state("MALE_SELECTION_SWORD_RECOVERY", 0.12)
	await _step(2)
	_check(not male_vfx.is_sword_trail_emitting(), "Male sword trail stops on recovery")

	# === FEMALE HERO TEST ===
	print("\n--- FEMALE HERO ---")
	cs._preview_hero_model(false, "Classic", true)
	await _step(5)
	_check(female_ctrl.is_active() and female_vfx.is_vfx_active(), "Female controller & FEMALE_HERO_SELECTION_VFX active")
	_check(not male_pres.is_active() and not male_ctrl.is_active() and not male_vfx.is_vfx_active(), "Male controller & VFX strictly inactive during Female preview")
	_check(female_ctrl.get_current_animation() == "FEMALE_SELECTION_IDLE", "Female Hero starts cleanly on FEMALE_SELECTION_IDLE")
	_check(female_ctrl.get_available_animations().size() == 11, "Female Hero has all 11 dedicated animations (%d/11)" % female_ctrl.get_available_animations().size())
	_check(female_ctrl.foot_contact != null, "FemaleFootContactController active")

	var f_model: Node3D = pivot.get_node_or_null("PreviewHeroModel") as Node3D
	var f_skel: Skeleton3D = _find_skeleton(f_model)
	if f_skel != null:
		var fl_arm_y: float = (f_skel.global_transform * f_skel.get_bone_global_pose(f_skel.find_bone("LeftUpperArm")).origin).y
		var fl_hand_y: float = (f_skel.global_transform * f_skel.get_bone_global_pose(f_skel.find_bone("LeftHand")).origin).y
		var fr_arm_y: float = (f_skel.global_transform * f_skel.get_bone_global_pose(f_skel.find_bone("RightUpperArm")).origin).y
		var fr_hand_y: float = (f_skel.global_transform * f_skel.get_bone_global_pose(f_skel.find_bone("RightHand")).origin).y
		_check(fl_hand_y < fl_arm_y - 0.25 and fr_hand_y < fr_arm_y - 0.25, "FEMALE ZERO T-POSE (L_drop=%.2fm, R_drop=%.2fm)" % [fl_arm_y - fl_hand_y, fr_arm_y - fr_hand_y])

		var ref_f: Dictionary = female_ctrl.foot_contact.get_foot_world_positions()
		var f_drift: float = 0.0
		for a in ["FEMALE_SELECTION_IDLE", "FEMALE_SELECTION_BREATHING", "FEMALE_SELECTION_WEIGHT_SHIFT", "FEMALE_SELECTION_HEAD_TURN", "FEMALE_SELECTION_WEAPON_READY", "FEMALE_SELECTION_WEAPON_SHOWCASE", "FEMALE_SELECTION_WEAPON_SWING", "FEMALE_SELECTION_WEAPON_RECOVERY", "FEMALE_SELECTION_LOOK_AROUND", "FEMALE_SELECTION_VICTORY"]:
			female_ctrl.play_state(a, 0.0)
			for _f in range(12):
				female_ctrl.get_animation_player().advance(0.06)
				await process_frame
				var cur_f: Dictionary = female_ctrl.foot_contact.get_foot_world_positions()
				f_drift = maxf(f_drift, (cur_f["left"] as Vector3).distance_to(ref_f["left"] as Vector3))
				f_drift = maxf(f_drift, (cur_f["right"] as Vector3).distance_to(ref_f["right"] as Vector3))
		_check(f_drift < 0.005, "FEMALE ZERO FOOT SLIDING across all 10 showcase states (max_drift=%.4fm)" % f_drift)

	female_ctrl.play_state("FEMALE_SELECTION_WEAPON_SWING", 0.10)
	await _step(6)
	_check(female_vfx.is_weapon_trail_emitting() and female_vfx.get_weapon_trail_point_count() >= 3, "Female weapon swing trail emits and tracks blade (pts=%d)" % female_vfx.get_weapon_trail_point_count())
	female_ctrl.play_state("FEMALE_SELECTION_WEAPON_RECOVERY", 0.12)
	await _step(2)
	_check(not female_vfx.is_weapon_trail_emitting(), "Female weapon trail stops on recovery")

	# === SHARED SWITCHING & OUTFIT COMPATIBILITY ===
	print("\n--- SHARED SWITCHING & OUTFIT COMPATIBILITY ---")
	var switch_ok: bool = true
	for tint_name in ["Classic", "Forest Emerald", "Royal Cobalt", "Crimson Dusk", "Gilded Ivory"]:
		cs._preview_hero_model(true, tint_name, false)
		await _step(2)
		if not male_ctrl.is_active() or female_ctrl.is_active() or not male_vfx.is_vfx_active() or female_vfx.is_vfx_active():
			switch_ok = false
		cs._preview_hero_model(false, tint_name, false)
		await _step(2)
		if male_ctrl.is_active() or not female_ctrl.is_active() or male_vfx.is_vfx_active() or not female_vfx.is_vfx_active():
			switch_ok = false
	_check(switch_ok, "All 5 outfit styles & repeated Male <-> Female switches maintain strict animation & VFX isolation")

	cs.queue_free()
	await _step(2)

	print("\nDUAL_HERO_SELECTION_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)
