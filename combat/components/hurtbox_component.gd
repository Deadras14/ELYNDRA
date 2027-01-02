class_name HurtboxComponent
extends Area3D

signal hit_received(info: DamageInfo, actual_damage: float)
signal parried(info: DamageInfo)
signal perfect_dodged(info: DamageInfo)

const LAYER_PLAYER_HURTBOX := 1 << 2  # Layer 3
const LAYER_ENEMY_HURTBOX := 1 << 3   # Layer 4

@export var health_component: HealthComponent
@export var owner_node: Node = null
@export var team: String = "player"
@export var block_reduction: float = 0.70

var is_blocking: bool = false
var is_parrying: bool = false
var perfect_dodge_active: bool = false
var external_damage_reduction: float = 0.0
var _debug_mesh: MeshInstance3D


func _ready() -> void:
	if owner_node == null:
		owner_node = get_parent()
	collision_layer = LAYER_PLAYER_HURTBOX if team == "player" else LAYER_ENEMY_HURTBOX
	collision_mask = 0
	monitoring = false
	monitorable = true


func receive_hit(info: DamageInfo) -> float:
	if info == null or health_component == null:
		return 0.0
	if info.source == owner_node:
		return 0.0

	if is_parrying:
		parried.emit(info)
		return 0.0

	if perfect_dodge_active:
		perfect_dodged.emit(info)
		return 0.0

	var actual_mult: float = 1.0
	var reduction: float = 0.0
	if is_blocking:
		reduction = maxf(reduction, clampf(block_reduction, 0.0, 1.0))
	if external_damage_reduction > 0.0:
		reduction = maxf(reduction, clampf(external_damage_reduction, 0.0, 0.95))
	actual_mult = 1.0 - reduction

	var effective_amount: float = maxf(0.0, info.amount * actual_mult)
	var applied_info: DamageInfo = DamageInfo.create(
		effective_amount,
		info.attack_id,
		info.source,
		info.category,
		info.knockback
	)
	var did_apply: bool = health_component.apply_damage(applied_info)

	var actual: float = effective_amount if did_apply else 0.0
	if actual > 0.0 or is_blocking:
		hit_received.emit(applied_info, actual)
	return actual


func set_debug_visible(enabled: bool) -> void:
	if enabled and _debug_mesh == null:
		var col := _find_shape_node()
		if col != null and col.shape is CapsuleShape3D:
			var cs := col.shape as CapsuleShape3D
			var m := CapsuleMesh.new()
			m.radius = cs.radius
			m.height = cs.height
			_debug_mesh = _make_debug_mesh(m, Color(0.2, 0.9, 0.3, 0.32), col.position)
			add_child(_debug_mesh)
		elif col != null and col.shape is BoxShape3D:
			var bs := col.shape as BoxShape3D
			var m := BoxMesh.new()
			m.size = bs.size
			_debug_mesh = _make_debug_mesh(m, Color(0.2, 0.9, 0.3, 0.32), col.position)
			add_child(_debug_mesh)
	if _debug_mesh != null:
		_debug_mesh.visible = enabled


func _make_debug_mesh(mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(0, mat)
	mi.mesh = mesh
	mi.position = pos
	return mi


func _find_shape_node() -> CollisionShape3D:
	for c in get_children():
		if c is CollisionShape3D:
			return c as CollisionShape3D
	return null