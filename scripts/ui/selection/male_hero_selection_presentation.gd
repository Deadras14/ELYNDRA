class_name MaleHeroSelectionPresentation
extends Node

## Authoritative Phase 7 Presentation Coordinator for the MALE HERO in Character Selection.
## Coordinates grounded MaleHeroSelectionController + MaleHeroSelectionVFX, guarantees
## both feet stay planted on the platform, prevents overlapping showcase sequences, and
## cleanly separates male presentation from FemaleHeroSelectionController.

var anim_controller: MaleHeroSelectionController = null
var vfx_controller: MaleHeroSelectionVFX = null
var _active: bool = false


func bind_controllers(anim_ctrl: MaleHeroSelectionController, vfx_ctrl: MaleHeroSelectionVFX) -> void:
	anim_controller = anim_ctrl
	vfx_controller = vfx_ctrl
	if anim_controller != null and vfx_controller != null:
		if not anim_controller.sword_swing_started.is_connected(_on_sword_swing_started):
			anim_controller.sword_swing_started.connect(_on_sword_swing_started)
		if not anim_controller.sword_swing_ended.is_connected(_on_sword_swing_ended):
			anim_controller.sword_swing_ended.connect(_on_sword_swing_ended)


func activate_male_hero(hero_model: Node3D, sword_node: Node3D, play_intro: bool = false) -> bool:
	deactivate()
	if hero_model == null or anim_controller == null:
		return false
	var ok: bool = anim_controller.setup(hero_model, sword_node)
	if not ok:
		return false
	if play_intro:
		anim_controller.play_selection_intro()
	if vfx_controller != null:
		vfx_controller.set_active(true)
		vfx_controller.attach_sword_vfx(sword_node)
		if play_intro:
			vfx_controller.trigger_selection_pulse()
	_active = true
	return true


func deactivate() -> void:
	_active = false
	if anim_controller != null:
		anim_controller.teardown()
	if vfx_controller != null:
		vfx_controller.detach_sword_vfx()
		vfx_controller.set_active(false)


func update(delta: float) -> void:
	if not _active or anim_controller == null:
		return
	anim_controller.update_preview(delta)


func trigger_sword_showcase() -> void:
	if _active and anim_controller != null:
		anim_controller.start_sword_showcase_sequence()


func is_active() -> bool:
	return _active


func _on_sword_swing_started() -> void:
	if vfx_controller != null:
		vfx_controller.set_sword_trail_emitting(true)


func _on_sword_swing_ended() -> void:
	if vfx_controller != null:
		vfx_controller.set_sword_trail_emitting(false)
