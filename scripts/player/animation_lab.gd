extends Node3D

const HERO_MALE_PATH := "res://assets/characters/male/HERO_MALE_ANIMATED.glb"
const HERO_FEMALE_PATH := "res://assets/characters/female/HERO_FEMALE_ANIMATED.glb"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")

var _camera: Camera3D
var _yaw := 0.35
var _pitch := -0.18
var _distance := 3.4
var _target := Vector3(0.0, 0.95, 0.0)

var _hero_model: Node3D
var _anim_player: AnimationPlayer
var _showing_male := true
var _is_playing := true
var _playback_speed := 1.0
var _active_clip := ""

var _clip_dropdown: OptionButton
var _play_btn: Button
var _speed_label: Label
var _status_label: Label


func _ready() -> void:
	_setup_studio()
	_setup_camera()
	_setup_ui()
	_load_hero(true)


func _process(_delta: float) -> void:
	_update_status_label()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= event.relative.x * 0.006
		_pitch = clamp(_pitch - event.relative.y * 0.006, -0.9, 0.5)
		_apply_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = clamp(_distance - 0.3, 1.4, 7.5)
			_apply_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = clamp(_distance + 0.3, 1.4, 7.5)
			_apply_camera()


func _setup_studio() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.16, 0.20)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.80, 0.90)
	env.ambient_light_energy = 0.65

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Key light
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.96, 0.88)
	key.light_energy = 1.4
	key.shadow_enabled = true
	key.rotation_degrees = Vector3(-35.0, -35.0, 0.0)
	add_child(key)

	# Rim / fill light
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.65, 0.82, 1.0)
	fill.light_energy = 0.55
	fill.rotation_degrees = Vector3(-20.0, 145.0, 0.0)
	add_child(fill)

	# Studio floor disc
	var floor_mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.6
	cyl.bottom_radius = 2.6
	cyl.height = 0.08
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.24, 0.28)
	mat.roughness = 0.85
	cyl.material = mat
	floor_mi.mesh = cyl
	floor_mi.position = Vector3(0.0, -0.04, 0.0)
	add_child(floor_mi)


func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 48.0
	add_child(_camera)
	_apply_camera()
	_camera.current = true


func _apply_camera() -> void:
	if _camera == null:
		return
	var offset := Vector3(
		sin(_yaw) * cos(_pitch),
		-sin(_pitch),
		cos(_yaw) * cos(_pitch)
	) * _distance
	_camera.position = _target + offset
	_camera.look_at(_target, Vector3.UP)


func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DebugUI"
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(20.0, 20.0)
	panel.custom_minimum_size = Vector2(300.0, 0.0)
	layer.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "ELYNDRA — Animation Lab"
	vbox.add_child(title)

	var hero_btn := Button.new()
	hero_btn.text = "Toggle Hero (HERO_MALE / HERO_FEMALE)"
	hero_btn.pressed.connect(func(): _load_hero(not _showing_male))
	vbox.add_child(hero_btn)

	_clip_dropdown = OptionButton.new()
	_clip_dropdown.item_selected.connect(_on_clip_selected)
	vbox.add_child(_clip_dropdown)

	_play_btn = Button.new()
	_play_btn.text = "Pause"
	_play_btn.pressed.connect(_on_play_pause_pressed)
	vbox.add_child(_play_btn)

	_speed_label = Label.new()
	_speed_label.text = "Speed: 1.00x"
	vbox.add_child(_speed_label)

	var speed_slider := HSlider.new()
	speed_slider.min_value = 0.25
	speed_slider.max_value = 2.0
	speed_slider.step = 0.05
	speed_slider.value = 1.0
	speed_slider.value_changed.connect(_on_speed_changed)
	vbox.add_child(speed_slider)

	_status_label = Label.new()
	_status_label.text = "Clip: - | State: - | Time: 0.00"
	vbox.add_child(_status_label)


func _load_hero(is_male: bool) -> void:
	_showing_male = is_male
	if _hero_model != null:
		remove_child(_hero_model)
		_hero_model.queue_free()
		_hero_model = null
	_anim_player = null

	var path := HERO_MALE_PATH if is_male else HERO_FEMALE_PATH
	var hero_name := "HERO_MALE" if is_male else "HERO_FEMALE"
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("AnimationLab: failed to load %s" % path)
		return

	_hero_model = scene.instantiate() as Node3D
	_hero_model.name = hero_name
	add_child(_hero_model)
	ToonShaderApplier.apply_to_node(_hero_model)

	_anim_player = _find_animation_player(_hero_model)
	_clip_dropdown.clear()
	if _anim_player != null:
		var clips := _anim_player.get_animation_list()
		for i in range(clips.size()):
			var cname := clips[i]
			_clip_dropdown.add_item(cname, i)
			var anim := _anim_player.get_animation(cname)
			var is_one_shot := cname == "Jump" or cname == "ANIM_LAND_SOFT" or cname.begins_with("ANIM_DODGE_")
			if anim != null:
				anim.loop_mode = Animation.LOOP_NONE if is_one_shot else Animation.LOOP_LINEAR
		if clips.size() > 0:
			var default_idx := 0
			for i in range(clips.size()):
				if clips[i] == "Idle":
					default_idx = i
					break
			_clip_dropdown.select(default_idx)
			_play_clip(clips[default_idx])


func _play_clip(clip_name: String) -> void:
	if _anim_player == null or clip_name.is_empty():
		return
	_active_clip = clip_name
	_anim_player.speed_scale = _playback_speed if _is_playing else 0.0
	_anim_player.play(StringName(clip_name))


func _on_clip_selected(index: int) -> void:
	_play_clip(_clip_dropdown.get_item_text(index))


func _on_play_pause_pressed() -> void:
	_is_playing = not _is_playing
	_play_btn.text = "Pause" if _is_playing else "Play"
	if _anim_player != null:
		_anim_player.speed_scale = _playback_speed if _is_playing else 0.0


func _on_speed_changed(val: float) -> void:
	_playback_speed = val
	_speed_label.text = "Speed: %.2fx" % val
	if _anim_player != null and _is_playing:
		_anim_player.speed_scale = _playback_speed


func _update_status_label() -> void:
	if _status_label == null:
		return
	var hero_name := "HERO_MALE" if _showing_male else "HERO_FEMALE"
	var state_str := "Playing" if _is_playing else "Paused"
	var norm_t := 0.0
	if _anim_player != null and not _active_clip.is_empty() and _anim_player.current_animation_length > 0.001:
		norm_t = _anim_player.current_animation_position / _anim_player.current_animation_length
	_status_label.text = "%s | Clip: %s\nState: %s | Norm Time: %.2f" % [hero_name, _active_clip, state_str, norm_t]


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_animation_player(c)
		if f != null:
			return f
	return null
