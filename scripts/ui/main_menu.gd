class_name MainMenuScene
extends Node3D

## ELYNDRA — Polished Fantasy Main Menu with live animated 3D Verdant Shrine backdrop,
## weathered ruins, swaying grass, glowing shrine crystal, Settings & Credits modals,
## Character Selection entry, and Enter World transition.

const WORLD_SCENE_PATH := "res://scenes/world/verdant_reach.tscn"
const CHAR_SELECT_SCENE_PATH := "res://scenes/ui/character_select.tscn"
const LOGO_MAIN_PATH := "res://assets/ui/branding/elyndra_logo_main.png"
const RUINS_DIR := "res://assets/models/ruins/mossback_ruins/"
const NATURE_DIR := "res://assets/environments/stylized_nature/"
const FOREST_DIR := "res://assets/environments/forgotten_forest/"
const VERDANT_DIR := "res://assets/environments/verdant_reach/"
const GROUND_SHADER_PATH := "res://assets/shaders/forest_ground.gdshader"
const GRASS_MESH_PATH := "res://assets/models/vegetation/stylized_grass/grass.glb"
const GRASS_SHADER_PATH := "res://shaders/stylized/elyndra_grass.gdshader"

const SLATE_BG := Color(0.06, 0.09, 0.12, 0.86)
const GOLD_BORDER := Color("#c8a86b")

var _noise_tex: NoiseTexture2D
var _camera: Camera3D
var _crystal: Node3D
var _crystal_light: OmniLight3D
var _motes_mm: MultiMeshInstance3D
var _mote_origins: Array[Vector3] = []
var _mote_phases: Array[float] = []
var _time: float = 0.0

var _ui_layer: CanvasLayer
var _menu_card: PanelContainer
var _enter_btn: Button
var _active_hero_lbl: Label
var _ambient_player: AudioStreamPlayer
var _settings_panel: PanelContainer
var _credits_panel: PanelContainer
var _shake_check: CheckButton
var _mute_check: CheckButton
var _quality_check: CheckButton


func _ready() -> void:
	_init_noise()
	_build_3d_backdrop()
	_build_menu_ui()
	_build_ambient_audio()
	_refresh_active_hero_label()
	_animate_menu_entrance()


func _init_noise() -> void:
	var n := FastNoiseLite.new()
	n.seed = 77
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.045
	n.fractal_octaves = 3
	_noise_tex = NoiseTexture2D.new()
	_noise_tex.width = 256
	_noise_tex.height = 256
	_noise_tex.seamless = true
	_noise_tex.noise = n


func _process(delta: float) -> void:
	_time += delta
	if _camera != null:
		var ang: float = sin(_time * 0.16) * 0.24
		_camera.position = Vector3(sin(ang) * 9.8 + 1.4, 2.85 + sin(_time * 0.32) * 0.14, cos(ang) * 9.8)
		_camera.look_at(Vector3(1.2, 1.85, -2.0), Vector3.UP)
	if _crystal != null and is_instance_valid(_crystal):
		_crystal.rotate_y(0.85 * delta)
		_crystal.position.y = 2.02 + sin(_time * 2.1) * 0.08
	if _crystal_light != null and is_instance_valid(_crystal_light):
		_crystal_light.light_energy = 2.6 + sin(_time * 2.4) * 0.45
	if _motes_mm != null and _motes_mm.multimesh != null:
		var mm: MultiMesh = _motes_mm.multimesh
		for i in range(_mote_origins.size()):
			var b: Vector3 = _mote_origins[i]
			var ph: float = _mote_phases[i]
			var p := Vector3(b.x + sin(_time * 0.48 + ph) * 0.48, b.y + sin(_time * 0.78 + ph) * 0.32, b.z + cos(_time * 0.42 + ph) * 0.48)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))


