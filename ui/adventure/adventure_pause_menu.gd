class_name AdventurePauseMenu
extends PanelContainer

## ELYNDRA — Full-Screen Zelda-Inspired Adventure Menu
## Tabs: World Map (interactive zoom/pan + Fast Travel), Inventory, Adventure Log (Journal),
## Character Status, Abilities, and System (Settings / Save Game / Return).

signal fast_travel_requested(waystone_id: String)
signal game_saved()
signal menu_closed()

const SLATE_BG := Color(0.05, 0.08, 0.11, 0.94)
const GOLD_BORDER := Color("#c8a86b")
const EMERALD_ACCENT := Color("#2ecc71")
const ATLAS_TEX_PATH := "res://assets/ui/world_map/verdant_reach_atlas.png"
const MARKER_DIR := "res://assets/ui/world_map/markers/"

var _atlas_tex: Texture2D = null
var _marker_textures: Dictionary = {}
var _map_discovered_list: VBoxContainer = null

var _player: PlayerController = null
var _tab_buttons: Dictionary = {}
var _tab_pages: Dictionary = {}
var _active_tab: String = "Map"

# World Map state
var _map_canvas: Control
var _map_zoom: float = 1.0
var _map_pan: Vector2 = Vector2.ZERO
var _map_dragging: bool = false
var _map_last_drag: Vector2 = Vector2.ZERO
var _selected_loc_id: String = "arrival_clearing"
var _selected_custom_pin_id: String = ""
var _pin_placement_mode: bool = false
var _pin_category: String = "General"
var _confirm_fast_travel: bool = false
var _map_detail_lbl: Label
var _fast_travel_btn: Button
var _pin_mode_btn: Button
var _pin_cat_btn: Button
var _track_dest_btn: Button
var _remove_pin_btn: Button

# Inventory state
var _inv_equip_lbl: Label
var _inv_grid: GridContainer
var _inv_detail_lbl: Label
var _inv_action_btn: Button
var _selected_item_id: String = ""

# Journal state
var _journal_filter: String = "All"
var _journal_list: VBoxContainer

# Status & Abilities state
var _status_lbl: Label
var _abilities_lbl: Label

# Settings state
var _shake_chk: CheckButton
var _mute_chk: CheckButton
var _quality_chk: CheckButton
var _save_feedback_lbl: Label


func _ready() -> void:
	name = "AdventurePauseMenu"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 24.0
	offset_top = 18.0
	offset_right = -24.0
	offset_bottom = -18.0
	visible = false
	add_theme_stylebox_override("panel", _make_style(GOLD_BORDER, 14, 2))
	_build_layout()


func bind_player(player_node: PlayerController) -> void:
	_player = player_node


func open_tab(tab_name: String = "Map") -> void:
	visible = true
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.18).set_ease(Tween.EASE_OUT)
	_switch_tab(tab_name)


func close_menu() -> void:
	visible = false
	menu_closed.emit()


func _get_store() -> CharacterProfileStore:
	return get_node_or_null("/root/CharacterStore") as CharacterProfileStore


func _make_style(border_col: Color = GOLD_BORDER, radius: int = 10, bw: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = SLATE_BG
	s.border_color = border_col
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 10.0
	s.content_margin_bottom = 10.0
	return s


func _make_btn(btn_name: String, txt: String, primary: bool = false) -> Button:
	var b := Button.new()
	b.name = btn_name
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, 30.0)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", Color("#fff8e4"))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.13, 0.36, 0.24, 0.94) if primary else Color(0.09, 0.13, 0.17, 0.90)
	st.border_color = Color("#ecd080") if primary else GOLD_BORDER
	st.set_border_width_all(2 if primary else 1)
	st.set_corner_radius_all(8)
	var hov := st.duplicate() as StyleBoxFlat
	hov.bg_color = st.bg_color.lightened(0.14)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	return b


func _build_layout() -> void:
	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 8)
	add_child(root_box)

	# Top Bar: Tabs + Return to Game
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	root_box.add_child(top_bar)

	for tab_id in ["Map", "Inventory", "Journal", "Status", "Abilities", "System"]:
		var tb: Button = _make_btn("PauseTab_" + tab_id, tab_id)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tid: String = tab_id
		tb.pressed.connect(func() -> void: _switch_tab(tid))
		top_bar.add_child(tb)
		_tab_buttons[tab_id] = tb

	var close_btn: Button = _make_btn("PauseReturnBtn", "Return [ESC]", true)
	close_btn.custom_minimum_size = Vector2(108.0, 30.0)
	close_btn.pressed.connect(close_menu)
	top_bar.add_child(close_btn)

	# Content Stack
	var content_host := Control.new()
	content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(content_host)

	_build_map_page(content_host)
	_build_inventory_page(content_host)
	_build_journal_page(content_host)
	_build_status_page(content_host)
	_build_abilities_page(content_host)
	_build_system_page(content_host)


