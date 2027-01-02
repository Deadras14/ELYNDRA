class_name VerdantReachRuntime
extends Node3D

## ELYNDRA — Phase 6 Open-World Vertical Slice: The Verdant Reach
## Compact 96m x 96m explorable region featuring 7 authored zones,
## 4 bespoke Blender 5.3.1 interactable landmarks, Forest Scout encounter,
## subtle atmospheric variation, and scene-local checkpoint/session state.

const NATURE_DIR := "res://assets/environments/stylized_nature/"
const FOREST_DIR := "res://assets/environments/forgotten_forest/"
const RUINS_DIR := "res://assets/models/ruins/mossback_ruins/"
const VERDANT_DIR := "res://assets/environments/verdant_reach/"
const SUNFALL_DIR := "res://assets/environments/sunfall_village/"
const HAND_PAINTED_DIR := "res://assets/environments/hand_painted_ruins/"
const STYLIZED_GRASS_MESH_PATH := "res://assets/models/vegetation/stylized_grass/grass.glb"
const STYLIZED_GRASS_SHADER_PATH := "res://shaders/stylized/elyndra_grass.gdshader"
const GROUND_SHADER_PATH := "res://assets/shaders/forest_ground.gdshader"
const WATER_SHADER_PATH := "res://assets/shaders/water/toon_realist_water.gdshader"
const WATER_CC0_SHADER_PATH := "res://assets/shaders/water/stylized_water_cc0/stylized_water.gdshader"
const WATER_CC0_NORMAL_A := "res://assets/shaders/water/stylized_water_cc0/water_normal_a.png"
const WATER_CC0_NORMAL_B := "res://assets/shaders/water/stylized_water_cc0/water_normal_b.png"
const RIVERBED_SHADER_PATH := "res://assets/shaders/water/forest_riverbed.gdshader"
const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const SCOUT_SCENE_PATH := "res://scenes/enemies/forest_scout.tscn"
const GOBLIN_SCENE_PATH := "res://scenes/enemies/goblin_skirmisher.tscn"
const SENTINEL_SCENE_PATH := "res://scenes/enemies/stone_sentinel.tscn"
const SLIME_SCENE_PATH := "res://scenes/enemies/blue_slime.tscn"
const BOSS_SCENE_PATH := "res://scenes/enemies/infernal_demon_lord.tscn"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")

const TERRAIN_SIZE: float = 96.0
const TERRAIN_RES: int = 72
const WATER_LEVEL: float = -0.30
const BROOK_HALF_WIDTH: float = 3.2

# Authoritative scene-local session state (no disk save format invented in Phase 6)
var respawn_position: Vector3 = Vector3(0.0, 0.0, 4.5)
var collected_relics: Array[StringName] = []
var shrine_activated: bool = false
var gate_opened: bool = false

var _noise: FastNoiseLite
var _noise_tex: NoiseTexture2D
var _normal_tex: NoiseTexture2D
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _sun_base_energy: float = 1.12
var _atmo_time: float = 0.0
var _motes_mm: MultiMeshInstance3D
var _mote_origins: Array[Vector3] = []
var _mote_phases: Array[float] = []

var _player: PlayerController
var _scout: EnemyBase
var _extra_enemies: Array[EnemyBase] = []
var _raider_camp: EnemyCampController
var _boss: InfernalDemonLordBoss
var _mobile_controls: MobileControls
var _combat_hud: CombatHUD
var _combat_feedback: CombatFeedback
var _sfx_bank: CombatSFXBank
var _exploration: ExplorationManager
var _wildlife: AmbientWildlifeController
var _time_manager: WorldTimeManager
var _quest_manager: QuestManager
var _dialogue_manager: DialogueManager
var _elder_rowan: QuestNPC
var _scout_mara: QuestNPC
var _living_npcs: Array[QuestNPC] = []
var _royal_castle: RoyalCastleBuilder
var _queen_residence: QueenResidenceController
var _royal_guards: Array[RoyalGuardController] = []
var _treasure_chests: Array[TreasureChestInteractable] = []

var _lore_tablet: LoreTabletInteractable
var _shrine_seal: ShrineMechanismInteractable
var _relic_pickup: CollectibleRelicInteractable
var _ancient_gate: AncientGateInteractable
var _checkpoint: CheckpointInteractable
var _shrine_waystone: CheckpointInteractable
var _waystone_positions: Dictionary = {}
var _discovery_timer: float = 0.0


func _ready() -> void:
	QualitySettings.detect_default_profile()
	_init_noises()
	_setup_environment()
	_build_terrain_and_brook()
	_build_landmarks_and_foliage()
	_build_sunfall_hamlet_and_boss_sanctum()
	_build_traversal_course()
	_build_frostfall_and_hidden_locations()
	_build_physics_puzzle_courtyard()
	_build_phase7_shrines()
	_build_interactables()
	_build_navigation_and_encounter()
	_spawn_player_and_hud()
	_setup_exploration_and_wildlife()
	_refresh_exploration_quest()


func _process(delta: float) -> void:
	_atmo_time += delta
	# Subtle, restrained daylight variation (warmth/intensity breathing, never darkens gameplay)
	if _sun != null:
		var pulse: float = sin(_atmo_time * 0.08) * 0.06
		_sun.light_energy = _sun_base_energy + pulse
	# Lightweight drifting forest pollen motes
	if _motes_mm != null and _motes_mm.multimesh != null:
		var mm: MultiMesh = _motes_mm.multimesh
		for i in range(_mote_origins.size()):
			var base: Vector3 = _mote_origins[i]
			var ph: float = _mote_phases[i]
			var pos := Vector3(
				base.x + sin(_atmo_time * 0.45 + ph) * 0.65,
				base.y + sin(_atmo_time * 0.80 + ph * 1.3) * 0.35,
				base.z + cos(_atmo_time * 0.40 + ph) * 0.65
			)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))

	# ExplorationManager owns throttled region + landmark discovery (zero duplicate polling)


func _init_noises() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = 2026
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.026
	_noise.fractal_octaves = 3

	var ground_noise := FastNoiseLite.new()
	ground_noise.seed = 77
	ground_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ground_noise.frequency = 0.042
	ground_noise.fractal_octaves = 3
	_noise_tex = NoiseTexture2D.new()
	_noise_tex.width = 256
	_noise_tex.height = 256
	_noise_tex.seamless = true
	_noise_tex.noise = ground_noise

	var wave_noise := FastNoiseLite.new()
	wave_noise.seed = 109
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
	sky_mat.sky_top_color = Color("#4694e6")
	sky_mat.sky_horizon_color = Color("#d2eef8")
	sky_mat.ground_bottom_color = Color("#6f9462")
	sky_mat.ground_horizon_color = Color("#c8e3d6")
	sky_mat.sun_angle_max = 20.0
	sky_mat.sun_curve = 0.14
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#b8dff0")
	env.fog_depth_begin = 28.0
	env.fog_depth_end = 96.0
	env.fog_depth_curve = 1.15
	env.fog_density = 0.0045
	env.glow_enabled = true
	env.glow_intensity = minf(QualitySettings.get_glow_intensity(), 0.18)
	env.glow_hdr_threshold = 1.28
	env.ssao_enabled = QualitySettings.use_ssao()

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.light_color = Color("#ffe9c4")
	_sun.light_energy = _sun_base_energy
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.shadow_blur = 1.25
	_sun.directional_shadow_max_distance = QualitySettings.get_shadow_max_distance()
	_sun.rotation_degrees = Vector3(-34.0, -28.0, 0.0)
	add_child(_sun)

	_spawn_ambient_pollen_motes()


func _spawn_ambient_pollen_motes() -> void:
	var count: int = 36
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	var sphere := SphereMesh.new()
	sphere.radius = 0.045
	sphere.height = 0.09
	sphere.radial_segments = 6
	sphere.rings = 4
	mm.mesh = sphere

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.98, 0.94, 0.68, 0.72)
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.88, 0.56)
	mat.emission_energy_multiplier = 1.35
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var rng := RandomNumberGenerator.new()
	rng.seed = 606
	for i in range(count):
		var px: float
		var pz: float
		if i < 10:
			# Extra golden motes guiding the eye into the Hidden Side Clearing
			px = rng.randf_range(-27.0, -17.0)
			pz = rng.randf_range(-8.0, 1.0)
		else:
			px = rng.randf_range(-26.0, 24.0)
			pz = rng.randf_range(-32.0, 26.0)
		var py: float = _sample_height(px, pz) + rng.randf_range(0.8, 3.2)
		var origin := Vector3(px, py, pz)
		_mote_origins.append(origin)
		_mote_phases.append(rng.randf_range(0.0, TAU))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, origin))

	_motes_mm = MultiMeshInstance3D.new()
	_motes_mm.name = "AmbientPollenMotes"
	_motes_mm.multimesh = mm
	_motes_mm.material_override = mat
	_motes_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motes_mm)


func _brook_center_x(z: float) -> float:
	return -14.0 + sin(z * 0.10) * 2.2


func _trail_center_x(z: float) -> float:
	return sin(z * 0.12) * 1.6


func _sample_height(x: float, z: float) -> float:
	# Gentle natural bowl: flat playable interior, rising natural cliffs at outer rim (r > 36m)
	var dist_origin: float = Vector2(x, z).length()
	var rim_mask: float = smoothstep(35.0, 47.0, dist_origin)
	var rim_cliff: float = rim_mask * 7.5

	# Subtle rolling terrain in midground, kept flat at key clearings & shrine
	var noise_h: float = (_noise.get_noise_2d(x, z) * 0.5 + 0.5) * 1.4
	var arrival_flat: float = 1.0 - smoothstep(4.0, 11.0, Vector2(x, z - 22.0).length())
	var shrine_flat: float = 1.0 - smoothstep(6.0, 14.0, Vector2(x, z + 24.0).length())
	var hollow_flat: float = 1.0 - smoothstep(4.5, 9.5, Vector2(x + 24.0, z + 4.0).length())
	var watchpost_flat: float = 1.0 - smoothstep(5.5, 11.0, Vector2(x - 16.0, z + 2.0).length())
	var boss_arena_flat: float = 1.0 - smoothstep(9.0, 14.5, Vector2(x - 24.0, z + 23.0).length())
	var trail_flat: float = (1.0 - smoothstep(2.2, 5.2, absf(x - _trail_center_x(z)))) if (z > -26.0 and z < 24.0) else 0.0
	var flatten: float = clampf(maxf(maxf(arrival_flat, shrine_flat), maxf(maxf(hollow_flat, watchpost_flat), maxf(boss_arena_flat, trail_flat))), 0.0, 1.0)

	# Elevated northern shrine terrace (+1.2m gentle ramp from z = -12 to z = -19)
	var shrine_terrace: float = smoothstep(-10.0, -18.5, z) * (1.0 - smoothstep(11.0, 19.0, absf(x))) * 1.15

	# Whispering Brook shallow channel along west flank (ford raised slightly near z = -4)
	# Plus a deeper Crystal Pool swim/dive basin centered around (-15.5, -16.0)
	var dist_brook: float = absf(x - _brook_center_x(z))
	var ford_mask: float = 1.0 - smoothstep(1.6, 4.2, absf(z + 4.0))
	var cut_depth: float = lerpf(0.85, 0.42, ford_mask)
	var brook_cut: float = (1.0 - smoothstep(1.0, BROOK_HALF_WIDTH + 1.6, dist_brook)) * cut_depth
	var pool_dist: float = Vector2(x + 15.5, z + 16.0).length()
	var pool_cut: float = (1.0 - smoothstep(2.8, 6.2, pool_dist)) * 3.15

	return noise_h * (1.0 - flatten) + shrine_terrace + rim_cliff - maxf(brook_cut, pool_cut)


func _build_terrain_and_brook() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half: float = TERRAIN_SIZE * 0.5
	var step: float = TERRAIN_SIZE / float(TERRAIN_RES)

	for iz in range(TERRAIN_RES):
		for ix in range(TERRAIN_RES):
			var x0: float = -half + float(ix) * step
			var z0: float = -half + float(iz) * step
			var x1: float = x0 + step
			var z1: float = z0 + step

			var p00 := Vector3(x0, _sample_height(x0, z0), z0)
			var p10 := Vector3(x1, _sample_height(x1, z0), z0)
			var p01 := Vector3(x0, _sample_height(x0, z1), z1)
			var p11 := Vector3(x1, _sample_height(x1, z1), z1)

			var uv00 := Vector2(float(ix) / float(TERRAIN_RES), float(iz) / float(TERRAIN_RES))
			var uv10 := Vector2(float(ix + 1) / float(TERRAIN_RES), float(iz) / float(TERRAIN_RES))
			var uv01 := Vector2(float(ix) / float(TERRAIN_RES), float(iz + 1) / float(TERRAIN_RES))
			var uv11 := Vector2(float(ix + 1) / float(TERRAIN_RES), float(iz + 1) / float(TERRAIN_RES))

			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv01); st.add_vertex(p01)
			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv01); st.add_vertex(p01)

	st.generate_normals()
	var terrain_mesh: ArrayMesh = st.commit()

	var ground_mat := ShaderMaterial.new()
	ground_mat.shader = load(GROUND_SHADER_PATH) as Shader
	ground_mat.set_shader_parameter("noise_tex", _noise_tex)
	ground_mat.set_shader_parameter("water_level", WATER_LEVEL)

	var terrain_mi := MeshInstance3D.new()
	terrain_mi.name = "VerdantTerrain"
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

	# Whispering Brook riverbed + stylized water surface
	var rb_mesh := PlaneMesh.new()
	rb_mesh.size = Vector2(18.0, 76.0)
	rb_mesh.subdivide_width = 16
	rb_mesh.subdivide_depth = 32
	var rb_mat := ShaderMaterial.new()
	rb_mat.shader = load(RIVERBED_SHADER_PATH) as Shader
	rb_mat.set_shader_parameter("noise_tex", _noise_tex)
	rb_mat.set_shader_parameter("normal_tex", _normal_tex)
	var rb_mi := MeshInstance3D.new()
	rb_mi.name = "WhisperingBrookRiverbed"
	rb_mi.mesh = rb_mesh
	rb_mi.material_override = rb_mat
	rb_mi.position = Vector3(-14.0, -0.52, 0.0)
	add_child(rb_mi)

	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(14.0, 76.0)
	water_mesh.subdivide_width = 16
	water_mesh.subdivide_depth = 32
	var water_mat := ShaderMaterial.new()
	var cc0_shader: Shader = load(WATER_CC0_SHADER_PATH) as Shader
	var cc0_norm_a: Texture2D = load(WATER_CC0_NORMAL_A) as Texture2D
	var cc0_norm_b: Texture2D = load(WATER_CC0_NORMAL_B) as Texture2D
	if QualitySettings.use_depth_water_shader() and cc0_shader != null and cc0_norm_a != null and cc0_norm_b != null:
		water_mat.shader = cc0_shader
		water_mat.set_shader_parameter("normal_map_a", cc0_norm_a)
		water_mat.set_shader_parameter("normal_map_b", cc0_norm_b)
		water_mat.set_shader_parameter("shallow_color", Color(0.28, 0.76, 0.72, 0.40))
		water_mat.set_shader_parameter("deep_color", Color(0.06, 0.30, 0.38, 0.88))
		water_mat.set_shader_parameter("wave_height", 0.035)
		water_mat.set_shader_parameter("wave_speed", 0.32)
		water_mat.set_shader_parameter("foam_width", 0.20)
	else:
		water_mat.shader = load(WATER_SHADER_PATH) as Shader
		water_mat.set_shader_parameter("wave_noise_texture", _normal_tex)
		water_mat.set_shader_parameter("foam_noise_texture", _noise_tex)
		water_mat.set_shader_parameter("shallow_color", Color(0.28, 0.72, 0.68, 0.28))
		water_mat.set_shader_parameter("deep_color", Color(0.06, 0.30, 0.36, 0.86))
		water_mat.set_shader_parameter("fresnel_color", Color("#a9e2f3"))

	var water_mi := MeshInstance3D.new()
	water_mi.name = "WhisperingBrookWater"
	water_mi.mesh = water_mesh
	water_mi.material_override = water_mat
	water_mi.position = Vector3(-14.0, WATER_LEVEL, 0.0)
	add_child(water_mi)

	# Swimmable Crystal Pool water volume along northern Whispering Brook (supports surface swimming + diving)
	var pool_vol := WaterVolume3D.new()
	pool_vol.name = "CrystalPoolWaterVolume"
	pool_vol.water_surface_y = WATER_LEVEL
	pool_vol.water_floor_y = _sample_height(-15.5, -16.0)
	pool_vol.position = Vector3(-15.5, WATER_LEVEL - 1.75, -16.0)
	var pool_shape := CollisionShape3D.new()
	var pool_box := BoxShape3D.new()
	pool_box.size = Vector3(10.0, 4.0, 10.5)
	pool_shape.shape = pool_box
	pool_vol.add_child(pool_shape)
	add_child(pool_vol)


