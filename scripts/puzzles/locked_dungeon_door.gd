class_name LockedDungeonDoor
extends AnimatableBody3D

## ELYNDRA Phase 7 — Key-Locked Ancient Dungeon Door
## Validates key possession in CharacterStore, optionally consumes the key,
## opens smoothly with collision disabled, and persists unlocked state.

signal door_unlocked(door_id: String)

@export var door_id: String = "hollowlight_vault_door"
@export var required_key_id: String = "hollowlight_bronze_key"
@export var required_key_name: String = "Sanctum Bronze Key"
@export var consume_key: bool = true
@export var door_size: Vector3 = Vector3(2.8, 3.0, 0.45)

var is_unlocked: bool = false
var _closed_pos: Vector3 = Vector3.ZERO
var _col: CollisionShape3D
var _interact_area: InteractableProp
var _lock_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("locked_door")
	collision_layer = 1
	collision_mask = 0
	_closed_pos = position
	_build_visual()
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("is_door_unlocked") and bool(store.is_door_unlocked(door_id)):
		_open_door(true)


func _build_visual() -> void:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = door_size
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#4d433b")
	mat.roughness = 0.85
	mesh.material_override = mat
	mesh.position = Vector3(0.0, door_size.y * 0.5, 0.0)
	add_child(mesh)

	var lock := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.42, 0.52, door_size.z + 0.08)
	lock.mesh = lm
	_lock_mat = StandardMaterial3D.new()
	_lock_mat.albedo_color = Color("#f0c869")
	_lock_mat.emission_enabled = true
	_lock_mat.emission = Color("#d49b38")
	_lock_mat.emission_energy_multiplier = 1.2
	lock.material_override = _lock_mat
	lock.position = Vector3(0.0, door_size.y * 0.48, 0.0)
	add_child(lock)

	_col = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = door_size
	_col.shape = bs
	_col.position = Vector3(0.0, door_size.y * 0.5, 0.0)
	add_child(_col)

	_interact_area = InteractableProp.new()
	_interact_area.name = "DoorLockInteract"
	_interact_area.category = InteractableProp.Category.DOOR
	_interact_area.interact_priority = 3
	_interact_area.prompt_text = "Unlock Door (%s) [E]" % required_key_name
	var icol := CollisionShape3D.new()
	var isph := SphereShape3D.new()
	isph.radius = 2.4
	icol.shape = isph
	_interact_area.add_child(icol)
	_interact_area.activated.connect(func(p: Node, _m: String) -> void: try_unlock(p))
	add_child(_interact_area)


func try_unlock(_player: Node = null) -> String:
	if is_unlocked:
		return "Door is already unlocked."
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store == null or not store.has_method("has_dungeon_key") or not bool(store.has_dungeon_key(required_key_id)):
		return "Locked. Requires %s." % required_key_name
	if consume_key and store.has_method("consume_dungeon_key"):
		store.consume_dungeon_key(required_key_id)
	if store.has_method("mark_door_unlocked"):
		store.mark_door_unlocked(door_id)
	_open_door(false)
	door_unlocked.emit(door_id)
	return "Unlocked using %s!" % required_key_name


func _open_door(instant: bool) -> void:
	is_unlocked = true
	if _col != null:
		_col.set_deferred("disabled", true)
	if _interact_area != null:
		_interact_area.set_deferred("monitorable", false)
	if _lock_mat != null:
		_lock_mat.emission = Color("#46ece0")
	var target: Vector3 = _closed_pos + Vector3(0.0, door_size.y + 0.1, 0.0)
	if instant or not is_inside_tree():
		position = target
	else:
		var tw: Tween = create_tween()
		tw.tween_property(self, "position", target, 0.65).set_trans(Tween.TRANS_SINE)
