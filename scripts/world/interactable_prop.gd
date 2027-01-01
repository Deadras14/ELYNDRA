class_name InteractableProp
extends Area3D

signal activated(player: Node, message: String)

@export var prompt_text := "Inspect"
@export var description := "An ancient relic of the Forgotten Forest."


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true


func get_interaction_prompt() -> String:
	return prompt_text


func interact(player: Node) -> String:
	activated.emit(player, description)
	return description