func _place_prop(path: String, node_name: String, pos_xz: Vector2, yaw_deg: float = 0.0, scl: float = 1.0, col_mode: String = "none", y_offset: float = 0.0) -> Node3D:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		push_warning("VerdantReach: missing asset %s" % path)
		return null
	var inst: Node3D = scene.instantiate() as Node3D
	inst.name = node_name
	inst.position = Vector3(pos_xz.x, _sample_height(pos_xz.x, pos_xz.y) + y_offset, pos_xz.y)
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = Vector3.ONE * scl
	add_child(inst)

	if col_mode == "convex":
		_add_convex_collision_recursive(inst)
	elif col_mode == "trunk":
		var sb := StaticBody3D.new()
		sb.name = node_name + "_TrunkCol"
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.position = Vector3(0.0, 1.5, 0.0)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45
		cyl.height = 3.0
		cs.shape = cyl
		sb.add_child(cs)
		inst.add_child(sb)
	return inst


func _add_convex_collision_recursive(node: Node) -> void:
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
		_add_convex_collision_recursive(child)


func _build_landmarks_and_foliage() -> void:
	# --- ZONE 2: Ancient Stone Trail weathered mossy flagstones & storytelling ruins ---
	var flagstone_mat := StandardMaterial3D.new()
	flagstone_mat.albedo_color = Color(0.54, 0.53, 0.48)
	flagstone_mat.albedo_texture = _noise_tex
	flagstone_mat.roughness = 0.92
	flagstone_mat.metallic = 0.0
	flagstone_mat.uv1_scale = Vector3(1.6, 1.6, 1.6)
	var flagstone_mesh := BoxMesh.new()
	flagstone_mesh.size = Vector3(1.15, 0.10, 0.78)
	for i in range(18):
		var z: float = 18.0 - float(i) * 2.1
		var x: float = _trail_center_x(z) + (0.38 if i % 2 == 0 else -0.38)
		var slab := MeshInstance3D.new()
		slab.name = "TrailSlab_%d" % i
		slab.mesh = flagstone_mesh
		slab.material_override = flagstone_mat
		slab.position = Vector3(x, _sample_height(x, z) - 0.01, z)
		slab.rotation_degrees = Vector3(0.0, float((i * 23) % 36 - 18), 0.0)
		slab.scale = Vector3(0.85 + float(i % 3) * 0.14, 1.0, 0.85 + float((i + 1) % 3) * 0.14)
		add_child(slab)

	# Trail-side broken columns & ruins framing the sightline to the Forgotten Shrine
	_place_prop(RUINS_DIR + "MR_Column_Broken_Tall.gltf", "TrailColumnL1", Vector2(-3.6, 12.0), 18.0, 0.82, "convex")
	_place_prop(RUINS_DIR + "MR_Column_Broken_Low.gltf", "TrailColumnR1", Vector2(4.4, 8.5), -24.0, 0.80, "convex")
	_place_prop(RUINS_DIR + "MR_Column_Drum.gltf", "TrailDrum1", Vector2(-4.2, 2.5), 42.0, 0.85, "convex")
	_place_prop(RUINS_DIR + "MR_Column_Broken_Mid.gltf", "TrailColumnR2", Vector2(4.6, -5.0), 12.0, 0.85, "convex")
	_place_prop(RUINS_DIR + "MR_Wall_Stub.gltf", "TrailWallStubL", Vector2(-5.2, -10.5), 25.0, 0.78, "convex")

	# --- ZONE 3: Whispering Brook stepping stones & west-bank ruined alcove ---
	var ford_mesh := CylinderMesh.new()
	ford_mesh.top_radius = 0.62
	ford_mesh.bottom_radius = 0.72
	ford_mesh.height = 0.22
	ford_mesh.radial_segments = 8
	for j in range(5):
		var fx: float = -10.5 - float(j) * 1.75
		var fz: float = -4.0 + sin(float(j) * 1.1) * 0.45
		var fstone := MeshInstance3D.new()
		fstone.name = "BrookFordStone_%d" % j
		fstone.mesh = ford_mesh
		fstone.material_override = flagstone_mat
		fstone.position = Vector3(fx, _sample_height(fx, fz) + 0.04, fz)
		fstone.rotation_degrees = Vector3(0.0, float(j * 37), 0.0)
		add_child(fstone)
	_place_prop(RUINS_DIR + "MR_Alcove.gltf", "BrookAlcove", Vector2(-19.5, 6.5), 78.0, 0.75, "convex")

	# --- ZONE 4: Hidden Side Clearing (Mossy Hollow) visual framing ---
	_place_prop(RUINS_DIR + "MR_Gateway_Small.gltf", "HollowEntranceArch", Vector2(-18.8, -4.0), 90.0, 0.78, "none")
	_place_prop(RUINS_DIR + "MR_Column_Fallen.gltf", "HollowFallenCol", Vector2(-21.5, -8.5), 32.0, 0.82, "convex")
	_place_prop(RUINS_DIR + "MR_Column_Broken_Low.gltf", "HollowPillarW", Vector2(-27.8, -1.5), -15.0, 0.80, "convex")

	# --- ZONE 5: Enemy Encounter Pocket (Sunken Watchpost) ---
	_place_prop(RUINS_DIR + "MR_Wall_Short.gltf", "WatchpostWallN", Vector2(16.5, -9.5), 5.0, 0.85, "convex")
	_place_prop(RUINS_DIR + "MR_Column_Broken_Tall.gltf", "WatchpostColE", Vector2(23.0, -2.5), -35.0, 0.85, "convex")
	_place_prop(RUINS_DIR + "MR_Column_Broken_Mid.gltf", "WatchpostColS", Vector2(11.5, 3.5), 22.0, 0.82, "convex")
	_place_prop(RUINS_DIR + "MR_Column_Drum.gltf", "WatchpostDrum", Vector2(19.0, 2.5), 60.0, 0.85, "convex")

	# --- ZONE 6: Forgotten Shrine Monumental Landmark (Northern Ridge) ---
	_place_prop(RUINS_DIR + "MR_Column_Whole.gltf", "ShrineColWL", Vector2(-6.2, -19.5), 0.0, 0.92, "convex")
	_place_prop(RUINS_DIR + "MR_Column_Whole.gltf", "ShrineColWR", Vector2(6.2, -19.5), 0.0, 0.92, "convex")
	_place_prop(RUINS_DIR + "MR_Column_Whole.gltf", "ShrineColNL", Vector2(-6.6, -26.5), 0.0, 0.95, "convex")
	_place_prop(RUINS_DIR + "MR_Column_Whole.gltf", "ShrineColNR", Vector2(6.6, -26.5), 0.0, 0.95, "convex")
	_place_prop(RUINS_DIR + "MR_Wall_Long.gltf", "ShrineFlankWallL", Vector2(-8.2, -28.0), 0.0, 0.88, "convex")
	_place_prop(RUINS_DIR + "MR_Wall_Long.gltf", "ShrineFlankWallR", Vector2(8.2, -28.0), 0.0, 0.88, "convex")
	_place_prop(RUINS_DIR + "MR_Temple_Dais.gltf", "SanctumOverlookDais", Vector2(0.0, -34.5), 0.0, 0.85, "none")

	# --- Trees, Perimeter Forest & Stylized Boulders ---
	var tree_paths: Array[String] = [
		NATURE_DIR + "CommonTree_1.gltf",
		NATURE_DIR + "CommonTree_2.gltf",
		NATURE_DIR + "CommonTree_3.gltf",
		NATURE_DIR + "Pine_1.gltf",
		NATURE_DIR + "Pine_3.gltf",
		NATURE_DIR + "TwistedTree_1.gltf",
	]
	var rock_paths: Array[String] = [
		FOREST_DIR + "rock_01.glb",
		FOREST_DIR + "rock_02.glb",
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4096

	# Natural perimeter ring of trees + boulders (avoids invisible walls & excludes Royal Castle footprint)
	for k in range(38):
		var ang: float = (float(k) / 38.0) * TAU + rng.randf_range(-0.06, 0.06)
		var rad: float = rng.randf_range(33.5, 42.0)
		var tx: float = cos(ang) * rad
		var tz: float = sin(ang) * rad
		if tx > -13.5 and tx < 17.5 and tz > 12.5 and tz < 46.5:
			continue
		_place_prop(tree_paths[k % tree_paths.size()], "RimTree_%d" % k, Vector2(tx, tz), rng.randf_range(0.0, 360.0), rng.randf_range(1.05, 1.45), "trunk")

	# Curated trees framing the Royal Castle & Courtyard strictly outside its walls
	var castle_frame_trees: Array[Vector2] = [
		Vector2(-14.5, 25.5), Vector2(17.5, 25.0), Vector2(-14.8, 39.0), Vector2(18.0, 38.5),
	]
	for cf_idx in range(castle_frame_trees.size()):
		var cpt: Vector2 = castle_frame_trees[cf_idx]
		_place_prop(tree_paths[cf_idx % tree_paths.size()], "CastleFrameTree_%d" % cf_idx, cpt, rng.randf_range(0.0, 360.0), rng.randf_range(1.05, 1.28), "trunk")

	# Curated interior framing trees (keeping sightlines & trails clear)
	var interior_trees: Array[Vector2] = [
		Vector2(-9.5, 21.0), Vector2(9.2, 20.0), Vector2(-8.2, 11.5),
		Vector2(9.8, 12.0), Vector2(-9.5, -13.0), Vector2(9.5, -13.5),
		Vector2(-26.5, 5.0), Vector2(-28.0, -11.5), Vector2(25.5, -12.0),
		Vector2(24.5, 9.0), Vector2(-11.0, -29.0), Vector2(11.5, -29.5),
	]
	for t_idx in range(interior_trees.size()):
		var pt: Vector2 = interior_trees[t_idx]
		_place_prop(tree_paths[(t_idx + 2) % tree_paths.size()], "GroveTree_%d" % t_idx, pt, rng.randf_range(0.0, 360.0), rng.randf_range(0.95, 1.25), "trunk")

	# Boulders around brook banks, watchpost rim, and shrine ridge
	var boulder_pts: Array[Vector2] = [
		Vector2(-10.8, 14.0), Vector2(-17.2, 10.5), Vector2(-11.2, -10.5),
		Vector2(-17.5, -14.0), Vector2(12.0, -16.5), Vector2(24.0, -8.0),
		Vector2(-29.0, -5.5), Vector2(17.5, 25.5), Vector2(-15.5, 26.0),
	]
	for b_idx in range(boulder_pts.size()):
		_place_prop(rock_paths[b_idx % rock_paths.size()], "Rock_%d" % b_idx, boulder_pts[b_idx], rng.randf_range(0.0, 360.0), rng.randf_range(1.1, 1.75), "convex")

	# Wind-animated stylized grass MultiMesh (GPU-instanced, mobile-safe)
	_build_stylized_grass(rng)


func _build_stylized_grass(rng: RandomNumberGenerator) -> void:
	var grass_scene: PackedScene = load(STYLIZED_GRASS_MESH_PATH) as PackedScene
	var grass_shader: Shader = load(STYLIZED_GRASS_SHADER_PATH) as Shader
	if grass_scene == null or grass_shader == null:
		return
	var temp_node: Node = grass_scene.instantiate()
	var grass_mesh: Mesh = _find_first_mesh(temp_node)
	temp_node.queue_free()
	if grass_mesh == null:
		return

	var target_count: int = 340 if QualitySettings.get_grass_density_scale() >= 0.9 else 200
	var transforms: Array[Transform3D] = []
	for _i in range(target_count * 3):
		if transforms.size() >= target_count:
			break
		var gx: float = rng.randf_range(-34.0, 34.0)
		var gz: float = rng.randf_range(-34.0, 32.0)
		# Keep brook, main trail, spawn clearing, shrine, hollow, watchpost & Royal Castle/Courtyard unobstructed
		if gx > -13.0 and gx < 17.0 and gz > 13.0 and gz < 46.0:
			continue
		if absf(gx - _brook_center_x(gz)) < BROOK_HALF_WIDTH + 1.0:
			continue
		if absf(gx - _trail_center_x(gz)) < 3.0 and gz > -28.0 and gz < 25.0:
			continue
		if Vector2(gx, gz - 22.0).length() < 6.5:
			continue
		if Vector2(gx, gz + 22.0).length() < 7.0:
			continue
		if Vector2(gx + 24.0, gz + 4.0).length() < 4.5:
			continue
		if Vector2(gx - 16.0, gz + 2.0).length() < 5.5:
			continue
		var gy: float = _sample_height(gx, gz)
		var xz_scale: float = rng.randf_range(0.68, 1.05)
		var y_scale: float = rng.randf_range(0.42, 0.72)
		var grass_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(xz_scale, y_scale, xz_scale))
		transforms.append(Transform3D(grass_basis, Vector3(gx, gy, gz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = transforms.size()
	mm.mesh = grass_mesh
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mat := ShaderMaterial.new()
	mat.shader = grass_shader
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "VerdantStylizedGrass"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 42.0
	mmi.visibility_range_end_margin = 6.0
	add_child(mmi)


func _find_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			return mi.mesh
	for child in node.get_children():
		var found: Mesh = _find_first_mesh(child)
		if found != null:
			return found
	return null


func _make_interact_sphere(radius: float = 2.0, y_center: float = 1.0) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = radius
	cs.shape = sph
	cs.position = Vector3(0.0, y_center, 0.0)
	return cs


func _build_sunfall_hamlet_and_boss_sanctum() -> void:
	## Phase 7 Integrated Field Assets:
	## 1. Sunfall Outpost Hamlet (Forest of Clearing — Sunfall Mill Stylized 3D Village GLBs)
	## 2. Ancient Ruins Archways (Hand-Painted Ruins GLBs)
	## 3. Dedicated Corrupted Boss Sanctum Arena (North-East at 24.0, -23.0 — Hand-Painted Crystal Spires & Cliffs)
	var region_root := Node3D.new()
	region_root.name = "IntegratedWorldRegions"
	add_child(region_root)

	# 1. Sunfall Hamlet (Forest of Clearing — riverside cottages, watermill, well, market stall, hay cart)
	_place_prop(SUNFALL_DIR + "watermill.glb", "SunfallWatermill", Vector2(-11.4, 17.8), 78.0, 1.15, "convex")
	_place_prop(SUNFALL_DIR + "amber-cottage.glb", "SunfallAmberCottage", Vector2(-6.8, 16.2), 24.0, 1.05, "convex")
	_place_prop(SUNFALL_DIR + "village-well.glb", "SunfallVillageWell", Vector2(-3.2, 16.5), 10.0, 1.0, "convex")
	_place_prop(SUNFALL_DIR + "market-stall.glb", "SunfallMarketStall", Vector2(5.8, 17.5), -32.0, 1.05, "convex")
	_place_prop(SUNFALL_DIR + "hay-cart.glb", "SunfallHayCart", Vector2(7.6, 20.8), 18.0, 1.0, "convex")
	_place_prop(SUNFALL_DIR + "teal-cottage.glb", "SunfallTealCottage", Vector2(9.2, 15.2), -55.0, 1.05, "convex")

	# Downloaded Blacksmith Workshop (textured timber-stone cottage + PBR forge & anvil), Quest Board & Healer Cauldron Props
	var vprops_dir: String = "res://assets/models/village_props/"
	_place_prop(SUNFALL_DIR + "amber-cottage.glb", "SunfallBlacksmithShop", Vector2(-10.8, 12.6), 22.0, 1.02, "convex")
	_place_prop(vprops_dir + "medieval-blacksmith-forge.glb", "SunfallBlacksmithForge", Vector2(-9.2, 13.2), 20.0, 0.95, "convex")
	_place_prop(vprops_dir + "blacksmith-iron-anvil.glb", "SunfallBlacksmithAnvil", Vector2(-8.6, 14.3), 15.0, 0.72, "convex")
	_place_prop(vprops_dir + "wooden-quest-board.glb", "SunfallQuestBoard", Vector2(-0.8, 17.2), -15.0, 0.92, "convex")
	_place_prop(vprops_dir + "cast-iron-hanging-cauldron.glb", "SunfallHealerCauldron", Vector2(-5.8, 21.0), 10.0, 0.85, "convex")

	# Dedicated Royal Castle of Elyndra (modular AN Castle + medieval-throne + LastWizard interiors & fire VFX)
	_royal_castle = RoyalCastleBuilder.new()
	add_child(_royal_castle)
	_royal_castle.build_castle(Callable(self, "_sample_height"))

	# Phase 4 & 5 Integrated Medieval Buildings Sampler & Castle Ruins Pack
	var bld_dir: String = "res://assets/environment/buildings/"
	var ruins_dir: String = "res://assets/environment/ruins/"
	_place_prop(bld_dir + "Avonmere_House_II.glb", "AvonmereVillageHouse", Vector2(11.8, 19.6), -42.0, 0.72, "convex")
	_place_prop(bld_dir + "Granite_Legion_Watchtower_III.glb", "GraniteLegionWatchtower", Vector2(-15.8, 19.8), 35.0, 0.80, "convex")
	_place_prop(bld_dir + "Wolfhold_Barracks_II.glb", "WolfholdRoyalBarracks", Vector2(-13.8, 29.8), 18.0, 0.56, "convex")
	_place_prop(ruins_dir + "chateau-well.glb", "ChateauRoyalWell", Vector2(-1.8, 11.2), 0.0, 1.35, "convex")
	_place_prop(ruins_dir + "forge-medieval.glb", "VillageStoneForge", Vector2(-7.2, 12.2), 25.0, 1.25, "convex")
	_place_prop(ruins_dir + "medieval-stone-house-ruin.glb", "OutskirtsStoneHouseRuin", Vector2(15.5, 24.5), -30.0, 0.92, "convex")
	_place_prop(ruins_dir + "medieval-engraved-stone.glb", "ShrineEngravedMonolith", Vector2(-3.2, -16.5), 12.0, 1.85, "convex")
	_place_prop(ruins_dir + "medieval-temple-ruins.glb", "AncientTempleRuins", Vector2(-11.8, -16.8), -20.0, 2.75, "convex")
	_place_prop(ruins_dir + "medieval-castle-ruin.glb", "HighlandCastleRuins", Vector2(18.5, -9.5), 40.0, 1.55, "convex")
	_place_prop(ruins_dir + "medieval-watermill.glb", "BrookMedievalWatermill", Vector2(-16.2, 7.2), 65.0, 0.95, "convex")

	# 2. Ancient Ruins Gateway Arches framing Northern Shrine approach
	_place_prop(HAND_PAINTED_DIR + "Ruin_Arch_Intact.glb", "AncientRuinsArchNorth", Vector2(-4.8, -12.5), 15.0, 1.35, "convex")
	_place_prop(HAND_PAINTED_DIR + "Ruin_Arch_Broken.glb", "AncientRuinsArchWest", Vector2(-9.5, -16.8), -40.0, 1.25, "convex")
	_place_prop(HAND_PAINTED_DIR + "Ruin_Altar.glb", "AncientRuinsAltar", Vector2(-7.8, -18.5), 20.0, 1.10, "convex")

	# 3. Dedicated Corrupted Boss Sanctum Arena (Center: 24.0, -23.0, clear 11m combat ring)
	var arena_center := Vector2(24.0, -23.0)
	_place_prop(HAND_PAINTED_DIR + "Crystal_Outcrop_Arch.glb", "BossArenaEntranceArch", Vector2(14.5, -19.5), -58.0, 1.65, "convex")
	var ring_spires: Array = [
		[Vector2(24.0, -33.5), 0.0, 1.85],
		[Vector2(33.5, -26.5), -65.0, 1.75],
		[Vector2(32.5, -15.5), -120.0, 1.65],
		[Vector2(15.5, -29.5), 55.0, 1.70],
	]
	for idx in range(ring_spires.size()):
		var sp: Array = ring_spires[idx]
		_place_prop(HAND_PAINTED_DIR + "Crystal_Spire_Large.glb", "BossArenaCrystalSpire_%d" % idx, sp[0] as Vector2, float(sp[1]), float(sp[2]), "convex")
	_place_prop(HAND_PAINTED_DIR + "Crystal_Cluster_Medium_B.glb", "BossArenaClusterA", Vector2(18.0, -14.2), 25.0, 1.35, "convex")
	_place_prop(HAND_PAINTED_DIR + "Crystal_Cluster_Medium_A.glb", "BossArenaClusterB", Vector2(29.5, -31.0), -30.0, 1.40, "convex")
	_place_prop(HAND_PAINTED_DIR + "Rock_Boulder_Angular.glb", "BossArenaBoulderA", Vector2(34.5, -21.0), 40.0, 1.80, "convex")
	_place_prop(HAND_PAINTED_DIR + "Rock_Arch_Natural.glb", "OverlookNaturalArch", Vector2(-18.5, 4.5), 18.0, 1.35, "convex")

	# Atmospheric crimson boss sanctum beacon light (mobile-safe single OmniLight3D)
	var sanctum_light := OmniLight3D.new()
	sanctum_light.name = "BossSanctumGlow"
	sanctum_light.light_color = Color("#ff5a36")
	sanctum_light.light_energy = 1.6
	sanctum_light.omni_range = 16.0
	sanctum_light.position = Vector3(arena_center.x, _sample_height(arena_center.x, arena_center.y) + 2.8, arena_center.y)
	region_root.add_child(sanctum_light)


func _build_traversal_course() -> void:
	## Phase 7 Authored Traversal Route: Warden's Overlook (Climb -> Ledge Mantle -> Aetherwing Glide)
	## Positioned on the western ridge overlooking Whispering Brook (x = -19.5, z = 11.5).
	var course_root := Node3D.new()
	course_root.name = "WardensOverlookCourse"
	add_child(course_root)

	var base_x: float = -21.0
	var base_z: float = 11.5
	var ground_y: float = _sample_height(base_x + 3.2, base_z)
	var wall_height: float = 5.4
	var top_y: float = ground_y + wall_height

	# Stylized weathered stone + moss material for the overlook terrace
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_texture = _noise_tex
	stone_mat.uv1_scale = Vector3(2.5, 2.5, 2.5)
	stone_mat.albedo_color = Color(0.50, 0.52, 0.48)
	stone_mat.roughness = 0.88

	# Distinct carved climbable cliff-wall material (warm sandstone-slate with mossy crevices)
	var climb_mat := StandardMaterial3D.new()
	climb_mat.albedo_texture = _noise_tex
	climb_mat.uv1_scale = Vector3(3.0, 4.0, 3.0)
	climb_mat.albedo_color = Color(0.62, 0.56, 0.44)
	climb_mat.roughness = 0.84

	# Subtle luminous rune handhold accent so climbable face is visually readable
	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = Color("#46ece0")
	rune_mat.emission_enabled = true
	rune_mat.emission = Color("#46ece0")
	rune_mat.emission_energy_multiplier = 1.25
	rune_mat.roughness = 0.35

	# 1. Main Overlook Terrace Foundation (solid world layer 1)
	var terrace_body := StaticBody3D.new()
	terrace_body.name = "WardensOverlookTerrace"
	terrace_body.collision_layer = 1
	terrace_body.collision_mask = 0
	terrace_body.position = Vector3(base_x, ground_y + wall_height * 0.5, base_z)
	var terrace_mesh := BoxMesh.new()
	terrace_mesh.size = Vector3(6.2, wall_height, 6.4)
	var terrace_mi := MeshInstance3D.new()
	terrace_mi.mesh = terrace_mesh
	terrace_mi.material_override = stone_mat
	terrace_body.add_child(terrace_mi)
	var terrace_col := CollisionShape3D.new()
	var terrace_shape := BoxShape3D.new()
	terrace_shape.size = terrace_mesh.size
	terrace_col.shape = terrace_shape
	terrace_body.add_child(terrace_col)
	course_root.add_child(terrace_body)

	# 2. Designated Climbable Carved Ruin Wall on East Face (+X, facing Whispering Brook & Trail)
	# Explicit group "climbable_surface" + Layer 6 (32) | Layer 1 (1) = 33
	var climb_wall := StaticBody3D.new()
	climb_wall.name = "ClimbableOverlookWall"
	climb_wall.add_to_group("climbable_surface")
	climb_wall.collision_layer = 1 | 32
	climb_wall.collision_mask = 0
	climb_wall.position = Vector3(base_x + 3.25, ground_y + wall_height * 0.5, base_z)
	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(0.55, wall_height, 5.2)
	var wall_mi := MeshInstance3D.new()
	wall_mi.mesh = wall_mesh
	wall_mi.material_override = climb_mat
	climb_wall.add_child(wall_mi)
	var wall_col := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = wall_mesh.size
	wall_col.shape = wall_shape
	climb_wall.add_child(wall_col)
	course_root.add_child(climb_wall)

	# Visual carved horizontal handhold ledges along the climbable face
	for i in range(6):
		var rung := MeshInstance3D.new()
		var rung_box := BoxMesh.new()
		rung_box.size = Vector3(0.14, 0.14, 4.4)
		rung.mesh = rung_box
		rung.material_override = stone_mat
		rung.position = Vector3(0.28, -wall_height * 0.5 + 0.75 + float(i) * 0.80, 0.0)
		climb_wall.add_child(rung)

	# Vertical subtle rune-trim guide strips framing the climbable face
	for side_z in [-2.35, 2.35]:
		var trim := MeshInstance3D.new()
		var trim_box := BoxMesh.new()
		trim_box.size = Vector3(0.08, wall_height - 0.5, 0.12)
		trim.mesh = trim_box
		trim.material_override = rune_mat
		trim.position = Vector3(0.30, 0.0, side_z)
		climb_wall.add_child(trim)

	# 3. Cantilevered Glide Launch Ledge on the North-East Overlook Edge (scenic leap over Whispering Brook)
	var launch_body := StaticBody3D.new()
	launch_body.name = "OverlookGlideLedge"
	launch_body.collision_layer = 1
	launch_body.collision_mask = 0
	launch_body.position = Vector3(base_x + 4.3, top_y - 0.18, base_z - 1.6)
	var launch_mesh := BoxMesh.new()
	launch_mesh.size = Vector3(2.8, 0.36, 2.4)
	var launch_mi := MeshInstance3D.new()
	launch_mi.mesh = launch_mesh
	launch_mi.material_override = stone_mat
	launch_body.add_child(launch_mi)
	var launch_col := CollisionShape3D.new()
	var launch_shape := BoxShape3D.new()
	launch_shape.size = launch_mesh.size
	launch_col.shape = launch_shape
	launch_body.add_child(launch_col)
	course_root.add_child(launch_body)

	# Glowing Aether Wind Beacon on the Overlook Terrace signaling the glide launch
	var beacon := MeshInstance3D.new()
	beacon.name = "OverlookWindBeacon"
	var beacon_cyl := CylinderMesh.new()
	beacon_cyl.top_radius = 0.14
	beacon_cyl.bottom_radius = 0.24
	beacon_cyl.height = 1.6
	beacon.mesh = beacon_cyl
	beacon.material_override = rune_mat
	beacon.position = Vector3(base_x + 2.2, top_y + 0.8, base_z - 2.6)
	course_root.add_child(beacon)

	var beacon_light := OmniLight3D.new()
	beacon_light.light_color = Color("#46ece0")
	beacon_light.light_energy = 1.2
	beacon_light.omni_range = 6.5
	beacon_light.position = Vector3(0.0, 0.6, 0.0)
	beacon.add_child(beacon_light)


func _build_frostfall_and_hidden_locations() -> void:
	## Phase 3 — Interconnected Frostfall Highlands alpine ridge + 3 enterable hidden locations
	## with persistent TreasureChestInteractable rewards and original ELYNDRA lore inscriptions.
	var exp_root := Node3D.new()
	exp_root.name = "Phase3ExplorationSites"
	add_child(exp_root)

	# 1. THE FROSTFALL HIGHLANDS (North-West snow-dusted alpine ridge around -28, -25)
	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_texture = _noise_tex
	snow_mat.uv1_scale = Vector3(3.0, 3.0, 3.0)
	snow_mat.albedo_color = Color("#e3f0f8")
	snow_mat.roughness = 0.78

	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color("#9be0ff")
	ice_mat.emission_enabled = true
	ice_mat.emission = Color("#5ec4f8")
	ice_mat.emission_energy_multiplier = 0.75
	ice_mat.roughness = 0.22
	ice_mat.metallic = 0.15

	var ridge_x: float = -28.0
	var ridge_z: float = -25.0
	var ridge_y: float = _sample_height(ridge_x, ridge_z)
	var snow_patch := MeshInstance3D.new()
	snow_patch.name = "FrostfallSnowField"
	var sp_mesh := CylinderMesh.new()
	sp_mesh.top_radius = 6.8
	sp_mesh.bottom_radius = 8.4
	sp_mesh.height = 0.22
	snow_patch.mesh = sp_mesh
	snow_patch.material_override = snow_mat
	snow_patch.position = Vector3(ridge_x, ridge_y + 0.02, ridge_z)
	exp_root.add_child(snow_patch)

	for i in range(4):
		var ang: float = float(i) * 1.55 + 0.4
		var cx: float = ridge_x + cos(ang) * 4.4
		var cz: float = ridge_z + sin(ang) * 4.2
		var spire := MeshInstance3D.new()
		spire.name = "FrostCrystalSpire_%d" % i
		var cm := PrismMesh.new()
		cm.size = Vector3(0.75, 2.2 + float(i) * 0.35, 0.75)
		spire.mesh = cm
		spire.material_override = ice_mat
		spire.position = Vector3(cx, _sample_height(cx, cz) + 1.0, cz)
		spire.rotation_degrees = Vector3(float(i % 2) * 8.0 - 4.0, float(i) * 45.0, 5.0)
		exp_root.add_child(spire)

	# Hidden Location A: Frostfall Ice Alcove (-28.5, -24.5)
	_spawn_treasure_chest(
		exp_root,
		"chest_frostfall_vault",
		Vector2(-28.5, -24.5),
		35.0,
		"frostfall_crystal_pendant",
		"Frostfall Crystal Pendant",
		"accessory",
		"Rare",
		4, 5, 20, 5, 30,
		"A chilled alpine crystal pendant left behind by northern summit scouts."
	)
	_spawn_lore_note(
		exp_root,
		"FrostfallExpeditionNote",
		"lore_frostfall_journal",
		Vector2(-26.8, -23.5),
		"Summit Scout's Journal",
		"Day 14 — The frost winds along the northwestern ridge never truly sleep. We cached our crystal pendant inside the Ice Alcove before descending toward the Hollowlight gates."
	)

	# Hidden Location B: Whispering Grotto (-22.5, -14.5) beside Crystal Pool
	_place_prop(HAND_PAINTED_DIR + "Rock_Arch_Natural.glb", "WhisperingGrottoArch", Vector2(-21.2, -14.5), 90.0, 1.35, "convex")
	_spawn_treasure_chest(
		exp_root,
		"chest_whispering_grotto",
		Vector2(-22.5, -14.5),
		90.0,
		"warden_moss_charm",
		"Warden's Moss Charm",
		"accessory",
		"Rare",
		3, 6, 25, 4, 30,
		"An ancient river-stone talisman hidden inside the Whispering Grotto."
	)
	_spawn_lore_note(
		exp_root,
		"WhisperingGrottoInscription",
		"lore_grotto_oath",
		Vector2(-21.8, -13.2),
		"Oath of the Brook Wardens",
		"Beneath the singing waters of the Crystal Pool, the first Wardens swore to guard the basin and shelter any traveler brave enough to seek the grotto behind the arch."
	)

	# Hidden Location C: Abandoned Ashen Camp (25.5, 9.5) behind eastern ruins
	_place_prop(RUINS_DIR + "MR_Column_Broken_Tall.gltf", "AshenCampRuinA", Vector2(23.2, 8.2), 18.0, 1.15, "convex")
	_place_prop(RUINS_DIR + "MR_Wall_Stub.gltf", "AshenCampRuinB", Vector2(27.2, 11.4), -24.0, 1.05, "convex")
	_spawn_treasure_chest(
		exp_root,
		"chest_ashen_camp",
		Vector2(25.5, 9.5),
		-135.0,
		"ember_forged_signet",
		"Ember-Forged Signet",
		"accessory",
		"Rare",
		6, 3, 15, 7, 30,
		"A warm bronze signet ring recovered from an abandoned camp on the Ashen border."
	)
	_spawn_lore_note(
		exp_root,
		"AshenCampLetter",
		"lore_ashen_letter",
		Vector2(24.6, 10.6),
		"Weathered Camp Letter",
		"To whoever finds our firepit: the eastern ridge grows hotter each dusk. We retreated toward Sunfall Hamlet before the horned giant claimed the northern sanctum."
	)


func _spawn_treasure_chest(parent: Node3D, cid: String, pos_xz: Vector2, yaw_deg: float, item_id: String, item_name: String, slot_name: String, rarity: String, atk: int, def_v: int, hp_v: int, crit_v: int, exp_v: int, desc: String) -> TreasureChestInteractable:
	var chest := TreasureChestInteractable.new()
	chest.name = cid
	chest.chest_id = cid
	chest.reward_item_id = item_id
	chest.reward_name = item_name
	chest.reward_slot = slot_name
	chest.reward_rarity = rarity
	chest.reward_atk = atk
	chest.reward_def = def_v
	chest.reward_hp = hp_v
	chest.reward_crit = crit_v
	chest.reward_exp = exp_v
	chest.reward_desc = desc
	chest.position = Vector3(pos_xz.x, _sample_height(pos_xz.x, pos_xz.y), pos_xz.y)
	chest.rotation_degrees.y = yaw_deg
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.4
	col.shape = sph
	chest.add_child(col)
	chest.chest_opened.connect(_on_treasure_chest_opened)
	parent.add_child(chest)
	_treasure_chests.append(chest)
	return chest


func _spawn_lore_note(parent: Node3D, node_name: String, lore_id: String, pos_xz: Vector2, title: String, body: String) -> LoreTabletInteractable:
	var note := LoreTabletInteractable.new()
	note.name = node_name
	note.lore_title = title
	note.lore_body = body
	note.prompt_text = "Read " + title
	note.position = Vector3(pos_xz.x, _sample_height(pos_xz.x, pos_xz.y), pos_xz.y)
	var stone := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.55, 0.92, 0.16)
	stone.mesh = sm
	var mat := StandardMaterial3D.new()
	var stone_tex: Texture2D = load("res://assets/models/ruins/mossback_ruins/textures/MR_Stone_Albedo.png") as Texture2D
	if stone_tex != null:
		mat.albedo_texture = stone_tex
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.8, 0.8, 0.8)
	mat.albedo_color = Color("#9aa09a")
	mat.roughness = 0.85
	stone.material_override = mat
	stone.position = Vector3(0.0, 0.46, 0.0)
	note.add_child(stone)
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.3
	col.shape = sph
	note.add_child(col)
	note.lore_requested.connect(func(t: String, b: String) -> void:
		if _exploration != null:
			_exploration.record_lore_entry(lore_id, t, b)
		if _combat_hud != null:
			_combat_hud.show_lore_panel(t, b)
	)
	parent.add_child(note)
	return note


func _build_physics_puzzle_courtyard() -> void:
	## Phase 5 — Ancient Mechanism Courtyard (East of Arrival Clearing around x=12..18, z=14..21)
	## Features push/pull Heavy Stone Block, carry/throw Wooden Crate & Throwing Stone,
	## Rotatable Rune Pillar, Weight Pressure Plate + Pull Lever -> Mechanism Gate -> Reliquary Chest,
	## and 2 Destructible Ancient Urns.
	var puz_root := Node3D.new()
	puz_root.name = "Phase5MechanismCourtyard"
	add_child(puz_root)

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_texture = _noise_tex
	stone_mat.albedo_color = Color("#6e7376")
	stone_mat.roughness = 0.88

	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_color = Color("#7a5230")
	crate_mat.roughness = 0.84

	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = Color("#46ece0")
	rune_mat.emission_enabled = true
	rune_mat.emission = Color("#46ece0")
	rune_mat.emission_energy_multiplier = 1.4

	# 1. Ancient Pressure Plate (requires >= 60kg: Heavy Stone Block or Player)
	var plate := PressurePlate3D.new()
	plate.name = "CourtyardPressurePlate"
	plate.plate_id = "courtyard_plate_1"
	plate.required_weight_kg = 60.0
	plate.add_to_group("echo_detectable")
	plate.position = Vector3(13.5, _sample_height(13.5, 17.5), 17.5)
	puz_root.add_child(plate)

	# 2. Mechanical Pull Lever
	var lever := MechanicalLever3D.new()
	lever.name = "CourtyardMechanismLever"
	lever.lever_id = "courtyard_lever_1"
	lever.add_to_group("echo_detectable")
	lever.position = Vector3(11.2, _sample_height(11.2, 16.0), 16.0)
	puz_root.add_child(lever)

	# 3. Sealed Mechanism Gate (opens when plate OR lever activates, latched & persisted)
	var gate := MechanismGate3D.new()
	gate.name = "CourtyardMechanismGate"
	gate.gate_id = "courtyard_gate_1"
	gate.required_inputs = 1
	gate.latch_open = true
	gate.add_to_group("echo_detectable")
	gate.position = Vector3(16.2, _sample_height(16.2, 17.5), 17.5)
	gate.rotation_degrees.y = 90.0
	puz_root.add_child(gate)

	plate.activated_changed.connect(func(active: bool) -> void:
		gate.set_input_signal("plate", active)
		if active and _combat_hud != null:
			_combat_hud.show_notification("PRESSURE PLATE ENGAGED!", 2.0)
	)
	lever.state_changed.connect(func(_lid: String, active: bool) -> void:
		gate.set_input_signal("lever", active)
		if _combat_hud != null:
			_combat_hud.show_notification("MECHANISM GATE %s" % ("UNSEALED!" if active else "RESET"), 2.2)
	)

	# Bonus Chest behind Mechanism Gate
	_spawn_treasure_chest(
		puz_root,
		"chest_mechanism_vault",
		Vector2(18.6, 17.5),
		-90.0,
		"warden_balance_band",
		"Warden's Balance Band",
		"accessory",
		"Rare",
		4, 5, 20, 6, 35,
		"A bronze relic band earned by solving the Ancient Mechanism Courtyard."
	)

	# 4. Heavy Push/Pull Stone Block (mass 85kg — activates Pressure Plate!)
	var block := PhysicsPropBody.new()
	block.name = "HeavyStoneBlock"
	block.prop_id = "courtyard_stone_block"
	block.display_name = "Heavy Stone Block"
	block.mass_kg = 85.0
	block.can_pickup = false
	block.can_push_pull = true
	block.can_rotate = false
	block.push_resistance = 1.25
	block.persist_state = true
	var bmesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.05, 1.05, 1.05)
	bmesh.mesh = bm
	bmesh.material_override = stone_mat
	block.add_child(bmesh)
	var bcol := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	bcol.shape = bs
	block.add_child(bcol)
	block.position = Vector3(11.6, _sample_height(11.6, 19.2) + 0.55, 19.2)
	puz_root.add_child(block)

	# 5. Carryable & Throwable Wooden Supply Crate (mass 18kg)
	var crate := PhysicsPropBody.new()
	crate.name = "WoodenSupplyCrate"
	crate.prop_id = "courtyard_wood_crate"
	crate.display_name = "Wooden Crate"
	crate.mass_kg = 18.0
	crate.can_pickup = true
	crate.can_push_pull = true
	crate.can_rotate = true
	crate.rotate_snap_degrees = 90.0
	crate.carry_offset = Vector3(0.0, 1.02, 0.85)
	crate.persist_state = true
	var cmesh := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.76, 0.76, 0.76)
	cmesh.mesh = cm
	cmesh.material_override = crate_mat
	crate.add_child(cmesh)
	var ccol := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = cm.size
	ccol.shape = cs
	crate.add_child(ccol)
	crate.position = Vector3(10.2, _sample_height(10.2, 18.2) + 0.42, 18.2)
	puz_root.add_child(crate)

	# 6. Light Throwing Stone (mass 6kg — travels farther when thrown)
	var stone := PhysicsPropBody.new()
	stone.name = "ThrowingStone"
	stone.prop_id = "courtyard_throw_stone"
	stone.display_name = "River Stone"
	stone.mass_kg = 6.0
	stone.can_pickup = true
	stone.can_push_pull = false
	stone.can_rotate = false
	stone.throw_resistance = 0.75
	stone.carry_offset = Vector3(0.0, 1.0, 0.72)
	var smesh := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	smesh.mesh = sm
	smesh.material_override = stone_mat
	stone.add_child(smesh)
	var scol := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.24
	scol.shape = ss
	stone.add_child(scol)
	stone.position = Vector3(9.6, _sample_height(9.6, 17.0) + 0.30, 17.0)
	puz_root.add_child(stone)

	# 7. Rotatable Rune Pillar (90-degree snapped horizontal rotation)
	var pillar := PhysicsPropBody.new()
	pillar.name = "RotatableRunePillar"
	pillar.prop_id = "courtyard_rune_pillar"
	pillar.display_name = "Ancient Rune Pillar"
	pillar.mass_kg = 140.0
	pillar.can_pickup = false
	pillar.can_push_pull = false
	pillar.can_rotate = true
	pillar.rotate_snap_degrees = 90.0
	pillar.freeze = true
	pillar.persist_state = true
	var pmesh := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.85, 1.95, 0.85)
	pmesh.mesh = pm
	pmesh.material_override = stone_mat
	pmesh.position = Vector3(0.0, 0.975, 0.0)
	pillar.add_child(pmesh)
	var face_rune := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.45, 0.95, 0.10)
	face_rune.mesh = fm
	face_rune.material_override = rune_mat
	face_rune.position = Vector3(0.0, 1.05, 0.44)
	pillar.add_child(face_rune)
	var pcol := CollisionShape3D.new()
	var ps := BoxShape3D.new()
	ps.size = pm.size
	pcol.shape = ps
	pcol.position = Vector3(0.0, 0.975, 0.0)
	pillar.add_child(pcol)
	pillar.position = Vector3(13.5, _sample_height(13.5, 15.0), 15.0)
	puz_root.add_child(pillar)

	# 8. Two Controlled Destructible Ancient Urns
	var urn_coords: Array[Vector2] = [Vector2(14.5, 19.6), Vector2(12.2, 20.4)]
	for idx in range(urn_coords.size()):
		var u := DestructibleProp3D.new()
		u.name = "AncientClayUrn_%d" % idx
		u.prop_id = "courtyard_urn_%d" % idx
		u.position = Vector3(urn_coords[idx].x, _sample_height(urn_coords[idx].x, urn_coords[idx].y), urn_coords[idx].y)
		u.prop_destroyed.connect(func(_pid: String, exp_amt: int) -> void:
			if _combat_hud != null:
				_combat_hud.show_notification("DESTROYED ANCIENT URN! +%d EXP" % exp_amt, 1.8)
		)
		puz_root.add_child(u)

	# 9. Phase 6 Aether Sight Hidden Runes (invisible until Aether Sight is activated!)
	var aether_rune_mat := StandardMaterial3D.new()
	aether_rune_mat.albedo_color = Color("#9886ff")
	aether_rune_mat.emission_enabled = true
	aether_rune_mat.emission = Color("#9886ff")
	aether_rune_mat.emission_energy_multiplier = 2.6
	var rune_trail: Array[Vector2] = [Vector2(10.8, 14.2), Vector2(8.5, 10.5), Vector2(5.2, 5.5)]
	for ridx in range(rune_trail.size()):
		var r_node := MeshInstance3D.new()
		r_node.name = "AetherHiddenRune_%d" % ridx
		r_node.add_to_group("aether_hidden")
		var rm := TorusMesh.new()
		rm.inner_radius = 0.42
		rm.outer_radius = 0.56
		r_node.mesh = rm
		r_node.material_override = aether_rune_mat
		r_node.position = Vector3(rune_trail[ridx].x, _sample_height(rune_trail[ridx].x, rune_trail[ridx].y) + 0.14, rune_trail[ridx].y)
		r_node.visible = false
		puz_root.add_child(r_node)


