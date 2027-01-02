class_name LoadingScreen
extends Control

## ELYNDRA — Real Threaded ResourceLoader Loading Screen
## Uses Godot 4.8 ResourceLoader.load_threaded_request() / load_threaded_get_status() / load_threaded_get().
## Never displays fake progress; handles missing resources and load failures gracefully.

const LOADING_SCENE_PATH := "res://scenes/ui/loading_screen.tscn"
const LOGO_PATH := "res://assets/ui/branding/elyndra_logo_loading.png"
const EMBLEM_PATH := "res://assets/ui/branding/elyndra_hud_emblem.png"

const LOADING_TIPS: Array[String] = [
	"Tip: Climb carved rune-trimmed walls [F] and mantle onto high ledges to reach hidden vistas.",
	"Tip: Press [Space] while airborne from a high ledge to deploy your Aetherwing Mantle glider.",
	"Tip: Watch the Infernal Demon Lord's ground runes—sprint or dodge out of the ring before the blades fall.",
	"Tip: Activate Waystones across The Verdant Reach to restore full health and unlock fast travel.",
	"Tip: Press [X] to draw or holster the Dragon Sword, and [1]/[2]/[3] to weave elemental magic.",
]

static var pending_target_path: String = "res://scenes/world/verdant_reach.tscn"
static var pending_title: String = "THE VERDANT REACH"

var _target_path: String = ""
var _progress_bar: ProgressBar
var _pct_label: Label
var _title_label: Label
var _tip_label: Label
var _error_label: Label
var _retry_btn: Button
var _crystal_icon: Control
var _motes: Array[ColorRect] = []
var _mote_speeds: Array[float] = []
var _anim_t: float = 0.0
var _loading_active: bool = false
var _load_failed: bool = false


static func transition_to(tree: SceneTree, target_scene_path: String, title_text: String = "THE VERDANT REACH") -> Error:
	pending_target_path = target_scene_path
	pending_title = title_text
	if tree == null:
		return ERR_INVALID_PARAMETER
	return tree.change_scene_to_file(LOADING_SCENE_PATH)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	start_threaded_load(pending_target_path, pending_title)


func start_threaded_load(scene_path: String, title_text: String = "THE VERDANT REACH") -> bool:
	_target_path = scene_path
	_load_failed = false
	_loading_active = false
	if _title_label != null:
		_title_label.text = "ENTERING %s" % title_text.to_upper()
	if _error_label != null:
		_error_label.visible = false
	if _retry_btn != null:
		_retry_btn.visible = false
	if _progress_bar != null:
		_progress_bar.value = 0.0
	if _pct_label != null:
		_pct_label.text = "0%"

	if _target_path.is_empty() or not ResourceLoader.exists(_target_path):
		_handle_load_error("Scene resource not found: %s" % _target_path)
		return false

	var err: Error = ResourceLoader.load_threaded_request(_target_path, "PackedScene", false)
	if err != OK:
		_handle_load_error("Failed to start threaded load (error %d)" % int(err))
		return false

	_loading_active = true
	return true


func is_loading_failed() -> bool:
	return _load_failed


func _process(delta: float) -> void:
	_anim_t += delta
	if _crystal_icon != null:
		_crystal_icon.rotation = _anim_t * 1.1
		var pulse: float = 1.0 + sin(_anim_t * 3.0) * 0.06
		_crystal_icon.scale = Vector2(pulse, pulse)

	for i in range(_motes.size()):
		var m: ColorRect = _motes[i]
		m.position.y -= _mote_speeds[i] * delta
		if m.position.y < -12.0:
			m.position.y = get_viewport_rect().size.y + 12.0

	if not _loading_active:
		return

	var progress: Array = []
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_target_path, progress)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var pct: float = clampf(float(progress[0]) if not progress.is_empty() else 0.0, 0.0, 0.99)
			_update_progress(pct)
		ResourceLoader.THREAD_LOAD_LOADED:
			_loading_active = false
			_update_progress(1.0)
			var packed: PackedScene = ResourceLoader.load_threaded_get(_target_path) as PackedScene
			if packed == null:
				_handle_load_error("Loaded resource is not a valid PackedScene.")
				return
			get_tree().change_scene_to_packed(packed)
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loading_active = false
			_handle_load_error("Failed to load scene: %s" % _target_path)


