extends Node3D

const ENV_DIR := "res://assets/environments/forgotten_forest/"
const HERO_MALE_PATH := "res://blender/characters/male/HERO_MALE.glb"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")

var _camera: Camera3D
var _orbit_angle := 0.0
var _orbit_target := Vector3(0.0, 1.2, -3.0)
var _orbit_radius := 11.5
var _orbit_height := 4.0
var _auto_orbit := false


func _ready() -> void:
	_setup_environment()
	_setup_camera()
	_build_forest_entrance()
	_setup_hero()
	_setup_ui()


func _process(delta: float) -> void:
	if _auto_orbit and _camera != null:
		_orbit_angle += delta * 0.2
		_camera.position = _orbit_target + Vector3(
			sin(_orbit_angle) * _orbit_radius,
			_orbit_height,
			cos(_orbit_angle) * _orbit_radius
		)
		_camera.look_at(_orbit_target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_O:
			_auto_orbit = not _auto_orbit


func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.50, 0.92)
	sky_mat.sky_horizon_color = Color(0.95, 0.78, 0.58)
	sky_mat.ground_bottom_color = Color(0.20, 0.30, 0.20)
	sky_mat.ground_horizon_color = Color(0.72, 0.74, 0.60)
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.78, 0.84)
	env.fog_density = 0.009

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#fff4e0")
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	add_child(sun)


func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "PreviewCamera"
	_camera.fov = 55.0
	_camera.position = _orbit_target + Vector3(0.0, _orbit_height, _orbit_radius)
	add_child(_camera)
	_camera.look_at(_orbit_target, Vector3.UP)
	_camera.current = true


func _place_glb(filename: String, node_name: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Node3D:
	var path := ENV_DIR + filename
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Missing environment GLB: %s" % path)
		return null
	var inst := scene.instantiate() as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	add_child(inst)
	return inst


func _build_forest_entrance() -> void:
	_place_glb("ground_tile.glb", "ArrivalGround", Vector3(0.0, 0.0, 0.0))
	_place_glb("stone_gateway.glb", "StoneGateway", Vector3(0.0, 0.0, -8.0))

	_place_glb("tree_01.glb", "Tree01_Left", Vector3(-6.0, 0.0, -4.0), Vector3(0.0, 25.0, 0.0))
	_place_glb("tree_02.glb", "Tree02_Right", Vector3(6.5, 0.0, -5.0), Vector3(0.0, -30.0, 0.0))
	_place_glb("tree_03.glb", "Tree03_BackLeft", Vector3(-9.0, 0.0, -11.0), Vector3(0.0, 55.0, 0.0))
	_place_glb("tree_01.glb", "Tree01_BackRight", Vector3(9.0, 0.0, -12.0), Vector3(0.0, -65.0, 0.0))

	_place_glb("rock_01.glb", "Rock01_Left", Vector3(-4.5, 0.0, 1.5), Vector3(0.0, 15.0, 0.0))
	_place_glb("rock_02.glb", "Rock02_Right", Vector3(5.0, 0.0, 0.5), Vector3(0.0, -40.0, 0.0))

	_place_glb("ruin_wall.glb", "RuinWall_Left", Vector3(-8.5, 0.0, -7.5), Vector3(0.0, 18.0, 0.0))
	_place_glb("ruin_wall.glb", "RuinWall_Right", Vector3(8.5, 0.0, -7.5), Vector3(0.0, -18.0, 0.0))

	_place_glb("stone_slab_01.glb", "StoneSlab01", Vector3(-1.8, 0.0, -2.5), Vector3(0.0, 8.0, 0.0))
	_place_glb("stone_slab_02.glb", "StoneSlab02", Vector3(1.6, 0.0, -4.5), Vector3(0.0, -12.0, 0.0))

	_spawn_bush_multimesh()


func _spawn_bush_multimesh() -> void:
	var scene := load(ENV_DIR + "bush_01.glb") as PackedScene
	if scene == null:
		return
	var temp := scene.instantiate()
	var source_mesh := _find_first_mesh(temp)
	temp.free()
	if source_mesh == null:
		return

	var positions := [
		Vector3(-3.5, 0.0, -1.5),
		Vector3(3.8, 0.0, -1.8),
		Vector3(-5.2, 0.0, -6.0),
		Vector3(5.2, 0.0, -6.2),
		Vector3(-2.6, 0.0, -9.5),
		Vector3(2.8, 0.0, -9.2),
	]

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = positions.size()
	mm.mesh = source_mesh
	for i in range(positions.size()):
		var basis := Basis(Vector3.UP, float(i) * 1.1)
		mm.set_instance_transform(i, Transform3D(basis, positions[i]))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BushMultiMesh"
	mmi.multimesh = mm
	add_child(mmi)


func _find_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			return mi.mesh
	for child in node.get_children():
		var found := _find_first_mesh(child)
		if found != null:
			return found
	return null


func _setup_hero() -> void:
	var scene := load(HERO_MALE_PATH) as PackedScene
	if scene == null:
		push_error("Failed to load %s" % HERO_MALE_PATH)
		return
	var hero := scene.instantiate() as Node3D
	hero.name = "HERO_MALE"
	hero.position = Vector3(0.0, 0.0, 2.0)
	add_child(hero)
	ToonShaderApplier.apply_to_node(hero)


func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)

	var title := Label.new()
	title.text = "ELYNDRA — Forgotten Forest Entrance Showcase  (Press O to toggle orbit)"
	title.position = Vector2(20.0, 20.0)
	layer.add_child(title)
