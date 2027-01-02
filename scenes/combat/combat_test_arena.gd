extends Node3D

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const SCOUT_SCENE_PATH := "res://scenes/enemies/forest_scout.tscn"
const NATURE_DIR := "res://assets/environments/stylized_nature/"
const RUINS_DIR := "res://assets/models/ruins/mossback_ruins/"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")

var player: PlayerController
var scout: EnemyBase
var dummy: TrainingDummy
var mobile_hud: MobileControls
var combat_hud: CombatHUD
var combat_feedback: CombatFeedback

var _stone_mat: Material
var _moss_mat: Material
var _grass_mat: Material
var _trim_mat: Material


func _ready() -> void:
	_init_materials()
	_build_environment()
	_build_arena_geometry()
	_populate_forest_backdrop()
	_spawn_actors_and_hud()


func _init_materials() -> void:
	var stone_noise := FastNoiseLite.new()
	stone_noise.seed = 77
	stone_noise.frequency = 0.06
	stone_noise.fractal_octaves = 3
	var stone_tex := NoiseTexture2D.new()
	stone_tex.width = 256
	stone_tex.height = 256
	stone_tex.seamless = true
	stone_tex.noise = stone_noise

	var stone_std := StandardMaterial3D.new()
	stone_std.albedo_color = Color(0.58, 0.55, 0.48)
	stone_std.albedo_texture = stone_tex
	stone_std.roughness = 0.88
	stone_std.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	stone_std.uv1_scale = Vector3(4.0, 4.0, 4.0)
	var stone_toon: ShaderMaterial = ToonShaderApplier.make_toon_material_from_standard(stone_std)
	if stone_toon != null:
		_stone_mat = stone_toon
	else:
		_stone_mat = stone_std

	var trim_std := StandardMaterial3D.new()
	trim_std.albedo_color = Color(0.46, 0.44, 0.38)
	trim_std.roughness = 0.86
	trim_std.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var trim_toon: ShaderMaterial = ToonShaderApplier.make_toon_material_from_standard(trim_std)
	if trim_toon != null:
		_trim_mat = trim_toon
	else:
		_trim_mat = trim_std

	var moss_std := StandardMaterial3D.new()
	moss_std.albedo_color = Color(0.28, 0.42, 0.24)
	moss_std.roughness = 0.92
	moss_std.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var moss_toon: ShaderMaterial = ToonShaderApplier.make_toon_material_from_standard(moss_std)
	if moss_toon != null:
		_moss_mat = moss_toon
	else:
		_moss_mat = moss_std

	var grass_noise := FastNoiseLite.new()
	grass_noise.seed = 202
	grass_noise.frequency = 0.05
	grass_noise.fractal_octaves = 3
	var grass_tex := NoiseTexture2D.new()
	grass_tex.width = 256
	grass_tex.height = 256
	grass_tex.seamless = true
	grass_tex.noise = grass_noise

	var grass_std := StandardMaterial3D.new()
	grass_std.albedo_color = Color("#4e7a46")
	grass_std.albedo_texture = grass_tex
	grass_std.roughness = 0.94
	grass_std.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	grass_std.uv1_scale = Vector3(6.0, 6.0, 6.0)
	var grass_toon: ShaderMaterial = ToonShaderApplier.make_toon_material_from_standard(grass_std)
	if grass_toon != null:
		_grass_mat = grass_toon
	else:
		_grass_mat = grass_std


func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#4b9be8")
	sky_mat.sky_horizon_color = Color("#cdeef8")
	sky_mat.ground_bottom_color = Color("#7a9c6e")
	sky_mat.ground_horizon_color = Color("#c8e3d6")
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#f6e6c9")
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#b8dff0")
	env.fog_depth_begin = 20.0
	env.fog_depth_end = 78.0
	env.fog_depth_curve = 1.15
	env.fog_density = 0.006
	env.glow_enabled = true
	env.glow_intensity = QualitySettings.get_glow_intensity()
	env.glow_hdr_threshold = 1.1
	env.ssao_enabled = QualitySettings.use_ssao()
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.10

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#fff1d0")
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = QualitySettings.get_shadow_max_distance()
	sun.rotation_degrees = Vector3(-35.0, -32.0, 0.0)
	add_child(sun)

	_spawn_courtyard_motes()


