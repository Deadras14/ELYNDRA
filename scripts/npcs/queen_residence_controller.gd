class_name QueenResidenceController
extends Node

## Phase 3 Dedicated Royal Castle Residence Controller for QUEEN SERAPHINA.
## Guarantees the Queen ALWAYS resides inside the Royal Castle and moves ONLY between
## her 6 authorized royal locations (Throne Room, Audience Chamber, Private Chamber,
## Royal Balcony, Restricted Royal Garden, Council Chamber) according to her royal
## schedule or authorized story events. Never allows ordinary village wandering.

signal royal_zone_changed(zone_id: String, world_xz: Vector2)
signal navigation_rejected(attempted_xz: Vector2, reason: String)

const ZONE_THRONE_ROOM: String = "THRONE_ROOM"
const ZONE_AUDIENCE_CHAMBER: String = "AUDIENCE_CHAMBER"
const ZONE_PRIVATE_CHAMBER: String = "PRIVATE_CHAMBER"
const ZONE_ROYAL_BALCONY: String = "ROYAL_BALCONY"
const ZONE_ROYAL_GARDEN: String = "ROYAL_GARDEN"
const ZONE_COUNCIL_CHAMBER: String = "COUNCIL_CHAMBER"

var queen_npc: QuestNPC = null
var time_manager: WorldTimeManager = null
var castle_center_xz: Vector2 = Vector2(2.0, 32.5)
var castle_boundary_radius: float = 13.5
var allowed_zones: Dictionary = {} # zone_id -> Vector2
var current_zone_id: String = ZONE_THRONE_ROOM
var active_story_event: String = ""


func setup(npc: QuestNPC, tm: WorldTimeManager, center_xz: Vector2, zones: Dictionary, boundary_radius: float = 13.5) -> void:
	queen_npc = npc
	time_manager = tm
	castle_center_xz = center_xz
	allowed_zones = zones.duplicate(true)
	castle_boundary_radius = boundary_radius
	if queen_npc != null:
		queen_npc.wander_radius = 0.0
		queen_npc.residence_locked = true
	if time_manager != null and not time_manager.hour_changed.is_connected(_on_hour_changed):
		time_manager.hour_changed.connect(_on_hour_changed)
	var start_hour: int = time_manager.current_hour if time_manager != null else 9
	evaluate_royal_schedule(start_hour, true)


func is_position_inside_castle(pos_xz: Vector2) -> bool:
	return pos_xz.distance_to(castle_center_xz) <= castle_boundary_radius


func get_zone_for_hour(hour: int) -> String:
	# Default Queen Schedule:
	# MORNING (6..11): Throne Room
	# MIDDAY (11..14): Audience Chamber
	# AFTERNOON (14..18): Council Chamber (14..16) / Restricted Royal Garden (16..18)
	# EVENING (18..21) & NIGHT (21..6): Private Royal Chamber
	if hour >= 6 and hour < 11:
		return ZONE_THRONE_ROOM
	if hour >= 11 and hour < 14:
		return ZONE_AUDIENCE_CHAMBER
	if hour >= 14 and hour < 16:
		return ZONE_COUNCIL_CHAMBER
	if hour >= 16 and hour < 18:
		return ZONE_ROYAL_GARDEN
	return ZONE_PRIVATE_CHAMBER


func evaluate_royal_schedule(hour: int, instant_place: bool = false) -> void:
	if not active_story_event.is_empty():
		return
	var target_zone: String = get_zone_for_hour(hour)
	move_to_royal_zone(target_zone, instant_place)


func move_to_royal_zone(zone_id: String, instant_place: bool = false) -> bool:
	if not allowed_zones.has(zone_id):
		navigation_rejected.emit(Vector2.ZERO, "Unauthorized royal zone: %s" % zone_id)
		return false
	var dest_xz: Vector2 = allowed_zones[zone_id] as Vector2
	if not request_move_to(dest_xz, false, instant_place):
		return false
	current_zone_id = zone_id
	royal_zone_changed.emit(zone_id, dest_xz)
	return true


func request_move_to(target_xz: Vector2, story_authorized: bool = false, instant_place: bool = false) -> bool:
	if not story_authorized and not is_position_inside_castle(target_xz):
		navigation_rejected.emit(target_xz, "Destination outside Royal Castle boundary")
		return false
	if queen_npc == null or not is_instance_valid(queen_npc):
		return false
	if instant_place:
		var gy: float = queen_npc.global_position.y
		if queen_npc._height_sampler.is_valid():
			gy = float(queen_npc._height_sampler.call(target_xz.x, target_xz.y))
		queen_npc.global_position = Vector3(target_xz.x, gy, target_xz.y)
		queen_npc._has_move_target = false
		queen_npc._set_state("NPC_IDLE")
	else:
		queen_npc._move_target_xz = target_xz
		queen_npc._has_move_target = true
		queen_npc._scheduled_arrival_state = "NPC_IDLE"
		queen_npc._set_state("NPC_WALKING")
	return true


func trigger_story_event(event_id: String, zone_id: String) -> bool:
	if not allowed_zones.has(zone_id):
		return false
	active_story_event = event_id
	return move_to_royal_zone(zone_id, false)


func end_story_event() -> void:
	active_story_event = ""
	var h: int = time_manager.current_hour if time_manager != null else 9
	evaluate_royal_schedule(h, false)


func _on_hour_changed(hour: int, _day: int) -> void:
	evaluate_royal_schedule(hour, false)