func _build_phase7_shrines() -> void:
	## Phase 7 — Two Standalone Ancient Shrines in Verdant Reach:
	## 1. Sunbeam Mirror Sanctum (MirrorBeamPuzzle + 3-level PuzzleHintStone + ShrineTrialController)
	## 2. Brook Sluice Trial (WaterRoutingPuzzle + 3-level PuzzleHintStone + ShrineTrialController)
	var shrine_root := Node3D.new()
	shrine_root.name = "Phase7AncientShrines"
	add_child(shrine_root)

	# --- SHRINE 1: THE SUNBEAM MIRROR SANCTUM (East Ridge x=14..20, z=-14..-8) ---
	var mirror_puz := MirrorBeamPuzzle.new()
	mirror_puz.name = "SunbeamMirrorPuzzle"
	mirror_puz.puzzle_id = "puzzle_sunbeam_mirror"
	mirror_puz.position = Vector3(14.0, _sample_height(14.0, -9.0), -9.0)
	shrine_root.add_child(mirror_puz)

	var mirror_shrine := ShrineTrialController.new()
	mirror_shrine.name = "SunbeamMirrorShrine"
	mirror_shrine.definition = ShrineDefinition.make_shrine(
		"shrine_sunbeam_mirror", "Sunbeam Mirror Sanctum", "Clockwork Sanctum", "ashen_wastelands",
		"Align the ancient mirror pedestal to focus the golden beam into the crystal receiver.",
		"sunbeam_prism_crest", "Sunbeam Prism Crest", 50
	)
	mirror_shrine.position = Vector3(19.0, _sample_height(19.0, -16.5), -16.5)
	shrine_root.add_child(mirror_shrine)
	if mirror_puz.is_solved:
		mirror_shrine.notify_trial_solved()
	mirror_puz.puzzle_solved.connect(func(_pid: String) -> void:
		mirror_shrine.notify_trial_solved()
		if _combat_hud != null:
			_combat_hud.show_discovery_banner("SUNBEAM SANCTUM AWAKENED", "Claim your blessing at the Shrine Altar!", Color("#ffe58f"), 3.4)
	)
	mirror_shrine.shrine_completed.connect(func(sid: String, rew: Dictionary) -> void:
		if _quest_manager != null:
			_quest_manager.notify_event("complete_shrine", sid, 1)
		if _combat_hud != null:
			_combat_hud.show_discovery_banner("SHRINE COMPLETED!", "Claimed %s (+%d EXP)" % [str(rew.get("name", "")), int(rew.get("exp", 50))], Color("#46ece0"), 3.6)
	)

	var mirror_hint := PuzzleHintStone.new()
	mirror_hint.name = "SunbeamHintStone"
	mirror_hint.puzzle_title = "Sunbeam Mirror Sanctum"
	mirror_hint.hint_level_1 = "Sunlight strikes the central mirror but misses the northern crystal."
	mirror_hint.hint_level_2 = "Interact with the Sunbeam Mirror pedestal to turn its reflective face."
	mirror_hint.hint_level_3 = "Rotate the mirror twice (90 degrees total) to bounce the golden beam north into the crystal receiver."
	mirror_hint.position = Vector3(13.2, _sample_height(13.2, -11.5), -11.5)
	mirror_hint.hint_revealed.connect(func(_lvl: int, htxt: String) -> void:
		if _combat_hud != null:
			_combat_hud.show_notification(htxt, 4.0)
	)
	shrine_root.add_child(mirror_hint)

	# --- SHRINE 2: THE BROOK SLUICE TRIAL (Whispering Brook Bank x=-10.5, z=-10.5) ---
	var water_puz := WaterRoutingPuzzle.new()
	water_puz.name = "BrookSluicePuzzle"
	water_puz.puzzle_id = "puzzle_brook_sluice"
	water_puz.position = Vector3(-10.5, _sample_height(-10.5, -10.5), -10.5)
	shrine_root.add_child(water_puz)

	var sluice_shrine := ShrineTrialController.new()
	sluice_shrine.name = "BrookSluiceShrine"
	sluice_shrine.definition = ShrineDefinition.make_shrine(
		"shrine_brook_sluice", "Brook Sluice Trial", "Resonance Sanctum", "whispering_marshes",
		"Open the ancient hydraulic sluice valve to refill the stone reservoir.",
		"tidekeeper_seal", "Tidekeeper's Seal", 50
	)
	sluice_shrine.position = Vector3(-6.2, _sample_height(-6.2, -12.0), -12.0)
	shrine_root.add_child(sluice_shrine)
	if water_puz.is_solved:
		sluice_shrine.notify_trial_solved()
	water_puz.reservoir_filled.connect(func(_pid: String) -> void:
		sluice_shrine.notify_trial_solved()
		if _combat_hud != null:
			_combat_hud.show_discovery_banner("RESERVOIR RESTORED", "Claim your blessing at the Brook Sluice Altar!", Color("#46ece0"), 3.4)
	)
	sluice_shrine.shrine_completed.connect(func(_sid: String, rew: Dictionary) -> void:
		if _combat_hud != null:
			_combat_hud.show_discovery_banner("SHRINE COMPLETED!", "Claimed %s (+%d EXP)" % [str(rew.get("name", "")), int(rew.get("exp", 50))], Color("#46ece0"), 3.6)
	)

	var sluice_hint := PuzzleHintStone.new()
	sluice_hint.name = "BrookSluiceHintStone"
	sluice_hint.puzzle_title = "Brook Sluice Trial"
	sluice_hint.hint_level_1 = "The stone reservoir stands dry beside Whispering Brook."
	sluice_hint.hint_level_2 = "A bronze wheel controls the western aqueduct sluice gate."
	sluice_hint.hint_level_3 = "Interact with the Sluice Valve [E] to channel brook water into the basin."
	sluice_hint.position = Vector3(-12.5, _sample_height(-12.5, -12.5), -12.5)
	sluice_hint.hint_revealed.connect(func(_lvl: int, htxt: String) -> void:
		if _combat_hud != null:
			_combat_hud.show_notification(htxt, 4.0)
	)
	shrine_root.add_child(sluice_hint)


