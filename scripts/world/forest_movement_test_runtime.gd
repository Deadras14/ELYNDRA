extends Node3D

const NATURE_DIR := "res://assets/environments/stylized_nature/"
const FOREST_DIR := "res://assets/environments/forgotten_forest/"
const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const GROUND_SHADER_PATH := "res://assets/shaders/forest_ground.gdshader"
const WATER_SHADER_PATH := "res://assets/shaders/water/toon_realist_water.gdshader"
const RIVERBED_SHADER_PATH := "res://assets/shaders/water/forest_riverbed.gdshader"

const TERRAIN_SIZE := 84.0
const TERRAIN_RES := 64
const WATER_LEVEL := -0.28
const STREAM_HALF_WIDTH := 3.6

var _noise: FastNoiseLite
var _noise_tex: NoiseTexture2D
var _normal_tex: NoiseTexture2D


func _ready() -> void:
	_init_noises()
	_setup_environment()
	_build_terrain_and_water()
	_populate_nature_assets()
	_build_interactables()
	_spawn_player_and_hud()


func _init_noises() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = 1337
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.032
	_noise.fractal_octaves = 3

	var ground_noise := FastNoiseLite.new()
	ground_noise.seed = 42
	ground_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ground_noise.frequency = 0.045
	ground_noise.fractal_octaves = 3

	_noise_tex = NoiseTexture2D.new()
	_noise_tex.width = 256
	_noise_tex.height = 256
	_noise_tex.seamless = true
	_noise_tex.noise = ground_noise

	var wave_noise := FastNoiseLite.new()
	wave_noise.seed = 99
	wave_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	wave_noise.frequency = 0.06
	wave_noise.fractal_octaves = 3

	_normal_tex = NoiseTexture2D.new()
	_normal_tex.width = 256
	_normal_tex.height = 256
	_normal_tex.seamless = true
	_normal_tex.as_normal_map = true
	_normal_tex.bump_strength = 4.0
	_normal_tex.noise = wave_noise


func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2b7de9")
	sky_mat.sky_horizon_color = Color("#bfe9f5")
	sky_mat.ground_bottom_color = Color("#34592f")
	sky_mat.ground_horizon_color = Color("#a8d6cf")
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.14
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color("#bfe9f5")
	env.fog_density = 0.005

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#fff3d6")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	add_child(sun)


func _stream_center_x(z: float) -> float:
	return -8.5 + sin(z * 0.14) * 2.2


func _path_center_x(z: float) -> float:
	return -sin(z * 0.20) * 0.55


func _sample_height(x: float, z: float) -> float:
	# Flat central clearing around (0, -4)
	var clearing_dist := Vector2(x, z + 4.0).length()
	var hill_mask := smoothstep(12.0, 32.0, clearing_dist)
	var hill_h := (_noise.get_noise_2d(x, z) * 0.5 + 0.5) * 4.2 * hill_mask

	# Shallow meandering stream channel on the left side of the clearing
	var dist_stream := absf(x - _stream_center_x(z))
	var stream_cut := (1.0 - smoothstep(1.2, STREAM_HALF_WIDTH + 1.8, dist_stream)) * 1.15
	return hill_h - stream_cut


func _is_in_stream(x: float, z: float, pad: float = 0.8) -> bool:
	return absf(x - _stream_center_x(z)) < (STREAM_HALF_WIDTH + pad)


func _is_on_path(x: float, z: float, pad: float = 0.0) -> bool:
	return absf(x - _path_center_x(z)) < (2.1 + pad) and z > -19.0 and z < 11.0


