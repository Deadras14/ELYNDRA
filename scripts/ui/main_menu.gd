class_name MainMenuScene
extends Node3D

## ELYNDRA — Premium Fantasy Main Menu with live animated 3D Verdant Shrine backdrop,
## Settings modal, Credits modal, Character Selection entry, and Enter World transition.

const WORLD_SCENE_PATH := "res://scenes/world/verdant_reach.tscn"
const CHAR_SELECT_SCENE_PATH := "res://scenes/ui/character_select.tscn"
const LOGO_PATH := "res://assets/ui/elyndra_logo.png"
const RUINS_DIR := "res://assets/models/ruins/mossback_ruins/"
const NATURE_DIR := "res://assets/environments/stylized_nature/"
const VERDANT_DIR := "res://assets/environments/verdant_reach/"

const SLATE_BG := Color(0.06, 0.09, 0.12, 0.84)
const GOLD_BORDER := Color("#c8a86b")
const EMERALD_ACCENT := Color("#2ecc71")

var _camera: Camera3D
var _crystal: Node3D
var _motes_mm: MultiMeshInstance3D
var _mote_origins: Array[Vector3] = []
var _mote_phases: Array[float] = []
var _time: float = 0.0

var _ui_layer: CanvasLayer
var _active_hero_lbl: Label
var _settings_panel: PanelContainer
var _credits_panel: PanelContainer
var _shake_check: CheckButton
var _mute_check: CheckButton
var _quality_check: CheckButton


func _ready() -> void:
	_build_3d_backdrop()
	_build_menu_ui()
	_refresh_active_hero_label()


func _process(delta: float) -> void:
	_time += delta
	if _camera != null:
		var ang: float = sin(_time * 0.18) * 0.28
		_camera.position = Vector3(sin(ang) * 9.5 + 1.8, 3.1 + sin(_time * 0.35) * 0.18, cos(ang) * 9.5)
		_camera.look_at(Vector3(0.4, 1.9, -1.0), Vector3.UP)
	if _crystal != null and is_instance_valid(_crystal):
		_crystal.rotate_y(0.9 * delta)
		_crystal.position.y = 2.02 + sin(_time * 2.1) * 0.08
	if _motes_mm != null and _motes_mm.multimesh != null:
		var mm: MultiMesh = _motes_mm.multimesh
		for i in range(_mote_origins.size()):
			var b: Vector3 = _mote_origins[i]
			var ph: float = _mote_phases[i]
			var p := Vector3(b.x + sin(_time * 0.5 + ph) * 0.45, b.y + sin(_time * 0.8 + ph) * 0.30, b.z + cos(_time * 0.45 + ph) * 0.45)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))