func _build_interactables() -> void:
	# A. Ancient Lore Tablet (Arrival Clearing north-east edge)
	var tablet_pos := Vector2(3.8, 17.0)
	var tablet_vis: Node3D = _place_prop(VERDANT_DIR + "VERDANT_LORE_TABLET.glb", "LoreTabletModel", tablet_pos, -25.0, 1.0, "convex")
	_weather_stone_materials(tablet_vis)
	_lore_tablet = LoreTabletInteractable.new()
	_lore_tablet.name = "AncientLoreTablet"
	_lore_tablet.position = tablet_vis.position if tablet_vis != null else Vector3(tablet_pos.x, _sample_height(tablet_pos.x, tablet_pos.y), tablet_pos.y)
	_lore_tablet.prompt_text = "Read Lore Tablet"
	_lore_tablet.lore_title = "Chronicle of the Verdant Reach"
	_lore_tablet.lore_body = (
		"\"Beyond the Whispering Brook once stood the Wardens of the Reach, "
		+ "who sealed the Northern Sanctum before the forest reclaimed their halls.\n\n"
		+ "Seek the dormant Shrine Seal along the Stone Trail to unseal the Ancient Gate — "
		+ "and follow the golden motes across the shallow ford if you wish to recover "
		+ "the lost Sunleaf Sigil.\""
	)
	_lore_tablet.add_child(_make_interact_sphere(2.2, 1.1))
	_lore_tablet.lore_requested.connect(_on_lore_requested)
	add_child(_lore_tablet)

	# B. Ancient Shrine Seal Mechanism (Forgotten Shrine)
	var seal_pos := Vector2(0.0, -21.5)
	var seal_vis: Node3D = _place_prop(VERDANT_DIR + "VERDANT_SHRINE_SEAL.glb", "ShrineSealModel", seal_pos, 0.0, 1.0, "convex")
	_weather_stone_materials(seal_vis)
	var seal_light := OmniLight3D.new()
	seal_light.name = "ShrineSealLight"
	seal_light.light_color = Color("#46ece0")
	seal_light.light_energy = 1.1
	seal_light.omni_range = 6.5
	seal_light.position = Vector3(0.0, 2.0, 0.0)
	if seal_vis != null:
		seal_vis.add_child(seal_light)
	var crystal_node: Node3D = seal_vis.find_child("SealCrystal", true, false) as Node3D if seal_vis != null else null

	_shrine_seal = ShrineMechanismInteractable.new()
	_shrine_seal.name = "AncientShrineSeal"
	_shrine_seal.position = seal_vis.position if seal_vis != null else Vector3(seal_pos.x, _sample_height(seal_pos.x, seal_pos.y), seal_pos.y)
	_shrine_seal.bind_visuals(crystal_node, seal_light)
	_shrine_seal.add_child(_make_interact_sphere(2.5, 1.1))
	_shrine_seal.mechanism_activated.connect(_on_shrine_activated)
	add_child(_shrine_seal)

	# C. Collectible Relic — Sunleaf Sigil (Hidden Side Clearing)
	var relic_pos := Vector2(-24.0, -4.0)
	var relic_vis: Node3D = _place_prop(VERDANT_DIR + "VERDANT_RELIC_PEDESTAL.glb", "RelicPedestalModel", relic_pos, 90.0, 1.0, "none")
	var relic_orb: Node3D = relic_vis.find_child("RelicOrb", true, false) as Node3D if relic_vis != null else null
	var relic_light := OmniLight3D.new()
	relic_light.name = "RelicGlowLight"
	relic_light.light_color = Color("#ffd56b")
	relic_light.light_energy = 2.0
	relic_light.omni_range = 7.0
	relic_light.position = Vector3(0.0, 1.7, 0.0)
	if relic_vis != null:
		relic_vis.add_child(relic_light)

	_relic_pickup = CollectibleRelicInteractable.new()
	_relic_pickup.name = "SunleafSigilRelic"
	_relic_pickup.position = relic_vis.position if relic_vis != null else Vector3(relic_pos.x, _sample_height(relic_pos.x, relic_pos.y), relic_pos.y)
	_relic_pickup.relic_id = &"sunleaf_sigil"
	_relic_pickup.relic_name = "Sunleaf Sigil"
	_relic_pickup.bind_visuals(relic_orb, relic_light)
	_relic_pickup.add_child(_make_interact_sphere(2.2, 1.1))
	_relic_pickup.relic_collected.connect(_on_relic_collected)
	add_child(_relic_pickup)

	# D. Ancient Gate (Guarding Sanctum Overlook at north end of Forgotten Shrine)
	var gate_pos := Vector2(0.0, -28.0)
	var gate_vis: Node3D = _place_prop(VERDANT_DIR + "VERDANT_ANCIENT_GATE.glb", "AncientGateModel", gate_pos, 0.0, 1.0, "none")
	_weather_stone_materials(gate_vis)
	var door_left: Node3D = gate_vis.find_child("GateDoorLeft", true, false) as Node3D if gate_vis != null else null
	var door_right: Node3D = gate_vis.find_child("GateDoorRight", true, false) as Node3D if gate_vis != null else null

	# Permanent pillar colliders + removable center gate blocker
	var gate_blocker_shape := CollisionShape3D.new()
	if gate_vis != null:
		var pillars_body := StaticBody3D.new()
		pillars_body.name = "GatePillarsCollision"
		pillars_body.collision_layer = 1
		pillars_body.collision_mask = 0
		for sx in [-2.25, 2.25]:
			var pcs := CollisionShape3D.new()
			var pbox := BoxShape3D.new()
			pbox.size = Vector3(1.1, 4.6, 1.2)
			pcs.shape = pbox
			pcs.position = Vector3(sx, 2.3, 0.0)
			pillars_body.add_child(pcs)
		gate_vis.add_child(pillars_body)

		var door_body := StaticBody3D.new()
		door_body.name = "GateDoorBlocker"
		door_body.collision_layer = 1
		door_body.collision_mask = 0
		var dbox := BoxShape3D.new()
		dbox.size = Vector3(3.6, 4.0, 0.6)
		gate_blocker_shape.name = "GateBlockerShape"
		gate_blocker_shape.shape = dbox
		gate_blocker_shape.position = Vector3(0.0, 2.0, 0.0)
		door_body.add_child(gate_blocker_shape)
		gate_vis.add_child(door_body)

	var gate_light := OmniLight3D.new()
	gate_light.name = "GateRuneLight"
	gate_light.light_color = Color("#46ece0")
	gate_light.light_energy = 0.8
	gate_light.omni_range = 7.5
	gate_light.position = Vector3(0.0, 4.2, 0.8)
	if gate_vis != null:
		gate_vis.add_child(gate_light)

	_ancient_gate = AncientGateInteractable.new()
	_ancient_gate.name = "AncientShrineGate"
	_ancient_gate.position = gate_vis.position if gate_vis != null else Vector3(gate_pos.x, _sample_height(gate_pos.x, gate_pos.y), gate_pos.y)
	_ancient_gate.bind_gate_parts(door_left, door_right, gate_blocker_shape, gate_light)
	_ancient_gate.add_child(_make_interact_sphere(2.8, 1.4))
	_ancient_gate.gate_opened.connect(_on_gate_opened)
	add_child(_ancient_gate)

	# E. Arrival Clearing Waystone (Scene-Local Checkpoint — unobstructed arrival plaza)
	var cp_pos := Vector2(-3.6, 4.5)
	var cp_vis: Node3D = _place_prop(FOREST_DIR + "rune_stone.glb", "ArrivalWaystoneModel", cp_pos, 22.0, 0.92, "convex")
	_weather_stone_materials(cp_vis)
	var cp_light := OmniLight3D.new()
	cp_light.name = "WaystoneLight"
	cp_light.light_color = Color("#7ef2cc")
	cp_light.light_energy = 1.15
	cp_light.omni_range = 5.5
	cp_light.position = Vector3(0.0, 1.3, 0.0)
	if cp_vis != null:
		cp_vis.add_child(cp_light)

	respawn_position = Vector3(0.0, _sample_height(0.0, 4.5) + 0.12, 4.5)
	_waystone_positions["arrival_waystone"] = respawn_position
	_checkpoint = CheckpointInteractable.new()
	_checkpoint.name = "ArrivalWaystone"
	_checkpoint.waystone_id = "arrival_waystone"
	_checkpoint.position = cp_vis.position if cp_vis != null else Vector3(cp_pos.x, _sample_height(cp_pos.x, cp_pos.y), cp_pos.y)
	_checkpoint.checkpoint_name = "Arrival Clearing Waystone"
	_checkpoint.respawn_position = respawn_position
	_checkpoint.waystone_light = cp_light
	_checkpoint.add_child(_make_interact_sphere(2.2, 1.0))
	_checkpoint.checkpoint_activated.connect(_on_checkpoint_activated)
	_checkpoint.waystone_fast_travel_menu_requested.connect(_on_waystone_map_requested)
	add_child(_checkpoint)

	# F. Northern Forgotten Shrine Waystone (unlockable fast-travel destination)
	var sw_pos := Vector2(4.6, -20.5)
	var sw_vis: Node3D = _place_prop(FOREST_DIR + "rune_stone.glb", "ShrineWaystoneModel", sw_pos, -35.0, 0.90, "convex")
	_weather_stone_materials(sw_vis)
	var sw_light := OmniLight3D.new()
	sw_light.name = "ShrineWaystoneLight"
	sw_light.light_color = Color("#46ece0")
	sw_light.light_energy = 1.0
	sw_light.omni_range = 5.5
	sw_light.position = Vector3(0.0, 1.3, 0.0)
	if sw_vis != null:
		sw_vis.add_child(sw_light)

	var sw_spawn := Vector3(3.0, _sample_height(3.0, -19.5) + 0.1, -19.5)
	_waystone_positions["shrine_waystone"] = sw_spawn
	_shrine_waystone = CheckpointInteractable.new()
	_shrine_waystone.name = "ShrineWaystone"
	_shrine_waystone.waystone_id = "shrine_waystone"
	_shrine_waystone.position = sw_vis.position if sw_vis != null else Vector3(sw_pos.x, _sample_height(sw_pos.x, sw_pos.y), sw_pos.y)
	_shrine_waystone.checkpoint_name = "Forgotten Shrine Waystone"
	_shrine_waystone.respawn_position = sw_spawn
	_shrine_waystone.waystone_light = sw_light
	_shrine_waystone.add_child(_make_interact_sphere(2.2, 1.0))
	_shrine_waystone.checkpoint_activated.connect(_on_checkpoint_activated)
	_shrine_waystone.waystone_fast_travel_menu_requested.connect(_on_waystone_map_requested)
	add_child(_shrine_waystone)

	# G. Phase 8 Dungeon Entrance: The Hollowlight Sanctum (Ancient Ruins terrace)
	var d_pos := Vector2(-9.5, -24.5)
	_place_prop(HAND_PAINTED_DIR + "Ruin_Arch_Intact.glb", "HollowlightEntranceArch", d_pos, 18.0, 1.55, "convex")
	var d_portal := DungeonPortalInteractable.new()
	d_portal.name = "HollowlightDungeonPortal"
	d_portal.target_scene_path = "res://scenes/dungeons/hollowlight_sanctum.tscn"
	d_portal.destination_title = "The Hollowlight Sanctum"
	d_portal.portal_prompt = "Enter The Hollowlight Sanctum"
	d_portal.position = Vector3(d_pos.x, _sample_height(d_pos.x, d_pos.y), d_pos.y)
	d_portal.add_child(_make_interact_sphere(2.8, 1.2))
	add_child(d_portal)
	var d_light := OmniLight3D.new()
	d_light.light_color = Color("#46f4e4")
	d_light.light_energy = 1.65
	d_light.omni_range = 7.5
	d_light.position = d_portal.position + Vector3(0.0, 1.8, 0.0)
	add_child(d_light)