func _build_3d_backdrop() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#3476cc")
	sky_mat.sky_horizon_color = Color("#c8e7f4")
	sky_mat.ground_bottom_color = Color("#3b5c38")
	sky_mat.ground_horizon_color = Color("#9ec4b0")
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#b2d8eb")
	env.fog_depth_begin = 12.0
	env.fog_depth_end = 46.0
	env.fog_density = 0.006
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_hdr_threshold = 1.22

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffe6be")
	sun.light_energy = 1.08
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.25
	sun.rotation_degrees = Vector3(-30.0, -34.0, 0.0)
	add_child(sun)

	# Textured stylized meadow ground (forest_ground.gdshader)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(76.0, 76.0)
	plane.subdivide_width = 12
	plane.subdivide_depth = 12
	ground.mesh = plane
	var gmat := ShaderMaterial.new()
	gmat.shader = load(GROUND_SHADER_PATH) as Shader
	gmat.set_shader_parameter("noise_tex", _noise_tex)
	gmat.set_shader_parameter("path_half_width", 1.8)
	gmat.set_shader_parameter("trail_amp", 0.35)
	gmat.set_shader_parameter("water_level", -2.0)
	ground.material_override = gmat
	add_child(ground)

	# Centerpiece Ancient Shrine Seal + weathered Ancient Gate + Mossback Ruins
	var seal_node: Node3D = _place_prop(VERDANT_DIR + "VERDANT_SHRINE_SEAL.glb", "MenuShrineSeal", Vector3(1.6, 0.0, -1.6), 14.0, 1.05)
	_weather_stone(seal_node)
	if seal_node != null:
		_crystal = seal_node.find_child("SealCrystal", true, false) as Node3D
		_crystal_light = OmniLight3D.new()
		_crystal_light.light_color = Color("#46ece0")
		_crystal_light.light_energy = 2.6
		_crystal_light.omni_range = 10.0
		_crystal_light.position = Vector3(0.0, 2.1, 0.0)
		seal_node.add_child(_crystal_light)

	var gate_node: Node3D = _place_prop(VERDANT_DIR + "VERDANT_ANCIENT_GATE.glb", "MenuGate", Vector3(1.6, 0.0, -7.2), 0.0, 1.02)
	_weather_stone(gate_node)

	_place_prop(RUINS_DIR + "MR_Column_Whole.gltf", "MenuColL", Vector3(-3.0, 0.0, -3.5), 12.0, 0.92)
	_place_prop(RUINS_DIR + "MR_Column_Broken_Tall.gltf", "MenuColR", Vector3(6.2, 0.0, -3.2), -25.0, 0.92)
	_place_prop(RUINS_DIR + "MR_Column_Broken_Low.gltf", "MenuColF", Vector3(5.2, 0.0, 1.8), 34.0, 0.85)
	_place_prop(RUINS_DIR + "MR_Wall_Short.gltf", "MenuWallL", Vector3(-4.2, 0.0, -7.4), 8.0, 0.88)
	_place_prop(RUINS_DIR + "MR_Wall_Short.gltf", "MenuWallR", Vector3(7.4, 0.0, -7.4), -8.0, 0.88)
	_place_prop(FOREST_DIR + "rock_01.glb", "MenuRock1", Vector3(-2.6, 0.0, 1.2), 20.0, 1.15)
	_place_prop(FOREST_DIR + "rock_02.glb", "MenuRock2", Vector3(7.2, 0.0, 0.4), -45.0, 1.25)

	_place_prop(NATURE_DIR + "CommonTree_1.gltf", "MenuTree1", Vector3(-7.0, 0.0, -6.5), 20.0, 1.25)
	_place_prop(NATURE_DIR + "Pine_1.gltf", "MenuTree2", Vector3(8.8, 0.0, -8.0), -15.0, 1.32)
	_place_prop(NATURE_DIR + "CommonTree_3.gltf", "MenuTree3", Vector3(-1.4, 0.0, -13.5), 70.0, 1.35)
	_place_prop(NATURE_DIR + "TwistedTree_1.gltf", "MenuTree4", Vector3(6.2, 0.0, -12.8), -40.0, 1.18)
	_place_prop(NATURE_DIR + "Pine_3.gltf", "MenuTree5", Vector3(-8.5, 0.0, -12.0), 10.0, 1.22)

	_build_menu_grass()
	_build_menu_motes()

	_camera = Camera3D.new()
	_camera.name = "MenuCamera"
	_camera.fov = 50.0
	_camera.current = true
	_camera.position = Vector3(1.4, 2.85, 9.8)
	add_child(_camera)
	_camera.look_at(Vector3(1.2, 1.85, -2.0), Vector3.UP)


