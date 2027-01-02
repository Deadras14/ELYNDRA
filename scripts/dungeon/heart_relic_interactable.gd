class_name HeartRelicInteractable
extends InteractableProp

## Final Heart Chamber discovery: claims the Heart of Hollowlight relic cleanly
## via CharacterStore (preventing duplicate claims) and unlocks the return waygate.

signal heart_claimed(relic_id: StringName, relic_name: String)

@export var relic_id: StringName = &"heart_of_hollowlight"
@export var relic_name: String = "Heart of Hollowlight"

var _claimed: bool = false


func _ready() -> void:
	super._ready()
	prompt_text = "Claim %s" % relic_name


func is_claimed() -> bool:
	return _claimed


func restore_claimed() -> void:
	_claimed = true


func get_interaction_prompt() -> String:
	return "Inspect Awakened Heart Core" if _claimed else ("Claim %s" % relic_name)


func interact(player: Node) -> String:
	if _claimed:
		var done_msg: String = "The Heart of Hollowlight already resonates within your pack."
		activated.emit(player, done_msg)
		return done_msg

	_claimed = true
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.set_world_flag("hollowlight_sanctum_cleared", true)
		store.discover_location("hollowlight_sanctum")
		store.add_relic_to_active_inventory(
			String(relic_id),
			relic_name,
			"An ancient geometric astrolabe crystal recovered from the Heart Chamber of The Hollowlight Sanctum."
		)
	var msg: String = "CLAIMED RELIC: %s!" % relic_name.to_upper()
	activated.emit(player, msg)
	heart_claimed.emit(relic_id, relic_name)
	return msg