func _build_navigation_and_encounter() -> void:
	# Region-wide NavigationMesh covering Forest of Clearing, Watchpost, Ancient Ruins & Corrupted Boss Sanctum
	var nav_region := NavigationRegion3D.new()
	nav_region.name = "WatchpostNavRegion"
	var nav_mesh := NavigationMesh.new()
	var y_wp: float = _sample_height(8.0, -6.0)
	nav_mesh.vertices = PackedVector3Array([
		Vector3(-28.0, y_wp, -35.0),
		Vector3(36.0, y_wp, -35.0),
		Vector3(36.0, y_wp, 24.0),
		Vector3(-28.0, y_wp, 24.0),
	])
	nav_mesh.add_polygon(PackedInt32Array([0, 1, 2]))
	nav_mesh.add_polygon(PackedInt32Array([0, 2, 3]))
	nav_region.navigation_mesh = nav_mesh
	add_child(nav_region)

	var scout_scene: PackedScene = load(SCOUT_SCENE_PATH) as PackedScene
	if scout_scene == null:
		push_warning("VerdantReach: missing Forest Scout scene %s" % SCOUT_SCENE_PATH)
		return
	_scout = scout_scene.instantiate() as EnemyBase
	_scout.name = "WatchpostForestScout"
	_scout.position = Vector3(16.0, _sample_height(16.0, -2.0) + 0.08, -2.0)
	_scout.patrol_waypoints = [
		Vector3(14.0, _sample_height(14.0, -6.0), -6.0),
		Vector3(20.0, _sample_height(20.0, -2.0), -2.0),
		Vector3(14.0, _sample_height(14.0, 4.0), 4.0),
	]
	add_child(_scout)
	_scout.apply_profile(EnemyProfileData.create_preset("forest_scout", EnemyProfileData.TIER_STANDARD))

	# Phase 6+7+11 Integrated Monster Encounters (Azure Slime, Goblin Skirmisher, Stone Sentinel, Raider Camp, Boss)
	_extra_enemies.clear()
	var slime_brook: EnemyBase = _spawn_world_enemy(SLIME_SCENE_PATH, "BrookAzureSlime", Vector2(-9.5, 4.5), [
		Vector2(-10.5, 2.5), Vector2(-8.0, 6.0)
	])
	if slime_brook != null:
		slime_brook.apply_profile(EnemyProfileData.create_preset("blue_slime", EnemyProfileData.TIER_STANDARD))

	var sentinel: EnemyBase = _spawn_world_enemy(SENTINEL_SCENE_PATH, "ShrineStoneSentinel", Vector2(-6.5, -15.0), [
		Vector2(-8.0, -14.0), Vector2(-5.0, -16.5)
	])
	if sentinel != null:
		sentinel.apply_profile(EnemyProfileData.create_preset("stone_sentinel", EnemyProfileData.TIER_VETERAN))

	# Phase 11 Playable Enemy Camp: Sunleaf Raider Camp (coordinated group alert, unique captain, persistent clear)
	_raider_camp = EnemyCampController.new()
	_raider_camp.name = "SunleafRaiderCamp"
	_raider_camp.camp_id = "camp_sunleaf_raiders"
	_raider_camp.camp_name = "Sunleaf Raider Camp"
	_raider_camp.position = Vector3(-18.5, _sample_height(-18.5, -2.5), -2.5)
	_raider_camp.territory_radius = 16.0
	_raider_camp.group_alert_radius = 14.0
	add_child(_raider_camp)
	if not _raider_camp.is_cleared():
		var hollow_goblin: EnemyBase = _spawn_world_enemy(GOBLIN_SCENE_PATH, "HollowGoblinSkirmisher", Vector2(-19.0, -3.0), [
			Vector2(-21.0, -5.0), Vector2(-17.5, -1.0)
		])
		if hollow_goblin != null:
			hollow_goblin.apply_profile(EnemyProfileData.create_preset("goblin_skirmisher", EnemyProfileData.TIER_STANDARD))
			_raider_camp.register_enemy(hollow_goblin)

		var store: Node = get_tree().root.get_node_or_null("CharacterStore")
		var captain_defeated: bool = store != null and store.has_method("is_unique_enemy_defeated") and bool(store.call("is_unique_enemy_defeated", "unique_sunleaf_raider_captain"))
		if not captain_defeated:
			var captain: EnemyBase = _spawn_world_enemy(GOBLIN_SCENE_PATH, "SunleafRaiderCaptain", Vector2(-16.5, -4.0), [
				Vector2(-16.5, -4.0), Vector2(-18.5, -1.5)
			])
			if captain != null:
				captain.enemy_name = "Sunleaf Raider Captain"
				captain.region_name = "Sunleaf Raider Camp"
				captain.apply_profile(EnemyProfileData.create_preset("goblin_skirmisher", EnemyProfileData.TIER_VETERAN, "unique_sunleaf_raider_captain"))
				_raider_camp.register_enemy(captain)

		var camp_slime: EnemyBase = _spawn_world_enemy(SLIME_SCENE_PATH, "CampAzureSlime", Vector2(-20.5, -1.0), [
			Vector2(-20.5, -1.0), Vector2(-18.0, -3.5)
		])
		if camp_slime != null:
			camp_slime.apply_profile(EnemyProfileData.create_preset("blue_slime", EnemyProfileData.TIER_STANDARD))
			_raider_camp.register_enemy(camp_slime)

	# Boss Approach Vanguard guarding the crystal arch into the Corrupted Boss Sanctum
	var vanguard: EnemyBase = _spawn_world_enemy(GOBLIN_SCENE_PATH, "ApproachGoblinVanguard", Vector2(12.5, -14.5), [
		Vector2(10.5, -13.0), Vector2(14.0, -16.0)
	])
	if vanguard != null:
		vanguard.enemy_name = "Ashen Vanguard"
		vanguard.region_name = "Boss Approach"
		vanguard.apply_profile(EnemyProfileData.create_preset("goblin_skirmisher", EnemyProfileData.TIER_VETERAN))

	# Dedicated Corrupted Boss Sanctum (North-East Arena at 24.0, -23.0 — separated from forest paths)
	var boss_inst: EnemyBase = _spawn_world_enemy(BOSS_SCENE_PATH, "SanctumInfernalDemonLord", Vector2(24.0, -23.0), [
		Vector2(22.0, -21.5), Vector2(26.0, -24.5)
	])
	if boss_inst is InfernalDemonLordBoss:
		_boss = boss_inst as InfernalDemonLordBoss