func _build_3d_backdrop() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#3a7fd5")
	sky_mat.sky_horizon_color = Color("#cceaf5")
	sky_mat.ground_bottom_color = Color("#486942")
	sky_mat.ground_horizon_color = Color("#a8ccb8")
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#b8dff0")
	env.fog_depth_begin = 14.0
	env.fog_depth_end = 52.0
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_hdr_threshold = 1.15

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffe9c4")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-32.0, -35.0, 0.0)
	add_child(sun)

	# Stylized meadow floor
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(70.0, 70.0)
	ground.mesh = plane
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.19, 0.35, 0.16)
	gmat.roughness = 0.95
	ground.material_override = gmat
	add_child(ground)

	# Centerpiece Forgotten Shrine diorama
	_place_prop(VERDANT_DIR + "VERDANT_SHRINE_SEAL.glb", "MenuShrineSeal", Vector3(1.6, 0.0, -1.5), 15.0, 1.05)
	var seal_node: Node = get_node_or_null("MenuShrineSeal")
	if seal_node != null:
		_crystal = seal_node.find_child("SealCrystal", true, false) as Node3D
		var seal_light := OmniLight3D.new()
		seal_light.light_color = Color("#46ece0")
		seal_light.light_energy = 2.6
		seal_light.omni_range = 9.0
		seal_light.position = Vector3(0.0, 2.2, 0.0)
		seal_node.add_child(seal_light)

	_place_prop(VERDANT_DIR + "VERDANT_ANCIENT_GATE.glb", "MenuGate", Vector3(1.6, 0.0, -7.2), 0.0, 1.0)
	_place_prop(RUINS_DIR + "MR_Column_Whole.gltf", "MenuColL", Vector3(-3.0, 0.0, -3.5), 12.0, 0.92)
	_place_prop(RUINS_DIR + "MR_Column_Broken_Tall.gltf", "MenuColR", Vector3(6.2, 0.0, -3.2), -25.0, 0.90)
	_place_prop(RUINS_DIR + "MR_Column_Broken_Low.gltf", "MenuColF", Vector3(5.0, 0.0, 1.8), 34.0, 0.85)
	_place_prop(NATURE_DIR + "CommonTree_1.gltf", "MenuTree1", Vector3(-6.8, 0.0, -7.0), 20.0, 1.25)
	_place_prop(NATURE_DIR + "Pine_1.gltf", "MenuTree2", Vector3(8.5, 0.0, -8.5), -15.0, 1.30)
	_place_prop(NATURE_DIR + "CommonTree_3.gltf", "MenuTree3", Vector3(-1.5, 0.0, -13.5), 70.0, 1.35)
	_place_prop(NATURE_DIR + "TwistedTree_1.gltf", "MenuTree4", Vector3(6.0, 0.0, -13.0), -40.0, 1.15)

	# Drifting golden pollen motes
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 28
	var sph := SphereMesh.new()
	sph.radius = 0.04
	sph.height = 0.08
	mm.mesh = sph
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.98, 0.92, 0.62, 0.78)
	mmat.emission_enabled = true
	mmat.emission = Color(0.98, 0.88, 0.52)
	mmat.emission_energy_multiplier = 1.6
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in range(28):
		var o := Vector3(rng.randf_range(-5.5, 7.5), rng.randf_range(0.6, 4.2), rng.randf_range(-8.0, 3.0))
		_mote_origins.append(o)
		_mote_phases.append(rng.randf_range(0.0, TAU))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, o))
	_motes_mm = MultiMeshInstance3D.new()
	_motes_mm.multimesh = mm
	_motes_mm.material_override = mmat
	_motes_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motes_mm)

	_camera = Camera3D.new()
	_camera.name = "MenuCamera"
	_camera.fov = 52.0
	_camera.current = true
	_camera.position = Vector3(1.8, 3.1, 9.5)
	add_child(_camera)
	_camera.look_at(Vector3(0.4, 1.9, -1.0), Vector3.UP)


func _place_prop(path: String, node_name: String, pos: Vector3, yaw_deg: float, scl: float) -> void:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return
	var inst: Node3D = scene.instantiate() as Node3D
	inst.name = node_name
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
	s.content_margin_left = 18.0
	s.content_margin_right = 18.0
	s.content_margin_top = 14.0
	s.content_margin_bottom = 14.0
	return s


func _make_menu_button(btn_name: String, label_text: String, primary: bool = false) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(230.0, 40.0 if primary else 34.0)
	btn.add_theme_font_size_override("font_size", 14 if primary else 12)
	btn.add_theme_color_override("font_color", Color("#fff8e4") if primary else Color(0.92, 0.90, 0.84))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.13, 0.34, 0.24, 0.92) if primary else Color(0.08, 0.11, 0.15, 0.84)
	normal.border_color = Color("#e8c878") if primary else GOLD_BORDER
	normal.set_border_width_all(2 if primary else 1)
	normal.set_corner_radius_all(10)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.18, 0.44, 0.30, 0.96) if primary else Color(0.16, 0.20, 0.25, 0.92)
	hover.border_color = Color("#ffe599")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	return btn


