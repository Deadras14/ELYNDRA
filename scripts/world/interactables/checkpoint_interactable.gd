class_name CheckpointInteractable
extends InteractableProp

signal checkpoint_activated(checkpoint_name: String, respawn_pos: Vector3)

@export var checkpoint_name: String = "Arrival Clearing Waystone"
var respawn_position: Vector3 = Vector3.ZERO


func _ready() -> void:
	super._ready()
	prompt_text = "Rest at Waystone"
	description = "A warm moss-covered waystone marking the Arrival Clearing."


func interact(player: Node) -> String:
	if player is PlayerController:
		var pc: PlayerController = player as PlayerController
		var combat: PlayerCombatController = pc.get_combat_controller()
		if combat != null and combat.health != null:
			combat.health.heal(combat.health.max_health)
	checkpoint_activated.emit(checkpoint_name, respawn_position)
	var msg: String = "Waystone Attuned: %s (HP restored)" % checkpoint_name
	activated.emit(player, msg)
	return msg