func _switch_tab(tab_id: String) -> void:
	_active_tab = tab_id
	for k in _tab_pages.keys():
		var page: Control = _tab_pages[k] as Control
		page.visible = (String(k) == tab_id)
	for k in _tab_buttons.keys():
		var b: Button = _tab_buttons[k] as Button
		var active: bool = (String(k) == tab_id)
		b.modulate = Color(1.22, 1.24, 0.96) if active else Color(0.84, 0.86, 0.88)

	if tab_id == "Map":
		_refresh_map()
	elif tab_id == "Inventory":
		_refresh_inventory()
	elif tab_id == "Journal":
		_refresh_journal()
	elif tab_id == "Status":
		_refresh_status()
	elif tab_id == "Abilities":
		_refresh_abilities()
	elif tab_id == "System":
		_refresh_system()


# === TAB 1: INTERACTIVE WORLD MAP ===
func _build_map_page(host: Control) -> void:
	_atlas_tex = load(ATLAS_TEX_PATH) as Texture2D
	for key in ["player", "waypoint", "quest-available", "quest-complete", "boss", "treasure-spot", "map-pin"]:
		var t: Texture2D = load(MARKER_DIR + key + ".png") as Texture2D
		if t != null:
			_marker_textures[key] = t

	var hbox := HBoxContainer.new()
	hbox.name = "MapPage"
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 10)
	host.add_child(hbox)
	_tab_pages["Map"] = hbox

	# Left Interactive Map Viewport
	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mstyle := _make_style(GOLD_BORDER, 10, 1)
	mstyle.bg_color = Color(0.08, 0.14, 0.12, 0.96)
	mstyle.set_content_margin_all(4)
	map_frame.add_theme_stylebox_override("panel", mstyle)
	hbox.add_child(map_frame)

	_map_canvas = Control.new()
	_map_canvas.name = "WorldMapCanvas"
	_map_canvas.clip_contents = true
	_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_canvas.draw.connect(_draw_world_map)
	_map_canvas.gui_input.connect(_on_map_gui_input)
	map_frame.add_child(_map_canvas)

	# Zoom controls overlay inside map frame
	var zoom_row := HBoxContainer.new()
	zoom_row.anchor_left = 0.0
	zoom_row.anchor_top = 1.0
	zoom_row.anchor_bottom = 1.0
	zoom_row.offset_left = 10.0
	zoom_row.offset_top = -38.0
	zoom_row.offset_bottom = -8.0
	zoom_row.add_theme_constant_override("separation", 5)
	_map_canvas.add_child(zoom_row)

	var zin: Button = _make_btn("MapZoomInBtn", "+")
	zin.custom_minimum_size = Vector2(32.0, 28.0)
	zin.pressed.connect(func() -> void:
		_map_zoom = clampf(_map_zoom + 0.25, 0.75, 2.25)
		_map_canvas.queue_redraw()
	)
	zoom_row.add_child(zin)

	var zout: Button = _make_btn("MapZoomOutBtn", "−")
	zout.custom_minimum_size = Vector2(32.0, 28.0)
	zout.pressed.connect(func() -> void:
		_map_zoom = clampf(_map_zoom - 0.25, 0.75, 2.25)
		_map_canvas.queue_redraw()
	)
	zoom_row.add_child(zout)

	var zrst: Button = _make_btn("MapResetBtn", "Reset")
	zrst.custom_minimum_size = Vector2(54.0, 28.0)
	zrst.pressed.connect(func() -> void:
		_map_zoom = 1.0
		_map_pan = Vector2.ZERO
		_map_canvas.queue_redraw()
	)
	zoom_row.add_child(zrst)

	var center_btn: Button = _make_btn("MapCenterPlayerBtn", "Center")
	center_btn.custom_minimum_size = Vector2(58.0, 28.0)
	center_btn.pressed.connect(center_on_player)
	zoom_row.add_child(center_btn)

	_pin_mode_btn = _make_btn("MapPinModeBtn", "Add Pin")
	_pin_mode_btn.custom_minimum_size = Vector2(66.0, 28.0)
	_pin_mode_btn.pressed.connect(func() -> void:
		_pin_placement_mode = not _pin_placement_mode
		_pin_mode_btn.text = "Placing..." if _pin_placement_mode else "Add Pin"
		_pin_mode_btn.modulate = Color(1.25, 1.15, 0.75) if _pin_placement_mode else Color.WHITE
	)
	zoom_row.add_child(_pin_mode_btn)

	_pin_cat_btn = _make_btn("MapPinCatBtn", _pin_category)
	_pin_cat_btn.custom_minimum_size = Vector2(74.0, 28.0)
	_pin_cat_btn.pressed.connect(func() -> void:
		var idx: int = CharacterProfileStore.CUSTOM_MARKER_CATEGORIES.find(_pin_category)
		_pin_category = String(CharacterProfileStore.CUSTOM_MARKER_CATEGORIES[(idx + 1) % CharacterProfileStore.CUSTOM_MARKER_CATEGORIES.size()])
		_pin_cat_btn.text = _pin_category
	)
	zoom_row.add_child(_pin_cat_btn)

	# Right Location Details + Fast Travel Card
	var detail_card := PanelContainer.new()
	detail_card.custom_minimum_size = Vector2(235.0, 0.0)
	detail_card.add_theme_stylebox_override("panel", _make_style(GOLD_BORDER, 10, 1))
	hbox.add_child(detail_card)

	var dvbox := VBoxContainer.new()
	dvbox.add_theme_constant_override("separation", 8)
	detail_card.add_child(dvbox)

	var mhdr := Label.new()
	mhdr.text = "THE VERDANT REACH"
	mhdr.add_theme_font_size_override("font_size", 13)
	mhdr.add_theme_color_override("font_color", Color("#f6dc96"))
	dvbox.add_child(mhdr)

	_map_detail_lbl = Label.new()
	_map_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_detail_lbl.add_theme_font_size_override("font_size", 10)
	_map_detail_lbl.add_theme_color_override("font_color", Color(0.90, 0.92, 0.88))
	dvbox.add_child(_map_detail_lbl)

	var disc_hdr := Label.new()
	disc_hdr.text = "DISCOVERED LOCATIONS"
	disc_hdr.add_theme_font_size_override("font_size", 10)
	disc_hdr.add_theme_color_override("font_color", GOLD_BORDER)
	dvbox.add_child(disc_hdr)

	_map_discovered_list = VBoxContainer.new()
	_map_discovered_list.add_theme_constant_override("separation", 4)
	_map_discovered_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dvbox.add_child(_map_discovered_list)

	_track_dest_btn = _make_btn("MapTrackBtn", "Track Destination")
	_track_dest_btn.pressed.connect(_on_track_destination_pressed)
	dvbox.add_child(_track_dest_btn)

	_remove_pin_btn = _make_btn("MapRemovePinBtn", "Remove Custom Pin")
	_remove_pin_btn.visible = false
	_remove_pin_btn.pressed.connect(_on_remove_pin_pressed)
	dvbox.add_child(_remove_pin_btn)

	_fast_travel_btn = _make_btn("MapFastTravelBtn", "Fast Travel to Waystone", true)
	_fast_travel_btn.pressed.connect(_on_fast_travel_pressed)
	dvbox.add_child(_fast_travel_btn)