func _build_terrain_and_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half := TERRAIN_SIZE * 0.5
	var step := TERRAIN_SIZE / float(TERRAIN_RES)

	for iz in range(TERRAIN_RES):
		for ix in range(TERRAIN_RES):
			var x0 := -half + float(ix) * step
			var z0 := -half + float(iz) * step
			var x1 := x0 + step
			var z1 := z0 + step

			var p00 := Vector3(x0, _sample_height(x0, z0), z0)
			var p10 := Vector3(x1, _sample_height(x1, z0), z0)
			var p01 := Vector3(x0, _sample_height(x0, z1), z1)
			var p11 := Vector3(x1, _sample_height(x1, z1), z1)

			var uv00 := Vector2(float(ix) / TERRAIN_RES, float(iz) / TERRAIN_RES)
			var uv10 := Vector2(float(ix + 1) / TERRAIN_RES, float(iz) / TERRAIN_RES)
			var uv01 := Vector2(float(ix) / TERRAIN_RES, float(iz + 1) / TERRAIN_RES)
			var uv11 := Vector2(float(ix + 1) / TERRAIN_RES, float(iz + 1) / TERRAIN_RES)

			# Triangle 1
			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv01); st.add_vertex(p01)
			# Triangle 2
			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv01); st.add_vertex(p01)

	st.generate_normals()
	var terrain_mesh := st.commit()

	var ground_mat := ShaderMaterial.new()
	ground_mat.shader = load(GROUND_SHADER_PATH) as Shader
	ground_mat.set_shader_parameter("noise_tex", _noise_tex)
	ground_mat.set_shader_parameter("water_level", WATER_LEVEL)

	var terrain_mi := MeshInstance3D.new()
	terrain_mi.name = "RollingTerrain"
	terrain_mi.mesh = terrain_mesh
	terrain_mi.material_override = ground_mat
	add_child(terrain_mi)

	var terrain_body := StaticBody3D.new()
	terrain_body.name = "TerrainCollision"
	terrain_body.collision_layer = 1
	terrain_body.collision_mask = 0
	var terrain_col := CollisionShape3D.new()
	terrain_col.shape = terrain_mesh.create_trimesh_shape()
	terrain_body.add_child(terrain_col)
	add_child(terrain_body)

	# Dedicated riverbed strip using forest_riverbed.gdshader beneath the water plane
	var rb_mesh := PlaneMesh.new()
	rb_mesh.size = Vector2(22.0, 68.0)
	rb_mesh.subdivide_width = 28
	rb_mesh.subdivide_depth = 48
	var rb_mat := ShaderMaterial.new()
	rb_mat.shader = load(RIVERBED_SHADER_PATH) as Shader
	rb_mat.set_shader_parameter("noise_tex", _noise_tex)
	rb_mat.set_shader_parameter("normal_tex", _normal_tex)
	var rb_mi := MeshInstance3D.new()
	rb_mi.name = "ForestRiverbed"
	rb_mi.mesh = rb_mesh
	rb_mi.material_override = rb_mat
	rb_mi.position = Vector3(-8.5, -0.35, -4.0)
	add_child(rb_mi)

	# Stylized crystal-clear stream water surface using toon_realist_water.gdshader
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(16.0, 74.0)
	water_mesh.subdivide_width = 24
	water_mesh.subdivide_depth = 48
	var water_mat := ShaderMaterial.new()
	water_mat.shader = load(WATER_SHADER_PATH) as Shader
	water_mat.set_shader_parameter("wave_noise_texture", _normal_tex)
	water_mat.set_shader_parameter("foam_noise_texture", _noise_tex)
	water_mat.set_shader_parameter("shallow_color", Color(0.28, 0.72, 0.68, 0.28))
	water_mat.set_shader_parameter("deep_color", Color(0.06, 0.30, 0.36, 0.88))
	water_mat.set_shader_parameter("fresnel_color", Color("#a9e2f3"))
	var water_mi := MeshInstance3D.new()
	water_mi.name = "ForestStreamWater"
	water_mi.mesh = water_mesh
	water_mi.material_override = water_mat
	water_mi.position = Vector3(-8.5, WATER_LEVEL, -4.0)
	add_child(water_mi)


func _place_model(full_path: String, node_name: String, pos_xz: Vector2, yaw_deg: float = 0.0, scl: float = 1.0, add_trunk_col: bool = false, col_radius: float = 0.45) -> Node3D:
	var scene := load(full_path) as PackedScene
	if scene == null:
		push_warning("Missing model: %s" % full_path)
		return null
	var inst := scene.instantiate() as Node3D
	inst.name = node_name
	var y := _sample_height(pos_xz.x, pos_xz.y)
	inst.position = Vector3(pos_xz.x, y, pos_xz.y)
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = Vector3.ONE * scl
	_tune_nature_materials(inst)
	add_child(inst)

	if add_trunk_col:
		_add_static_collision(inst, node_name, col_radius * scl)
	return inst


