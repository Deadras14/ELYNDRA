class_name ShrineTrialController
extends Node3D

## ELYNDRA Phase 7 — Reusable Ancient Shrine Trial Controller
## Manages shrine trial state, links to any puzzle completion signal,
## unlocks the Shrine Reward Altar on puzzle solve, and persists completion without duplicate rewards.

signal shrine_completed(shrine_id: String, reward: Dictionary)

@export var definition: ShrineDefinition

var trial_solved: bool = false
var reward_claimed: bool = false
var _altar_area: InteractableProp
var _altar_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("ancient_shrine")
	_build_altar()
	var store: Node = get_node_or_null("/root/CharacterStore")
	if definition != null and store != null and store.has_method("is_shrine_completed"):
		if bool(store.is_shrine_completed(definition.shrine_id)):
			trial_solved = true
			reward_claimed = true
			_refresh_altar_visual()


func _build_altar() -> void:
	var dais := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 1.05
	dm.bottom_radius = 1.30
	dm.height = 0.55
	dais.mesh = dm
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color("#58646a")
	dmat.roughness = 0.85
	dais.material_override = dmat
	dais.position = Vector3(0.0, 0.275, 0.0)
	add_child(dais)

	var crystal := MeshInstance3D.new()
	var cm := PrismMesh.new()
	cm.size = Vector3(0.55, 1.05, 0.55)
	crystal.mesh = cm
	_altar_mat = StandardMaterial3D.new()
	_altar_mat.albedo_color = Color("#7a868e")
	_altar_mat.emission_enabled = true
	_altar_mat.emission = Color("#4a5860")
	_altar_mat.emission_energy_multiplier = 0.5
	crystal.material_override = _altar_mat
	crystal.position = Vector3(0.0, 1.08, 0.0)
	add_child(crystal)

	_altar_area = InteractableProp.new()
	_altar_area.name = "ShrineRewardAltar"
	_altar_area.category = InteractableProp.Category.MECHANISM
	_altar_area.interact_priority = 3
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.3
	col.shape = sph
	_altar_area.add_child(col)
	_altar_area.activated.connect(func(p: Node, _m: String) -> void: claim_reward(p))
	add_child(_altar_area)
	_refresh_altar_visual()


func notify_trial_solved() -> void:
	trial_solved = true
	_refresh_altar_visual()


func claim_reward(_player: Node = null) -> String:
	if definition == null:
		return ""
	if not trial_solved:
		return "Complete the %s trial to awaken this altar." % definition.shrine_name
	if reward_claimed:
		return "%s has already bestowed its blessing." % definition.shrine_name

	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("mark_shrine_completed"):
		if not bool(store.mark_shrine_completed(definition.shrine_id)):
			reward_claimed = true
			_refresh_altar_visual()
			return "%s has already bestowed its blessing." % definition.shrine_name

	reward_claimed = true
	var reward := {
		"id": definition.reward_item_id,
		"name": definition.reward_item_name,
		"slot": "accessory",
		"rarity": "Relic",
		"atk": 5, "def": 5, "hp": 25, "crit": 6,
		"desc": "Ancient trial reward earned from %s." % definition.shrine_name,
		"exp": definition.reward_exp,
	}
	if store != null:
		store.add_item_to_active_inventory(reward)
		store.add_exploration_exp(definition.reward_exp)
	_refresh_altar_visual()
	shrine_completed.emit(definition.shrine_id, reward)
	return "Shrine Completed! Claimed %s (+%d EXP)" % [definition.reward_item_name, definition.reward_exp]


func _refresh_altar_visual() -> void:
	if _altar_area != null:
		if reward_claimed:
			_altar_area.prompt_text = "Shrine Completed"
		elif trial_solved:
			_altar_area.prompt_text = "Claim Shrine Blessing [E]"
		else:
			_altar_area.prompt_text = "Dormant Shrine Altar"
	if _altar_mat != null:
		if reward_claimed:
			_altar_mat.albedo_color = Color("#46ece0")
			_altar_mat.emission = Color("#46ece0")
			_altar_mat.emission_energy_multiplier = 1.4
		elif trial_solved:
			_altar_mat.albedo_color = Color("#ffe58f")
			_altar_mat.emission = Color("#ffd54f")
			_altar_mat.emission_energy_multiplier = 2.8
		else:
			_altar_mat.albedo_color = Color("#7a868e")
			_altar_mat.emission = Color("#4a5860")
			_altar_mat.emission_energy_multiplier = 0.5