func _build_menu_grass() -> void:
	var gscene: PackedScene = load(GRASS_MESH_PATH) as PackedScene
	var gshader: Shader = load(GRASS_SHADER_PATH) as Shader
	if gscene == null or gshader == null:
		return
	var tmp: Node = gscene.instantiate()
	var gmesh: Mesh = _find_first_mesh(tmp)
	tmp.queue_free()
	if gmesh == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var xforms: Array[Transform3D] = []
	for _i in range(260):
		var gx: float = rng.randf_range(-12.0, 14.0)
		var gz: float = rng.randf_range(-13.0, 4.5)
		if Vector2(gx - 1.6, gz + 1.6).length() < 2.6:
			continue
		if absf(gx - 1.6) < 1.8 and gz > -7.0 and gz < 3.0:
			continue
		var xz_s: float = rng.randf_range(0.65, 1.05)
		var y_s: float = rng.randf_range(0.40, 0.68)
		var gbasis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(xz_s, y_s, xz_s))
		xforms.append(Transform3D(gbasis, Vector3(gx, 0.0, gz)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = xforms.size()
	mm.mesh = gmesh
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mat := ShaderMaterial.new()
	mat.shader = gshader
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_menu_motes() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 36
	var sph := SphereMesh.new()
	sph.radius = 0.04
	sph.height = 0.08
	mm.mesh = sph
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.98, 0.94, 0.66, 0.80)
	mmat.emission_enabled = true
	mmat.emission = Color(0.64, 0.96, 0.84)
	mmat.emission_energy_multiplier = 1.6
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in range(36):
		var o := Vector3(rng.randf_range(-4.5, 7.5), rng.randf_range(0.6, 4.4), rng.randf_range(-8.0, 3.0))
		_mote_origins.append(o)
		_mote_phases.append(rng.randf_range(0.0, TAU))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, o))
	_motes_mm = MultiMeshInstance3D.new()
	_motes_mm.multimesh = mm
	_motes_mm.material_override = mmat
	_motes_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motes_mm)


func _find_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh
	for c in node.get_children():
		var f: Mesh = _find_first_mesh(c)
		if f != null:
			return f
	return null


func _weather_stone(node: Node) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var src: Material = mi.get_active_material(s)
				if src is StandardMaterial3D:
					var sm: StandardMaterial3D = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					if not sm.emission_enabled and sm.metallic < 0.35:
						sm.albedo_texture = _noise_tex
						sm.uv1_scale = Vector3(2.2, 2.2, 2.2)
						sm.albedo_color = sm.albedo_color.lerp(Color(0.55, 0.53, 0.46), 0.52)
						sm.roughness = maxf(sm.roughness, 0.90)
					mi.set_surface_override_material(s, sm)
	for c in node.get_children():
		_weather_stone(c)


func _place_prop(path: String, node_name: String, pos: Vector3, yaw_deg: float, scl: float) -> Node3D:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var inst: Node3D = scene.instantiate() as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = Vector3.ONE * scl
	add_child(inst)
	return inst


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
	btn.custom_minimum_size = Vector2(236.0, 42.0 if primary else 34.0)
	btn.add_theme_font_size_override("font_size", 14 if primary else 12)
	btn.add_theme_color_override("font_color", Color("#fff8e4") if primary else Color(0.92, 0.90, 0.84))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.13, 0.36, 0.24, 0.94) if primary else Color(0.08, 0.11, 0.15, 0.86)
	normal.border_color = Color("#ecd080") if primary else GOLD_BORDER
	normal.set_border_width_all(2 if primary else 1)
	normal.set_corner_radius_all(10)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.18, 0.46, 0.31, 0.98) if primary else Color(0.15, 0.20, 0.26, 0.94)
	hover.border_color = Color("#ffe8a3")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	return btn