func _world_to_map(world_xz: Vector2) -> Vector2:
	var c: Vector2 = _map_canvas.size * 0.5 + _map_pan
	var scale_px: float = minf(_map_canvas.size.x, _map_canvas.size.y) / 96.0 * _map_zoom
	return c + world_xz * scale_px


func _map_to_world(map_pos: Vector2) -> Vector2:
	var c: Vector2 = _map_canvas.size * 0.5 + _map_pan
	var scale_px: float = maxf(minf(_map_canvas.size.x, _map_canvas.size.y) / 96.0 * _map_zoom, 0.01)
	return (map_pos - c) / scale_px


func center_on_player() -> void:
	if _player == null or not is_instance_valid(_player) or _map_canvas == null:
		return
	var scale_px: float = minf(_map_canvas.size.x, _map_canvas.size.y) / 96.0 * _map_zoom
	_map_pan = -Vector2(_player.global_position.x, _player.global_position.z) * scale_px
	_map_canvas.queue_redraw()


func _draw_world_map() -> void:
	if _map_canvas == null:
		return
	var sz: Vector2 = _map_canvas.size
	var map_side: float = minf(sz.x, sz.y) * _map_zoom
	var tl: Vector2 = _world_to_map(Vector2(-48.0, -48.0))
	var map_rect := Rect2(tl, Vector2(map_side, map_side))

	# 1. Handcrafted aged-parchment Verdant Reach Atlas (exact [-48..+48] bounds)
	if _atlas_tex != null:
		_map_canvas.draw_texture_rect(_atlas_tex, map_rect, false)
	else:
		_map_canvas.draw_rect(map_rect, Color(0.76, 0.68, 0.52))

	var store: CharacterProfileStore = _get_store()
	var wp: Dictionary = store.ensure_world_progress(store.get_active_profile()) if store != null else {}
	var disc: Array = wp.get("discovered_locations", ["arrival_clearing"]) as Array
	var unlocked_ws: Array = wp.get("unlocked_waystones", ["arrival_waystone"]) as Array

	# 2. Persistent Grid-Based Fog of War (16x16 terrain exploration cells)
	if store != null:
		var g_sz: int = CharacterProfileStore.FOG_GRID_SIZE
		var cell_px: float = map_side / float(g_sz)
		for cz in range(g_sz):
			for cx in range(g_sz):
				if not store.is_fog_cell_explored(cx, cz):
					var cell_rect := Rect2(tl + Vector2(float(cx) * cell_px, float(cz) * cell_px), Vector2(cell_px + 0.6, cell_px + 0.6))
					_map_canvas.draw_rect(cell_rect, Color(0.10, 0.13, 0.13, 0.74))

	# 3. Draw discovered location markers using real licensed cartography icons
	for loc_id in disc:
		var lid: String = String(loc_id)
		if not CharacterProfileStore.VERDANT_LOCATIONS.has(lid):
			continue
		var info: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS[lid] as Dictionary
		var mp: Vector2 = _world_to_map(info.get("pos", Vector2.ZERO) as Vector2)
		var ltype: String = str(info.get("type", "landmark"))
		var is_sel: bool = lid == _selected_loc_id
		if is_sel:
			_map_canvas.draw_arc(mp, 18.0, 0.0, TAU, 24, Color("#ffe899"), 2.5)
			_map_canvas.draw_circle(mp, 16.0, Color(0.98, 0.88, 0.50, 0.22))

		var icon_key: String = "map-pin"
		if info.has("waystone_id"):
			var ws_id: String = str(info.get("waystone_id", ""))
			icon_key = "waypoint" if unlocked_ws.has(ws_id) else "map-pin"
		elif lid == "mossy_hollow":
			icon_key = "treasure-spot"
		elif ltype == "encounter":
			icon_key = "boss"
		var icon_tex: Texture2D = _marker_textures.get(icon_key) as Texture2D
		if icon_tex != null:
			_map_canvas.draw_texture_rect(icon_tex, Rect2(mp - Vector2(13.0, 13.0), Vector2(26.0, 26.0)), false)
		else:
			_map_canvas.draw_circle(mp, 6.5, Color("#f4dc96"))

	# 4. Custom User Map Markers & Tracked Destination Highlight
	if store != null:
		for cm in store.get_custom_markers():
			if cm is Dictionary:
				var cmd: Dictionary = cm as Dictionary
				var cid: String = str(cmd.get("id", ""))
				var cmp: Vector2 = _world_to_map(Vector2(float(cmd.get("x", 0.0)), float(cmd.get("z", 0.0))))
				if cid == _selected_custom_pin_id:
					_map_canvas.draw_arc(cmp, 15.0, 0.0, TAU, 20, Color("#ffe899"), 2.2)
				_map_canvas.draw_circle(cmp, 6.5, Color("#ff9f43"))
				_map_canvas.draw_arc(cmp, 7.5, 0.0, TAU, 16, Color("#fff2cc"), 1.5)
		var td: Dictionary = store.get_tracked_destination()
		if not td.is_empty() and td.has("x") and td.has("z"):
			var tpos_map: Vector2 = _world_to_map(Vector2(float(td["x"]), float(td["z"])))
			_map_canvas.draw_arc(tpos_map, 20.0, 0.0, TAU, 24, Color("#3ce896"), 2.4)

	# 5. Active Quest Marker (synced with tracked quest)
	var qt: Dictionary = store.get_tracked_quest_target() if store != null else {}
	var quest_key: String = "quest-complete" if bool(wp.get("shrine_activated", false)) and str(qt.get("quest_id", "")) == "main_shrine" else "quest-available"
	var q_tex: Texture2D = _marker_textures.get(quest_key) as Texture2D
	var qp: Vector2 = _world_to_map(qt.get("pos", Vector2(0.0, -21.5)) as Vector2) + Vector2(14.0, -14.0)
	if q_tex != null:
		_map_canvas.draw_texture_rect(q_tex, Rect2(qp - Vector2(11.0, 11.0), Vector2(22.0, 22.0)), false)

	# 5. Live Player Position Marker
	if _player != null and is_instance_valid(_player):
		var pp: Vector2 = _world_to_map(Vector2(_player.global_position.x, _player.global_position.z))
		var p_tex: Texture2D = _marker_textures.get("player") as Texture2D
		if p_tex != null:
			_map_canvas.draw_texture_rect(p_tex, Rect2(pp - Vector2(13.0, 13.0), Vector2(26.0, 26.0)), false)
		else:
			_map_canvas.draw_circle(pp, 6.0, EMERALD_ACCENT)


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_map_dragging = true
				_map_last_drag = mb.position
				_try_select_map_location(mb.position)
			else:
				_map_dragging = false
	elif event is InputEventMouseMotion and _map_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_map_pan += mm.position - _map_last_drag
		_map_last_drag = mm.position
		_map_canvas.queue_redraw()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_map_dragging = true
			_map_last_drag = st.position
			_try_select_map_location(st.position)
		else:
			_map_dragging = false
	elif event is InputEventScreenDrag and _map_dragging:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_map_pan += sd.relative
		_map_canvas.queue_redraw()