func _add_static_collision(node: Node3D, node_name: String, _trunk_radius: float = 0.45) -> void:
	if node_name.begins_with("Rock_") or node_name == "RuneStone":
		_add_mesh_convex_collisions_recursive(node)
		return

	# Trees: trunk cylinder collider at base (radius = 0.45, height = 3.0) so canopies never snag
	var body_cyl := StaticBody3D.new()
	body_cyl.name = node_name + "_Col"
	body_cyl.collision_layer = 1
	body_cyl.collision_mask = 0
	body_cyl.position = Vector3(0.0, 1.5, 0.0)
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.45
	cyl.height = 3.0
	col.shape = cyl
	body_cyl.add_child(col)
	node.add_child(body_cyl)


func _add_mesh_convex_collisions_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			mi.create_convex_collision(true, false)
			for child in mi.get_children():
				if child is StaticBody3D:
					var sb: StaticBody3D = child as StaticBody3D
					sb.collision_layer = 1
					sb.collision_mask = 0
	for child in node.get_children():
		_add_mesh_convex_collisions_recursive(child)


func _style_rune_stone(rune_node: Node3D) -> void:
	if rune_node == null:
		return
	var stone_noise := FastNoiseLite.new()
	stone_noise.seed = 707
	stone_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	stone_noise.frequency = 0.08
	stone_noise.fractal_octaves = 3

	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("#2d3c33"), Color("#4d5d53"), Color("#6b7a6f")])
	var stone_tex := NoiseTexture2D.new()
	stone_tex.width = 256
	stone_tex.height = 256
	stone_tex.seamless = true
	stone_tex.noise = stone_noise
	stone_tex.color_ramp = ramp

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_texture = stone_tex
	stone_mat.albedo_color = Color("#d8e4dc")
	stone_mat.roughness = 0.88
	stone_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	stone_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	stone_mat.emission_enabled = true
	stone_mat.emission = Color("#4ce0d2")
	stone_mat.emission_energy_multiplier = 0.18

	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = Color("#4ce0d2")
	rune_mat.roughness = 0.35
	rune_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	rune_mat.emission_enabled = true
	rune_mat.emission = Color("#4ce0d2")
	rune_mat.emission_energy_multiplier = 2.2

	_apply_rune_stone_materials(rune_node, stone_mat, rune_mat)


func _apply_rune_stone_materials(node: Node, stone_mat: StandardMaterial3D, rune_mat: StandardMaterial3D) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var src_mat: Material = mi.get_active_material(i)
				var is_rune_glow: bool = false
				if src_mat is StandardMaterial3D and (src_mat as StandardMaterial3D).emission_enabled:
					is_rune_glow = true
				elif mi.name.to_lower().contains("rune") or mi.name.to_lower().contains("glow"):
					is_rune_glow = true
				mi.set_surface_override_material(i, rune_mat if is_rune_glow else stone_mat)
	for child in node.get_children():
		_apply_rune_stone_materials(child, stone_mat, rune_mat)


