extends Node3D

const ENV_DIR := "res://assets/environments/forgotten_forest/"
const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const GRASS_SHADER_PATH := "res://assets/shaders/grass_wind.gdshader"
const GROUND_SHADER_PATH := "res://assets/shaders/forest_ground.gdshader"


func _ready() -> void:
	_setup_environment()
	_build_ground_and_platforms()
	_build_forest_props()
	_build_interactables()
	_spawn_player_and_hud()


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


func _build_ground_and_platforms() -> void:
	# Main flat collision floor + procedural grass/path shader mesh
	var floor_body := StaticBody3D.new()
	floor_body.name = "GroundCollision"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(64.0, 1.0, 64.0)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)

	var floor_mi := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(64.0, 64.0)
	floor_mesh.material = _make_ground_shader_mat()
	floor_mi.mesh = floor_mesh
	floor_mi.position = Vector3(0.0, -0.01, 0.0)
	floor_body.add_child(floor_mi)
	add_child(floor_body)

	# Visual rolling terrain berms framing the clearing
	_place_glb("ground_tile.glb", "TerrainBerms", Vector3(0.0, -0.03, -4.0))

	# Jump / camera collision test blocks styled as weathered stone
	_add_solid_box("JumpPlatformLow", Vector3(5.2, 0.4, -2.5), Vector3(2.8, 0.8, 2.8), Color("#6e736b"))
	_add_solid_box("JumpPlatformHigh", Vector3(8.3, 0.95, -2.5), Vector3(2.8, 1.9, 2.8), Color("#5c6159"))


func _add_solid_box(node_name: String, pos: Vector3, box_size: Vector3, tint: Color) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 0.88
	mesh.material = mat
	mi.mesh = mesh
	body.add_child(mi)

	add_child(body)


func _build_forest_props() -> void:
	# Focal point: ancient gateway + glowing rune stone framed by lush trees & boulders
	_place_glb("stone_gateway.glb", "StoneGateway", Vector3(0.0, 0.0, -10.5))
	_add_collider_box("GatewayPillarL", Vector3(-2.1, 1.9, -10.5), Vector3(1.0, 3.8, 1.0))
	_add_collider_box("GatewayPillarR", Vector3(2.1, 1.9, -10.5), Vector3(1.0, 3.8, 1.0))

	_place_glb("rune_stone.glb", "RuneStone", Vector3(-3.2, 0.0, -5.2), Vector3(0.0, 22.0, 0.0))
	_add_collider_box("RuneStoneCol", Vector3(-3.2, 1.1, -5.2), Vector3(1.0, 2.2, 0.8))

	# Foreground, midground, background trees
	_place_glb("tree_01.glb", "Tree01_FG_Left", Vector3(-7.4, 0.0, -3.0), Vector3(0.0, 25.0, 0.0))
	_place_glb("tree_02.glb", "Tree02_FG_Right", Vector3(7.8, 0.0, -4.5), Vector3(0.0, -35.0, 0.0))
	_place_glb("tree_03.glb", "Tree03_MG_Left", Vector3(-9.5, 0.0, -11.5), Vector3(0.0, 55.0, 0.0))
	_place_glb("tree_01.glb", "Tree01_MG_Right", Vector3(9.2, 0.0, -12.0), Vector3(0.0, -65.0, 0.0))
	_place_glb("tree_02.glb", "Tree02_BG_Left", Vector3(-4.5, 0.0, -18.5), Vector3(0.0, 110.0, 0.0))
	_place_glb("tree_03.glb", "Tree03_BG_Right", Vector3(4.8, 0.0, -19.0), Vector3(0.0, -120.0, 0.0))

	# Faceted mossy boulders
	_place_glb("rock_01.glb", "Rock01_Left", Vector3(-4.8, 0.0, 1.2), Vector3(0.0, 15.0, 0.0))
	_place_glb("rock_02.glb", "Rock02_Right", Vector3(5.2, 0.0, 0.6), Vector3(0.0, -40.0, 0.0))
	_place_glb("rock_01.glb", "Rock01_Back", Vector3(4.2, 0.0, -13.2), Vector3(0.0, 75.0, 0.0))
	_add_collider_box("Rock01Col", Vector3(-4.8, 0.6, 1.2), Vector3(1.5, 1.2, 1.4))
	_add_collider_box("Rock02Col", Vector3(5.2, 0.7, 0.6), Vector3(1.9, 1.4, 1.6))

	# Broken mossy ruin walls
	_place_glb("ruin_wall.glb", "RuinWall_Left", Vector3(-8.2, 0.0, -8.2), Vector3(0.0, 18.0, 0.0))
	_place_glb("ruin_wall.glb", "RuinWall_Right", Vector3(8.2, 0.0, -8.2), Vector3(0.0, -18.0, 0.0))

	_spawn_bush_multimesh()
	_spawn_grass_multimesh()


func _add_collider_box(node_name: String, pos: Vector3, box_size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)
	add_child(body)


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
		Vector3(-4.0, 0.0, -1.8),
		Vector3(3.8, 0.0, -4.6),
		Vector3(-6.0, 0.0, -7.2),
		Vector3(6.0, 0.0, -7.2),
		Vector3(-3.2, 0.0, -13.0),
		Vector3(3.2, 0.0, -13.0),
		Vector3(-6.5, 0.0, 2.5),
		Vector3(6.5, 0.0, 2.8),
	]

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = positions.size()
	mm.mesh = bush_mesh
	for i in range(positions.size()):
		var scl := 0.85 + float(i % 3) * 0.16
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(i) * 1.15).scaled(Vector3.ONE * scl), positions[i]))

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
		# Keep the central winding dirt trail clear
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


func _build_interactables() -> void:
	_add_interactable(
		"GatewayInteractable",
		Vector3(0.0, 1.0, -9.6),
		"Examine Gateway",
		"Ancient Stone Gateway — carved cyan runes hum with forgotten power."
	)
	_add_interactable(
		"RuneStoneInteractable",
		Vector3(-3.2, 1.0, -5.2),
		"Touch Rune Stone",
		"A glowing monolith of the Forgotten Forest — warm energy courses through its markings."
	)
	_add_interactable(
		"RuinInteractable",
		Vector3(7.4, 1.0, -7.4),
		"Inspect Ruin",
		"Fallen Sanctuary Wall — mossy stone blocks older than the forest path."
	)


func _add_interactable(node_name: String, pos: Vector3, prompt: String, desc: String) -> void:
	var area := InteractableProp.new()
	area.name = node_name
	area.position = pos
	area.prompt_text = prompt
	area.description = desc
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.8
	col.shape = sphere
	area.add_child(col)
	add_child(area)


func _spawn_player_and_hud() -> void:
	var player_scene := load(PLAYER_SCENE_PATH) as PackedScene
	if player_scene == null:
		push_error("Failed to load %s" % PLAYER_SCENE_PATH)
		return
	var player := player_scene.instantiate() as PlayerController
	player.name = "Player"
	player.position = Vector3(0.0, 0.0, 2.8)
	add_child(player)

	var hud := MobileControls.new()
	hud.name = "MobileControls"
	add_child(hud)
	hud.bind_player(player)
