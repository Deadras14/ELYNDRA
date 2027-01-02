class_name CharacterSelectScene
extends Node3D

## ELYNDRA — Full-Body 3D Character Selection & Character Creation Screen.
## Connects directly to CharacterStore (single authoritative persistence).
## Supports rotation (drag or buttons), slot selection, creation, deletion with confirmation,
## live outfit tint & model preview, equipment summary, and Enter World.

const WORLD_SCENE_PATH := "res://scenes/world/verdant_reach.tscn"
const MAIN_MENU_SCENE_PATH := "res://scenes/ui/main_menu.tscn"
const HERO_MALE_PATH := "res://assets/characters/male/HERO_MALE_ANIMATED.glb"
const HERO_FEMALE_PATH := "res://assets/characters/female/HERO_FEMALE_ANIMATED.glb"
const RUINS_DIR := "res://assets/models/ruins/mossback_ruins/"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")

const SLATE_BG := Color(0.06, 0.09, 0.12, 0.86)
const GOLD_BORDER := Color("#c8a86b")

var _preview_pivot: Node3D
var _preview_model: Node3D
var _anim_ctrl: PlayerAnimationController
var _camera: Camera3D
var _dragging: bool = false
var _last_drag_x: float = 0.0

var _ui_layer: CanvasLayer
var _slot_list_box: VBoxContainer
var _create_btn: Button
var _delete_btn: Button

var _detail_panel: PanelContainer
var _detail_name: Label
var _detail_meta: Label
var _detail_stats: Label
var _detail_gear: Label

var _create_panel: PanelContainer
var _create_name_input: LineEdit
var _create_is_male: bool = true
var _create_tint_name: String = "Classic"
var _male_btn: Button
var _female_btn: Button
var _tint_label: Label

var _confirm_delete_panel: PanelContainer
var _confirm_delete_label: Label
var _pending_delete_id: String = ""


func _ready() -> void:
	_build_3d_stage()
	_build_ui()
	_refresh_slot_list()
	_load_active_preview()


func _process(delta: float) -> void:
	if _anim_ctrl != null:
		_anim_ctrl.update_locomotion(delta, 0.0, 0.0, true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_drag_x = mb.position.x
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var dx: float = mm.position.x - _last_drag_x
		_last_drag_x = mm.position.x
		if _preview_pivot != null:
			_preview_pivot.rotate_y(dx * 0.012)
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if _preview_pivot != null:
			_preview_pivot.rotate_y(sd.relative.x * 0.012)


func _build_3d_stage() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2f68b5")
	sky_mat.sky_horizon_color = Color("#bddcf0")
	sky_mat.ground_bottom_color = Color("#324a34")
	sky_mat.ground_horizon_color = Color("#8eb5a2")
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#a8cee0")
	env.fog_depth_begin = 10.0
	env.fog_depth_end = 36.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Warm hero key light + subtle cool teal rim light for crisp facial & cloth modeling
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color("#ffecd0")
	key_light.light_energy = 1.18
	key_light.shadow_enabled = true
	key_light.rotation_degrees = Vector3(-28.0, 26.0, 0.0)
	add_child(key_light)

	var rim_light := OmniLight3D.new()
	rim_light.light_color = Color("#5ce6dc")
	rim_light.light_energy = 1.8
	rim_light.omni_range = 8.0
	rim_light.position = Vector3(-2.2, 2.3, -2.0)
	add_child(rim_light)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	floor_mi.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.18, 0.30, 0.16)
	fmat.roughness = 0.95
	floor_mi.material_override = fmat
	add_child(floor_mi)

	# Carved stone pedestal beneath hero
	var ped := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.15
	cyl.bottom_radius = 1.32
	cyl.height = 0.24
	cyl.radial_segments = 16
	ped.mesh = cyl
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.38, 0.40, 0.38)
	pmat.roughness = 0.88
	ped.material_override = pmat
	ped.position = Vector3(0.0, 0.12, 0.0)
	add_child(ped)

	_place_prop(RUINS_DIR + "MR_Column_Broken_Tall.gltf", Vector3(-3.4, 0.0, -3.6), 20.0, 0.85)
	_place_prop(RUINS_DIR + "MR_Column_Broken_Mid.gltf", Vector3(3.4, 0.0, -3.4), -30.0, 0.85)

	_preview_pivot = Node3D.new()
	_preview_pivot.name = "HeroPreviewPivot"
	_preview_pivot.position = Vector3(0.0, 0.24, 0.0)
	add_child(_preview_pivot)

	_anim_ctrl = PlayerAnimationController.new()
	_anim_ctrl.name = "PreviewAnimController"
	add_child(_anim_ctrl)

	_camera = Camera3D.new()
	_camera.name = "CharacterStageCamera"
	_camera.fov = 42.0
	_camera.current = true
	_camera.position = Vector3(0.0, 1.38, 3.65)
	add_child(_camera)
	_camera.look_at(Vector3(0.0, 1.12, 0.0), Vector3.UP)