func _build_menu_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "MainMenuUI"
	add_child(_ui_layer)

	# Left ornamental menu panel (responsive for desktop & mobile landscape)
	var card := PanelContainer.new()
	card.name = "MainMenuPanel"
	card.anchor_left = 0.0
	card.anchor_right = 0.0
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = 28.0
	card.offset_right = 310.0
	card.offset_top = -176.0
	card.offset_bottom = 176.0
	card.add_theme_stylebox_override("panel", _make_panel_style(GOLD_BORDER, 14, 2))
	_ui_layer.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	# Logo + Title Header
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	var logo_tex: Texture2D = load(LOGO_PATH) as Texture2D
	if logo_tex != null:
		var logo := TextureRect.new()
		logo.name = "ElyndraLogo"
		logo.texture = logo_tex
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(54.0, 54.0)
		header.add_child(logo)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 1)
	header.add_child(title_box)

	var title_lbl := Label.new()
	title_lbl.text = "ELYNDRA"
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", Color("#f6dc96"))
	title_box.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Echoes of the Forgotten Realm"
	sub_lbl.add_theme_font_size_override("font_size", 10)
	sub_lbl.add_theme_color_override("font_color", Color(0.82, 0.88, 0.84))
	title_box.add_child(sub_lbl)

	_active_hero_lbl = Label.new()
	_active_hero_lbl.name = "ActiveHeroSummary"
	_active_hero_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_active_hero_lbl.add_theme_font_size_override("font_size", 11)
	_active_hero_lbl.add_theme_color_override("font_color", Color("#8ff0b8"))
	vbox.add_child(_active_hero_lbl)

	var enter_btn: Button = _make_menu_button("EnterWorldButton", "Enter World", true)
	enter_btn.pressed.connect(_on_enter_world)
	vbox.add_child(enter_btn)

	var char_btn: Button = _make_menu_button("CharacterSelectButton", "Character Selection")
	char_btn.pressed.connect(_on_character_select)
	vbox.add_child(char_btn)

	var settings_btn: Button = _make_menu_button("SettingsButton", "Settings")
	settings_btn.pressed.connect(_on_open_settings)
	vbox.add_child(settings_btn)

	var credits_btn: Button = _make_menu_button("CreditsButton", "Credits")
	credits_btn.pressed.connect(_on_open_credits)
	vbox.add_child(credits_btn)

	var exit_btn: Button = _make_menu_button("ExitGameButton", "Exit Game")
	exit_btn.pressed.connect(_on_exit_game)
	vbox.add_child(exit_btn)

	# Bottom-center developer attribution
	var credit := Label.new()
	credit.text = "ELYNDRA · Developed by Ralph Emerson Almarez"
	credit.anchor_left = 0.5
	credit.anchor_right = 0.5
	credit.anchor_top = 1.0
	credit.anchor_bottom = 1.0
	credit.offset_left = -210.0
	credit.offset_right = 210.0
	credit.offset_top = -24.0
	credit.offset_bottom = -6.0
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credit.add_theme_font_size_override("font_size", 11)
	credit.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.72))
	credit.add_theme_constant_override("outline_size", 2)
	credit.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.75))
	_ui_layer.add_child(credit)

	_build_settings_modal()
	_build_credits_modal()


