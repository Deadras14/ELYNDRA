extends Node3D

const ENV_DIR := "res://assets/environments/forgotten_forest/"
const HERO_MALE_PATH := "res://assets/characters/male/HERO_MALE_ANIMATED.glb"
const GRASS_SHADER_PATH := "res://assets/shaders/grass_wind.gdshader"
const GROUND_SHADER_PATH := "res://assets/shaders/forest_ground.gdshader"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")

var _camera: Camera3D
var _orbit_angle := 0.0
var _orbit_target := Vector3(0.0, 1.4, -4.0)
var _orbit_radius := 11.5
var _orbit_height := 3.8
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
	sky_mat.sky_top_color = Color("#3b82d6")
	sky_mat.sky_horizon_color = Color("#b8e1f0")
	sky_mat.ground_bottom_color = Color("#2e4a2a")
	sky_mat.ground_horizon_color = Color("#9dc4b8")
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.12
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color("#a8d0e6")
	env.fog_density = 0.008

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#fff1d6")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	add_child(sun)


func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "PreviewCamera"
	_camera.fov = 52.0
	_camera.position = _orbit_target + Vector3(0.0, _orbit_height, _orbit_radius)
	add_child(_camera)
	_camera.look_at(_orbit_target, Vector3.UP)
	_camera.current = true


func _make_ground_shader_mat() -> ShaderMaterial:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.04
	noise.fractal_octaves = 3
	var noise_tex := NoiseTexture2D.new()
	noise_tex.width = 256
	noise_tex.height = 256
	noise_tex.seamless = true
	noise_tex.noise = noise

	var mat := ShaderMaterial.new()
	mat.shader = load(GROUND_SHADER_PATH) as Shader
	mat.set_shader_parameter("noise_tex", noise_tex)
	return mat


func _apply_toon_to_glb(node: Node, filename: String) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				if filename.begins_with("ground_tile"):
					mi.set_surface_override_material(i, _make_ground_shader_mat())
					continue
				var src_mat := mi.get_active_material(i)
				if src_mat is StandardMaterial3D:
					var mat := (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
					if not mat.emission_enabled:
						mat.roughness = maxf(mat.roughness, 0.80)
					mi.set_surface_override_material(i, mat)
	for child in node.get_children():
		_apply_toon_to_glb(child, filename)


func _place_glb(filename: String, node_name: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var path := ENV_DIR + filename
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Missing environment GLB: %s" % path)
		return null
	var inst := scene.instantiate() as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees = rot_deg
	_apply_toon_to_glb(inst, filename)
	add_child(inst)
	return inst


func _build_forest_entrance() -> void:
	_place_glb("ground_tile.glb", "ArrivalGround", Vector3(0.0, 0.0, -3.0))
	_place_glb("stone_gateway.glb", "StoneGateway", Vector3(0.0, 0.0, -10.5))
	_place_glb("rune_stone.glb", "RuneStone", Vector3(-3.2, 0.0, -5.2), Vector3(0.0, 22.0, 0.0))

	_place_glb("tree_01.glb", "Tree01_Left", Vector3(-7.0, 0.0, -3.5), Vector3(0.0, 25.0, 0.0))
	_place_glb("tree_02.glb", "Tree02_Right", Vector3(7.4, 0.0, -4.8), Vector3(0.0, -30.0, 0.0))
	_place_glb("tree_03.glb", "Tree03_BackLeft", Vector3(-9.2, 0.0, -11.5), Vector3(0.0, 55.0, 0.0))
	_place_glb("tree_01.glb", "Tree01_BackRight", Vector3(9.2, 0.0, -12.0), Vector3(0.0, -65.0, 0.0))

	_place_glb("rock_01.glb", "Rock01_Left", Vector3(-4.6, 0.0, 1.2), Vector3(0.0, 15.0, 0.0))
	_place_glb("rock_02.glb", "Rock02_Right", Vector3(5.0, 0.0, 0.5), Vector3(0.0, -40.0, 0.0))

	_place_glb("ruin_wall.glb", "RuinWall_Left", Vector3(-8.2, 0.0, -8.2), Vector3(0.0, 18.0, 0.0))
	_place_glb("ruin_wall.glb", "RuinWall_Right", Vector3(8.2, 0.0, -8.2), Vector3(0.0, -18.0, 0.0))

	_spawn_bush_multimesh()
	_spawn_grass_multimesh()


func _spawn_bush_multimesh() -> void:
	var scene := load(ENV_DIR + "bush_01.glb") as PackedScene
	if scene == null:
		return
	var temp := scene.instantiate()
	var source_mesh := _find_first_mesh(temp)
	temp.free()
	if source_mesh == null:
		return

	var bush_mesh := source_mesh.duplicate() as Mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#3d7a37")
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 0.85
	for i in range(bush_mesh.get_surface_count()):
		bush_mesh.surface_set_material(i, mat)

	var positions := [
		Vector3(-3.8, 0.0, -1.6),
		Vector3(3.8, 0.0, -2.0),
		Vector3(-5.5, 0.0, -6.2),
		Vector3(5.5, 0.0, -6.2),
		Vector3(-2.8, 0.0, -12.5),
		Vector3(2.8, 0.0, -12.5),
	]

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = positions.size()
	mm.mesh = bush_mesh
	for i in range(positions.size()):
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(i) * 1.1), positions[i]))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BushMultiMesh"
	mmi.multimesh = mm
	add_child(mmi)


func _spawn_grass_multimesh() -> void:
	var scene := load(ENV_DIR + "grass_clump.glb") as PackedScene
	if scene == null:
		return
	var temp := scene.instantiate()
	var source_mesh := _find_first_mesh(temp)
	temp.free()
	if source_mesh == null:
		return

	var grass_mesh := source_mesh.duplicate() as Mesh
	var grass_mat := ShaderMaterial.new()
	grass_mat.shader = load(GRASS_SHADER_PATH) as Shader
	for i in range(grass_mesh.get_surface_count()):
		grass_mesh.surface_set_material(i, grass_mat)

	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	var transforms: Array[Transform3D] = []
	var attempts := 0
	while transforms.size() < 480 and attempts < 2000:
		attempts += 1
		var x := rng.randf_range(-16.0, 16.0)
		var z := rng.randf_range(-18.0, 8.0)
		var wobble := sin(z * 0.22) * 0.55
		if absf(x + wobble) < 2.4:
			continue
		var scl := rng.randf_range(0.75, 1.35)
		var yaw := rng.randf_range(0.0, TAU)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(scl, scl * rng.randf_range(0.85, 1.25), scl))
		transforms.append(Transform3D(basis, Vector3(x, 0.0, z)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = transforms.size()
	mm.mesh = grass_mesh
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GrassMultiMesh"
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
	hero.position = Vector3(0.0, 0.0, 2.5)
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
