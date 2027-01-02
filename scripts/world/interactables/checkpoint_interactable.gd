class_name CheckpointInteractable
extends InteractableProp

signal checkpoint_activated(checkpoint_name: String, respawn_pos: Vector3, waystone_id: String, newly_unlocked: bool)
signal waystone_fast_travel_menu_requested(waystone_id: String)

@export var waystone_id: String = "arrival_waystone"
@export var checkpoint_name: String = "Arrival Clearing Waystone"
var respawn_position: Vector3 = Vector3.ZERO
var waystone_light: OmniLight3D = null
var _is_unlocked: bool = false


func _ready() -> void:
	super._ready()
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		_is_unlocked = store.is_waystone_unlocked(waystone_id)
	prompt_text = get_interaction_prompt()
	description = "An ancient moss-covered Waystone anchoring fast travel across the Verdant Reach."


func is_unlocked() -> bool:
	return _is_unlocked


func get_interaction_prompt() -> String:
	return "Waystone: Rest & Fast Travel" if _is_unlocked else "Activate Waystone"


func interact(player: Node) -> String:
	var newly_unlocked: bool = not _is_unlocked
	_is_unlocked = true
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.unlock_waystone(waystone_id)

	if player is PlayerController:
		var pc: PlayerController = player as PlayerController
		var combat: PlayerCombatController = pc.get_combat_controller()
		if combat != null and combat.health != null:
			combat.health.heal(combat.health.max_health)

	_spawn_waystone_pulse()
	if waystone_light != null and is_instance_valid(waystone_light):
		var tw: Tween = create_tween()
		tw.tween_property(waystone_light, "light_energy", 3.4, 0.35)
		tw.tween_property(waystone_light, "light_energy", 1.8, 0.55)

	checkpoint_activated.emit(checkpoint_name, respawn_position, waystone_id, newly_unlocked)
	if not newly_unlocked:
		waystone_fast_travel_menu_requested.emit(waystone_id)
		var travel_msg: String = "%s — HP restored · Opening World Map" % checkpoint_name
		activated.emit(player, travel_msg)
		return travel_msg

	var unlock_msg: String = "Waystone Unlocked: %s (HP restored)" % checkpoint_name
	activated.emit(player, unlock_msg)
	return unlock_msg


func _spawn_waystone_pulse() -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.78
	torus.rings = 16
	torus.ring_segments = 10
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.95, 0.85, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.40, 0.95, 0.86)
	mat.emission_energy_multiplier = 2.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.position = Vector3(0.0, 0.35, 0.0)
	add_child(ring)

	var tw: Tween = ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(4.5, 1.0, 4.5), 0.65).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.65)
	tw.tween_callback(ring.queue_free)