func _build_settings_modal() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.name = "SettingsModal"
	_settings_panel.anchor_left = 0.5
	_settings_panel.anchor_right = 0.5
	_settings_panel.anchor_top = 0.5
	_settings_panel.anchor_bottom = 0.5
	_settings_panel.offset_left = -160.0
	_settings_panel.offset_right = 160.0
	_settings_panel.offset_top = -125.0
	_settings_panel.offset_bottom = 125.0
	_settings_panel.visible = false
	_settings_panel.add_theme_stylebox_override("panel", _make_panel_style(GOLD_BORDER, 12, 2))
	_ui_layer.add_child(_settings_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "SETTINGS"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.add_theme_color_override("font_color", Color("#f2d58b"))
	vbox.add_child(hdr)

	var store: CharacterProfileStore = _get_store()
	_shake_check = CheckButton.new()
	_shake_check.text = "Combat Camera Shake"
	_shake_check.button_pressed = store.camera_shake_enabled if store != null else true
	vbox.add_child(_shake_check)

	_mute_check = CheckButton.new()
	_mute_check.text = "Mute Sound Effects"
	_mute_check.button_pressed = store.audio_muted if store != null else false
	vbox.add_child(_mute_check)

	_quality_check = CheckButton.new()
	_quality_check.text = "High Graphics Quality"
	_quality_check.button_pressed = store.high_quality_graphics if store != null else true
	vbox.add_child(_quality_check)

	var save_btn: Button = _make_menu_button("SettingsCloseButton", "Save & Close", true)
	save_btn.pressed.connect(func() -> void:
		var st: CharacterProfileStore = _get_store()
		if st != null:
			st.apply_settings(_shake_check.button_pressed, _mute_check.button_pressed, _quality_check.button_pressed)
		_settings_panel.visible = false
	)
	vbox.add_child(save_btn)


func _build_credits_modal() -> void:
	_credits_panel = PanelContainer.new()
	_credits_panel.name = "CreditsModal"
	_credits_panel.anchor_left = 0.5
	_credits_panel.anchor_right = 0.5
	_credits_panel.anchor_top = 0.5
	_credits_panel.anchor_bottom = 0.5
	_credits_panel.offset_left = -185.0
	_credits_panel.offset_right = 185.0
	_credits_panel.offset_top = -125.0
	_credits_panel.offset_bottom = 125.0
	_credits_panel.visible = false
	_credits_panel.add_theme_stylebox_override("panel", _make_panel_style(GOLD_BORDER, 12, 2))
	_ui_layer.add_child(_credits_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_credits_panel.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "CREDITS"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.add_theme_color_override("font_color", Color("#f2d58b"))
	vbox.add_child(hdr)

	var body := Label.new()
	body.text = (
		"ELYNDRA — Echoes of the Forgotten Realm\n\n"
		+ "Creator & Lead Developer:\nRalph Emerson Almarez\n\n"
		+ "Built with Godot Engine 4.8 & Blender 5.3.1\n"
		+ "Offline Single-Player Fantasy Adventure"
	)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 11)
	body.add_theme_color_override("font_color", Color(0.92, 0.91, 0.86))
	vbox.add_child(body)

	var close_btn: Button = _make_menu_button("CreditsCloseButton", "Close")
	close_btn.pressed.connect(func() -> void: _credits_panel.visible = false)
	vbox.add_child(close_btn)


func _get_store() -> CharacterProfileStore:
	return get_node_or_null("/root/CharacterStore") as CharacterProfileStore


func _refresh_active_hero_label() -> void:
	if _active_hero_lbl == null:
		return
	var store: CharacterProfileStore = _get_store()
	if store == null:
		_active_hero_lbl.text = "Warden Ready"
		return
	var p: Dictionary = store.get_active_profile()
	_active_hero_lbl.text = "Active: %s · Lv.%d %s" % [
		str(p.get("name", "Kaelen")),
		int(p.get("level", 1)),
		str(p.get("archetype", "Warden")),
	]


func _on_enter_world() -> void:
	get_tree().change_scene_to_file(WORLD_SCENE_PATH)


func _on_character_select() -> void:
	get_tree().change_scene_to_file(CHAR_SELECT_SCENE_PATH)


func _on_open_settings() -> void:
	_credits_panel.visible = false
	_settings_panel.visible = not _settings_panel.visible


func _on_open_credits() -> void:
	_settings_panel.visible = false
	_credits_panel.visible = not _credits_panel.visible


func _on_exit_game() -> void:
	get_tree().quit()