func _spawn_world_enemy(scene_path: String, node_name: String, xz: Vector2, patrol_xz: Array) -> EnemyBase:
	if not ResourceLoader.exists(scene_path):
		return null
	var ps: PackedScene = load(scene_path) as PackedScene
	if ps == null:
		return null
	var e: EnemyBase = ps.instantiate() as EnemyBase
	if e == null:
		return null
	e.name = node_name
	e.position = Vector3(xz.x, _sample_height(xz.x, xz.y) + 0.08, xz.y)
	var pts: Array[Vector3] = []
	for p in patrol_xz:
		var v2: Vector2 = p as Vector2
		pts.append(Vector3(v2.x, _sample_height(v2.x, v2.y), v2.y))
	e.patrol_waypoints = pts
	add_child(e)
	_extra_enemies.append(e)
	return e


func _spawn_player_and_hud() -> void:
	var player_scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	if player_scene == null:
		push_error("VerdantReach: failed to load %s" % PLAYER_SCENE_PATH)
		return
	_player = player_scene.instantiate() as PlayerController
	_player.name = "Player"
	_player.position = respawn_position
	add_child(_player)
	_player.initialize_world_camera(0.0)

	if _scout != null:
		_scout.set_target(_player)
		_player.exclude_camera_collider(_scout.get_rid())
	for extra_e in _extra_enemies:
		if extra_e != null and is_instance_valid(extra_e):
			extra_e.set_target(_player)
			_player.exclude_camera_collider(extra_e.get_rid())

	if _player.get_combat_controller() != null and _player.get_combat_controller().health != null:
		_player.get_combat_controller().health.died.connect(_on_player_died)

	_mobile_controls = MobileControls.new()
	_mobile_controls.name = "MobileControls"
	add_child(_mobile_controls)
	_mobile_controls.bind_player(_player)

	_combat_hud = CombatHUD.new()
	_combat_hud.name = "CombatHUD"
	add_child(_combat_hud)
	_combat_hud.bind_actors(_player, _scout, null)
	_combat_hud.show_region_banner("THE VERDANT REACH", "Forgotten Frontier of the Ancients")
	if _combat_hud.get_adventure_menu() != null:
		_combat_hud.get_adventure_menu().fast_travel_requested.connect(fast_travel_to_waystone)
	if _scout != null and not _scout.defeated.is_connected(_on_watchpost_scout_defeated):
		_scout.defeated.connect(_on_watchpost_scout_defeated)
	for extra_e in _extra_enemies:
		if extra_e != null and is_instance_valid(extra_e):
			extra_e.engaged_changed.connect(func(engaged: bool) -> void:
				if engaged and _combat_hud != null and is_instance_valid(extra_e):
					_combat_hud.set_active_target(extra_e)
			)
	if _boss != null and is_instance_valid(_boss):
		_boss.boss_intro_started.connect(func(_bname: String, _btitle: String) -> void:
			if _combat_hud != null:
				_combat_hud.set_active_target(_boss)
			if _player != null and is_instance_valid(_player):
				_player.request_camera_effect(3.5, 0.85, 1.45)
		)

	_combat_feedback = CombatFeedback.new()
	_combat_feedback.name = "CombatFeedback"
	add_child(_combat_feedback)
	_combat_feedback.bind_player(_player)
	if _scout != null:
		_combat_feedback.bind_enemy(_scout)
	for extra_e in _extra_enemies:
		if extra_e != null and is_instance_valid(extra_e):
			_combat_feedback.bind_enemy(extra_e)

	_spawn_stylized_world_vfx()

	_sfx_bank = CombatSFXBank.new()
	_sfx_bank.name = "CombatSFXBank"
	add_child(_sfx_bank)
	_sfx_bank.bind_feedback(_combat_feedback, _player.get_ability_controller())


