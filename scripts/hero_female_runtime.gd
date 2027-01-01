extends Node3D

const HERO_FEMALE_PATH := "res://blender/characters/female/HERO_FEMALE.glb"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")

var _turntable: Node3D
var _status_label: Label


func _ready() -> void:
	_setup_environment()
	_setup_camera()

	_turntable = Node3D.new()
	_turntable.name = "HeroTurntable"
	add_child(_turntable)

	var scene := load(HERO_FEMALE_PATH) as PackedScene
	if scene != null:
		var hero := scene.instantiate()
		hero.name = "HERO_FEMALE"
		_turntable.add_child(hero)
		ToonShaderApplier.apply_to_node(hero)
	else:
		push_error("Failed to load %s" % HERO_FEMALE_PATH)

	_setup_ui("HERO_FEMALE Preview (Toon Shader)")


func _process(delta: float) -> void:
	if _turntable != null:
		_turntable.rotate_y(delta * 0.45)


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


func _setup_ui(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)

	_status_label = Label.new()
	_status_label.text = text
	_status_label.position = Vector2(20.0, 20.0)
	layer.add_child(_status_label)
