extends Node3D

## Dedicated preview scene for the exported/imported Forest Scout GLB.
## Loads FOREST_SCOUT.glb directly with no enemy AI script required.

const SCOUT_MODEL_PATH: String = "res://assets/enemies/forest_scout/FOREST_SCOUT.glb"
const CLIP_ORDER: Array[String] = [
	"ANIM_IDLE",
	"ANIM_PATROL",
	"ANIM_CHASE",
	"ANIM_ALERT",
	"ANIM_TELEGRAPH",
	"ANIM_ATTACK",
	"ANIM_HURT",
	"ANIM_DEFEATED",
]
const NON_LOOPING_CLIPS: Array[String] = [
	"ANIM_ALERT",
	"ANIM_TELEGRAPH",
	"ANIM_ATTACK",
	"ANIM_HURT",
	"ANIM_DEFEATED",
]

var _camera: Camera3D
var _yaw: float = 0.25
var _pitch: float = -0.14
var _distance: float = 3.5
var _target: Vector3 = Vector3(0.0, 0.98, 0.0)

var _model: Node3D
var _anim_player: AnimationPlayer
var _active_clip: String = "ANIM_IDLE"
var _is_playing: bool = true
var _playback_speed: float = 1.0

var _status_label: Label
var _clip_dropdown: OptionButton
var _play_btn: Button


func _ready() -> void:
	_setup_studio()
	_setup_camera()
	_setup_ui()
	_load_scout()


func _process(_delta: float) -> void:
	_update_status()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw -= motion.relative.x * 0.006
		_pitch = clampf(_pitch - motion.relative.y * 0.006, -0.85, 0.55)
		_apply_camera()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_distance = clampf(_distance - 0.28, 1.1, 7.0)
				_apply_camera()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_distance = clampf(_distance + 0.28, 1.1, 7.0)
				_apply_camera()


func _setup_studio() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.17, 0.21)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.80, 0.88)
	env.ambient_light_energy = 0.65

	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	var key_light: DirectionalLight3D = DirectionalLight3D.new()
	key_light.name = "KeyLight"
	key_light.light_color = Color(1.0, 0.95, 0.86)
	key_light.light_energy = 1.35
	key_light.shadow_enabled = true
	key_light.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	add_child(key_light)

	var rim_light: DirectionalLight3D = DirectionalLight3D.new()
	rim_light.name = "RimLight"
	rim_light.light_color = Color(0.68, 0.82, 1.0)
	rim_light.light_energy = 0.60
	rim_light.rotation_degrees = Vector3(-22.0, 148.0, 0.0)
	add_child(rim_light)

	var floor_mi: MeshInstance3D = MeshInstance3D.new()
	floor_mi.name = "PreviewFloor"
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 2.4
	cyl.bottom_radius = 2.4
	cyl.height = 0.08
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.25, 0.29)
	mat.roughness = 0.88
	cyl.material = mat
	floor_mi.mesh = cyl
	floor_mi.position = Vector3(0.0, -0.04, 0.0)
	add_child(floor_mi)


func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "PreviewCamera"
	_camera.fov = 46.0
	add_child(_camera)
	_apply_camera()
	_camera.current = true


func _apply_camera() -> void:
	if _camera == null:
		return
	var cam_offset: Vector3 = Vector3(
		sin(_yaw) * cos(_pitch),
		-sin(_pitch),
		cos(_yaw) * cos(_pitch)
	) * _distance
	_camera.position = _target + cam_offset
	_camera.look_at(_target, Vector3.UP)


