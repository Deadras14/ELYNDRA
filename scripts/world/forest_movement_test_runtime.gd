extends Node3D

const ENV_DIR := "res://assets/environments/forgotten_forest/"
const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"

# Stylized cel-shaded environment palette
const COL_GRASS := Color("#4a7c3f")
const COL_DIRT := Color("#8c6d46")
const COL_BARK := Color("#5c4033")
const COL_FOLIAGE := Color("#356a38")
const COL_FOLIAGE_LIGHT := Color("#4a8440")
const COL_STONE := Color("#7a7d75")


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
	sky_mat.sky_top_color = Color(0.18, 0.48, 0.88)
	sky_mat.sky_horizon_color = Color(0.86, 0.78, 0.64)
	sky_mat.ground_bottom_color = Color(0.18, 0.28, 0.16)
	sky_mat.ground_horizon_color = Color(0.55, 0.62, 0.48)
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


func _make_toon_mat(color: Color, roughness := 0.88) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = roughness
	mat.metallic = 0.0
	return mat


func _apply_env_palette(root_node: Node, filename: String) -> void:
	if root_node is MeshInstance3D:
		var mi := root_node as MeshInstance3D
		if mi.mesh != null:
			var n := mi.name.to_lower()
			var col := COL_STONE
			if filename.begins_with("ground_tile"):
				col = COL_DIRT if ("trail" in n or "path" in n or "plane.007" in n or "plane.008" in n or "plane.009" in n or "plane.010" in n) else COL_GRASS
			elif filename.begins_with("tree_"):
				col = COL_BARK if ("trunk" in n or "cyl" in n) else COL_FOLIAGE
			elif filename.begins_with("bush_") or filename.begins_with("grass_"):
				col = COL_FOLIAGE_LIGHT
			elif filename.begins_with("rock_") or filename.begins_with("stone_") or filename.begins_with("ruin_"):
				col = COL_STONE
			var mat := _make_toon_mat(col)
			for i in range(mi.mesh.get_surface_count()):
				mi.set_surface_override_material(i, mat)
	for child in root_node.get_children():
		_apply_env_palette(child, filename)


func _build_ground_and_platforms() -> void:
	# Main flat collision floor + visible grassy terrain base
	var floor_body := StaticBody3D.new()
	floor_body.name = "GroundCollision"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(60.0, 1.0, 60.0)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)

	var floor_mi := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(60.0, 60.0)
	floor_mesh.material = _make_toon_mat(COL_GRASS, 0.92)
	floor_mi.mesh = floor_mesh
	floor_mi.position = Vector3(0.0, -0.02, 0.0)
	floor_body.add_child(floor_mi)
	add_child(floor_body)

	# Visual forest ground tiles & dirt trail
	_place_glb("ground_tile.glb", "GroundTile_Center", Vector3(0.0, 0.0, 0.0))

	# Stepping / jump test platforms (also test SpringArm3D collision)
	_add_solid_box("JumpPlatformLow", Vector3(4.5, 0.4, -2.0), Vector3(2.8, 0.8, 2.8), COL_STONE)
	_add_solid_box("JumpPlatformHigh", Vector3(7.6, 0.95, -2.0), Vector3(2.8, 1.9, 2.8), COL_STONE.darkened(0.12))
	_add_solid_box("CameraCollisionWall", Vector3(-6.0, 2.0, -2.0), Vector3(0.8, 4.0, 6.0), COL_BARK.lerp(COL_STONE, 0.5))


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
	mesh.material = _make_toon_mat(tint, 0.88)
	mi.mesh = mesh
	body.add_child(mi)

	add_child(body)


