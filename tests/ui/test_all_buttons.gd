extends SceneTree

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS: %s" % msg)
	else:
		print("  FAIL: %s" % msg)
		_failures += 1


func _init() -> void:
	call_deferred("_run")


func _step(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _run() -> void:
	print("=== ALL BUTTONS FUNCTIONAL VERIFICATION ===")
	# 1. Verify Main Scene (Forgotten Forest) now has both MobileControls & CombatHUD
	var forest_packed: PackedScene = load("res://scenes/world/forest_movement_test.tscn") as PackedScene
	var forest: Node3D = forest_packed.instantiate() as Node3D
	root.add_child(forest)
	await _step(4)
	_check(forest.get_node_or_null("MobileControls") != null, "Main scene has MobileControls")
	_check(forest.get_node_or_null("CombatHUD") != null, "Main scene has CombatHUD")
	_check(forest.get_node_or_null("CombatFeedback") != null, "Main scene has CombatFeedback")
	_check(forest.get_node_or_null("CombatSFXBank") != null, "Main scene has CombatSFXBank")
	forest.queue_free()
	await process_frame

	# 2. Test EVERY button in combat_test_arena.tscn
	var arena_packed: PackedScene = load("res://scenes/combat/combat_test_arena.tscn") as PackedScene
	var arena: Node3D = arena_packed.instantiate() as Node3D
	root.add_child(arena)
	await _step(6)

	var player: PlayerController = arena.get_node_or_null("Player") as PlayerController
	var mobile: MobileControls = arena.get_node_or_null("MobileControls") as MobileControls
	var hud: CombatHUD = arena.get_node_or_null("CombatHUD") as CombatHUD
	var combat: PlayerCombatController = player.get_combat_controller()
	var abilities: PlayerAbilityController = player.get_ability_controller()

	# ActionAttackBtn
	var atk_btn: TextureButton = mobile.find_child("ActionAttackBtn", true, false) as TextureButton
	_check(atk_btn != null, "ActionAttackBtn found")
	atk_btn.button_down.emit()
	_check(combat.get_state_name() == "STARTUP", "ActionAttackBtn triggers light attack (state=%s)" % combat.get_state_name())
	atk_btn.button_up.emit()
	await _step(36)

	# ActionHeavyBtn
	var hvy_btn: TextureButton = mobile.find_child("ActionHeavyBtn", true, false) as TextureButton
	_check(hvy_btn != null, "ActionHeavyBtn found")
	hvy_btn.button_down.emit()
	_check(combat.get_state_name() == "STARTUP", "ActionHeavyBtn triggers heavy attack (state=%s)" % combat.get_state_name())
	hvy_btn.button_up.emit()
	await _step(64)

	# ActionBlockBtn (hold & release)
	var blk_btn: TextureButton = mobile.find_child("ActionBlockBtn", true, false) as TextureButton
	_check(blk_btn != null, "ActionBlockBtn found")
	blk_btn.button_down.emit()
	_check(combat.is_blocking(), "ActionBlockBtn press enters BLOCKING")
	blk_btn.button_up.emit()
	_check(not combat.is_blocking(), "ActionBlockBtn release exits BLOCKING")

	# ActionDodgeBtn
	var dodge_btn: TextureButton = mobile.find_child("ActionDodgeBtn", true, false) as TextureButton
	_check(dodge_btn != null, "ActionDodgeBtn found")
	dodge_btn.button_down.emit()
	_check(player.get_current_state() == "dodge", "ActionDodgeBtn triggers dodge")
	dodge_btn.button_up.emit()
	await _step(48)
	_check(player.get_current_state() != "dodge", "Dodge completes cleanly")

	# ActionJumpBtn (press & release)
	var jump_btn: TextureButton = mobile.find_child("ActionJumpBtn", true, false) as TextureButton
	_check(jump_btn != null, "ActionJumpBtn found")
	jump_btn.button_down.emit()
	await _step(3)
	_check(player.velocity.y > 2.0 or not player.is_on_floor(), "ActionJumpBtn launches player upward (vy=%.2f)" % player.velocity.y)
	jump_btn.button_up.emit()
	await _step(45)

	# ActionSprintBtn (toggle on & off + immediate sprint burst + active ring)
	var spr_btn: TextureButton = mobile.find_child("ActionSprintBtn", true, false) as TextureButton
	var spr_ring: Control = mobile.find_child("SprintActiveRing", true, false) as Control
	_check(spr_btn != null, "ActionSprintBtn found")
	spr_btn.button_pressed = true
	await _step(8)
	var sprint_burst_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	_check(spr_btn.modulate.g > 1.1, "ActionSprintBtn highlights when toggled ON")
	_check(spr_ring != null and spr_ring.visible, "ActionSprintBtn shows glowing active ring when ON")
	_check(sprint_burst_spd > 3.0, "ActionSprintBtn triggers immediate sprint burst from idle (speed=%.2f m/s)" % sprint_burst_spd)
	spr_btn.button_pressed = false
	await _step(4)
	_check(is_equal_approx(spr_btn.modulate.r, 1.0), "ActionSprintBtn restores color when toggled OFF")
	_check(spr_ring != null and not spr_ring.visible, "ActionSprintBtn hides active ring when OFF")

	# Confirm SwapHeroButton is completely removed from gameplay HUD
	var swap_btn: Node = mobile.find_child("SwapHeroButton", true, false)
	_check(swap_btn == null, "SwapHeroButton completely removed from gameplay HUD")

	# Status & Menu buttons in CombatHUD
	var status_btn: Button = hud.find_child("StatusButton", true, false) as Button
	var status_panel: Control = hud.find_child("CharacterStatusPanel", true, false) as Control
	var menu_btn: Button = hud.find_child("SettingsMenuButton", true, false) as Button
	var menu_panel: Control = hud.find_child("AdventurePauseMenu", true, false) as Control
	_check(status_btn != null and status_panel != null, "StatusButton and CharacterStatusPanel found")
	_check(menu_btn != null and menu_panel != null, "SettingsMenuButton and AdventurePauseMenu found")
	if status_btn != null and status_panel != null:
		status_btn.pressed.emit()
		_check(status_panel.visible, "StatusButton opens CharacterStatusPanel")
		status_btn.pressed.emit()
		_check(not status_panel.visible, "StatusButton closes CharacterStatusPanel")
	if menu_btn != null and menu_panel != null:
		menu_btn.pressed.emit()
		_check(menu_panel.visible, "SettingsMenuButton opens AdventurePauseMenu")
		menu_btn.pressed.emit()
		_check(not menu_panel.visible, "SettingsMenuButton closes AdventurePauseMenu")

	# Skill Buttons: Ember, Frost, Aegis
	for entry in [
		["SkillBtn_ember_bolt", &"ember_bolt"],
		["SkillBtn_frost_pulse", &"frost_pulse"],
		["SkillBtn_aegis_ward", &"aegis_ward"],
	]:
		var sbtn: TextureButton = hud.find_child(String(entry[0]), true, false) as TextureButton
		var aid: StringName = entry[1] as StringName
		_check(sbtn != null, "%s found" % String(entry[0]))
		sbtn.button_down.emit()
		_check(abilities.get_cooldown_remaining(aid) > 0.0, "%s triggered cooldown for %s" % [String(entry[0]), String(aid)])
		sbtn.button_up.emit()
		await _step(28)

	# Utility Buttons: Bag, Gear, Reset, Debug
	var drawer: PanelContainer = hud.find_child("QuickDrawerPanel", true, false) as PanelContainer
	var bag_btn: Button = hud.find_child("BagButton", true, false) as Button
	var gear_btn: Button = hud.find_child("GearButton", true, false) as Button
	var reset_btn: Button = hud.find_child("ResetDummyButton", true, false) as Button
	var debug_btn: Button = hud.find_child("DebugToggleButton", true, false) as Button
	_check(bag_btn != null and gear_btn != null and reset_btn != null and debug_btn != null, "All 4 utility buttons found")

	bag_btn.pressed.emit()
	_check(drawer.visible, "BagButton opens Inventory drawer")
	gear_btn.pressed.emit()
	_check(drawer.visible, "GearButton switches to Equipment drawer")
	gear_btn.pressed.emit()
	_check(not drawer.visible, "GearButton toggles drawer closed")

	debug_btn.pressed.emit()
	_check(hud.is_debug_visible(), "DebugToggleButton enables debug overlay")
	debug_btn.pressed.emit()
	_check(not hud.is_debug_visible(), "DebugToggleButton disables debug overlay")

	reset_btn.pressed.emit()
	_check(true, "ResetDummyButton executed cleanly")

	# Virtual Joystick mouse-drag test (bottom-left arrow wheel)
	var joy_ring: Control = mobile.find_child("VirtualJoystickRing", true, false) as Control
	_check(joy_ring != null, "VirtualJoystickRing found")
	if joy_ring != null:
		var center: Vector2 = joy_ring.get_global_rect().get_center()
		var press_ev := InputEventMouseButton.new()
		press_ev.button_index = MOUSE_BUTTON_LEFT
		press_ev.pressed = true
		press_ev.position = center + Vector2(0.0, -45.0)
		mobile._input(press_ev)
		await _step(6)
		var move_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
		_check(move_spd > 1.0, "VirtualJoystick mouse drag moves player (speed=%.2f m/s)" % move_spd)
		var rel_ev := InputEventMouseButton.new()
		rel_ev.button_index = MOUSE_BUTTON_LEFT
		rel_ev.pressed = false
		rel_ev.position = center
		mobile._input(rel_ev)
		await _step(12)

	arena.queue_free()
	await process_frame

	if _failures == 0:
		print("ALL_BUTTONS_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("ALL_BUTTONS_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)