func _spawn_courtyard_motes() -> void:
	var motes := CPUParticles3D.new()
	motes.name = "CourtyardAmbientMotes"
	motes.position = Vector3(0.0, 2.0, 0.0)
	motes.amount = QualitySettings.get_ambient_particle_count()
	motes.lifetime = 5.0
	motes.preprocess = 1.5
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(13.0, 2.0, 13.0)
	motes.direction = Vector3(0.3, 0.2, 0.2)
	motes.spread = 40.0
	motes.gravity = Vector3(0.0, 0.04, 0.0)
	motes.initial_velocity_min = 0.10
	motes.initial_velocity_max = 0.30
	var sm := SphereMesh.new()
	sm.radius = 0.032
	sm.height = 0.064
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.94, 0.70, 0.72)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.88, 0.52)
	mat.emission_energy_multiplier = 1.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	motes.mesh = sm
	add_child(motes)


func _build_arena_geometry() -> void:
	# Flat outer mossy grass ground (72m x 72m for seamless forest backdrop)
	var floor_body := StaticBody3D.new()
	floor_body.name = "ArenaFloor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(72.0, 0.4, 72.0)
	floor_col.shape = floor_shape
	floor_col.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(floor_col)

	var grass_mi := MeshInstance3D.new()
	grass_mi.name = "MossyGround"
	var grass_mesh := BoxMesh.new()
	grass_mesh.size = Vector3(72.0, 0.4, 72.0)
	grass_mesh.material = _grass_mat
	grass_mi.mesh = grass_mesh
	grass_mi.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(grass_mi)
	add_child(floor_body)

	# Central circular carved-stone combat ring (radius = 12m, strictly flush at y = 0.0)
	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "CourtyardStoneRing"
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 12.0
	ring_mesh.bottom_radius = 12.2
	ring_mesh.height = 0.04
	ring_mesh.radial_segments = 48
	ring_mesh.material = _stone_mat
	ring_mi.mesh = ring_mesh
	ring_mi.position = Vector3(0.0, -0.015, 0.0)
	add_child(ring_mi)

	# Subtle inner carved emblem ring
	var inner_ring := MeshInstance3D.new()
	inner_ring.name = "InnerRingTrim"
	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = 5.4
	inner_torus.outer_radius = 5.75
	inner_torus.rings = 40
	inner_torus.ring_segments = 6
	inner_torus.material = _trim_mat
	inner_ring.mesh = inner_torus
	inner_ring.position = Vector3(0.0, 0.005, 0.0)
	inner_ring.scale = Vector3(1.0, 0.25, 1.0)
	add_child(inner_ring)

	# Stylized mossy ruin cover pillars for LOS & dodge testing
	var pillar_positions: Array[Vector3] = [
		Vector3(-5.5, 0.0, -2.5),
		Vector3(5.5, 0.0, -2.5),
	]
	for i in range(pillar_positions.size()):
		_build_ruin_pillar("RuinPillar_%d" % i, pillar_positions[i])

	# Low weathered stone perimeter courtyard walls + capstones
	var wall_defs: Array = [
		["Wall_N", Vector3(0.0, 0.85, -18.0), Vector3(36.0, 1.7, 0.9)],
		["Wall_S", Vector3(0.0, 0.85, 18.0), Vector3(36.0, 1.7, 0.9)],
		["Wall_W", Vector3(-18.0, 0.85, 0.0), Vector3(0.9, 1.7, 36.0)],
		["Wall_E", Vector3(18.0, 0.85, 0.0), Vector3(0.9, 1.7, 36.0)],
	]
	for wd in wall_defs:
		var wb := StaticBody3D.new()
		wb.name = wd[0]
		wb.collision_layer = 1
		wb.position = wd[1]
		var wcol := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = wd[2]
		wcol.shape = wbox
		wb.add_child(wcol)

		var wmi := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = wd[2]
		wm.material = _stone_mat
		wmi.mesh = wm
		wb.add_child(wmi)

		# Capstone trim
		var cap_mi := MeshInstance3D.new()
		var cap_mesh := BoxMesh.new()
		var sz: Vector3 = wd[2]
		cap_mesh.size = Vector3(sz.x + 0.16, 0.22, sz.z + 0.16)
		cap_mesh.material = _trim_mat
		cap_mi.mesh = cap_mesh
		cap_mi.position = Vector3(0.0, sz.y * 0.5 + 0.11, 0.0)
		wb.add_child(cap_mi)
		add_child(wb)


