class_name CollectibleRelicInteractable
extends InteractableProp

signal relic_collected(relic_id: StringName, relic_name: String)

@export var relic_id: StringName = &"sunleaf_sigil"
@export var relic_name: String = "Sunleaf Sigil"
@export var relic_summary: String = "A warm gilded emblem carried by the ancient wardens of the Verdant Reach."

var relic_visual: Node3D = null
var relic_light: OmniLight3D = null

var _collected: bool = false
var _time: float = 0.0
var _base_y: float = 1.66


func _ready() -> void:
	super._ready()
	prompt_text = "Collect %s" % relic_name
	description = relic_summary


func bind_visuals(visual: Node3D, light: OmniLight3D) -> void:
	relic_visual = visual
	relic_light = light
	if relic_visual != null:
		_base_y = relic_visual.position.y


func is_collected() -> bool:
	return _collected


func _process(delta: float) -> void:
	if _collected:
		return
	_time += delta
	if relic_visual != null and is_instance_valid(relic_visual):
		relic_visual.rotate_y(1.4 * delta)
		relic_visual.position.y = _base_y + sin(_time * 2.8) * 0.07


func get_interaction_prompt() -> String:
	return "" if _collected else ("Collect %s" % relic_name)


func interact(player: Node) -> String:
	if _collected:
		return ""
	_collected = true
	if relic_visual != null and is_instance_valid(relic_visual):
		relic_visual.visible = false
	if relic_light != null and is_instance_valid(relic_light):
		relic_light.visible = false
	set_deferred("monitorable", false)
	relic_collected.emit(relic_id, relic_name)
	var msg: String = "Collected Relic: %s" % relic_name
	activated.emit(player, msg)
	return msg
