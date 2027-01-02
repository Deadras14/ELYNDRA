class_name TreasureChestInteractable
extends InteractableProp

## ELYNDRA Phase 3 — Persistent Fantasy Treasure Chest
## Integrates directly with CharacterStore inventory + opened_chests persistence
## so duplicate rewards are strictly prevented across saves and reloads.

signal chest_opened(chest_id: String, reward: Dictionary)

@export var chest_id: String = ""
@export var reward_item_id: String = ""
@export var reward_name: String = "Ancient Relic"
@export var reward_slot: String = "accessory"
@export var reward_rarity: String = "Rare"
@export var reward_atk: int = 3
@export var reward_def: int = 3
@export var reward_hp: int = 15
@export var reward_crit: int = 4
@export var reward_exp: int = 25
@export_multiline var reward_desc: String = "A weathered treasure discovered in the wilds of Elyndra."

var is_opened: bool = false
var _lid_pivot: Node3D
var _glow_mote: MeshInstance3D


func _ready() -> void:
	super._ready()
	_build_chest_visual()
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and not chest_id.is_empty() and store.is_chest_opened(chest_id):
		_apply_opened_state(true)
	else:
		prompt_text = "Open Treasure Chest"


func _build_chest_visual() -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color("#5a3b24")
	wood_mat.roughness = 0.82

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color("#d4ab55")
	trim_mat.metallic = 0.72
	trim_mat.roughness = 0.34

	var base := MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(0.95, 0.52, 0.62)
	base.mesh = base_box
	base.material_override = wood_mat
	base.position = Vector3(0.0, 0.26, 0.0)
	add_child(base)

	var clasp := MeshInstance3D.new()
	var clasp_box := BoxMesh.new()
	clasp_box.size = Vector3(0.18, 0.22, 0.66)
	clasp.mesh = clasp_box
	clasp.material_override = trim_mat
	clasp.position = Vector3(0.0, 0.42, 0.0)
	add_child(clasp)

	_lid_pivot = Node3D.new()
	_lid_pivot.name = "ChestLidPivot"
	_lid_pivot.position = Vector3(0.0, 0.52, -0.31)
	add_child(_lid_pivot)

	var lid := MeshInstance3D.new()
	var lid_box := BoxMesh.new()
	lid_box.size = Vector3(0.98, 0.20, 0.64)
	lid.mesh = lid_box
	lid.material_override = wood_mat
	lid.position = Vector3(0.0, 0.10, 0.31)
	_lid_pivot.add_child(lid)

	var lid_band := MeshInstance3D.new()
	var band_box := BoxMesh.new()
	band_box.size = Vector3(1.01, 0.22, 0.12)
	lid_band.mesh = band_box
	lid_band.material_override = trim_mat
	lid_band.position = Vector3(0.0, 0.10, 0.31)
	_lid_pivot.add_child(lid_band)

	_glow_mote = MeshInstance3D.new()
	var glow_mesh := SphereMesh.new()
	glow_mesh.radius = 0.11
	glow_mesh.height = 0.22
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color("#ffe082")
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("#ffcf56")
	glow_mat.emission_energy_multiplier = 2.0
	glow_mesh.material = glow_mat
	_glow_mote.mesh = glow_mesh
	_glow_mote.position = Vector3(0.0, 0.92, 0.0)
	add_child(_glow_mote)


func interact(player: Node) -> String:
	if is_opened:
		return "This chest has already been looted."

	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and not chest_id.is_empty():
		if not store.mark_chest_opened(chest_id):
			_apply_opened_state(true)
			return "This chest has already been looted."

	var reward := {
		"id": reward_item_id if not reward_item_id.is_empty() else chest_id,
		"name": reward_name,
		"slot": reward_slot,
		"rarity": reward_rarity,
		"atk": reward_atk,
		"def": reward_def,
		"hp": reward_hp,
		"crit": reward_crit,
		"desc": reward_desc,
		"exp": reward_exp,
	}

	if store != null:
		store.add_item_to_active_inventory(reward)
		if reward_exp > 0:
			store.add_exploration_exp(reward_exp)

	_apply_opened_state(false)
	chest_opened.emit(chest_id, reward)
	var msg: String = "Found %s! (+%d EXP)" % [reward_name, reward_exp]
	activated.emit(player, msg)
	return msg


func _apply_opened_state(instant: bool) -> void:
	is_opened = true
	prompt_text = "Opened Chest"
	if _glow_mote != null:
		_glow_mote.visible = false
	if _lid_pivot != null:
		if instant or not is_inside_tree():
			_lid_pivot.rotation_degrees.x = -85.0
		else:
			var tw: Tween = create_tween()
			tw.tween_property(_lid_pivot, "rotation_degrees:x", -85.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
