class_name LockOnController
extends Node

## ELYNDRA Phase 10 — Third-Person Combat Lock-On Targeting Controller
## Acquires nearest visible, alive EnemyBase within range + line-of-sight,
## supports manual target switching, auto-releases dead/out-of-range targets,
## and renders a clean floating 3D target reticle.

signal lock_on_changed(target: EnemyBase)

@export var acquisition_range: float = 18.0
@export var break_range: float = 22.0

var _player: Node3D
var _target: EnemyBase = null
var _reticle: MeshInstance3D = null


func setup(player: Node3D) -> void:
	_player = player


func is_locked_on() -> bool:
	return _target != null and is_instance_valid(_target) and not _target.is_defeated()


func get_target() -> EnemyBase:
	return _target if is_locked_on() else null


func toggle_lock_on() -> bool:
	if is_locked_on():
		release_lock_on()
		return false
	return acquire_nearest_target()


func acquire_nearest_target() -> bool:
	var candidates: Array[EnemyBase] = _gather_valid_targets()
	if candidates.is_empty():
		return false
	_set_target(candidates[0])
	return true


func switch_target() -> bool:
	var candidates: Array[EnemyBase] = _gather_valid_targets()
	if candidates.size() <= 1:
		return false
	var idx: int = candidates.find(_target)
	var next_t: EnemyBase = candidates[(idx + 1) % candidates.size()]
	_set_target(next_t)
	return true


func release_lock_on() -> void:
	if _target != null or _reticle != null:
		_target = null
		_clear_reticle()
		lock_on_changed.emit(null)


func _physics_process(_delta: float) -> void:
	if _target == null:
		return
	if not is_instance_valid(_target) or _target.is_defeated():
		release_lock_on()
		return
	if _player != null and _player.global_position.distance_to(_target.global_position) > break_range:
		release_lock_on()
		return
	if _reticle != null and is_instance_valid(_reticle):
		_reticle.rotation.y += 0.05


func _gather_valid_targets() -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	if _player == null or not _player.is_inside_tree():
		return out
	var list: Array = []
	for n in get_tree().get_nodes_in_group("enemies"):
		if not (n is EnemyBase):
			continue
		var e: EnemyBase = n as EnemyBase
		if e.is_defeated() or not e.visible:
			continue
		var d: float = _player.global_position.distance_to(e.global_position)
		if d > acquisition_range:
			continue
		if not _has_los(e):
			continue
		list.append({"enemy": e, "dist": d})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	for item in list:
		out.append(item["enemy"] as EnemyBase)
	return out


func _has_los(enemy: EnemyBase) -> bool:
	if _player == null or _player.get_world_3d() == null:
		return true
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var origin: Vector3 = _player.global_position + Vector3(0.0, 1.25, 0.0)
	var dest: Vector3 = enemy.global_position + Vector3(0.0, 1.15, 0.0)
	var q := PhysicsRayQueryParameters3D.create(origin, dest, 1)
	q.exclude = [_player.get_rid(), enemy.get_rid()]
	return space.intersect_ray(q).is_empty()


func _set_target(next_t: EnemyBase) -> void:
	_target = next_t
	_clear_reticle()
	if _target != null and is_instance_valid(_target):
		_reticle = MeshInstance3D.new()
		_reticle.name = "LockOnReticle"
		var tm := TorusMesh.new()
		tm.inner_radius = 0.22
		tm.outer_radius = 0.30
		_reticle.mesh = tm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#ffe082")
		mat.emission_enabled = true
		mat.emission = Color("#ffd54f")
		mat.emission_energy_multiplier = 2.6
		_reticle.material_override = mat
		_reticle.position = Vector3(0.0, 2.25, 0.0)
		_target.add_child(_reticle)
	lock_on_changed.emit(_target)


func _clear_reticle() -> void:
	if _reticle != null and is_instance_valid(_reticle):
		_reticle.queue_free()
	_reticle = null