func _try_select_map_location(click_pos: Vector2) -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	if _pin_placement_mode:
		var world_xz: Vector2 = _map_to_world(click_pos)
		var added: Dictionary = store.add_custom_marker(world_xz, _pin_category)
		_pin_placement_mode = false
		if _pin_mode_btn != null:
			_pin_mode_btn.text = "Add Pin"
			_pin_mode_btn.modulate = Color.WHITE
		if not added.is_empty():
			_selected_custom_pin_id = str(added.get("id", ""))
			_selected_loc_id = ""
			_confirm_fast_travel = false
			_refresh_map()
		return

	# Check custom pins first
	for cm in store.get_custom_markers():
		if cm is Dictionary:
			var cmd: Dictionary = cm as Dictionary
			var cmp: Vector2 = _world_to_map(Vector2(float(cmd.get("x", 0.0)), float(cmd.get("z", 0.0))))
			if cmp.distance_to(click_pos) <= 15.0:
				_selected_custom_pin_id = str(cmd.get("id", ""))
				_selected_loc_id = ""
				_confirm_fast_travel = false
				_refresh_map()
				return

	var wp: Dictionary = store.ensure_world_progress(store.get_active_profile())
	var disc: Array = wp.get("discovered_locations", ["arrival_clearing"]) as Array
	for loc_id in disc:
		var lid: String = String(loc_id)
		if not CharacterProfileStore.VERDANT_LOCATIONS.has(lid):
			continue
		var info: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS[lid] as Dictionary
		var mp: Vector2 = _world_to_map(info.get("pos", Vector2.ZERO) as Vector2)
		if mp.distance_to(click_pos) <= 18.0:
			_selected_loc_id = lid
			_selected_custom_pin_id = ""
			_confirm_fast_travel = false
			_refresh_map()
			return


