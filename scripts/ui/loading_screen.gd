class_name LoadingScreen
extends Control

## ELYNDRA — Modern AAA-Inspired 3D Fantasy Loading Screen
## Full-screen live 3D Sanctuary SubViewport showcase + real Godot 4.8 ResourceLoader threaded loading.
## Never fakes 100% completion while resources are still loading; handles errors gracefully.

const LOADING_SCENE_PATH := "res://scenes/ui/loading_screen.tscn"
const LOGO_PATH := "res://assets/ui/branding/elyndra_logo_loading.png"
const EMBLEM_PATH := "res://assets/ui/branding/elyndra_hud_emblem.png"
const RUIN_ARCH_PATH := "res://assets/environments/hand_painted_ruins/Ruin_Arch_Intact.glb"
const CRYSTAL_SPIRE_PATH := "res://assets/environments/hand_painted_ruins/Crystal_Spire_Large.glb"
const VERSION_STRING := "v0.8 · Echoes of the Forgotten Realm"

const LOADING_TIPS: Array[String] = [
	"Tip: Climb carved rune-trimmed walls [F] and mantle over high ledges to reach hidden vistas.",
	"Tip: Press [Space] while airborne to deploy your Aetherwing Mantle—hold [Shift] to boost forward speed.",
	"Tip: Watch the Infernal Demon Lord's ground runes—sprint or dodge out of the ring before the blades fall.",
	"Tip: Activate Waystones across The Verdant Reach to restore full health and unlock fast travel.",
	"Tip: Press [X] to draw or holster the Dragon Sword, and [1]/[2]/[3] to weave elemental magic.",
]

static var pending_target_path: String = "res://scenes/world/verdant_reach.tscn"
static var pending_title: String = "THE VERDANT REACH"

var _target_path: String = ""
var _progress_bar: ProgressBar
var _pct_label: Label
var _status_label: Label
var _title_label: Label
var _tip_label: Label
var _error_label: Label
var _retry_btn: Button
var _crystal_icon: Control
var _cam_pivot: Node3D
var _center_crystal: MeshInstance3D
var _motes: Array[ColorRect] = []
var _mote_speeds: Array[float] = []
var _anim_t: float = 0.0
var _tip_timer: float = 0.0
var _tip_index: int = 0
var _display_pct: float = 0.0
var _target_pct: float = 0.0
var _loading_active: bool = false
var _finishing_transition: bool = false
var _finish_hold_timer: float = 0.0
var _loaded_scene: PackedScene = null
var _load_failed: bool = false
var _loader_mgr: WorldLoadingManager = null
var _stage_text: String = "INITIALIZING WORLD..."
var _overlay_layer: CanvasLayer = null
var _overlay_root: Control = null


static func transition_to(tree: SceneTree, target_scene_path: String, title_text: String = "THE VERDANT REACH") -> Error:
	pending_target_path = target_scene_path
	pending_title = title_text
	if tree == null:
		return ERR_INVALID_PARAMETER
	return tree.change_scene_to_file(LOADING_SCENE_PATH)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "LoadingScreenTopLayer"
	_overlay_layer.layer = 128
	add_child(_overlay_layer)
	_overlay_root = Control.new()
	_overlay_root.name = "LoadingOverlayRoot"
	_overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.add_child(_overlay_root)

	_loader_mgr = WorldLoadingManager.new()
	_loader_mgr.name = "WorldLoadingManager"
	_loader_mgr.stage_changed.connect(_on_loader_stage_changed)
	_loader_mgr.load_completed.connect(_on_loader_completed)
	_loader_mgr.load_failed.connect(_on_loader_failed)
	add_child(_loader_mgr)
	_build_3d_sanctuary_backdrop()
	_build_ui_overlay()
	_overlay_root.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(_overlay_root, "modulate:a", 1.0, 0.30).set_ease(Tween.EASE_OUT)
	start_threaded_load(pending_target_path, pending_title)


func get_loading_manager() -> WorldLoadingManager:
	return _loader_mgr


func start_threaded_load(scene_path: String, title_text: String = "THE VERDANT REACH") -> bool:
	_target_path = scene_path
	_load_failed = false
	_loading_active = false
	_finishing_transition = false
	_finish_hold_timer = 0.0
	_loaded_scene = null
	_display_pct = 0.0
	_target_pct = 0.0
	_stage_text = "INITIALIZING WORLD..."
	if _title_label != null:
		_title_label.text = "ENTERING %s" % title_text.to_upper()
	if _status_label != null:
		_status_label.text = _stage_text
	if _error_label != null:
		_error_label.visible = false
	if _retry_btn != null:
		_retry_btn.visible = false
	_apply_progress_visual(0.0)

	if _loader_mgr == null:
		_handle_load_error("WorldLoadingManager not initialized.")
		return false
	var ok: bool = _loader_mgr.begin_load(_target_path)
	_loading_active = ok
	return ok


