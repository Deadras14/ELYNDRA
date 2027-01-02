class_name CompassHUD
extends Control

## ELYNDRA Phase 4 — Real-Time Fantasy Compass Ribbon
## Displays N/NE/E/SE/S/SW/W/NW bearings driven by live camera/player yaw,
## plus active Tracked Destination, Tracked Quest direction, and nearby Discovered Landmarks.

const COMPASS_WIDTH: float = 340.0
const COMPASS_HEIGHT: float = 34.0
const FOV_SPAN_RAD: float = deg_to_rad(130.0)
const NEARBY_LANDMARK_DIST: float = 36.0

const CARDINALS := [
	{"label": "N", "angle": 0.0, "major": true},
	{"label": "NE", "angle": PI * 0.25, "major": false},
	{"label": "E", "angle": PI * 0.50, "major": true},
	{"label": "SE", "angle": PI * 0.75, "major": false},
	{"label": "S", "angle": PI, "major": true},
	{"label": "SW", "angle": -PI * 0.75, "major": false},
	{"label": "W", "angle": -PI * 0.50, "major": true},
	{"label": "NW", "angle": -PI * 0.25, "major": false},
]

var _player: Node3D
var _font: Font
var _heading_rad: float = 0.0
var _dist_label: Label


func _ready() -> void:
	name = "CompassHUD"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -COMPASS_WIDTH * 0.5
	offset_right = COMPASS_WIDTH * 0.5
	offset_top = 8.0
	offset_bottom = 8.0 + COMPASS_HEIGHT
	_font = ThemeDB.fallback_font

	_dist_label = Label.new()
	_dist_label.name = "CompassTargetDistance"
	_dist_label.anchor_left = 0.5
	_dist_label.anchor_right = 0.5
	_dist_label.offset_left = -120.0
	_dist_label.offset_right = 120.0
	_dist_label.offset_top = 18.0
	_dist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dist_label.add_theme_font_size_override("font_size", 10)
	_dist_label.add_theme_color_override("font_color", Color("#ffe08a"))
	_dist_label.add_theme_constant_override("outline_size", 2)
	_dist_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	add_child(_dist_label)


func bind_player(player: Node3D) -> void:
	_player = player


func get_heading_degrees() -> float:
	_update_heading()
	return fposmod(rad_to_deg(_heading_rad), 360.0)


func _update_heading() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var cam_pivot: Node3D = _player.get_node_or_null("CameraPivot") as Node3D
	if cam_pivot != null:
		# Godot -Z is North (heading 0); rotating CameraPivot yaw CCW turns left toward West (-PI/2)
		_heading_rad = wrapf(-cam_pivot.rotation.y, -PI, PI)
	else:
		_heading_rad = wrapf(-_player.rotation.y, -PI, PI)


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_update_heading()
	queue_redraw()


func _bearing_to_world_xz(from_xz: Vector2, target_xz: Vector2) -> float:
	var d: Vector2 = target_xz - from_xz
	if d.length() < 0.01:
		return 0.0
	# North = (0, -1) => 0 rad, East = (+1, 0) => +PI/2
	return atan2(d.x, -d.y)


