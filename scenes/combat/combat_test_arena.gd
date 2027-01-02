extends Node3D

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const SCOUT_SCENE_PATH := "res://scenes/enemies/forest_scout.tscn"

var player: PlayerController
var scout: EnemyBase
var dummy: TrainingDummy
var mobile_hud: MobileControls
var combat_hud: CombatHUD
var combat_feedback: CombatFeedback


func _ready() -> void:
	_build_environment()
	_build_arena_geometry()
	_spawn_actors_and_hud()


func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2b7de9")
	sky_mat.sky_horizon_color = Color("#bfe9f5")
	sky_mat.ground_bottom_color = Color("#34592f")
	sky_mat.ground_horizon_color = Color("#a8d6cf")
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_ACES

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#fff3d6")
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	add_child(sun)


func _build_arena_geometry() -> void:
	# Arena Floor (36m x 36m)
	var floor_body := StaticBody3D.new()
	floor_body.name = "ArenaFloor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(36.0, 0.4, 36.0)
	floor_col.shape = floor_shape
	floor_col.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(floor_col)

	var floor_mesh_inst := MeshInstance3D.new()
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(36.0, 0.4, 36.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.28, 0.38, 0.24)
	floor_mat.roughness = 0.90
	floor_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	floor_mesh.material = floor_mat
	floor_mesh_inst.mesh = floor_mesh
	floor_mesh_inst.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(floor_mesh_inst)
	add_child(floor_body)

	# Cover pillars for LOS & wall-slide testing
	var pillar_positions: Array[Vector3] = [
		Vector3(-5.5, 1.5, -2.5),
		Vector3(5.5, 1.5, -2.5),
	]
	for i in range(pillar_positions.size()):
		var p_body := StaticBody3D.new()
		p_body.name = "StonePillar_%d" % i
		p_body.collision_layer = 1
		p_body.position = pillar_positions[i]
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.8, 3.0, 1.8)
		col.shape = box
		p_body.add_child(col)
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.8, 3.0, 1.8)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.46, 0.49, 0.47)
		mat.roughness = 0.85
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mesh.material = mat
		mi.mesh = mesh
		p_body.add_child(mi)
		add_child(p_body)

	# Low perimeter boundary walls
	var wall_defs: Array = [
		["Wall_N", Vector3(0.0, 1.0, -18.0), Vector3(36.0, 2.0, 0.6)],
		["Wall_S", Vector3(0.0, 1.0, 18.0), Vector3(36.0, 2.0, 0.6)],
		["Wall_W", Vector3(-18.0, 1.0, 0.0), Vector3(0.6, 2.0, 36.0)],
		["Wall_E", Vector3(18.0, 1.0, 0.0), Vector3(0.6, 2.0, 36.0)],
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
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.36, 0.40, 0.36)
		wmat.roughness = 0.90
		wm.material = wmat
		wmi.mesh = wm
		wb.add_child(wmi)
		add_child(wb)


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