func _build_ruin_pillar(node_name: String, base_pos: Vector3) -> void:
	var p_body := StaticBody3D.new()
	p_body.name = node_name
	p_body.collision_layer = 1
	p_body.position = base_pos

	var col := CollisionShape3D.new()
	var cyl_col := CylinderShape3D.new()
	cyl_col.radius = 0.92
	cyl_col.height = 3.2
	col.shape = cyl_col
	col.position = Vector3(0.0, 1.6, 0.0)
	p_body.add_child(col)

	var col_path: String = RUINS_DIR + ("MR_Column_Broken_Tall.gltf" if base_pos.x < 0.0 else "MR_Column_Whole.gltf")
	var packed: PackedScene = load(col_path) as PackedScene
	if packed != null:
		var inst: Node3D = packed.instantiate() as Node3D
		inst.name = "MossbackColumnMesh"
		inst.scale = Vector3.ONE * 0.85
		_apply_toon(inst)
		p_body.add_child(inst)
	else:
		var shaft_mi := MeshInstance3D.new()
		var shaft_mesh := CylinderMesh.new()
		shaft_mesh.top_radius = 0.72
		shaft_mesh.bottom_radius = 0.80
		shaft_mesh.height = 3.0
		shaft_mesh.material = _stone_mat
		shaft_mi.mesh = shaft_mesh
		shaft_mi.position = Vector3(0.0, 1.5, 0.0)
		p_body.add_child(shaft_mi)

	add_child(p_body)