func _angle_to_x(target_bearing: float) -> float:
	var diff: float = wrapf(target_bearing - _heading_rad, -PI, PI)
	return size.x * 0.5 + (diff / (FOV_SPAN_RAD * 0.5)) * (size.x * 0.46)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	# Translucent fantasy slate bar with subtle gold border
	draw_rect(Rect2(0.0, 0.0, w, 20.0), Color(0.05, 0.08, 0.11, 0.72))
	draw_line(Vector2(0.0, 20.0), Vector2(w, 20.0), Color(0.78, 0.66, 0.42, 0.65), 1.5)
	# Center notch indicator
	draw_line(Vector2(w * 0.5, 0.0), Vector2(w * 0.5, 5.0), Color("#ffe08a"), 2.0)

	# 1. Cardinal & Intercardinal directions
	for c in CARDINALS:
		var ang: float = float(c["angle"])
		var diff: float = wrapf(ang - _heading_rad, -PI, PI)
		if absf(diff) > FOV_SPAN_RAD * 0.55:
			continue
		var x: float = _angle_to_x(ang)
		var is_major: bool = bool(c["major"])
		var lbl: String = str(c["label"])
		var col: Color = Color("#ffe08a") if lbl == "N" else (Color("#eef4f8") if is_major else Color(0.70, 0.78, 0.82, 0.8))
		var fsize: int = 12 if is_major else 9
		if _font != null:
			draw_string(_font, Vector2(x - (4.5 if lbl.length() == 1 else 7.5), 14.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)

	if _player == null or not is_instance_valid(_player):
		return
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store == null:
		return

	var p2 := Vector2(_player.global_position.x, _player.global_position.z)
	var wp: Dictionary = store.ensure_world_progress(store.get_active_profile())
	var disc: Array = wp.get("discovered_locations", []) as Array
	var used_x: Array[float] = []

	# 2. Nearby Discovered Landmarks (filtered within NEARBY_LANDMARK_DIST, non-overlapping)
	for lid_v in disc:
		var lid: String = String(lid_v)
		if not CharacterProfileStore.VERDANT_LOCATIONS.has(lid):
			continue
		var info: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS[lid] as Dictionary
		var pos2: Vector2 = info.get("pos", Vector2.ZERO) as Vector2
		var dist: float = p2.distance_to(pos2)
		if dist > NEARBY_LANDMARK_DIST or dist < 2.5:
			continue
		var x: float = _angle_to_x(_bearing_to_world_xz(p2, pos2))
		if x < 12.0 or x > w - 12.0:
			continue
		var overlap: bool = false
		for ux in used_x:
			if absf(ux - x) < 14.0:
				overlap = true
				break
		if overlap:
			continue
		used_x.append(x)
		draw_circle(Vector2(x, 10.0), 3.0, Color("#7ae8dc"))

	# 3. Tracked Quest Objective (Gold Diamond)
	var q_target: Dictionary = store.get_tracked_quest_target()
	var readout_parts: Array[String] = []
	if not q_target.is_empty():
		var qpos: Vector2 = q_target.get("pos", Vector2.ZERO) as Vector2
		var qdist: float = p2.distance_to(qpos)
		var qx: float = clampf(_angle_to_x(_bearing_to_world_xz(p2, qpos)), 10.0, w - 10.0)
		var diamond := PackedVector2Array([
			Vector2(qx, 4.0), Vector2(qx + 5.0, 10.0), Vector2(qx, 16.0), Vector2(qx - 5.0, 10.0)
		])
		draw_colored_polygon(diamond, Color("#ffd54f"))
		readout_parts.append("Quest: %s (%dm)" % [str(q_target.get("name", "")), int(roundf(qdist))])

	# 4. Tracked Custom/Landmark Destination (Emerald Pin)
	var td: Dictionary = store.get_tracked_destination()
	if not td.is_empty() and td.has("x") and td.has("z"):
		var tpos := Vector2(float(td["x"]), float(td["z"]))
		var tdist: float = p2.distance_to(tpos)
		var tx: float = clampf(_angle_to_x(_bearing_to_world_xz(p2, tpos)), 10.0, w - 10.0)
		draw_circle(Vector2(tx, 10.0), 4.5, Color("#3ce896"))
		draw_arc(Vector2(tx, 10.0), 6.5, 0.0, TAU, 16, Color("#ffffff"), 1.2)
		readout_parts.insert(0, "Pin: %s (%dm)" % [str(td.get("name", "Waypoint")), int(roundf(tdist))])

	if _dist_label != null:
		_dist_label.text = readout_parts[0] if not readout_parts.is_empty() else ""
		_dist_label.visible = not readout_parts.is_empty()