func _refresh_map() -> void:
	if _map_canvas != null:
		_map_canvas.queue_redraw()
	var store: CharacterProfileStore = _get_store()
	if store == null or _map_detail_lbl == null:
		return
	var wp: Dictionary = store.ensure_world_progress(store.get_active_profile())
	var disc: Array = wp.get("discovered_locations", ["arrival_clearing"]) as Array
	var p2: Vector2 = Vector2(_player.global_position.x, _player.global_position.z) if (_player != null and is_instance_valid(_player)) else Vector2.ZERO
	var fog_pct: int = int(roundf(store.get_explored_fog_ratio() * 100.0))

	if not _selected_custom_pin_id.is_empty():
		var found_pin: Dictionary = {}
		for cm in store.get_custom_markers():
			if cm is Dictionary and str((cm as Dictionary).get("id", "")) == _selected_custom_pin_id:
				found_pin = cm as Dictionary
				break
		if not found_pin.is_empty():
			var pin_xz := Vector2(float(found_pin.get("x", 0.0)), float(found_pin.get("z", 0.0)))
			_map_detail_lbl.text = "%s\nCategory: %s\nCoords: (%.1f, %.1f) · Distance: %dm\nExplored Terrain: %d%%" % [
				str(found_pin.get("label", "Custom Pin")),
				str(found_pin.get("category", "General")),
				pin_xz.x, pin_xz.y, int(roundf(p2.distance_to(pin_xz))), fog_pct
			]
			_fast_travel_btn.disabled = true
			_fast_travel_btn.text = "No Unlocked Waystone"
			if _remove_pin_btn != null:
				_remove_pin_btn.visible = true
			return
		_selected_custom_pin_id = ""

	if _remove_pin_btn != null:
		_remove_pin_btn.visible = false
	if not disc.has(_selected_loc_id) and disc.size() > 0:
		_selected_loc_id = String(disc[0])
	var info: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS.get(_selected_loc_id, {}) as Dictionary
	var loc_pos: Vector2 = info.get("pos", Vector2.ZERO) as Vector2
	var ws_id: String = str(info.get("waystone_id", ""))
	var can_travel: bool = not ws_id.is_empty() and store.is_waystone_unlocked(ws_id)
	_map_detail_lbl.text = "%s (%s)\n%s\n\nDistance: %dm · Explored: %d%%\nDiscovered: %d / %d · Waystone: %s" % [
		str(info.get("name", "Unknown")),
		str(info.get("type", "landmark")).capitalize(),
		str(info.get("desc", "")),
		int(roundf(p2.distance_to(loc_pos))),
		fog_pct,
		disc.size(),
		CharacterProfileStore.VERDANT_LOCATIONS.size(),
		"Unlocked" if can_travel else ("Locked" if not ws_id.is_empty() else "None"),
	]
	_fast_travel_btn.disabled = not can_travel
	if can_travel:
		_fast_travel_btn.text = "Confirm Fast Travel?" if _confirm_fast_travel else "Fast Travel Here"
	else:
		_fast_travel_btn.text = "No Unlocked Waystone"

	# Populate clickable Discovered Locations list
	if _map_discovered_list != null:
		for c in _map_discovered_list.get_children():
			c.queue_free()
		for lid_v in disc:
			var lid_s: String = String(lid_v)
			if not CharacterProfileStore.VERDANT_LOCATIONS.has(lid_s):
				continue
			var linfo: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS[lid_s] as Dictionary
			var lbtn: Button = _make_btn("MapLocBtn_" + lid_s, str(linfo.get("name", lid_s)), lid_s == _selected_loc_id)
			lbtn.custom_minimum_size = Vector2(0.0, 22.0)
			lbtn.add_theme_font_size_override("font_size", 10)
			var pick_id: String = lid_s
			lbtn.pressed.connect(func() -> void:
				_selected_loc_id = pick_id
				_selected_custom_pin_id = ""
				_confirm_fast_travel = false
				_refresh_map()
			)
			_map_discovered_list.add_child(lbtn)


