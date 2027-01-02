class_name CombatSlotManager
extends RefCounted

## Lightweight radial combat-slot coordinator around a target (player).
## Prevents multiple enemies from stacking on the exact same world position during melee combat.

const MAX_SLOTS: int = 8

static var _slot_owners: Dictionary = {} # slot_index (int) -> enemy_instance_id (int)


static func clear_all() -> void:
	_slot_owners.clear()


static func release_slot(enemy_id: int) -> void:
	for idx in _slot_owners.keys():
		if int(_slot_owners[idx]) == enemy_id:
			_slot_owners.erase(idx)


static func get_combat_position(enemy: Node3D, target: Node3D, desired_radius: float) -> Vector3:
	if enemy == null or target == null:
		return Vector3.ZERO
	var eid: int = enemy.get_instance_id()
	# Clean dead/freed owners
	for idx in _slot_owners.keys():
		var owner_id: int = int(_slot_owners[idx])
		if instance_from_id(owner_id) == null:
			_slot_owners.erase(idx)

	# Reuse existing slot if already assigned
	var assigned: int = -1
	for idx in _slot_owners.keys():
		if int(_slot_owners[idx]) == eid:
			assigned = int(idx)
			break

	if assigned < 0:
		# Pick the closest unoccupied angular slot around the target
		var to_enemy: Vector3 = enemy.global_position - target.global_position
		var base_angle: float = atan2(to_enemy.x, to_enemy.z)
		var best_slot: int = 0
		var best_diff: float = 1e+6
		for i in range(MAX_SLOTS):
			if _slot_owners.has(i):
				continue
			var slot_angle: float = (float(i) / float(MAX_SLOTS)) * TAU
			var diff: float = absf(wrapf(slot_angle - base_angle, -PI, PI))
			if diff < best_diff:
				best_diff = diff
				best_slot = i
		assigned = best_slot
		_slot_owners[assigned] = eid

	var angle: float = (float(assigned) / float(MAX_SLOTS)) * TAU
	var offset := Vector3(sin(angle) * desired_radius, 0.0, cos(angle) * desired_radius)
	return target.global_position + offset