func _setup_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "PreviewUI"
	add_child(layer)

	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(20.0, 20.0)
	panel.custom_minimum_size = Vector2(290.0, 0.0)
	layer.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "ELYNDRA — Forest Scout Preview"
	vbox.add_child(title)

	_clip_dropdown = OptionButton.new()
	for i in range(CLIP_ORDER.size()):
		_clip_dropdown.add_item(CLIP_ORDER[i], i)
	_clip_dropdown.item_selected.connect(_on_clip_selected)
	vbox.add_child(_clip_dropdown)

	var btn_row: HBoxContainer = HBoxContainer.new()
	vbox.add_child(btn_row)

	_play_btn = Button.new()
	_play_btn.text = "Pause"
	_play_btn.pressed.connect(_on_toggle_play)
	btn_row.add_child(_play_btn)

	var replay_btn: Button = Button.new()
	replay_btn.text = "Replay"
	replay_btn.pressed.connect(_on_replay)
	btn_row.add_child(replay_btn)

	var cam_row: HBoxContainer = HBoxContainer.new()
	vbox.add_child(cam_row)

	for preset in [
		["Front", 0.0, -0.10, 3.4, 0.98],
		["Side", 1.57, -0.08, 3.4, 0.98],
		["Back", 3.14, -0.10, 3.4, 0.98],
		["Face", 0.14, -0.05, 1.35, 1.66],
	]:
		var btn: Button = Button.new()
		btn.text = String(preset[0])
		var pyaw: float = float(preset[1])
		var ppitch: float = float(preset[2])
		var pdist: float = float(preset[3])
		var pty: float = float(preset[4])
		btn.pressed.connect(func() -> void: _set_camera_preset(pyaw, ppitch, pdist, pty))
		cam_row.add_child(btn)

	_status_label = Label.new()
	_status_label.text = "Loading..."
	vbox.add_child(_status_label)


func _set_camera_preset(yaw: float, pitch: float, dist: float, target_y: float) -> void:
	_yaw = yaw
	_pitch = pitch
	_distance = dist
	_target = Vector3(0.0, target_y, 0.0)
	_apply_camera()


func _load_scout() -> void:
	var packed: PackedScene = load(SCOUT_MODEL_PATH) as PackedScene
	if packed == null:
		push_error("ForestScoutPreview: failed to load %s" % SCOUT_MODEL_PATH)
		return
	_model = packed.instantiate() as Node3D
	_model.name = "ForestScoutModel"
	add_child(_model)
	_apply_toon_materials(_model)

	_anim_player = _find_animation_player(_model)
	if _anim_player != null:
		for anim_name in _anim_player.get_animation_list():
			var anim: Animation = _anim_player.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_NONE if NON_LOOPING_CLIPS.has(String(anim_name)) else Animation.LOOP_LINEAR
		play_clip("ANIM_IDLE")


func play_clip(clip_name: String) -> bool:
	if _anim_player == null or not _anim_player.has_animation(StringName(clip_name)):
		return false
	_active_clip = clip_name
	_anim_player.speed_scale = _playback_speed
	_anim_player.play(StringName(clip_name), 0.12)
	_is_playing = true
	if _play_btn != null:
		_play_btn.text = "Pause"
	var idx: int = CLIP_ORDER.find(clip_name)
	if _clip_dropdown != null and idx >= 0:
		_clip_dropdown.select(idx)
	return true


func get_available_clips() -> Array[String]:
	var out: Array[String] = []
	if _anim_player == null:
		return out
	for a in _anim_player.get_animation_list():
		out.append(String(a))
	return out


func _on_clip_selected(index: int) -> void:
	if index >= 0 and index < CLIP_ORDER.size():
		play_clip(CLIP_ORDER[index])


func _on_toggle_play() -> void:
	if _anim_player == null:
		return
	if _is_playing:
		_anim_player.pause()
		_is_playing = false
		_play_btn.text = "Play"
	else:
		_anim_player.play()
		_is_playing = true
		_play_btn.text = "Pause"


func _on_replay() -> void:
	if _anim_player == null:
		return
	_anim_player.stop()
	play_clip(_active_clip)


func _update_status() -> void:
	if _status_label == null or _anim_player == null:
		return
	var len_s: float = _anim_player.current_animation_length
	var pos_s: float = _anim_player.current_animation_position
	var mode_txt: String = "one-shot" if NON_LOOPING_CLIPS.has(_active_clip) else "loop"
	_status_label.text = "Clip: %s (%s)\nTime: %.2f / %.2f s" % [_active_clip, mode_txt, pos_s, len_s]


func _apply_toon_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var src: Material = mi.get_active_material(i)
				if src is StandardMaterial3D:
					var dup: StandardMaterial3D = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					dup.specular_mode = BaseMaterial3D.SPECULAR_TOON
					mi.set_surface_override_material(i, dup)
	for child in node.get_children():
		_apply_toon_materials(child)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found: AnimationPlayer = _find_animation_player(c)
		if found != null:
			return found
	return null