func _on_track_destination_pressed() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	if not _selected_custom_pin_id.is_empty():
		for cm in store.get_custom_markers():
			if cm is Dictionary and str((cm as Dictionary).get("id", "")) == _selected_custom_pin_id:
				var d: Dictionary = cm as Dictionary
				store.set_tracked_destination(_selected_custom_pin_id, str(d.get("label", "Pin")), Vector2(float(d.get("x", 0.0)), float(d.get("z", 0.0))), "custom")
				_refresh_map()
				return
	elif CharacterProfileStore.VERDANT_LOCATIONS.has(_selected_loc_id):
		var info: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS[_selected_loc_id] as Dictionary
		store.set_tracked_destination(_selected_loc_id, str(info.get("name", "")), info.get("pos", Vector2.ZERO) as Vector2, "landmark")
		_refresh_map()


func _on_remove_pin_pressed() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null or _selected_custom_pin_id.is_empty():
		return
	if store.remove_custom_marker(_selected_custom_pin_id):
		_selected_custom_pin_id = ""
		_refresh_map()


func _on_fast_travel_pressed() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	var info: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS.get(_selected_loc_id, {}) as Dictionary
	var ws_id: String = str(info.get("waystone_id", ""))
	if ws_id.is_empty() or not store.is_waystone_unlocked(ws_id):
		return
	if not _confirm_fast_travel:
		_confirm_fast_travel = true
		_refresh_map()
		return
	_confirm_fast_travel = false
	close_menu()
	fast_travel_requested.emit(ws_id)


# === TAB 2: INVENTORY & EQUIPMENT ===
func _build_inventory_page(host: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.name = "InventoryPage"
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 6)
	vbox.visible = false
	host.add_child(vbox)
	_tab_pages["Inventory"] = vbox

	_inv_equip_lbl = Label.new()
	_inv_equip_lbl.add_theme_font_size_override("font_size", 11)
	_inv_equip_lbl.add_theme_color_override("font_color", Color("#8ff0b8"))
	vbox.add_child(_inv_equip_lbl)

	_inv_grid = GridContainer.new()
	_inv_grid.columns = 4
	_inv_grid.add_theme_constant_override("h_separation", 8)
	_inv_grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(_inv_grid)

	_inv_detail_lbl = Label.new()
	_inv_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inv_detail_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inv_detail_lbl.add_theme_font_size_override("font_size", 11)
	vbox.add_child(_inv_detail_lbl)

	_inv_action_btn = _make_btn("PauseEquipBtn", "Equip Selected", true)
	_inv_action_btn.custom_minimum_size = Vector2(180.0, 32.0)
	_inv_action_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_inv_action_btn.visible = false
	_inv_action_btn.pressed.connect(_on_equip_pressed)
	vbox.add_child(_inv_action_btn)


func _refresh_inventory() -> void:
	for c in _inv_grid.get_children():
		c.queue_free()
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	var p: Dictionary = store.get_active_profile()
	var eq: Dictionary = p.get("equipped", {}) as Dictionary
	var w_i: Dictionary = store.get_item_by_id(p, str(eq.get("weapon", "")))
	var a_i: Dictionary = store.get_item_by_id(p, str(eq.get("armor", "")))
	var c_i: Dictionary = store.get_item_by_id(p, str(eq.get("accessory", "")))
	_inv_equip_lbl.text = "Equipped — Weapon: %s  |  Armor: %s  |  Accessory: %s" % [
		str(w_i.get("name", "None")), str(a_i.get("name", "None")), str(c_i.get("name", "None"))
	]
	var inv: Array = p.get("inventory", []) as Array
	for entry in inv:
		if not (entry is Dictionary):
			continue
		var item: Dictionary = entry as Dictionary
		var iid: String = str(item.get("id", ""))
		var slot: String = str(item.get("slot", ""))
		var is_eq: bool = str(eq.get(slot, "")) == iid
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(145.0, 44.0)
		btn.text = "%s%s" % ["[E] " if is_eq else "", str(item.get("name", "Item"))]
		btn.add_theme_font_size_override("font_size", 10)
		btn.add_theme_color_override("font_color", store.get_rarity_color(str(item.get("rarity", "Common"))))
		btn.add_theme_stylebox_override("normal", _make_style(Color("#7cf29c") if iid == _selected_item_id else GOLD_BORDER, 6, 2 if is_eq else 1))
		btn.pressed.connect(func() -> void:
			_selected_item_id = iid
			_refresh_inventory()
		)
		_inv_grid.add_child(btn)

	if not _selected_item_id.is_empty():
		var sel: Dictionary = store.get_item_by_id(p, _selected_item_id)
		if not sel.is_empty():
			var slot_s: String = str(sel.get("slot", ""))
			var is_cur: bool = str(eq.get(slot_s, "")) == _selected_item_id
			_inv_detail_lbl.text = "%s [%s · %s]\n%s\nBonuses: +%d ATK | +%d DEF | +%d HP | +%d%% CRIT" % [
				str(sel.get("name", "")), str(sel.get("rarity", "Common")), slot_s.capitalize(),
				str(sel.get("desc", "")), int(sel.get("atk", 0)), int(sel.get("def", 0)),
				int(sel.get("hp", 0)), int(sel.get("crit", 0)),
			]
			_inv_action_btn.text = "Unequip" if is_cur else "Equip Item"
			_inv_action_btn.visible = true
			return
	_inv_detail_lbl.text = "Select an item to inspect its rarity, stats, and equip it."
	_inv_action_btn.visible = false