func _on_lore_requested(title: String, body: String) -> void:
	if _exploration != null:
		_exploration.record_lore_entry("lore_" + title.to_snake_case(), title, body)
	if _combat_hud != null:
		_combat_hud.show_lore_panel(title, body)


func _setup_exploration_and_wildlife() -> void:
	_exploration = ExplorationManager.new()
	_exploration.name = "ExplorationManager"
	add_child(_exploration)
	_exploration.setup(_player, _sun, _world_env)
	_exploration.landmark_discovered.connect(_on_landmark_discovered)
	_exploration.hidden_location_found.connect(_on_hidden_location_found)
	_exploration.region_entered.connect(_on_region_entered)
	_exploration.exploration_milestone_reached.connect(_on_exploration_milestone)

	_wildlife = AmbientWildlifeController.new()
	_wildlife.name = "AmbientWildlifeController"
	add_child(_wildlife)
	_wildlife.setup(_player, Callable(self, "_sample_height"))

	_setup_quests_and_npcs()


func _setup_quests_and_npcs() -> void:
	_time_manager = WorldTimeManager.new()
	_time_manager.name = "WorldTimeManager"
	add_child(_time_manager)
	_time_manager.bind_sun(_sun)

	_quest_manager = QuestManager.new()
	_quest_manager.name = "QuestManager"
	add_child(_quest_manager)

	_dialogue_manager = DialogueManager.new()
	_dialogue_manager.name = "DialogueManager"
	add_child(_dialogue_manager)
	_dialogue_manager.setup(_quest_manager, _time_manager)

	_quest_manager.quest_discovered.connect(func(_qid: String, def: QuestDefinition) -> void:
		if _combat_hud != null:
			_combat_hud.show_discovery_banner("HIDDEN QUEST DISCOVERED", def.title, Color("#b07cff"), 3.6)
		_refresh_exploration_quest()
	)
	_quest_manager.quest_completed.connect(func(_qid: String, def: QuestDefinition, rew: Dictionary) -> void:
		if _combat_hud != null:
			_combat_hud.show_discovery_banner("QUEST COMPLETED: %s" % def.title.to_upper(), "+%d EXP" % int(rew.get("exp", 0)), Color("#46ece0"), 3.6)
		_refresh_exploration_quest()
	)
	_quest_manager.objective_updated.connect(func(_qid: String, _oid: String, _c: int, _r: int) -> void:
		_refresh_exploration_quest()
	)

	if _exploration != null:
		_exploration.landmark_discovered.connect(func(lid: String, _d: Dictionary) -> void: _quest_manager.notify_event("discover_landmark", lid, 1))
		_exploration.hidden_location_found.connect(func(lid: String, _d: Dictionary) -> void: _quest_manager.notify_event("discover_landmark", lid, 1))
		_exploration.lore_discovered.connect(func(lid: String, _t: String, _b: String) -> void: _quest_manager.notify_event("lore_discovered", lid, 1))

	# Friendly NPCs in Sunfall Hamlet (properly spaced away from buildings/stalls/well)
	NPCDestinationReservationManager.clear_all()
	var npc_root := Node3D.new()
	npc_root.name = "SunfallHamletNPCs"
	add_child(npc_root)

	_elder_rowan = QuestNPC.new()
	_elder_rowan.name = "ElderRowanNPC"
	_elder_rowan.npc_id = "elder_rowan"
	_elder_rowan.npc_name = "Elder Rowan"
	_elder_rowan.cloak_color = Color("#2f5a4f")
	_elder_rowan.model_path = "res://assets/npcs/rigged/old-wizard-with-staff.glb"
	_elder_rowan.position = Vector3(-1.8, _sample_height(-1.8, 17.6), 17.6)
	_elder_rowan.npc_talked.connect(_on_npc_talked)
	npc_root.add_child(_elder_rowan)
	NPCDestinationReservationManager.reserve_position("elder_rowan", Vector2(-1.8, 17.6))

	_scout_mara = QuestNPC.new()
	_scout_mara.name = "ScoutMaraNPC"
	_scout_mara.npc_id = "scout_mara"
	_scout_mara.npc_name = "Scout Mara"
	_scout_mara.cloak_color = Color("#7a5534")
	_scout_mara.model_path = "res://assets/npcs/rigged/female-elf-warrior.glb"
	_scout_mara.can_escort = true
	_scout_mara.escort_destination = Vector3(0.0, _sample_height(0.0, -6.0), -6.0)
	_scout_mara.setup_escort_terrain(Callable(self, "_sample_height"))
	_scout_mara.position = Vector3(1.4, _sample_height(1.4, 15.8), 15.8)
	_scout_mara.npc_talked.connect(_on_npc_talked)
	_scout_mara.escort_reached_destination.connect(func(nid: String) -> void:
		if _quest_manager != null:
			_quest_manager.notify_event("escort_npc", nid, 1)
	)
	npc_root.add_child(_scout_mara)
	NPCDestinationReservationManager.reserve_position("scout_mara", Vector2(1.4, 15.8))

	# Spaced Sunfall Hamlet Village Population (Blacksmith at Workshop, Merchant at Market Stall, Farmer in Fields, Guard on Perimeter, Traveler, Villager, Healer at Cauldron)
	var living_profiles: Array[NPCProfileData] = [
		NPCProfileData.make_profile(
			"bram_blacksmith", "Bram the Blacksmith", "Blacksmith", "GRUMPY", Color("#5c3a2e"),
			Vector2(-7.8, 16.0), Vector2(-7.8, 14.4), Vector2(-4.8, 18.0),
			[
				{"start": 7, "end": 17, "state": "NPC_WORKING", "target": "work"},
				{"start": 17, "end": 20, "state": "NPC_SOCIALIZING", "target": "social"},
				{"start": 20, "end": 7, "state": "NPC_SLEEPING", "target": "home"},
			],
			[], 8, 18, "res://assets/npcs/rigged/medieval-blacksmith-character.glb", "BLACKSMITH"
		),
		NPCProfileData.make_profile(
			"talia_merchant", "Talia the Merchant", "Merchant", "MERCHANT", Color("#7d4e6d"),
			Vector2(5.2, 19.6), Vector2(4.5, 17.6), Vector2(3.6, 18.2),
			[
				{"start": 8, "end": 18, "state": "NPC_TRADING", "target": "work"},
				{"start": 18, "end": 21, "state": "NPC_SOCIALIZING", "target": "social"},
				{"start": 21, "end": 8, "state": "NPC_SLEEPING", "target": "home"},
			],
			[], 8, 18, "res://assets/npcs/rigged/medieval-merchant-character.glb", "MERCHANT",
			[
				{"id": "sunleaf_tonic", "name": "Sunleaf Tonic", "price": 15, "description": "Restores 45 HP on the trail."},
				{"id": "aether_draught", "name": "Aether Draught", "price": 25, "description": "Restores 40 Aether Energy."},
				{"id": "traveler_ration", "name": "Traveler Ration", "price": 10, "description": "Hearty provisions for long climbs."},
			]
		),
		NPCProfileData.make_profile(
			"corin_farmer", "Corin the Farmer", "Farmer", "FRIENDLY", Color("#4e6e3a"),
			Vector2(-9.8, 15.8), Vector2(-10.5, 10.2), Vector2(-4.2, 19.0),
			[
				{"start": 6, "end": 17, "state": "NPC_WORKING", "target": "work"},
				{"start": 17, "end": 20, "state": "NPC_SOCIALIZING", "target": "social"},
				{"start": 20, "end": 6, "state": "NPC_SLEEPING", "target": "home"},
			],
			[], 6, 18, "res://assets/npcs/rigged/medieval-peasant-farmer.glb", "FARMER"
		),
		NPCProfileData.make_profile(
			"warden_hal", "Warden Hal", "Guard", "BRAVE", Color("#3b4c6b"),
			Vector2(-1.8, 13.0), Vector2(-1.8, 13.0), Vector2(-1.0, 14.5),
			[
				{"start": 0, "end": 24, "state": "NPC_PATROLLING", "target": "work"},
			],
			[Vector2(-1.8, 13.0), Vector2(3.5, 14.5), Vector2(3.5, 22.0), Vector2(-4.5, 22.0)],
			0, 24, "res://assets/npcs/rigged/medieval-town-guard.glb", "GUARD"
		),
		NPCProfileData.make_profile(
			"vesper_traveler", "Vesper the Traveler", "Traveler", "CURIOUS", Color("#4b6e78"),
			Vector2(1.2, 21.2), Vector2(1.2, 21.2), Vector2(0.0, 19.5),
			[
				{"start": 6, "end": 19, "state": "NPC_TRAVELING", "target": "work"},
				{"start": 19, "end": 6, "state": "NPC_RESTING", "target": "social"},
			],
			[Vector2(1.2, 21.2), Vector2(-5.5, 14.5), Vector2(-10.5, 4.0), Vector2(0.5, 19.0)],
			6, 19, "res://assets/npcs/rigged/jungle-explorer.glb", "TRAVELER"
		),
		NPCProfileData.make_profile(
			"maren_villager", "Maren the Villager", "Villager", "FRIENDLY", Color("#6b5c4d"),
			Vector2(2.6, 20.4), Vector2(2.2, 18.6), Vector2(1.0, 18.2),
			[
				{"start": 7, "end": 18, "state": "NPC_IDLE", "target": "work"},
				{"start": 18, "end": 21, "state": "NPC_SOCIALIZING", "target": "social"},
				{"start": 21, "end": 7, "state": "NPC_SLEEPING", "target": "home"},
			],
			[], 7, 21, "res://assets/npcs/rigged/medieval-peasant-woman.glb", "VILLAGER"
		),
		NPCProfileData.make_profile(
			"lyris_healer", "Lyris the Healer", "Healer", "FRIENDLY", Color("#4a7c6f"),
			Vector2(-4.8, 20.6), Vector2(-4.8, 20.6), Vector2(-3.2, 19.6),
			[
				{"start": 6, "end": 20, "state": "NPC_IDLE", "target": "work"},
				{"start": 20, "end": 6, "state": "NPC_RESTING", "target": "home"},
			],
			[], 6, 20, "res://assets/npcs/rigged/anime-healer-girl.glb", "HEALER"
		),
	]

	for p in living_profiles:
		var v := QuestNPC.new()
		v.name = p.npc_id
		v.profile = p
		var raw_xz: Vector2 = p.work_pos if p.occupation != "Traveler" else p.home_pos
		var spawn_xz: Vector2 = NPCDestinationReservationManager.reserve_position(p.npc_id, raw_xz)
		v.position = Vector3(spawn_xz.x, _sample_height(spawn_xz.x, spawn_xz.y), spawn_xz.y)
		v.npc_talked.connect(_on_npc_talked)
		npc_root.add_child(v)
		v.bind_living_world(_time_manager, _player, Callable(self, "_sample_height"))
		_living_npcs.append(v)

	# === ROYAL CASTLE RESIDENTS (Queen Seraphina, King Aldric, Royal Guards) ===
	var castle_zones: Dictionary = _royal_castle.get_royal_zones() if _royal_castle != null else {}
	var castle_center: Vector2 = _royal_castle.get_castle_center_xz() if _royal_castle != null else Vector2(2.0, 32.5)
	var throne_xz: Vector2 = castle_zones.get(QueenResidenceController.ZONE_THRONE_ROOM, Vector2(2.0, 34.7)) as Vector2

	var queen_profile: NPCProfileData = NPCProfileData.make_profile(
		"lady_seraphina", "Queen Seraphina", "Queen", "CURIOUS", Color("#6f3b5b"),
		castle_zones.get(QueenResidenceController.ZONE_PRIVATE_CHAMBER, Vector2(-4.0, 34.9)) as Vector2,
		throne_xz,
		castle_zones.get(QueenResidenceController.ZONE_AUDIENCE_CHAMBER, Vector2(2.0, 30.9)) as Vector2,
		[{"start": 0, "end": 24, "state": "NPC_IDLE", "target": "work"}],
		[], 6, 22, "res://assets/npcs/rigged/fantasy-queen-character.glb", "QUEEN"
	)
	var castle_y: float = _royal_castle.get_floor_y() if _royal_castle != null else _sample_height(throne_xz.x, throne_xz.y)
	var castle_height_cb := Callable(self, "_sample_castle_or_terrain_height")
	var queen_npc := QuestNPC.new()
	queen_npc.name = "lady_seraphina"
	queen_npc.profile = queen_profile
	queen_npc.residence_locked = true
	queen_npc.wander_radius = 0.0
	queen_npc.position = Vector3(throne_xz.x, castle_y, throne_xz.y)
	queen_npc.npc_talked.connect(_on_npc_talked)
	npc_root.add_child(queen_npc)
	queen_npc.bind_living_world(_time_manager, _player, castle_height_cb)
	_living_npcs.append(queen_npc)

	_queen_residence = QueenResidenceController.new()
	_queen_residence.name = "QueenResidenceController"
	add_child(_queen_residence)
	_queen_residence.setup(queen_npc, _time_manager, castle_center, castle_zones, RoyalCastleBuilder.CASTLE_RADIUS)

	# King Aldric in the Royal Throne Room beside Queen Seraphina
	var king_xz: Vector2 = throne_xz + Vector2(1.9, 0.0)
	var king_profile: NPCProfileData = NPCProfileData.make_profile(
		"king_aldric", "King Aldric", "King", "BRAVE", Color("#7c2f3e"),
		king_xz, king_xz, throne_xz,
		[{"start": 0, "end": 24, "state": "NPC_IDLE", "target": "work"}],
		[], 6, 22, "res://assets/npcs/rigged/king-in-royal-robes.glb", "KING"
	)
	var king_npc := QuestNPC.new()
	king_npc.name = "king_aldric"
	king_npc.profile = king_profile
	king_npc.residence_locked = true
	king_npc.wander_radius = 0.0
	king_npc.position = Vector3(king_xz.x, castle_y, king_xz.y)
	king_npc.npc_talked.connect(_on_npc_talked)
	npc_root.add_child(king_npc)
	king_npc.bind_living_world(_time_manager, _player, castle_height_cb)
	_living_npcs.append(king_npc)

	# Two Royal Guards stationed at the Royal Castle Entrance & Throne Hall (using animated LastWizard SK_Knight!)
	_royal_guards.clear()
	var rg_specs: Array[Dictionary] = [
		{
			"id": "royal_guard_west", "name": "Royal Guard Thorne",
			"model": "res://assets/characters/knights/SK_Knight_Animated.glb",
			"scale": 0.52,
			"pos": castle_center + Vector2(-2.2, -5.0),
			"patrol": [castle_center + Vector2(-2.2, -5.0), castle_center + Vector2(-2.2, -0.5)],
		},
		{
			"id": "royal_guard_east", "name": "Royal Guard Kael",
			"model": "res://assets/characters/knights/SK_Knight_Animated.glb",
			"scale": 0.52,
			"pos": castle_center + Vector2(2.2, -5.0),
			"patrol": [castle_center + Vector2(2.2, -5.0), castle_center + Vector2(2.2, -0.5)],
		},
	]
	for spec in rg_specs:
		var rpos: Vector2 = spec["pos"] as Vector2
		var rpat: Array[Vector2] = []
		for pt in (spec["patrol"] as Array):
			rpat.append(pt as Vector2)
		var rg_prof: NPCProfileData = NPCProfileData.make_profile(
			String(spec["id"]), String(spec["name"]), "ROYAL_GUARD", "BRAVE", Color("#2a4a5e"),
			rpos, rpos, rpos,
			[{"start": 0, "end": 24, "state": "NPC_PATROLLING", "target": "work"}],
			rpat, 0, 24, String(spec["model"]), "ROYAL_GUARD"
		)
		rg_prof.model_scale = float(spec.get("scale", 1.0))
		var rg_npc := QuestNPC.new()
		rg_npc.name = rg_prof.npc_id
		rg_npc.profile = rg_prof
		rg_npc.position = Vector3(rpos.x, castle_y, rpos.y)
		rg_npc.npc_talked.connect(_on_npc_talked)
		npc_root.add_child(rg_npc)
		rg_npc.bind_living_world(_time_manager, _player, castle_height_cb)
		_living_npcs.append(rg_npc)

		var rg_ctrl := RoyalGuardController.new()
		rg_ctrl.name = rg_prof.npc_id + "_Controller"
		add_child(rg_ctrl)
		rg_ctrl.setup(rg_npc, castle_center, RoyalCastleBuilder.CASTLE_RADIUS + 1.5)
		_royal_guards.append(rg_ctrl)


