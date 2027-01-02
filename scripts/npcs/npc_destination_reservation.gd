class_name NPCDestinationReservationManager
extends RefCounted

## Phase 7 NPC Destination Reservation & Anti-Crowding Manager.
## Prevents multiple NPCs from reserving or standing on the exact same coordinates
## and prevents crowding near shop entrances and quest givers.

const MIN_RESERVATION_SPACING: float = 1.65

static var _reservations: Dictionary = {} # npc_id (String) -> Vector2


static func clear_all() -> void:
	_reservations.clear()


static func release(npc_id: String) -> void:
	_reservations.erase(npc_id)


static func reserve_position(npc_id: String, desired_xz: Vector2) -> Vector2:
	if npc_id.is_empty():
		return desired_xz
	var chosen: Vector2 = desired_xz
	if not _is_conflicting(npc_id, chosen):
		_reservations[npc_id] = chosen
		return chosen

	# Search concentric ring offsets around desired_xz for a clean unoccupied spot
	for ring in [1.75, 2.55]:
		for i in range(8):
			var ang: float = (float(i) / 8.0) * TAU
			var cand: Vector2 = desired_xz + Vector2(cos(ang) * ring, sin(ang) * ring)
			if not _is_conflicting(npc_id, cand):
				_reservations[npc_id] = cand
				return cand

	_reservations[npc_id] = chosen
	return chosen


static func get_reservation(npc_id: String) -> Vector2:
	return _reservations.get(npc_id, Vector2.ZERO) as Vector2


static func _is_conflicting(npc_id: String, pos_xz: Vector2) -> bool:
	for other_id in _reservations.keys():
		if String(other_id) == npc_id:
			continue
		var other_pos: Vector2 = _reservations[other_id] as Vector2
		if pos_xz.distance_to(other_pos) < MIN_RESERVATION_SPACING:
			return true
	return false