func _on_loader_stage_changed(_stage_idx: int, stage_label: String, progress: float) -> void:
	_stage_text = stage_label
	_target_pct = maxf(_target_pct, clampf(progress, 0.0, 1.0))
	if _status_label != null:
		_status_label.text = _stage_text


func _on_loader_completed(_world_node: Node) -> void:
	_loading_active = false
	_target_pct = 1.0
	_stage_text = "ENTERING ELYNDRA..."
	_finishing_transition = true
	_finish_hold_timer = 0.0


func _on_loader_failed(error_message: String) -> void:
	_handle_load_error(error_message)


func is_loading_failed() -> bool:
	return _load_failed


func _process(delta: float) -> void:
	_anim_t += delta
	if _cam_pivot != null:
		_cam_pivot.rotation.y = sin(_anim_t * 0.22) * 0.38
	if _center_crystal != null:
		_center_crystal.rotation.y = _anim_t * 0.85
		_center_crystal.position.y = 1.65 + sin(_anim_t * 1.9) * 0.14
	if _crystal_icon != null:
		_crystal_icon.rotation = _anim_t * 1.1

	_tip_timer += delta
	if _tip_timer >= 4.2 and _tip_label != null:
		_tip_timer = 0.0
		_tip_index = (_tip_index + 1) % LOADING_TIPS.size()
		_tip_label.text = LOADING_TIPS[_tip_index]

	var vp_h: float = maxf(get_viewport_rect().size.y, 480.0)
	for i in range(_motes.size()):
		var m: ColorRect = _motes[i]
		m.position.y -= _mote_speeds[i] * delta
		if m.position.y < -12.0:
			m.position.y = vp_h + 12.0

	if _finishing_transition:
		_display_pct = move_toward(_display_pct, 1.0, delta * 2.4)
		_apply_progress_visual(_display_pct)
		if _display_pct >= 0.999:
			_apply_progress_visual(1.0)
			_finish_hold_timer += delta
			if _finish_hold_timer >= 0.25:
				_finishing_transition = false
				if _loader_mgr != null:
					_loader_mgr.reveal_world_ui()
				var fade_target: Control = _overlay_root if _overlay_root != null else self
				var fade_tw: Tween = create_tween()
				fade_tw.tween_property(fade_target, "modulate:a", 0.0, 0.25).set_ease(Tween.EASE_IN)
				fade_tw.finished.connect(func() -> void:
					if is_inside_tree():
						queue_free()
				)
		return

	if not _loading_active:
		return

	# Smoothly advance displayed percentage toward real completed WorldLoadingManager stage
	_display_pct = move_toward(_display_pct, minf(_target_pct, 0.99), delta * 1.8)
	_apply_progress_visual(_display_pct)


func _update_progress(ratio: float) -> void:
	_target_pct = clampf(ratio, 0.0, 1.0)
	_display_pct = _target_pct
	_apply_progress_visual(_display_pct)


func _apply_progress_visual(ratio: float) -> void:
	var pct_int: int = int(round(clampf(ratio, 0.0, 1.0) * 100.0))
	if _progress_bar != null:
		_progress_bar.value = float(pct_int)
	if _pct_label != null:
		_pct_label.text = "%d%%" % pct_int
	if _status_label != null:
		_status_label.text = _stage_text


func _handle_load_error(msg: String) -> void:
	_load_failed = true
	_loading_active = false
	push_warning("LoadingScreen: %s" % msg)
	if _error_label != null:
		_error_label.text = msg
		_error_label.visible = true
	if _retry_btn != null:
		_retry_btn.visible = true


