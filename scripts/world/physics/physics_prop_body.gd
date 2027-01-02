class_name PhysicsPropBody
extends RigidBody3D

## ELYNDRA Phase 5 — Reusable Physics-Interactive World Prop
## Supports pickup/carry, weight-scaled throwing, push/pull, and snapped/free rotation.
## Remains a real gameplay RigidBody3D (never replaced with a decorative clone).

signal prop_picked_up(prop: PhysicsPropBody)
signal prop_dropped(prop: PhysicsPropBody)
signal prop_thrown(prop: PhysicsPropBody, impulse: Vector3)
signal prop_rotated(prop: PhysicsPropBody, yaw_deg: float)
signal prop_broken(prop: PhysicsPropBody)

@export var prop_id: String = ""
@export var display_name: String = "Wooden Crate"
@export var mass_kg: float = 18.0
@export var can_pickup: bool = true
@export var can_push_pull: bool = true
@export var can_rotate: bool = true
@export var rotate_snap_degrees: float = 90.0
@export var throw_resistance: float = 1.0
@export var push_resistance: float = 1.0
@export var carry_offset: Vector3 = Vector3(0.0, 1.05, 0.88)
@export var is_fragile: bool = false
@export var break_impact_speed: float = 9.5
@export var max_linear_speed: float = 16.0
@export var persist_state: bool = false

var is_carried: bool = false
var is_grabbed_for_push: bool = false
var is_broken: bool = false
var _interact_proxy: InteractableProp
var _saved_layer: int = 1
var _saved_mask: int = 1


func _ready() -> void:
	add_to_group("physics_prop")
	mass = maxf(mass_kg, 0.5)
	gravity_scale = 1.0
	linear_damp = 0.45
	angular_damp = 1.8
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4
	collision_layer = 1
	collision_mask = 1
	_saved_layer = collision_layer
	_saved_mask = collision_mask
	body_entered.connect(_on_body_entered)

	_interact_proxy = InteractableProp.new()
	_interact_proxy.name = "PropInteractArea"
	_interact_proxy.category = InteractableProp.Category.CARRYABLE if can_pickup else (InteractableProp.Category.PUSHABLE if can_push_pull else InteractableProp.Category.ROTATABLE)
	_interact_proxy.interact_priority = 2 if can_pickup else 1
	_interact_proxy.prompt_text = _build_prompt()
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.55
	col.shape = sph
	_interact_proxy.add_child(col)
	_interact_proxy.set_meta("physics_prop", self)
	add_child(_interact_proxy)


func _build_prompt() -> String:
	if can_pickup:
		return "Pick Up %s [E]" % display_name
	if can_push_pull:
		return "Push / Pull %s [E]" % display_name
	if can_rotate:
		return "Rotate %s [E]" % display_name
	return "Inspect %s [E]" % display_name


func get_weight_kg() -> float:
	return mass_kg


func begin_carry() -> void:
	is_carried = true
	is_grabbed_for_push = false
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	if _interact_proxy != null:
		_interact_proxy.set_deferred("monitorable", false)
	prop_picked_up.emit(self)


func end_carry(drop_pos: Vector3, throw_impulse: Vector3 = Vector3.ZERO) -> void:
	is_carried = false
	global_position = drop_pos
	collision_layer = _saved_layer
	collision_mask = _saved_mask
	freeze = false
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if _interact_proxy != null:
		_interact_proxy.set_deferred("monitorable", true)
	if throw_impulse.length() > 0.1:
		var clamped_imp: Vector3 = throw_impulse.limit_length(max_linear_speed * mass)
		apply_central_impulse(clamped_imp)
		prop_thrown.emit(self, clamped_imp)
	else:
		prop_dropped.emit(self)
	_persist_if_needed()


func begin_push_pull() -> void:
	is_grabbed_for_push = true
	sleeping = false
	lock_rotation = true


func end_push_pull() -> void:
	is_grabbed_for_push = false
	lock_rotation = false
	linear_velocity.x *= 0.25
	linear_velocity.z *= 0.25
	_persist_if_needed()


func rotate_step(direction: float = 1.0) -> float:
	if not can_rotate:
		return rotation_degrees.y
	var step_deg: float = rotate_snap_degrees if rotate_snap_degrees > 0.0 else 45.0
	rotation_degrees.y = wrapf(rotation_degrees.y + step_deg * signf(direction), 0.0, 360.0)
	sleeping = false
	prop_rotated.emit(self, rotation_degrees.y)
	_persist_if_needed()
	return rotation_degrees.y


## Clean Phase 6 extension point for magical remote manipulation
func set_remote_held(active: bool) -> void:
	freeze = active
	if not active:
		sleeping = false


func apply_external_impulse(impulse: Vector3) -> void:
	if is_carried or is_broken:
		return
	sleeping = false
	apply_central_impulse(impulse.limit_length(max_linear_speed * mass))


func _physics_process(_delta: float) -> void:
	if not freeze and linear_velocity.length() > max_linear_speed:
		linear_velocity = linear_velocity.normalized() * max_linear_speed


func _on_body_entered(body: Node) -> void:
	if is_carried or is_broken:
		return
	var impact_speed: float = linear_velocity.length()
	if body != null and body.has_method("receive_impact") and impact_speed >= 4.0:
		body.receive_impact(impact_speed * maxf(mass_kg * 0.12, 1.0), self)
	if is_fragile and impact_speed >= break_impact_speed:
		is_broken = true
		prop_broken.emit(self)
		visible = false
		collision_layer = 0
		collision_mask = 0
		freeze = true


func _persist_if_needed() -> void:
	if not persist_state or prop_id.is_empty():
		return
	var store: Node = get_node_or_null("/root/CharacterStore")
	if store != null and store.has_method("save_prop_transform"):
		store.save_prop_transform(prop_id, global_position, rotation_degrees.y)