func _populate_forest_backdrop() -> void:
	# Mossback Ruins courtyard sanctuary backdrop behind Forest Scout
	for ruin_def in [
		["MR_Gateway_Small.gltf", Vector3(0.0, 0.0, -15.5), 0.0, 1.05],
		["MR_Column_Fallen.gltf", Vector3(-9.5, 0.0, -11.0), 42.0, 0.90],
		["MR_Alcove.gltf", Vector3(10.5, 0.0, -12.0), -28.0, 0.95],
	]:
		var r_packed: PackedScene = load(RUINS_DIR + String(ruin_def[0])) as PackedScene
		if r_packed != null:
			var r_inst: Node3D = r_packed.instantiate() as Node3D
			r_inst.name = String(ruin_def[0]).get_basename()
			r_inst.position = ruin_def[1] as Vector3
			r_inst.rotation_degrees = Vector3(0.0, float(ruin_def[2]), 0.0)
			r_inst.scale = Vector3.ONE * float(ruin_def[3])
			_apply_toon(r_inst)
			add_child(r_inst)

	var props: Array = [
		["CommonTree_1.gltf", Vector3(-22.0, 0.0, -21.0), 15.0, 1.3],
		["Pine_1.gltf", Vector3(-11.0, 0.0, -23.5), -35.0, 1.35],
		["CommonTree_2.gltf", Vector3(2.0, 0.0, -24.0), 40.0, 1.4],
		["Pine_2.gltf", Vector3(14.0, 0.0, -22.5), 110.0, 1.3],
		["TwistedTree_1.gltf", Vector3(23.0, 0.0, -14.0), -60.0, 1.25],
		["CommonTree_3.gltf", Vector3(23.5, 0.0, 0.0), 22.0, 1.35],
		["Pine_1.gltf", Vector3(22.5, 0.0, 15.0), -80.0, 1.25],
		["CommonTree_2.gltf", Vector3(-23.5, 0.0, -8.0), 55.0, 1.3],
		["TwistedTree_1.gltf", Vector3(-22.5, 0.0, 9.0), -25.0, 1.25],
		["Bush_Common.gltf", Vector3(-19.8, 0.0, -12.0), 10.0, 1.2],
		["Bush_Common_Flowers.gltf", Vector3(19.6, 0.0, -7.0), 75.0, 1.25],
		["Rock_Medium_1.gltf", Vector3(-20.4, 0.0, 2.0), 30.0, 1.15],
		["Rock_Medium_2.gltf", Vector3(20.2, 0.0, 7.5), -45.0, 1.2],
		["Rock_Medium_3.gltf", Vector3(-7.0, 0.0, -20.5), 20.0, 1.1],
	]
	for i in range(props.size()):
		var entry: Array = props[i]
		var full_path: String = NATURE_DIR + String(entry[0])
		var packed: PackedScene = load(full_path) as PackedScene
		if packed == null:
			continue
		var inst: Node3D = packed.instantiate() as Node3D
		inst.name = "Backdrop_%d" % i
		inst.position = entry[1]
		inst.rotation_degrees = Vector3(0.0, float(entry[2]), 0.0)
		inst.scale = Vector3.ONE * float(entry[3])
		_apply_toon(inst)
		add_child(inst)


func _apply_toon(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var src: Material = mi.get_active_material(s)
				if src is StandardMaterial3D:
					var dup: StandardMaterial3D = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					dup.specular_mode = BaseMaterial3D.SPECULAR_TOON
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_apply_toon(child)


func _spawn_actors_and_hud() -> void:
	var player_scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	if player_scene == null:
		push_error("CombatTestArena: failed to load %s" % PLAYER_SCENE_PATH)
		return
	player = player_scene.instantiate() as PlayerController
	player.name = "Player"
	player.position = Vector3(0.0, 0.0, 8.5)
	player.add_to_group("player")
	add_child(player)

	var scout_scene: PackedScene = load(SCOUT_SCENE_PATH) as PackedScene
	if scout_scene == null:
		push_error("CombatTestArena: failed to load %s" % SCOUT_SCENE_PATH)
		return
	scout = scout_scene.instantiate() as EnemyBase
	scout.name = "ForestScout"
	scout.position = Vector3(0.0, 0.05, -6.5)
	var waypoints: Array[Vector3] = [
		Vector3(-4.0, 0.0, -6.5),
		Vector3(4.0, 0.0, -6.5),
	]
	scout.patrol_waypoints = waypoints
	add_child(scout)
	ToonShaderApplier.apply_to_node(scout)
	scout.set_target(player)

	dummy = TrainingDummy.new()
	dummy.name = "TrainingDummy"
	dummy.position = Vector3(4.5, 0.0, 6.2)
	add_child(dummy)

	mobile_hud = MobileControls.new()
	mobile_hud.name = "MobileControls"
	add_child(mobile_hud)
	mobile_hud.bind_player(player)

	combat_hud = CombatHUD.new()
	combat_hud.name = "CombatHUD"
	add_child(combat_hud)
	combat_hud.bind_actors(player, scout, dummy)

	combat_feedback = CombatFeedback.new()
	combat_feedback.name = "CombatFeedback"
	add_child(combat_feedback)
	combat_feedback.bind_player(player)
	combat_feedback.bind_enemy(scout)

	var sfx_bank := CombatSFXBank.new()
	sfx_bank.name = "CombatSFXBank"
	add_child(sfx_bank)
	sfx_bank.bind_feedback(combat_feedback, player.get_ability_controller())