func _build_3d_sanctuary_backdrop() -> void:
	var host: Control = _overlay_root if _overlay_root != null else self
	var svc := SubViewportContainer.new()
	svc.name = "SanctuaryBackdropContainer"
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(svc)

	var sv := SubViewport.new()
	sv.name = "SanctuarySubViewport"
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_2X
	svc.add_child(sv)

	var root_3d := Node3D.new()
	root_3d.name = "SanctuaryRoot"
	sv.add_child(root_3d)

	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#1b4f7a")
	sky_mat.sky_horizon_color = Color("#94d8d2")
	sky_mat.ground_bottom_color = Color("#1e3d35")
	sky_mat.ground_horizon_color = Color("#5b8c7c")
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#7ec4c8")
	env.fog_depth_begin = 9.0
	env.fog_depth_end = 36.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	root_3d.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffe7bd")
	sun.light_energy = 1.35
	sun.rotation_degrees = Vector3(-28.0, -32.0, 0.0)
	root_3d.add_child(sun)

	# Stylized mossy sanctuary dais floor
	var floor_mi := MeshInstance3D.new()
	var floor_cyl := CylinderMesh.new()
	floor_cyl.top_radius = 12.0
	floor_cyl.bottom_radius = 14.0
	floor_cyl.height = 0.8
	floor_mi.mesh = floor_cyl
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#2e5746")
	floor_mat.roughness = 0.88
	floor_mi.material_override = floor_mat
	floor_mi.position = Vector3(0.0, -0.4, 0.0)
	root_3d.add_child(floor_mi)

	# Floating luminous Aether Crystal centerpiece
	_center_crystal = MeshInstance3D.new()
	var prism := CylinderMesh.new()
	prism.top_radius = 0.02
	prism.bottom_radius = 0.42
	prism.height = 1.5
	prism.radial_segments = 6
	_center_crystal.mesh = prism
	var cry_mat := StandardMaterial3D.new()
	cry_mat.albedo_color = Color("#54f0e4")
	cry_mat.emission_enabled = true
	cry_mat.emission = Color("#3ad8cc")
	cry_mat.emission_energy_multiplier = 2.2
	cry_mat.roughness = 0.16
	_center_crystal.material_override = cry_mat
	_center_crystal.position = Vector3(0.0, 1.65, 0.0)
	root_3d.add_child(_center_crystal)

	var cry_light := OmniLight3D.new()
	cry_light.light_color = Color("#46ece0")
	cry_light.light_energy = 2.0
	cry_light.omni_range = 10.0
	cry_light.position = Vector3(0.0, 1.8, 0.0)
	root_3d.add_child(cry_light)

	# Real project ruin archway & crystal spires framing the sanctuary
	if ResourceLoader.exists(RUIN_ARCH_PATH):
		var arch_ps: PackedScene = load(RUIN_ARCH_PATH) as PackedScene
		if arch_ps != null:
			var arch: Node3D = arch_ps.instantiate() as Node3D
			arch.position = Vector3(0.0, 0.0, -4.6)
			arch.scale = Vector3.ONE * 1.45
			root_3d.add_child(arch)
	if ResourceLoader.exists(CRYSTAL_SPIRE_PATH):
		var sp_ps: PackedScene = load(CRYSTAL_SPIRE_PATH) as PackedScene
		if sp_ps != null:
			for pos in [Vector3(-4.2, 0.0, -3.0), Vector3(4.2, 0.0, -3.2)]:
				var sp: Node3D = sp_ps.instantiate() as Node3D
				sp.position = pos
				sp.scale = Vector3.ONE * 1.15
				root_3d.add_child(sp)

	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0.0, 1.75, 0.0)
	root_3d.add_child(_cam_pivot)
	var cam := Camera3D.new()
	cam.fov = 48.0
	cam.position = Vector3(0.0, 0.65, 7.6)
	cam.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	cam.current = true
	_cam_pivot.add_child(cam)


