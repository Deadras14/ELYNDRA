class_name DungeonKeyInteractable
extends InteractableProp

## ELYNDRA Phase 7 — Reusable Dungeon Key Pickup
## Integrates directly with CharacterStore dungeon_keys & inventory with strict deduplication.

signal key_collected(key_id: String, key_name: String)

@export var key_id: String = "hollowlight_bronze_key"
@export var key_name: String = "Sanctum Bronze Key"

var is_collected: bool = false
var _visual: MeshInstance3D


func _ready() -> void:
	category = Category.PICKUP
	interact_priority = 3
	prompt_text = "Take %s [E]" % key_name
	super._ready()
	add_to_group("echo_detectable")
	_build_visual()
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("has_dungeon_key") and (bool(store.has_dungeon_key(key_id)) or bool(store.is_door_unlocked(key_id + "_door"))):
		_hide_collected()


func _build_visual() -> void:
	_visual = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.14
	tor.outer_radius = 0.24
	_visual.mesh = tor
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#f0c869")
	mat.metallic = 0.85
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color("#ffd54f")
	mat.emission_energy_multiplier = 1.6
	_visual.material_override = mat
	_visual.position = Vector3(0.0, 0.72, 0.0)
	add_child(_visual)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.9
	col.shape = sph
	add_child(col)


func interact(player: Node) -> String:
	if is_collected:
		return "Key already collected."
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("add_dungeon_key"):
		if not bool(store.add_dungeon_key(key_id, key_name)):
			_hide_collected()
			return "You already carry the %s." % key_name
	_hide_collected()
	key_collected.emit(key_id, key_name)
	var msg: String = "Obtained %s!" % key_name
	activated.emit(player, msg)
	return msg


func _hide_collected() -> void:
	is_collected = true
	if _visual != null:
		_visual.visible = false
	set_deferred("monitorable", false)