func _update_progress(ratio: float) -> void:
	var pct_int: int = int(round(clampf(ratio, 0.0, 1.0) * 100.0))
	if _progress_bar != null:
		_progress_bar.value = float(pct_int)
	if _pct_label != null:
		_pct_label.text = "%d%%" % pct_int


func _handle_load_error(msg: String) -> void:
	_load_failed = true
	_loading_active = false
	push_warning("LoadingScreen: %s" % msg)
	if _error_label != null:
		_error_label.text = msg
		_error_label.visible = true
	if _retry_btn != null:
		_retry_btn.visible = true


func _build_ui() -> void:
	# Deep fantasy emerald-slate backdrop
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.09, 0.11, 1.0)
	add_child(bg)

	# Subtle drifting golden Aether motes
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	for i in range(18):
		var m := ColorRect.new()
		m.size = Vector2(4.0, 4.0)
		m.color = Color(0.86, 0.78, 0.46, rng.randf_range(0.25, 0.65))
		m.position = Vector2(rng.randf_range(40.0, 1240.0), rng.randf_range(40.0, 680.0))
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(m)
		_motes.append(m)
		_mote_speeds.append(rng.randf_range(16.0, 38.0))

	# Center layout container
	var center := VBoxContainer.new()
	center.anchor_left = 0.5
	center.anchor_right = 0.5
	center.anchor_top = 0.5
	center.anchor_bottom = 0.5
	center.offset_left = -310.0
	center.offset_right = 310.0
	center.offset_top = -180.0
	center.offset_bottom = 180.0
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 16)
	add_child(center)

	# ELYNDRA Logo
	if ResourceLoader.exists(LOGO_PATH):
		var logo := TextureRect.new()
		logo.texture = load(LOGO_PATH) as Texture2D
		logo.custom_minimum_size = Vector2(360.0, 110.0)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		center.add_child(logo)

	# Animated spinning Aether Emblem Crystal
	var emblem_holder := CenterContainer.new()
	emblem_holder.custom_minimum_size = Vector2(64.0, 64.0)
	center.add_child(emblem_holder)
	if ResourceLoader.exists(EMBLEM_PATH):
		var emb := TextureRect.new()
		emb.texture = load(EMBLEM_PATH) as Texture2D
		emb.custom_minimum_size = Vector2(54.0, 54.0)
		emb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emb.pivot_offset = Vector2(27.0, 27.0)
		emblem_holder.add_child(emb)
		_crystal_icon = emb

	# Destination title
	_title_label = Label.new()
	_title_label.text = "ENTERING THE VERDANT REACH"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.add_theme_color_override("font_color", Color("#e8d5a3"))
	center.add_child(_title_label)

	# Gold-rimmed Progress Bar + Percentage
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 12)
	center.add_child(bar_row)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.custom_minimum_size = Vector2(0.0, 18.0)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.09, 0.14, 0.17, 0.92)
	bg_sb.border_color = Color("#c8a86b")
	bg_sb.set_border_width_all(2)
	bg_sb.set_corner_radius_all(9)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("#34d89e")
	fill_sb.set_corner_radius_all(7)
	_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	bar_row.add_child(_progress_bar)

	_pct_label = Label.new()
	_pct_label.text = "0%"
	_pct_label.custom_minimum_size = Vector2(48.0, 0.0)
	_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct_label.add_theme_font_size_override("font_size", 14)
	_pct_label.add_theme_color_override("font_color", Color("#f2e6c9"))
	bar_row.add_child(_pct_label)

	# Rotating Gameplay Tip
	_tip_label = Label.new()
	_tip_label.text = LOADING_TIPS[int(Time.get_ticks_msec() / 1000) % LOADING_TIPS.size()]
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.add_theme_font_size_override("font_size", 13)
	_tip_label.add_theme_color_override("font_color", Color(0.76, 0.86, 0.84))
	center.add_child(_tip_label)

	# Error fallback UI (hidden unless load fails)
	_error_label = Label.new()
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_label.add_theme_font_size_override("font_size", 13)
	_error_label.add_theme_color_override("font_color", Color("#ff7675"))
	_error_label.visible = false
	center.add_child(_error_label)

	_retry_btn = Button.new()
	_retry_btn.text = "Return to Title Screen"
	_retry_btn.visible = false
	_retry_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)
	center.add_child(_retry_btn)
