class_name FemaleHeroSelectionController
extends Node

## Dedicated, independent Character Selection Animation Controller for the FEMALE HERO.
## Preserves the existing working female character appearance and animation playback
## while remaining strictly isolated from MaleHeroSelectionController.

var _anim_ctrl: PlayerAnimationController = null
var _hero_root: Node3D = null
var _active: bool = false


func setup(hero_model: Node3D, play_intro: bool = false) -> bool:
	teardown()
	if hero_model == null:
		return false
	_hero_root = hero_model
	_anim_ctrl = PlayerAnimationController.new()
	_anim_ctrl.name = "FemaleSelectionAnimController"
	add_child(_anim_ctrl)
	_anim_ctrl.setup(_hero_root, null)
	if play_intro:
		_anim_ctrl.trigger_combat_action("power_up", 0.65, 1.35)
	_active = true
	return true


func teardown() -> void:
	_active = false
	if _anim_ctrl != null and is_instance_valid(_anim_ctrl):
		_anim_ctrl.teardown()
		_anim_ctrl.queue_free()
	_anim_ctrl = null
	_hero_root = null


func update_preview(delta: float) -> void:
	if not _active or _anim_ctrl == null or _hero_root == null or not is_instance_valid(_hero_root):
		return
	_anim_ctrl.update_locomotion(delta, 0.0, 0.0, true)
	_hero_root.position.x = 0.0
	_hero_root.position.z = 0.0


func is_active() -> bool:
	return _active