func _on_equip_pressed() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null or _selected_item_id.is_empty():
		return
	var p: Dictionary = store.get_active_profile()
	var sel: Dictionary = store.get_item_by_id(p, _selected_item_id)
	if sel.is_empty():
		return
	var slot_s: String = str(sel.get("slot", ""))
	var eq: Dictionary = p.get("equipped", {}) as Dictionary
	if str(eq.get(slot_s, "")) == _selected_item_id:
		store.unequip_slot(slot_s)
	else:
		store.equip_item(_selected_item_id)
	_refresh_inventory()


# === TAB 3: ADVENTURE LOG (QUEST JOURNAL) ===
func _build_journal_page(host: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.name = "JournalPage"
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 8)
	vbox.visible = false
	host.add_child(vbox)
	_tab_pages["Journal"] = vbox

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 6)
	vbox.add_child(filter_row)
	for f_name in ["All", "Main", "Side", "Hidden", "Dungeon", "Shrine", "Completed"]:
		var fb: Button = _make_btn("JournalFilter_" + f_name, f_name)
		fb.custom_minimum_size = Vector2(72.0, 26.0)
		var fn: String = f_name
		fb.pressed.connect(func() -> void:
			_journal_filter = fn
			_refresh_journal()
		)
		filter_row.add_child(fb)

	_journal_list = VBoxContainer.new()
	_journal_list.add_theme_constant_override("separation", 8)
	_journal_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_journal_list)


func _refresh_journal() -> void:
	for c in _journal_list.get_children():
		c.queue_free()
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	var qm: QuestManager = get_tree().current_scene.find_child("QuestManager", true, false) as QuestManager if get_tree() != null and get_tree().current_scene != null else null
	var quests: Array[Dictionary] = qm.build_journal_entries() if qm != null else store.get_quests()
	var tracked_id: String = store.get_tracked_quest_id()
	var shown: int = 0
	for q in quests:
		var cat: String = str(q.get("category", "Main"))
		if _journal_filter != "All" and cat != _journal_filter:
			continue
		shown += 1
		var qid: String = str(q.get("id", ""))
		var card := PanelContainer.new()
		var done: bool = bool(q.get("completed", false))
		var is_tracked: bool = (qid == tracked_id) and not done
		card.add_theme_stylebox_override("panel", _make_style(EMERALD_ACCENT if done else (Color("#5cb8ff") if is_tracked else GOLD_BORDER), 8, 1))
		var qv := VBoxContainer.new()
		qv.add_theme_constant_override("separation", 2)
		card.add_child(qv)
		var hdr_row := HBoxContainer.new()
		qv.add_child(hdr_row)
		var title := Label.new()
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.text = "[%s] %s %s" % [cat.to_upper(), str(q.get("title", "")), "✓" if done else ("★ TRACKED" if is_tracked else "")]
		title.add_theme_font_size_override("font_size", 12)
		title.add_theme_color_override("font_color", EMERALD_ACCENT if done else Color("#f6dc96"))
		hdr_row.add_child(title)
		if not done and not qid.is_empty():
			var tbtn: Button = _make_btn("TrackQuestBtn_" + qid, "Tracked" if is_tracked else "Track", is_tracked)
			tbtn.custom_minimum_size = Vector2(68.0, 22.0)
			var pick_qid: String = qid
			tbtn.pressed.connect(func() -> void:
				store.set_tracked_quest(pick_qid)
				_refresh_journal()
			)
			hdr_row.add_child(tbtn)
		var body := Label.new()
		body.text = "%s\nLocation: %s  |  Objective: %s  |  Reward: %s" % [
			str(q.get("desc", "")), str(q.get("location", "")),
			str(q.get("objective", "")), str(q.get("reward", "")),
		]
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 10)
		body.add_theme_color_override("font_color", Color(0.88, 0.90, 0.86))
		qv.add_child(body)
		_journal_list.add_child(card)
	if shown == 0:
		var empty_l := Label.new()
		empty_l.text = "No quests in category: %s" % _journal_filter
		empty_l.add_theme_font_size_override("font_size", 12)
		_journal_list.add_child(empty_l)


