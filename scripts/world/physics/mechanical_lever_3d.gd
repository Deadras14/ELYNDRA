class_name MechanicalLever3D
extends InteractableProp

## ELYNDRA Phase 5 — Reusable Mechanical Lever / Switch
## Animates handle pivot, persists state via CharacterStore, and signals any connected mechanisms.

signal state_changed(lever_id: String, is_active: bool)

@export var lever_id: String = ""
@export var one_shot: bool = false
@export var persist_state: bool = true

var is_active: bool = false
var _handle_pivot: Node3D
var _gem_mat: StandardMaterial3D


func _ready() -> void:
	category = Category.LEVER
	interact_priority = 3
	super._ready()
	_build_visual()
	var store: Node = get_node_or_null("/root/CharacterStore")
	if persist_state and store != null and not lever_id.is_empty() and store.has_method("get_mechanism_state"):
		if bool(store.get_mechanism_state(lever_id)):
			_apply_state(true, true)
	_refresh_prompt()


func _build_visual() -> void:
	var ped := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.65, 0.72, 0.55)
	ped.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("#565c62")
	pmat.roughness = 0.85
	ped.material_override = pmat
	ped.position = Vector3(0.0, 0.36, 0.0)
	add_child(ped)

	_handle_pivot = Node3D.new()
	_handle_pivot.position = Vector3(0.0, 0.72, 0.0)
	_handle_pivot.rotation_degrees.x = -34.0
	add_child(_handle_pivot)

	var rod := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.04
	rm.bottom_radius = 0.05
	rm.height = 0.75
	rod.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("#c8a86b")
	rmat.metallic = 0.7
	rmat.roughness = 0.35
	rod.material_override = rmat
	rod.position = Vector3(0.0, 0.35, 0.0)
	_handle_pivot.add_child(rod)

	var gem := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.11
	gm.height = 0.22
	gem.mesh = gm
	_gem_mat = StandardMaterial3D.new()
	_gem_mat.albedo_color = Color("#ff8a4c")
	_gem_mat.emission_enabled = true
	_gem_mat.emission = Color("#ff6b35")
	_gem_mat.emission_energy_multiplier = 1.2
	gem.material_override = _gem_mat
	gem.position = Vector3(0.0, 0.74, 0.0)
	_handle_pivot.add_child(gem)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.1
	col.shape = sph
	add_child(col)


func interact(player: Node) -> String:
	if one_shot and is_active:
		return "The ancient lever is already locked in place."
	_apply_state(not is_active, false)
	var store: Node = get_node_or_null("/root/CharacterStore")
	if persist_state and store != null and not lever_id.is_empty() and store.has_method("set_mechanism_state"):
		store.set_mechanism_state(lever_id, is_active)
	state_changed.emit(lever_id, is_active)
	var msg: String = "Pulled lever: Mechanism Activated!" if is_active else "Reset lever: Mechanism Deactivated."
	activated.emit(player, msg)
	return msg


func _apply_state(active: bool, instant: bool) -> void:
	is_active = active
	_refresh_prompt()
	if _gem_mat != null:
		_gem_mat.albedo_color = Color("#46ece0") if is_active else Color("#ff8a4c")
		_gem_mat.emission = Color("#46ece0") if is_active else Color("#ff6b35")
	if _handle_pivot != null:
		var target_x: float = 34.0 if is_active else -34.0
		if instant or not is_inside_tree():
			_handle_pivot.rotation_degrees.x = target_x
		else:
			var tw: Tween = create_tween()
			tw.tween_property(_handle_pivot, "rotation_degrees:x", target_x, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_prompt() -> void:
	if one_shot and is_active:
		prompt_text = "Lever Activated"
	else:
		prompt_text = "Pull Lever [E]" if not is_active else "Reset Lever [E]"
