class_name InteractableProp
extends Area3D

signal activated(player: Node, message: String)

enum Category {
	INSPECTABLE,
	PICKUP,
	CARRYABLE,
	PUSHABLE,
	PULLABLE,
	ROTATABLE,
	SWITCH,
	LEVER,
	PRESSURE_PLATE,
	DOOR,
	GATE,
	CHEST,
	DESTRUCTIBLE,
	MECHANISM,
}

@export var category: Category = Category.INSPECTABLE
@export var prompt_text := "Inspect"
@export var description := "An ancient relic of the Forgotten Forest."
@export var interact_priority: int = 0
@export var interaction_range: float = 2.6
@export var require_line_of_sight: bool = true


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true


func get_interaction_prompt() -> String:
	return prompt_text


func get_category_name() -> String:
	return str(Category.keys()[int(category)])


func can_interact(_player: Node) -> bool:
	return true


func interact(player: Node) -> String:
	activated.emit(player, description)
	return description