func _build_ui_overlay() -> void:
	var host: Control = _overlay_root if _overlay_root != null else self
	# Soft top & bottom cinematic gradient scrims for crisp readability
	var top_scrim := ColorRect.new()
	top_scrim.anchor_left = 0.0
	top_scrim.anchor_right = 1.0
	top_scrim.anchor_top = 0.0
	top_scrim.anchor_bottom = 0.0
	top_scrim.offset_bottom = 170.0
	top_scrim.color = Color(0.04, 0.07, 0.09, 0.56)
	top_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(top_scrim)

	var bot_scrim := ColorRect.new()
	bot_scrim.anchor_left = 0.0
	bot_scrim.anchor_right = 1.0
	bot_scrim.anchor_top = 1.0
	bot_scrim.anchor_bottom = 1.0
	bot_scrim.offset_top = -175.0
	bot_scrim.color = Color(0.04, 0.07, 0.09, 0.72)
	bot_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bot_scrim)

	# Subtle drifting golden Aether motes
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	for i in range(18):
		var m := ColorRect.new()
		m.size = Vector2(4.0, 4.0)
		m.color = Color(0.92, 0.84, 0.52, rng.randf_range(0.28, 0.68))
		m.position = Vector2(rng.randf_range(40.0, 1240.0), rng.randf_range(40.0, 680.0))
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(m)
		_motes.append(m)
		_mote_speeds.append(rng.randf_range(16.0, 36.0))

	# === TOP: Logo + Title + Version ===
	var top_box := VBoxContainer.new()
	top_box.anchor_left = 0.5
	top_box.anchor_right = 0.5
	top_box.anchor_top = 0.0
	top_box.offset_left = -240.0
	top_box.offset_right = 240.0
	top_box.offset_top = 18.0
	top_box.alignment = BoxContainer.ALIGNMENT_CENTER
	top_box.add_theme_constant_override("separation", 4)
	host.add_child(top_box)

	if ResourceLoader.exists(LOGO_PATH):
		var logo := TextureRect.new()
		logo.texture = load(LOGO_PATH) as Texture2D
		logo.custom_minimum_size = Vector2(300.0, 88.0)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top_box.add_child(logo)

	var ver_lbl := Label.new()
	ver_lbl.text = VERSION_STRING
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver_lbl.add_theme_font_size_override("font_size", 11)
	ver_lbl.add_theme_color_override("font_color", Color(0.84, 0.78, 0.62, 0.85))
	top_box.add_child(ver_lbl)

	# === BOTTOM: Destination, Modern Progress Bar, Status, Tip & Studio Credit ===
	var bot_box := VBoxContainer.new()
	bot_box.anchor_left = 0.5
	bot_box.anchor_right = 0.5
	bot_box.anchor_top = 1.0
	bot_box.anchor_bottom = 1.0
	bot_box.offset_left = -360.0
	bot_box.offset_right = 360.0
	bot_box.offset_top = -158.0
	bot_box.offset_bottom = -14.0
	bot_box.add_theme_constant_override("separation", 8)
	host.add_child(bot_box)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	bot_box.add_child(header_row)

	if ResourceLoader.exists(EMBLEM_PATH):
		var emb := TextureRect.new()
		emb.texture = load(EMBLEM_PATH) as Texture2D
		emb.custom_minimum_size = Vector2(24.0, 24.0)
		emb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emb.pivot_offset = Vector2(12.0, 12.0)
		header_row.add_child(emb)
		_crystal_icon = emb

	_title_label = Label.new()
	_title_label.text = "ENTERING THE VERDANT REACH"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 15)
	_title_label.add_theme_color_override("font_color", Color("#f2dfb2"))
	header_row.add_child(_title_label)

	_status_label = Label.new()
	_status_label.text = "Initializing World..."
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(0.72, 0.90, 0.86))
	header_row.add_child(_status_label)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 12)
	bot_box.add_child(bar_row)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.custom_minimum_size = Vector2(0.0, 14.0)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.08, 0.13, 0.16, 0.94)
	bg_sb.border_color = Color("#c8a86b")
	bg_sb.set_border_width_all(2)
	bg_sb.set_corner_radius_all(7)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("#34e0a8")
	fill_sb.set_corner_radius_all(5)
	_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	bar_row.add_child(_progress_bar)

	_pct_label = Label.new()
	_pct_label.text = "0%"
	_pct_label.custom_minimum_size = Vector2(44.0, 0.0)
	_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct_label.add_theme_font_size_override("font_size", 14)
	_pct_label.add_theme_color_override("font_color", Color("#f5e7c2"))
	bar_row.add_child(_pct_label)

	_tip_index = int(Time.get_ticks_msec() / 1000) % LOADING_TIPS.size()
	_tip_label = Label.new()
	_tip_label.text = LOADING_TIPS[_tip_index]
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.add_theme_font_size_override("font_size", 12)
	_tip_label.add_theme_color_override("font_color", Color(0.84, 0.90, 0.88))
	bot_box.add_child(_tip_label)

	var credit_lbl := Label.new()
	credit_lbl.text = "ELYNDRA · Developed by Ralph Emerson Almarez"
	credit_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credit_lbl.add_theme_font_size_override("font_size", 10)
	credit_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.76, 0.65))
	bot_box.add_child(credit_lbl)

	_error_label = Label.new()
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_label.add_theme_font_size_override("font_size", 12)
	_error_label.add_theme_color_override("font_color", Color("#ff7675"))
	_error_label.visible = false
	bot_box.add_child(_error_label)

	_retry_btn = Button.new()
	_retry_btn.text = "Return to Title Screen"
	_retry_btn.visible = false
	_retry_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)
	bot_box.add_child(_retry_btn)