func _build_forest_props() -> void:
	_place_glb("stone_gateway.glb", "StoneGateway", Vector3(0.0, 0.0, -10.0))
	_add_collider_box("GatewayPillarL", Vector3(-1.9, 1.8, -10.0), Vector3(0.9, 3.6, 0.9))
	_add_collider_box("GatewayPillarR", Vector3(1.9, 1.8, -10.0), Vector3(0.9, 3.6, 0.9))

	_place_glb("tree_01.glb", "Tree01_Left", Vector3(-7.0, 0.0, -5.0), Vector3(0.0, 25.0, 0.0))
	_place_glb("tree_02.glb", "Tree02_Right", Vector3(7.5, 0.0, -6.5), Vector3(0.0, -30.0, 0.0))
	_place_glb("tree_03.glb", "Tree03_BackLeft", Vector3(-10.0, 0.0, -13.0), Vector3(0.0, 55.0, 0.0))
	_place_glb("tree_01.glb", "Tree01_BackRight", Vector3(10.0, 0.0, -13.5), Vector3(0.0, -65.0, 0.0))

	_place_glb("rock_01.glb", "Rock01_Left", Vector3(-4.5, 0.0, 2.2), Vector3(0.0, 15.0, 0.0))
	_place_glb("rock_02.glb", "Rock02_Right", Vector3(5.8, 0.0, 1.8), Vector3(0.0, -40.0, 0.0))
	_add_collider_box("Rock01Col", Vector3(-4.5, 0.6, 2.2), Vector3(1.4, 1.2, 1.4))
	_add_collider_box("Rock02Col", Vector3(5.8, 0.6, 1.8), Vector3(1.6, 1.2, 1.6))

	_place_glb("ruin_wall.glb", "RuinWall_Left", Vector3(-9.5, 0.0, -8.5), Vector3(0.0, 18.0, 0.0))
	_place_glb("ruin_wall.glb", "RuinWall_Right", Vector3(9.5, 0.0, -8.5), Vector3(0.0, -18.0, 0.0))

	_place_glb("stone_slab_01.glb", "StoneSlab01", Vector3(-2.0, 0.0, -3.2), Vector3(0.0, 8.0, 0.0))
	_place_glb("stone_slab_02.glb", "StoneSlab02", Vector3(1.8, 0.0, -5.8), Vector3(0.0, -12.0, 0.0))

	_spawn_bush_multimesh()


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
	_apply_env_palette(inst, filename)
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
	var bush_mat := _make_toon_mat(COL_FOLIAGE_LIGHT, 0.85)
	for i in range(bush_mesh.get_surface_count()):
		bush_mesh.surface_set_material(i, bush_mat)

	var positions := [
		Vector3(-3.8, 0.0, -1.5),
		Vector3(3.6, 0.0, -4.5),
		Vector3(-5.8, 0.0, -7.2),
		Vector3(5.8, 0.0, -7.2),
		Vector3(-2.8, 0.0, -12.0),
		Vector3(2.8, 0.0, -12.0),
	]

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = positions.size()
	mm.mesh = bush_mesh
	for i in range(positions.size()):
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(i) * 1.05), positions[i]))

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


func _build_interactables() -> void:
	_add_interactable(
		"GatewayInteractable",
		Vector3(0.0, 1.0, -9.2),
		"Examine Gateway",
		"Ancient Stone Gateway — carved runes faintly pulse in the forest breeze."
	)
	_add_interactable(
		"SlabInteractable",
		Vector3(-2.0, 0.8, -3.2),
		"Read Slab",
		"Weathered Trail Slab — marks the entrance to the Forgotten Forest."
	)
	_add_interactable(
		"RuinInteractable",
		Vector3(8.2, 1.0, -7.6),
		"Inspect Ruin",
		"Fallen Sanctuary Wall — overgrown with moss and older than the trail."
	)


func _add_interactable(node_name: String, pos: Vector3, prompt: String, desc: String) -> void:
	var area := InteractableProp.new()
	area.name = node_name
	area.position = pos
	area.prompt_text = prompt
	area.description = desc
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.6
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
	player.position = Vector3(0.0, 0.0, 3.0)
	add_child(player)

	var hud := MobileControls.new()
	hud.name = "MobileControls"
	add_child(hud)
	hud.bind_player(player)
