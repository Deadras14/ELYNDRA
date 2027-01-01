extends Node3D

const HERO_MALE_PATH := "res://blender/characters/male/HERO_MALE.glb"
const HERO_FEMALE_PATH := "res://blender/characters/female/HERO_FEMALE.glb"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")

var _turntable: Node3D
var _male_node: Node3D
var _female_node: Node3D
var _active_label: Label
var _showing_male := true


func _ready() -> void:
	_setup_environment()
	_setup_camera()

	_turntable = Node3D.new()
	_turntable.name = "RosterTurntable"
	add_child(_turntable)

	var male_scene := load(HERO_MALE_PATH) as PackedScene
	if male_scene != null:
		_male_node = male_scene.instantiate() as Node3D
		_male_node.name = "HERO_MALE"
		_turntable.add_child(_male_node)
		ToonShaderApplier.apply_to_node(_male_node)
	else:
		push_error("Failed to load %s" % HERO_MALE_PATH)

	var female_scene := load(HERO_FEMALE_PATH) as PackedScene
	if female_scene != null:
		_female_node = female_scene.instantiate() as Node3D
		_female_node.name = "HERO_FEMALE"
		_turntable.add_child(_female_node)
		ToonShaderApplier.apply_to_node(_female_node)
	else:
		push_error("Failed to load %s" % HERO_FEMALE_PATH)

	_setup_ui()
	_update_active_hero()


func _process(delta: float) -> void:
	if _turntable != null:
		_turntable.rotate_y(delta * 0.4)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_TAB:
			_on_toggle_pressed()


func _on_toggle_pressed() -> void:
	_showing_male = not _showing_male
	_update_active_hero()


func _update_active_hero() -> void:
	if _male_node != null:
		_male_node.visible = _showing_male
	if _female_node != null:
		_female_node.visible = not _showing_male
	if _active_label != null:
		var hero_name := "HERO_MALE" if _showing_male else "HERO_FEMALE"
		_active_label.text = "Active Hero: %s  (Press Space/Tab or click Toggle)" % hero_name


func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.52, 0.90)
	sky_mat.sky_horizon_color = Color(0.86, 0.80, 0.72)
	sky_mat.ground_bottom_color = Color(0.25, 0.30, 0.24)
	sky_mat.ground_horizon_color = Color(0.68, 0.70, 0.62)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-35.0, -35.0, 0.0)
	add_child(sun)


func _setup_camera() -> void:
	var cam := Camera3D.new()
	cam.name = "PreviewCamera"
	cam.fov = 50.0
	cam.position = Vector3(0.0, 1.35, 3.6)
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.95, 0.0), Vector3.UP)
	cam.current = true


func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)

	_active_label = Label.new()
	_active_label.position = Vector2(20.0, 20.0)
	layer.add_child(_active_label)

	var toggle_btn := Button.new()
	toggle_btn.text = "Toggle Hero"
	toggle_btn.position = Vector2(20.0, 56.0)
	toggle_btn.size = Vector2(140.0, 36.0)
	toggle_btn.pressed.connect(_on_toggle_pressed)
	layer.add_child(toggle_btn)