# === TAB 4: CHARACTER STATUS ===
func _build_status_page(host: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.name = "StatusPage"
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.visible = false
	host.add_child(vbox)
	_tab_pages["Status"] = vbox

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", Color(0.94, 0.93, 0.88))
	vbox.add_child(_status_lbl)


func _refresh_status() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null or _status_lbl == null:
		return
	var p: Dictionary = store.get_active_profile()
	var s: Dictionary = store.get_total_stats(p)
	_status_lbl.text = (
		"%s — Lv.%d %s (%s Style)\n%s\n\n"
		+ "Max Health: %d  (Gear +%d)\n"
		+ "Max Mana: %d\n"
		+ "Attack Power: %d  (Gear +%d)\n"
		+ "Defense Rating: %d  (Gear +%d)\n"
		+ "Critical Chance: %d%%  (Gear +%d%%)"
	) % [
		str(p.get("name", "Kaelen")), int(p.get("level", 1)), str(p.get("archetype", "Warden")),
		str(p.get("outfit_tint", "Classic")), store.get_saved_progress_summary(p),
		int(s.get("hp", 100)), int(s.get("bonus_hp", 0)), int(s.get("mp", 100)),
		int(s.get("atk", 16)), int(s.get("bonus_atk", 0)),
		int(s.get("def", 8)), int(s.get("bonus_def", 0)),
		int(s.get("crit", 10)), int(s.get("bonus_crit", 0)),
	]


# === TAB 5: ABILITIES ===
func _build_abilities_page(host: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.name = "AbilitiesPage"
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.visible = false
	host.add_child(vbox)
	_tab_pages["Abilities"] = vbox

	_abilities_lbl = Label.new()
	_abilities_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_abilities_lbl.add_theme_font_size_override("font_size", 12)
	_abilities_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.90))
	vbox.add_child(_abilities_lbl)


func _refresh_abilities() -> void:
	if _abilities_lbl == null:
		return
	var lines: Array[String] = ["WARDEN ELEMENTAL ABILITIES\n"]
	if _player != null and _player.get_ability_controller() != null:
		var ab: PlayerAbilityController = _player.get_ability_controller()
		var idx: int = 1
		for def in ab.get_abilities():
			if def != null:
				lines.append("[%d] %s  (Cooldown: %.1fs · %s)\n    %s\n" % [
					idx, def.display_name, def.cooldown, String(def.element).capitalize(), def.description
				])
				idx += 1
	else:
		lines.append("[1] Ember Bolt — Launches a searing fire projectile.\n[2] Frost Pulse — Radial frost wave that damages and slows foes.\n[3] Aegis Ward — Runic barrier mitigating incoming damage.")
	_abilities_lbl.text = "\n".join(lines)


# === TAB 6: SYSTEM (SETTINGS & SAVE) ===
func _build_system_page(host: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.name = "SystemPage"
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 8)
	vbox.visible = false
	host.add_child(vbox)
	_tab_pages["System"] = vbox

	_shake_chk = CheckButton.new()
	_shake_chk.text = "Combat Camera Shake"
	vbox.add_child(_shake_chk)

	_mute_chk = CheckButton.new()
	_mute_chk.text = "Mute Sound Effects & Ambience"
	vbox.add_child(_mute_chk)

	_quality_chk = CheckButton.new()
	_quality_chk.text = "High Graphics Quality"
	vbox.add_child(_quality_chk)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	var save_btn: Button = _make_btn("PauseSaveGameBtn", "Save Game", true)
	save_btn.custom_minimum_size = Vector2(140.0, 34.0)
	save_btn.pressed.connect(_on_save_game)
	btn_row.add_child(save_btn)

	var char_btn: Button = _make_btn("PauseCharSelectBtn", "Character Selection")
	char_btn.custom_minimum_size = Vector2(150.0, 34.0)
	char_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/ui/character_select.tscn"))
	btn_row.add_child(char_btn)

	var title_btn: Button = _make_btn("PauseTitleBtn", "Title Screen")
	title_btn.custom_minimum_size = Vector2(130.0, 34.0)
	title_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	btn_row.add_child(title_btn)

	_save_feedback_lbl = Label.new()
	_save_feedback_lbl.add_theme_font_size_override("font_size", 11)
	_save_feedback_lbl.add_theme_color_override("font_color", Color("#8ff0b8"))
	vbox.add_child(_save_feedback_lbl)


func _refresh_system() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	_shake_chk.button_pressed = store.camera_shake_enabled
	_mute_chk.button_pressed = store.audio_muted
	_quality_chk.button_pressed = store.high_quality_graphics
	_save_feedback_lbl.text = ""


func _on_save_game() -> void:
	var store: CharacterProfileStore = _get_store()
	if store != null:
		store.apply_settings(_shake_chk.button_pressed, _mute_chk.button_pressed, _quality_chk.button_pressed)
		store.save_store()
	_save_feedback_lbl.text = "Adventure & settings saved to character record."
	game_saved.emit()