func _tune_nature_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var src_mat := mi.get_active_material(i)
				if src_mat is StandardMaterial3D:
					var mat := (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
					if not mat.emission_enabled:
						mat.roughness = maxf(mat.roughness, 0.78)
					mi.set_surface_override_material(i, mat)
	for child in node.get_children():
		_tune_nature_materials(child)


func _populate_nature_assets() -> void:
	# Glowing Rune Stone focal point of the clearing
	var rune_stone: Node3D = _place_model(FOREST_DIR + "rune_stone.glb", "RuneStone", Vector2(2.6, -6.2), -24.0, 1.05, true, 0.55)
	_style_rune_stone(rune_stone)
	_place_model(FOREST_DIR + "stone_gateway.glb", "StoneGateway", Vector2(0.0, -13.5), 0.0, 1.05, false)
	_add_box_col("GatewayPillarL", Vector2(-2.2, -13.5), Vector3(1.0, 3.8, 1.0))
	_add_box_col("GatewayPillarR", Vector2(2.2, -13.5), Vector3(1.0, 3.8, 1.0))

	# Trees framing the clearing, stream bank, and rolling hills
	var trees := [
		["CommonTree_1.gltf", Vector2(7.5, -3.5), 20.0, 1.05],
		["CommonTree_2.gltf", Vector2(9.2, -9.8), -45.0, 1.15],
		["CommonTree_3.gltf", Vector2(-4.5, -14.8), 75.0, 1.0],
		["CommonTree_4.gltf", Vector2(5.2, -16.5), -110.0, 1.1],
		["CommonTree_5.gltf", Vector2(-15.5, -6.0), 15.0, 1.2],
		["Pine_1.gltf", Vector2(13.5, -15.5), 30.0, 1.25],
		["Pine_2.gltf", Vector2(-16.5, -14.5), -20.0, 1.3],
		["Pine_3.gltf", Vector2(14.5, -2.5), 85.0, 1.1],
		["Pine_1.gltf", Vector2(0.5, -22.5), -60.0, 1.35],
		["Pine_2.gltf", Vector2(-15.8, -21.8), 40.0, 1.25],
		["TwistedTree_1.gltf", Vector2(-14.6, 2.2), 115.0, 0.95],
		["TwistedTree_2.gltf", Vector2(11.0, 4.8), -55.0, 0.9],
		["CommonTree_2.gltf", Vector2(-17.5, 9.5), 40.0, 1.1],
		["Pine_3.gltf", Vector2(-15.5, 11.5), -25.0, 1.05],
		["CommonTree_4.gltf", Vector2(-3.2, 10.5), 85.0, 0.95],
		["Pine_1.gltf", Vector2(8.5, 10.8), 15.0, 1.15],
	]
	for i in range(trees.size()):
		var t: Array = trees[i]
		var tpos: Vector2 = t[1]
		# Never spawn a tree inside the stream or water margin
		if _is_in_stream(tpos.x, tpos.y, 1.8):
			continue
		_place_model(NATURE_DIR + t[0], "Tree_%d" % i, tpos, t[2], t[3], true, 0.48)

	# Boulders lining the stream bank and clearing edge
	var rocks := [
		["Rock_Medium_1.gltf", Vector2(-4.8, -1.8), 15.0, 1.1],
		["Rock_Medium_2.gltf", Vector2(-5.4, -7.8), 80.0, 1.25],
		["Rock_Medium_3.gltf", Vector2(-12.2, -3.5), -35.0, 1.3],
		["Rock_Medium_1.gltf", Vector2(-12.8, -10.5), 140.0, 1.15],
		["Rock_Medium_2.gltf", Vector2(5.8, 1.2), -20.0, 1.05],
		["Rock_Medium_3.gltf", Vector2(6.6, -11.5), 50.0, 1.2],
		["Rock_Medium_1.gltf", Vector2(-14.5, 6.2), 30.0, 0.85],
		["Rock_Medium_2.gltf", Vector2(-3.8, 7.8), -50.0, 0.8],
		["Rock_Medium_3.gltf", Vector2(5.2, 8.2), 65.0, 0.9],
	]
	for i in range(rocks.size()):
		var r: Array = rocks[i]
		_place_model(NATURE_DIR + r[0], "Rock_%d" % i, r[1], r[2], r[3], true, 0.85)

	# Stepping stone trail leading from arrival point toward the gateway
	var path_stones := [
		["RockPath_Round_Wide.gltf", 2.8, 0.0, 1.0],
		["RockPath_Round_Small_1.gltf", 0.6, 25.0, 1.0],
		["RockPath_Round_Small_2.gltf", -1.6, -18.0, 1.05],
		["RockPath_Round_Wide.gltf", -3.9, 12.0, 0.95],
		["RockPath_Round_Small_3.gltf", -6.2, -30.0, 1.0],
		["RockPath_Round_Small_1.gltf", -8.4, 40.0, 1.05],
		["RockPath_Round_Wide.gltf", -10.6, -8.0, 1.0],
	]
	for i in range(path_stones.size()):
		var ps: Array = path_stones[i]
		var pz: float = ps[1]
		var px := _path_center_x(pz)
		_place_model(NATURE_DIR + ps[0], "TrailStone_%d" % i, Vector2(px, pz), ps[2], ps[3], false)

	# Undergrowth: bushes, ferns, flowers, mushrooms
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	var undergrowth_pool := [
		"Bush_Common.gltf",
		"Bush_Common_Flowers.gltf",
		"Fern_1.gltf",
		"Flower_3_Group.gltf",
		"Flower_4_Group.gltf",
		"Mushroom_Common.gltf",
	]
	var placed := 0
	var attempts := 0
	while placed < 64 and attempts < 550:
		attempts += 1
		var x := rng.randf_range(-20.0, 18.0)
		var z := rng.randf_range(-20.0, 14.0)
		if _is_on_path(x, z, 0.6) or _is_in_stream(x, z, -0.3):
			continue
		var asset: String = undergrowth_pool[rng.randi() % undergrowth_pool.size()]
		var scl := rng.randf_range(0.45, 0.65) if asset.begins_with("Flower_") else rng.randf_range(0.65, 1.05)
		_place_model(NATURE_DIR + asset, "Undergrowth_%d" % placed, Vector2(x, z), rng.randf_range(0.0, 360.0), scl, false)
		placed += 1

	# Dense ankle-to-knee meadow grass via MultiMeshInstance3D (scale 0.30 - 0.50)
	_scatter_grass_multimesh("Grass_Common_Short.gltf", "GrassShortMM", 360, 3001)
	_scatter_grass_multimesh("Grass_Common_Tall.gltf", "GrassTallMM", 260, 4002)


func _scatter_grass_multimesh(filename: String, node_name: String, target_count: int, seed_val: int) -> void:
	var scene := load(NATURE_DIR + filename) as PackedScene
	if scene == null:
		push_warning("Missing grass asset: %s" % filename)
		return
	var temp := scene.instantiate()
	var source_mesh := _find_first_mesh(temp)
	temp.free()
	if source_mesh == null:
		return

	var grass_mesh := source_mesh.duplicate() as Mesh
	for i in range(grass_mesh.get_surface_count()):
		var sm := grass_mesh.surface_get_material(i)
		if sm is StandardMaterial3D:
			var dup := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			dup.specular_mode = BaseMaterial3D.SPECULAR_TOON
			dup.cull_mode = BaseMaterial3D.CULL_DISABLED
			grass_mesh.surface_set_material(i, dup)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var transforms: Array[Transform3D] = []
	var attempts := 0
	var rune_pos := Vector2(2.6, -6.2)
	while transforms.size() < target_count and attempts < target_count * 6:
		attempts += 1
		var x := rng.randf_range(-22.0, 20.0)
		var z := rng.randf_range(-22.0, 15.0)
		if _is_on_path(x, z, 0.35) or _is_in_stream(x, z, 0.4):
			continue
		if Vector2(x, z).distance_to(rune_pos) < 1.5:
			continue
		var y: float = _sample_height(x, z)
		var scl: float = rng.randf_range(0.22, 0.38)
		var inst_basis: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scl)
		transforms.append(Transform3D(inst_basis, Vector3(x, y, z)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = transforms.size()
	mm.mesh = grass_mesh
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	add_child(mmi)


func _add_box_col(node_name: String, pos_xz: Vector2, box_size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.position = Vector3(pos_xz.x, _sample_height(pos_xz.x, pos_xz.y) + box_size.y * 0.5, pos_xz.y)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)
	add_child(body)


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
		"RuneStoneInteractable",
		Vector2(2.6, -6.2),
		"Touch Rune Stone",
		"A glowing monolith of the Forgotten Forest — warm energy courses through its markings."
	)
	_add_interactable(
		"GatewayInteractable",
		Vector2(0.0, -12.6),
		"Examine Gateway",
		"Ancient Stone Gateway — carved cyan runes hum above the mossy trail."
	)
	_add_interactable(
		"StreamInteractable",
		Vector2(-5.4, -4.5),
		"Listen to Stream",
		"Crystal-clear forest water ripples smoothly over mossy stones."
	)


func _add_interactable(node_name: String, pos_xz: Vector2, prompt: String, desc: String) -> void:
	var area := InteractableProp.new()
	area.name = node_name
	area.position = Vector3(pos_xz.x, _sample_height(pos_xz.x, pos_xz.y) + 1.0, pos_xz.y)
	area.prompt_text = prompt
	area.description = desc
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.0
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
	player.position = Vector3(0.0, _sample_height(0.0, 3.6), 3.6)
	add_child(player)

	var hud := MobileControls.new()
	hud.name = "MobileControls"
	add_child(hud)
	hud.bind_player(player)