func _build_menu_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "MainMenuUI"
	add_child(_ui_layer)

	_menu_card = PanelContainer.new()
	_menu_card.name = "MainMenuPanel"
	_menu_card.anchor_left = 0.0
	_menu_card.anchor_right = 0.0
	_menu_card.anchor_top = 0.5
	_menu_card.anchor_bottom = 0.5
	_menu_card.offset_left = 26.0
	_menu_card.offset_right = 312.0
	_menu_card.offset_top = -178.0
	_menu_card.offset_bottom = 178.0
	_menu_card.add_theme_stylebox_override("panel", _make_panel_style(GOLD_BORDER, 14, 2))
	_ui_layer.add_child(_menu_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu_card.add_child(vbox)

	# High-resolution transparent ELYNDRA Main Logo
	var logo_tex: Texture2D = load(LOGO_MAIN_PATH) as Texture2D
	if logo_tex != null:
		var logo := TextureRect.new()
		logo.name = "ElyndraLogo"
		logo.texture = logo_tex
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(248.0, 96.0)
		vbox.add_child(logo)

	_active_hero_lbl = Label.new()
	_active_hero_lbl.name = "ActiveHeroSummary"
	_active_hero_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_active_hero_lbl.add_theme_font_size_override("font_size", 11)
	_active_hero_lbl.add_theme_color_override("font_color", Color("#8ff0b8"))
	vbox.add_child(_active_hero_lbl)

	_enter_btn = _make_menu_button("EnterWorldButton", "Continue Adventure", true)
	_enter_btn.pressed.connect(_on_enter_world)
	vbox.add_child(_enter_btn)

	var char_btn: Button = _make_menu_button("CharacterSelectButton", "New Adventure / Heroes")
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
	credit.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.78))
	credit.add_theme_constant_override("outline_size", 2)
	credit.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.80))
	_ui_layer.add_child(credit)

	_build_settings_modal()
	_build_credits_modal()


func _animate_menu_entrance() -> void:
	if _menu_card == null:
		return
	_menu_card.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw: Tween = create_tween()
	tw.tween_property(_menu_card, "modulate:a", 1.0, 0.45).set_ease(Tween.EASE_OUT)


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
		_sync_ambient_audio()
		_settings_panel.visible = false
	)
	vbox.add_child(save_btn)


func _build_ambient_audio() -> void:
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "TitleAmbientMusic"
	_ambient_player.volume_db = -16.0
	var sr: int = 22050
	var dur: float = 3.0
	var n: int = int(float(sr) * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env_loop: float = sin(PI * (t / dur))
		var chord: float = (
			sin(TAU * 220.0 * t) * 0.35
			+ sin(TAU * 261.63 * t) * 0.25
			+ sin(TAU * 329.63 * t) * 0.22
			+ sin(TAU * 392.0 * t) * 0.14
		) * (0.45 + 0.55 * env_loop) * 0.30
		var s16: int = clampi(int(chord * 32767.0), -32768, 32767)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = data
	_ambient_player.stream = wav
	add_child(_ambient_player)
	_sync_ambient_audio()


func _sync_ambient_audio() -> void:
	if _ambient_player == null:
		return
	var st: CharacterProfileStore = _get_store()
	var muted: bool = st.audio_muted if st != null else false
	if muted or DisplayServer.get_name() == "headless":
		_ambient_player.stop()
	elif not _ambient_player.playing:
		_ambient_player.play()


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
	if not store.has_valid_active_character():
		_active_hero_lbl.text = "No adventurers found · Create a Hero"
		_active_hero_lbl.add_theme_color_override("font_color", Color("#f2c17e"))
		if _enter_btn != null:
			_enter_btn.disabled = true
		return
	var p: Dictionary = store.get_active_profile()
	_active_hero_lbl.text = "%s · Lv.%d %s\n%s" % [
		str(p.get("name", "Kaelen")),
		int(p.get("level", 1)),
		str(p.get("archetype", "Warden")),
		store.get_saved_progress_summary(p),
	]
	_active_hero_lbl.add_theme_color_override("font_color", Color("#8ff0b8"))
	if _enter_btn != null:
		_enter_btn.disabled = false


func _on_enter_world() -> void:
	var store: CharacterProfileStore = _get_store()
	if store != null and not store.has_valid_active_character():
		get_tree().change_scene_to_file(CHAR_SELECT_SCENE_PATH)
		return
	LoadingScreen.transition_to(get_tree(), WORLD_SCENE_PATH, "The Verdant Reach")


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