func _place_prop(path: String, pos: Vector3, yaw_deg: float, scl: float) -> void:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return
	var inst: Node3D = scene.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = Vector3.ONE * scl
	add_child(inst)


func _make_panel_style(border_col: Color = GOLD_BORDER, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = SLATE_BG
	s.border_color = border_col
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 12.0
	s.content_margin_bottom = 12.0
	return s


func _make_button(btn_name: String, txt: String, primary: bool = false, danger: bool = false) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0.0, 34.0 if primary else 30.0)
	btn.add_theme_font_size_override("font_size", 13 if primary else 11)
	btn.add_theme_color_override("font_color", Color("#fff8e4"))
	var st := StyleBoxFlat.new()
	if primary:
		st.bg_color = Color(0.14, 0.36, 0.25, 0.94)
		st.border_color = Color("#e8c878")
	elif danger:
		st.bg_color = Color(0.38, 0.12, 0.12, 0.88)
		st.border_color = Color("#e07a7a")
	else:
		st.bg_color = Color(0.10, 0.14, 0.18, 0.88)
		st.border_color = GOLD_BORDER
	st.set_border_width_all(2 if primary else 1)
	st.set_corner_radius_all(8)
	var hov := st.duplicate() as StyleBoxFlat
	hov.bg_color = st.bg_color.lightened(0.14)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	return btn


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "CharacterSelectUI"
	add_child(_ui_layer)

	# Top Title Bar
	var title := Label.new()
	title.text = "CHARACTER SELECTION"
	title.anchor_left = 0.5
	title.anchor_right = 0.5
	title.offset_left = -160.0
	title.offset_right = 160.0
	title.offset_top = 12.0
	title.offset_bottom = 38.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color("#f4dc96"))
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.08, 0.9))
	_ui_layer.add_child(title)

	# Left Panel: Character Slots + Create / Delete / Back
	var left_panel := PanelContainer.new()
	left_panel.name = "CharacterSlotsPanel"
	left_panel.anchor_left = 0.0
	left_panel.anchor_right = 0.0
	left_panel.anchor_top = 0.5
	left_panel.anchor_bottom = 0.5
	left_panel.offset_left = 18.0
	left_panel.offset_right = 258.0
	left_panel.offset_top = -170.0
	left_panel.offset_bottom = 170.0
	left_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_ui_layer.add_child(left_panel)

	var lvbox := VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 6)
	left_panel.add_child(lvbox)

	var slots_hdr := Label.new()
	slots_hdr.text = "HERO ROSTER (MAX 4)"
	slots_hdr.add_theme_font_size_override("font_size", 11)
	slots_hdr.add_theme_color_override("font_color", GOLD_BORDER)
	lvbox.add_child(slots_hdr)

	_slot_list_box = VBoxContainer.new()
	_slot_list_box.name = "SlotListBox"
	_slot_list_box.add_theme_constant_override("separation", 5)
	_slot_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvbox.add_child(_slot_list_box)

	_create_btn = _make_button("CreateCharacterButton", "+ Create Character", true)
	_create_btn.pressed.connect(_open_create_mode)
	lvbox.add_child(_create_btn)

	_delete_btn = _make_button("DeleteCharacterButton", "Delete Selected", false, true)
	_delete_btn.pressed.connect(_request_delete_selected)
	lvbox.add_child(_delete_btn)

	var back_btn: Button = _make_button("BackToMenuButton", "← Main Menu")
	back_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH))
	lvbox.add_child(back_btn)

	# Bottom-Center Rotation Controls
	var rot_row := HBoxContainer.new()
	rot_row.anchor_left = 0.5
	rot_row.anchor_right = 0.5
	rot_row.anchor_top = 1.0
	rot_row.anchor_bottom = 1.0
	rot_row.offset_left = -105.0
	rot_row.offset_right = 105.0
	rot_row.offset_top = -46.0
	rot_row.offset_bottom = -14.0
	rot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rot_row.add_theme_constant_override("separation", 10)
	_ui_layer.add_child(rot_row)

	var rot_l: Button = _make_button("RotateLeftButton", "◀ Rotate")
	rot_l.custom_minimum_size = Vector2(96.0, 30.0)
	rot_l.pressed.connect(func() -> void:
		if _preview_pivot != null:
			_preview_pivot.rotate_y(-0.55)
	)
	rot_row.add_child(rot_l)

	var rot_r: Button = _make_button("RotateRightButton", "Rotate ▶")
	rot_r.custom_minimum_size = Vector2(96.0, 30.0)
	rot_r.pressed.connect(func() -> void:
		if _preview_pivot != null:
			_preview_pivot.rotate_y(0.55)
	)
	rot_row.add_child(rot_r)

	# Right Panel: Selected Character Details + Equipment Preview + Enter World
	_detail_panel = PanelContainer.new()
	_detail_panel.name = "CharacterDetailPanel"
	_detail_panel.anchor_left = 1.0
	_detail_panel.anchor_right = 1.0
	_detail_panel.anchor_top = 0.5
	_detail_panel.anchor_bottom = 0.5
	_detail_panel.offset_left = -268.0
	_detail_panel.offset_right = -18.0
	_detail_panel.offset_top = -170.0
	_detail_panel.offset_bottom = 170.0
	_detail_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_ui_layer.add_child(_detail_panel)

	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 8)
	_detail_panel.add_child(rvbox)

	_detail_name = Label.new()
	_detail_name.add_theme_font_size_override("font_size", 18)
	_detail_name.add_theme_color_override("font_color", Color("#f6dc96"))
	rvbox.add_child(_detail_name)

	_detail_meta = Label.new()
	_detail_meta.add_theme_font_size_override("font_size", 11)
	_detail_meta.add_theme_color_override("font_color", Color("#8ff0b8"))
	rvbox.add_child(_detail_meta)

	_detail_stats = Label.new()
	_detail_stats.add_theme_font_size_override("font_size", 11)
	_detail_stats.add_theme_color_override("font_color", Color(0.92, 0.91, 0.86))
	rvbox.add_child(_detail_stats)

	_detail_gear = Label.new()
	_detail_gear.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_gear.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_gear.add_theme_font_size_override("font_size", 11)
	_detail_gear.add_theme_color_override("font_color", Color(0.84, 0.88, 0.92))
	rvbox.add_child(_detail_gear)

	var enter_btn: Button = _make_button("EnterWorldFromSelectBtn", "Enter World", true)
	enter_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file(WORLD_SCENE_PATH))
	rvbox.add_child(enter_btn)

	# Right-Side Inline Character Creation Panel (replaces Detail Panel while creating)
	_build_create_panel()
	_build_delete_confirm_modal()


