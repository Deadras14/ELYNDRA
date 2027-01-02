class_name LoreTabletInteractable
extends InteractableProp

signal lore_requested(title: String, body: String)

@export var lore_title: String = "Inscription of the Verdant Reach"
@export_multiline var lore_body: String = ""


func _ready() -> void:
	super._ready()
	if prompt_text == "Inspect":
		prompt_text = "Read Lore Tablet"


func interact(player: Node) -> String:
	lore_requested.emit(lore_title, lore_body)
	var msg: String = "Examining: %s" % lore_title
	activated.emit(player, msg)
	return msg
