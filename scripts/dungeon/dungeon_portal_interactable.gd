class_name DungeonPortalInteractable
extends InteractableProp

## Clean scene-transition portal between The Verdant Reach and The Hollowlight Sanctum.
## Uses LoadingScreen.transition_to() for real threaded scene transitions.

signal portal_entered(target_scene: String)

@export var target_scene_path: String = "res://scenes/dungeons/hollowlight_sanctum.tscn"
@export var destination_title: String = "The Hollowlight Sanctum"
@export var portal_prompt: String = "Enter The Hollowlight Sanctum"
@export var locked: bool = false
@export var locked_message: String = "The ancient waygate is dormant."


func _ready() -> void:
	super._ready()
	prompt_text = portal_prompt


func get_interaction_prompt() -> String:
	return locked_message if locked else portal_prompt


func unlock_portal() -> void:
	locked = false


func interact(player: Node) -> String:
	if locked:
		activated.emit(player, locked_message)
		return locked_message
	var msg: String = "Entering %s..." % destination_title
	activated.emit(player, msg)
	portal_entered.emit(target_scene_path)
	if is_inside_tree() and get_tree() != null and DisplayServer.get_name() != "headless":
		LoadingScreen.transition_to(get_tree(), target_scene_path, destination_title)
	return msg
