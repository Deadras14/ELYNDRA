class_name HitboxComponent
extends Area3D

signal target_hit(hurtbox: HurtboxComponent, info: DamageInfo, actual_damage: float)

@export var team: String = "player"  # "player" or "enemy"

var owner_node: Node = null
var _active: bool = false
var _already_hit: Dictionary = {}
var _current_info: DamageInfo = null
var _debug_mesh: MeshInstance3D


func _ready() -> void:
	if owner_node == null:
		owner_node = get_parent()
	collision_layer = (1 << 4) if team == "player" else (1 << 5)
	collision_mask = MASK_ENEMY_HURTBOX if team == "player" else MASK_PLAYER_HURTBOX
	monitoring = false
	monitorable = false
	area_entered.connect(_on_area_entered)


func activate(info: DamageInfo) -> void:
	_current_info = info
	_already_hit.clear()
	_active = true
	monitoring = true
	# Check immediately overlapping hurtboxes on the activation frame
	for area in get_overlapping_areas():
		_try_hit_area(area)


func deactivate() -> void:
	_active = false
	_current_info = null
	_already_hit.clear()
	monitoring = false


func is_active() -> bool:
	return _active


func _physics_process(_delta: float) -> void:
	if not _active:
		return
	for area in get_overlapping_areas():
		_try_hit_area(area)


func _on_area_entered(area: Area3D) -> void:
	if _active:
		_try_hit_area(area)


func _try_hit_area(area: Area3D) -> void:
	if not _active or _current_info == null:
		return
	if not (area is HurtboxComponent):
		return
	var hurtbox := area as HurtboxComponent
	if hurtbox.team == team or hurtbox.owner_node == owner_node:
		return
	var tid := hurtbox.get_instance_id()
	if _already_hit.has(tid):
		return
	_already_hit[tid] = true
	var actual := hurtbox.receive_hit(_current_info)
	target_hit.emit(hurtbox, _current_info, actual)


func set_debug_visible(enabled: bool) -> void:
	if enabled and _debug_mesh == null:
		var col := _find_shape_node()
		if col != null and col.shape is BoxShape3D:
			var bs := col.shape as BoxShape3D
			var m := BoxMesh.new()
			m.size = bs.size
			var mi := MeshInstance3D.new()
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.95, 0.22, 0.18, 0.42)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.surface_set_material(0, mat)
			mi.mesh = m
			mi.position = col.position
			_debug_mesh = mi
			add_child(_debug_mesh)
	if _debug_mesh != null:
		_debug_mesh.visible = enabled


const MASK_ENEMY_HURTBOX := 1 << 3   # Layer 4
const MASK_PLAYER_HURTBOX := 1 << 2  # Layer 3

func _find_shape_node() -> CollisionShape3D:
	for c in get_children():
		if c is CollisionShape3D:
			return c as CollisionShape3D
	return null