func _build_create_panel() -> void:
	_create_panel = PanelContainer.new()
	_create_panel.name = "CharacterCreatePanel"
	_create_panel.anchor_left = 1.0
	_create_panel.anchor_right = 1.0
	_create_panel.anchor_top = 0.5
	_create_panel.anchor_bottom = 0.5
	_create_panel.offset_left = -268.0
	_create_panel.offset_right = -18.0
	_create_panel.offset_top = -170.0
	_create_panel.offset_bottom = 170.0
	_create_panel.visible = false
	_create_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#7cf29c"), 12, 2))
	_ui_layer.add_child(_create_panel)

	var cvbox := VBoxContainer.new()
	cvbox.add_theme_constant_override("separation", 8)
	_create_panel.add_child(cvbox)

	var chdr := Label.new()
	chdr.text = "CREATE NEW WARDEN"
	chdr.add_theme_font_size_override("font_size", 14)
	chdr.add_theme_color_override("font_color", Color("#f6dc96"))
	cvbox.add_child(chdr)

	_create_name_input = LineEdit.new()
	_create_name_input.name = "CreateNameInput"
	_create_name_input.placeholder_text = "Enter Hero Name..."
	_create_name_input.max_length = 18
	cvbox.add_child(_create_name_input)

	var model_row := HBoxContainer.new()
	model_row.add_theme_constant_override("separation", 6)
	cvbox.add_child(model_row)

	_male_btn = _make_button("ModelMaleBtn", "Male Hero")
	_male_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_male_btn.pressed.connect(func() -> void:
		_create_is_male = true
		_preview_hero_model(_create_is_male, _create_tint_name)
	)
	model_row.add_child(_male_btn)

	_female_btn = _make_button("ModelFemaleBtn", "Female Hero")
	_female_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_female_btn.pressed.connect(func() -> void:
		_create_is_male = false
		_preview_hero_model(_create_is_male, _create_tint_name)
	)
	model_row.add_child(_female_btn)

	_tint_label = Label.new()
	_tint_label.text = "Outfit Style: Classic"
	_tint_label.add_theme_font_size_override("font_size", 11)
	_tint_label.add_theme_color_override("font_color", Color(0.90, 0.92, 0.88))
	cvbox.add_child(_tint_label)

	var tint_btn: Button = _make_button("CycleTintButton", "Cycle Outfit Style ▶")
	tint_btn.pressed.connect(_cycle_create_tint)
	cvbox.add_child(tint_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cvbox.add_child(spacer)

	var confirm_create: Button = _make_button("ConfirmCreateButton", "Create Hero", true)
	confirm_create.pressed.connect(_confirm_create_character)
	cvbox.add_child(confirm_create)

	var cancel_create: Button = _make_button("CancelCreateButton", "Cancel")
	cancel_create.pressed.connect(_close_create_mode)
	cvbox.add_child(cancel_create)


func _build_delete_confirm_modal() -> void:
	_confirm_delete_panel = PanelContainer.new()
	_confirm_delete_panel.name = "DeleteConfirmModal"
	_confirm_delete_panel.anchor_left = 0.5
	_confirm_delete_panel.anchor_right = 0.5
	_confirm_delete_panel.anchor_top = 0.5
	_confirm_delete_panel.anchor_bottom = 0.5
	_confirm_delete_panel.offset_left = -155.0
	_confirm_delete_panel.offset_right = 155.0
	_confirm_delete_panel.offset_top = -72.0
	_confirm_delete_panel.offset_bottom = 72.0
	_confirm_delete_panel.visible = false
	_confirm_delete_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#e07a7a"), 12, 2))
	_ui_layer.add_child(_confirm_delete_panel)

	var dvbox := VBoxContainer.new()
	dvbox.add_theme_constant_override("separation", 10)
	_confirm_delete_panel.add_child(dvbox)

	_confirm_delete_label = Label.new()
	_confirm_delete_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_delete_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_delete_label.add_theme_font_size_override("font_size", 12)
	dvbox.add_child(_confirm_delete_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	dvbox.add_child(btn_row)

	var yes_btn: Button = _make_button("ConfirmDeleteYesBtn", "Delete", false, true)
	yes_btn.custom_minimum_size = Vector2(110.0, 32.0)
	yes_btn.pressed.connect(_confirm_delete_character)
	btn_row.add_child(yes_btn)

	var no_btn: Button = _make_button("ConfirmDeleteNoBtn", "Cancel")
	no_btn.custom_minimum_size = Vector2(110.0, 32.0)
	no_btn.pressed.connect(func() -> void: _confirm_delete_panel.visible = false)
	btn_row.add_child(no_btn)


func _get_store() -> CharacterProfileStore:
	return get_node_or_null("/root/CharacterStore") as CharacterProfileStore


func _refresh_slot_list() -> void:
	for child in _slot_list_box.get_children():
		child.queue_free()
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	var active_id: String = store.active_character_id
	for p in store.profiles:
		var cid: String = str(p.get("id", ""))
		var is_sel: bool = cid == active_id
		var label_str: String = "%s  (Lv.%d %s)" % [
			str(p.get("name", "Hero")),
			int(p.get("level", 1)),
			"M" if bool(p.get("is_male", true)) else "F",
		]
		var slot_btn: Button = _make_button("SlotBtn_" + cid, label_str, is_sel)
		slot_btn.pressed.connect(func() -> void:
			_close_create_mode()
			store.select_character(cid)
			_refresh_slot_list()
			_load_active_preview()
		)
		_slot_list_box.add_child(slot_btn)

	_create_btn.disabled = store.profiles.size() >= CharacterProfileStore.MAX_SLOTS
	_delete_btn.disabled = store.profiles.size() <= 1


func _load_active_preview() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	var p: Dictionary = store.get_active_profile()
	if p.is_empty():
		return
	var is_male: bool = bool(p.get("is_male", true))
	var tint_name: String = str(p.get("outfit_tint", "Classic"))
	_preview_hero_model(is_male, tint_name)

	var stats: Dictionary = store.get_total_stats(p)
	_detail_name.text = str(p.get("name", "Kaelen"))
	_detail_meta.text = "Lv.%d %s · %s Style" % [
		int(p.get("level", 1)),
		str(p.get("archetype", "Warden")),
		tint_name,
	]
	_detail_stats.text = "HP: %d  |  MP: %d\nATK: %d (+%d)  |  DEF: %d (+%d)\nCRIT: %d%%" % [
		int(stats.get("hp", 100)),
		int(stats.get("mp", 100)),
		int(stats.get("atk", 16)),
		int(stats.get("bonus_atk", 0)),
		int(stats.get("def", 8)),
		int(stats.get("bonus_def", 0)),
		int(stats.get("crit", 10)),
	]
	var eq: Dictionary = p.get("equipped", {}) as Dictionary
	var w_item: Dictionary = store.get_item_by_id(p, str(eq.get("weapon", "")))
	var a_item: Dictionary = store.get_item_by_id(p, str(eq.get("armor", "")))
	var acc_item: Dictionary = store.get_item_by_id(p, str(eq.get("accessory", "")))
	_detail_gear.text = "EQUIPPED GEAR:\n• Weapon: %s\n• Armor: %s\n• Accessory: %s" % [
		str(w_item.get("name", "None")),
		str(a_item.get("name", "None")),
		str(acc_item.get("name", "None")),
	]


func _preview_hero_model(is_male: bool, tint_name: String) -> void:
	if _anim_ctrl != null:
		_anim_ctrl.teardown()
	if _preview_model != null:
		_preview_pivot.remove_child(_preview_model)
		_preview_model.queue_free()
		_preview_model = null

	var path: String = HERO_MALE_PATH if is_male else HERO_FEMALE_PATH
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return
	_preview_model = scene.instantiate() as Node3D
	_preview_model.name = "PreviewHeroModel"
	_preview_pivot.add_child(_preview_model)
	var store: CharacterProfileStore = _get_store()
	var tint_col: Color = store.get_outfit_tint_color(tint_name) if store != null else Color.WHITE
	ToonShaderApplier.apply_to_node(_preview_model, tint_col)
	if _anim_ctrl != null:
		_anim_ctrl.setup(_preview_model, null)


func _open_create_mode() -> void:
	_detail_panel.visible = false
	_create_panel.visible = true
	_create_name_input.text = ""
	_create_is_male = true
	_create_tint_name = "Classic"
	_tint_label.text = "Outfit Style: Classic"
	_preview_hero_model(_create_is_male, _create_tint_name)


func _close_create_mode() -> void:
	_create_panel.visible = false
	_detail_panel.visible = true


func _cycle_create_tint() -> void:
	var keys: Array = CharacterProfileStore.OUTFIT_TINTS.keys()
	var idx: int = keys.find(_create_tint_name)
	idx = (idx + 1) % keys.size()
	_create_tint_name = str(keys[idx])
	_tint_label.text = "Outfit Style: %s" % _create_tint_name
	_preview_hero_model(_create_is_male, _create_tint_name)


func _confirm_create_character() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	var created: Dictionary = store.create_character(_create_name_input.text, _create_is_male, _create_tint_name)
	if not created.is_empty():
		_close_create_mode()
		_refresh_slot_list()
		_load_active_preview()


func _request_delete_selected() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null or store.profiles.size() <= 1:
		return
	var p: Dictionary = store.get_active_profile()
	_pending_delete_id = str(p.get("id", ""))
	_confirm_delete_label.text = "Delete hero \"%s\"?\nThis action cannot be undone." % str(p.get("name", ""))
	_confirm_delete_panel.visible = true


func _confirm_delete_character() -> void:
	_confirm_delete_panel.visible = false
	var store: CharacterProfileStore = _get_store()
	if store != null and not _pending_delete_id.is_empty():
		store.delete_character(_pending_delete_id)
		_pending_delete_id = ""
		_refresh_slot_list()
		_load_active_preview()