func _sample_castle_or_terrain_height(x: float, z: float) -> float:
	if _royal_castle != null:
		var c: Vector2 = _royal_castle.get_castle_center_xz()
		if absf(x - c.x) <= 9.2 and z >= c.y - 17.6 and z <= c.y + 7.2:
			return _royal_castle.get_floor_y()
	return _sample_height(x, z)


func get_royal_castle() -> RoyalCastleBuilder:
	return _royal_castle


func get_queen_residence_controller() -> QueenResidenceController:
	return _queen_residence


func get_royal_guard_controllers() -> Array[RoyalGuardController]:
	return _royal_guards


func get_world_time_manager() -> WorldTimeManager:
	return _time_manager


func get_living_npcs() -> Array[QuestNPC]:
	return _living_npcs


func get_quest_manager() -> QuestManager:
	return _quest_manager


func get_dialogue_manager() -> DialogueManager:
	return _dialogue_manager


func _on_npc_talked(npc_id: String, npc_name: String) -> void:
	if _dialogue_manager == null:
		return
	var payload: Dictionary = _dialogue_manager.start_npc_dialogue(npc_id, npc_name)
	if _combat_hud != null:
		_combat_hud.show_dialogue_panel(
			str(payload.get("speaker", npc_name)),
			str(payload.get("text", "")),
			payload.get("choices", []) as Array,
			func(choice_id: String) -> void:
				var msg: String = _dialogue_manager.select_choice(choice_id)
				if choice_id == "start_escort_mara" or choice_id == "retry_escort_mara":
					if _scout_mara != null and _player != null:
						_scout_mara.start_escort(_player)
				elif choice_id.begins_with("buy_"):
					var item_id: String = choice_id.substr(4)
					for v in _living_npcs:
						if v.npc_id == "talia_merchant":
							var res: Dictionary = v.purchase_shop_item(item_id)
							msg = "Purchased %s! (%d Gold left)" % [item_id.replace("_", " ").capitalize(), int(res.get("remaining_gold", 0))] if bool(res.get("ok", false)) else "Cannot purchase (%s)" % str(res.get("reason", "unavailable"))
							break
				elif choice_id == "heal_blessing":
					if _player != null and _player.get_combat_controller() != null and _player.get_combat_controller().health != null:
						_player.get_combat_controller().health.reset_full()
						msg = "Lyris restored your health completely!"
				if not msg.is_empty() and _combat_hud != null:
					_combat_hud.show_notification(msg, 2.8)
		)


func get_exploration_manager() -> ExplorationManager:
	return _exploration


func get_wildlife_controller() -> AmbientWildlifeController:
	return _wildlife


func get_treasure_chests() -> Array[TreasureChestInteractable]:
	return _treasure_chests


func _on_landmark_discovered(_loc_id: String, data: Dictionary) -> void:
	if _combat_hud != null:
		_combat_hud.show_discovery_banner(
			"DISCOVERED: %s" % str(data.get("name", "")).to_upper(),
			str(data.get("desc", "")),
			Color("#f6dc90"),
			3.4
		)


func _on_hidden_location_found(_loc_id: String, data: Dictionary) -> void:
	if _combat_hud != null:
		_combat_hud.show_discovery_banner(
			"SECRET FOUND: %s" % str(data.get("name", "")).to_upper(),
			str(data.get("desc", "")),
			Color("#66f2e8"),
			3.8
		)


func _on_region_entered(_region_id: String, data: Dictionary) -> void:
	if _combat_hud != null:
		_combat_hud.show_discovery_banner(
			str(data.get("name", "")).to_upper(),
			str(data.get("subtitle", "")),
			data.get("accent", Color("#f6dc90")) as Color,
			3.2
		)


func _on_exploration_milestone(_milestone_id: String, disc_count: int, total_count: int) -> void:
	if _combat_hud != null:
		_combat_hud.show_notification("EXPLORATION MILESTONE REACHED (%d/%d DISCOVERED)!" % [disc_count, total_count], 3.2)


func _on_treasure_chest_opened(chest_id: String, reward: Dictionary) -> void:
	if _exploration != null:
		_exploration.notify_treasure_collected(chest_id, reward)
	if _quest_manager != null:
		_quest_manager.notify_event("collect_item", chest_id, 1)
	if _combat_hud != null:
		_combat_hud.show_discovery_banner(
			"TREASURE FOUND: %s" % str(reward.get("name", "")).to_upper(),
			"+%d EXP · Added to Inventory" % int(reward.get("exp", 0)),
			Color("#ffd56b"),
			3.2
		)


func _on_shrine_activated() -> void:
	shrine_activated = true
	if _quest_manager != null:
		_quest_manager.notify_event("activate_mechanism", "shrine_seal", 1)
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.set_world_flag("shrine_activated", true)
		store.discover_location("forgotten_shrine")
	if _ancient_gate != null:
		_ancient_gate.unlock_and_open()
	if _combat_hud != null:
		_combat_hud.show_notification("SHRINE SEAL AWAKENED — ANCIENT GATE UNSEALED!", 3.2)
	if _combat_feedback != null and _shrine_seal != null:
		_combat_feedback.sfx_hit_heavy.emit(_shrine_seal.global_position)
	_refresh_exploration_quest()


func _on_gate_opened() -> void:
	gate_opened = true
	if _combat_hud != null:
		_combat_hud.show_notification("SANCTUM OVERLOOK ACCESSIBLE", 2.4)


func _on_relic_collected(relic_id: StringName, relic_name: String) -> void:
	if not collected_relics.has(relic_id):
		collected_relics.append(relic_id)
	if _quest_manager != null:
		_quest_manager.notify_event("collect_item", String(relic_id), 1)
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.set_world_flag("relic_collected", true)
		store.discover_location("mossy_hollow")
		store.add_relic_to_active_inventory(
			String(relic_id),
			relic_name,
			"An ancient gilded relic recovered from the Mossy Hollow of the Verdant Reach."
		)
	if _combat_hud != null:
		_combat_hud.show_notification("RELIC DISCOVERED: %s" % relic_name.to_upper(), 3.0)
	if _combat_feedback != null and _relic_pickup != null:
		_combat_feedback.sfx_block.emit(_relic_pickup.global_position)
	_refresh_exploration_quest()


func _on_checkpoint_activated(cp_name: String, pos: Vector3, waystone_id: String, newly_unlocked: bool) -> void:
	respawn_position = pos
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		if waystone_id == "shrine_waystone":
			store.discover_location("forgotten_shrine")
		else:
			store.discover_location("arrival_clearing")
	if _combat_hud != null:
		var prefix: String = "WAYSTONE UNLOCKED: " if newly_unlocked else "WAYSTONE RESTORED: "
		_combat_hud.show_notification(prefix + cp_name, 2.4)
	if _combat_feedback != null and _combat_feedback.get_vfx_hub() != null:
		_combat_feedback.get_vfx_hub().spawn_kroma(ElyndraVFXHub.KROMA_HEALING_WAVE, self, pos, 1.0, Color(0.40, 0.96, 0.84))


func _spawn_stylized_world_vfx() -> void:
	if _combat_feedback == null or _combat_feedback.get_vfx_hub() == null:
		return
	var hub: ElyndraVFXHub = _combat_feedback.get_vfx_hub()
	# Glyphlux Holy Magic Circles under Waystones (floor-aligned)
	if _checkpoint != null:
		hub.spawn_glyphlux_circle(ElyndraVFXHub.GLYPHLUX_HOLY, self, _checkpoint.global_position, 1.25)
	if _shrine_waystone != null:
		hub.spawn_glyphlux_circle(ElyndraVFXHub.GLYPHLUX_HOLY, self, _shrine_waystone.global_position, 1.25)
	# Glyphlux Dark Summon Circle in the Infernal Demon Lord boss sanctum
	if _boss != null:
		hub.spawn_glyphlux_circle(ElyndraVFXHub.GLYPHLUX_DARK, self, _boss.global_position, 2.2)
	# KromaFX3D stylized ambient world accents (mobile-safe low count)
	var camp_pos := Vector3(4.2, _sample_height(4.2, 20.0) + 0.05, 20.0)
	hub.spawn_ambient_kroma(ElyndraVFXHub.KROMA_CAMPFIRE, self, camp_pos, 0.72)
	hub.spawn_ambient_kroma(ElyndraVFXHub.KROMA_SMOKE_PLUME, self, camp_pos + Vector3(0.0, 0.45, 0.0), 0.55)
	var brook_pos := Vector3(_brook_center_x(2.0), WATER_LEVEL + 0.05, 2.0)
	hub.spawn_ambient_kroma(ElyndraVFXHub.KROMA_WATER_SPLASH, self, brook_pos, 0.65)
	var seal_pos := Vector3(0.0, _sample_height(0.0, -22.0) + 0.05, -22.0)
	hub.spawn_ambient_kroma(ElyndraVFXHub.KROMA_GREEN_AURA, self, seal_pos, 0.85)
	var updraft_pos := Vector3(-16.2, _sample_height(-16.2, 9.8) + 0.2, 9.8)
	hub.spawn_ambient_kroma(ElyndraVFXHub.KROMA_TORNADO, self, updraft_pos, 0.50)


func _on_waystone_map_requested(_waystone_id: String) -> void:
	if _combat_hud != null:
		_combat_hud.open_adventure_menu("Map")


func can_fast_travel() -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var combat: PlayerCombatController = _player.get_combat_controller()
	if combat != null and combat.health != null and combat.health.is_dead:
		return false
	if _boss != null and is_instance_valid(_boss) and not _boss.is_defeated() and _boss.is_engaged():
		return false
	if _scout != null and is_instance_valid(_scout) and not _scout.is_defeated() and _scout.is_engaged():
		return false
	return true


func fast_travel_to_waystone(waystone_id: String) -> bool:
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null and not store.is_waystone_unlocked(waystone_id):
		return false
	if not can_fast_travel():
		if _combat_hud != null:
			_combat_hud.show_notification("CANNOT FAST TRAVEL WHILE IN COMBAT", 2.2)
		return false
	if not _waystone_positions.has(waystone_id) or _player == null or not is_instance_valid(_player):
		return false
	var dest: Vector3 = _waystone_positions[waystone_id] as Vector3
	_player.global_position = dest
	_player.velocity = Vector3.ZERO
	respawn_position = dest
	if _combat_hud != null:
		var label: String = "Forgotten Shrine" if waystone_id == "shrine_waystone" else "Arrival Clearing"
		_combat_hud.show_notification("FAST TRAVELED TO %s" % label.to_upper(), 2.4)
	return true


func _on_watchpost_scout_defeated(_enemy: EnemyBase) -> void:
	if _quest_manager != null:
		_quest_manager.notify_event("defeat_enemy", "forest_scout", 1)
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.set_world_flag("scout_defeated", true)
		store.discover_location("sunken_watchpost")


func _check_zone_discovery() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store == null:
		return
	var p2 := Vector2(_player.global_position.x, _player.global_position.z)
	for loc_id in CharacterProfileStore.VERDANT_LOCATIONS.keys():
		var info: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS[loc_id] as Dictionary
		var lpos: Vector2 = info.get("pos", Vector2.ZERO) as Vector2
		if p2.distance_to(lpos) <= 9.5:
			if store.discover_location(String(loc_id)) and _combat_hud != null:
				_combat_hud.show_notification("DISCOVERED: %s" % str(info.get("name", "")).to_upper(), 2.6)


func _on_player_died() -> void:
	if _combat_hud != null:
		_combat_hud.show_notification("RETURNING TO ARRIVAL WAYSTONE...", 2.2)
	var timer: SceneTreeTimer = get_tree().create_timer(2.2)
	timer.timeout.connect(_respawn_player_at_checkpoint)


func _respawn_player_at_checkpoint() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_player.global_position = respawn_position
	_player.velocity = Vector3.ZERO
	_player.initialize_world_camera(0.0)
	var combat: PlayerCombatController = _player.get_combat_controller()
	if combat != null and combat.health != null:
		combat.health.reset_full()
	if _player.get_animation_controller() != null:
		_player.get_animation_controller().reset_from_death()
	_player.reset_camera_effects()
	if _combat_hud != null:
		_combat_hud.show_notification("RESTORED AT ARRIVAL WAYSTONE", 2.2)


func _weather_stone_materials(node: Node) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var src: Material = mi.get_active_material(s)
				if src is StandardMaterial3D:
					var sm: StandardMaterial3D = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					if not sm.emission_enabled and sm.metallic < 0.35:
						sm.albedo_texture = _noise_tex
						sm.uv1_scale = Vector3(2.2, 2.2, 2.2)
						sm.albedo_color = sm.albedo_color.lerp(Color(0.56, 0.54, 0.48), 0.45)
						sm.roughness = maxf(sm.roughness, 0.88)
					mi.set_surface_override_material(s, sm)
	for child in node.get_children():
		_weather_stone_materials(child)


func _refresh_exploration_quest() -> void:
	if _combat_hud == null:
		return
	var seal_line: String = "• Awaken Shrine Seal (1/1) ✓" if shrine_activated else "• Awaken Shrine Seal (0/1)"
	var relic_line: String = "• Find Hidden Relic (1/1) ✓" if collected_relics.size() > 0 else "• Find Hidden Relic (0/1)"
	_combat_hud.set_quest_text("%s\n%s" % [seal_line, relic_line])
