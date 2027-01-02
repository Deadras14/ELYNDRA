class_name RoyalCastleBuilder
extends Node3D

## Royal Castle of Elyndra — Full Medieval Architecture, Grand Courtyard & Throne Hall.
## Combines the supplied AN Castle Environment Vol.4 2m modular kit (upgraded with LastWizard
## PBR brick/flagstone normal & roughness textures), 4 Granite_Legion_Watchtower_III.glb
## corner towers with pitched tiled roofs, medieval-throne.glb, chateau-well.glb fountain,
## LastWizard interior props (SM_Fireplace, SM_Table, SM_Loot_Candlestick, SM_Loot_GoldChalice,
## SM_Loot_PhilosophersStone, SM_Container_Reliquary, SM_PoorRug, SM_Banner, SM_WallTorch),
## and live CastleFireVFX flames. Zero untextured flat-gray placeholder blocks.

const CASTLE_CENTER_XZ := Vector2(2.0, 32.5)
const CASTLE_RADIUS: float = 13.5

const AN_DIR := "res://assets/environment/castle/"
const RUINS_DIR := "res://assets/environment/ruins/"
const INT_DIR := "res://assets/environment/interiors/"
const PROPS_DIR := "res://assets/props/"
const BLD_DIR := "res://assets/environment/buildings/"

var _base_y: float = 0.0
var _zones: Dictionary = {}
var _cache: Dictionary = {}
var _mats: Dictionary = {}


func build_castle(height_sampler: Callable) -> Dictionary:
	name = "RoyalCastleOfElyndra"
	if height_sampler.is_valid():
		var max_h: float = float(height_sampler.call(CASTLE_CENTER_XZ.x, CASTLE_CENTER_XZ.y))
		for sx in [-9.0, -4.5, 0.0, 4.5, 9.0]:
			for sz in [-7.0, -3.5, 0.0, 3.5, 7.0]:
				var h: float = float(height_sampler.call(CASTLE_CENTER_XZ.x + sx, CASTLE_CENTER_XZ.y + sz))
				max_h = maxf(max_h, h)
		_base_y = max_h + 0.35
	else:
		_base_y = 0.0
	position = Vector3(CASTLE_CENTER_XZ.x, _base_y, CASTLE_CENTER_XZ.y)

	_zones = {
		QueenResidenceController.ZONE_THRONE_ROOM: CASTLE_CENTER_XZ + Vector2(0.0, 2.2),
		QueenResidenceController.ZONE_AUDIENCE_CHAMBER: CASTLE_CENTER_XZ + Vector2(0.0, -1.6),
		QueenResidenceController.ZONE_PRIVATE_CHAMBER: CASTLE_CENTER_XZ + Vector2(-6.0, 2.4),
		QueenResidenceController.ZONE_COUNCIL_CHAMBER: CASTLE_CENTER_XZ + Vector2(6.0, 2.2),
		QueenResidenceController.ZONE_ROYAL_GARDEN: CASTLE_CENTER_XZ + Vector2(6.0, -2.0),
		QueenResidenceController.ZONE_ROYAL_BALCONY: CASTLE_CENTER_XZ + Vector2(0.0, -5.0),
	}

	_init_shared_materials()
	_build_foundations_and_floors()
	_build_two_story_walls_and_battlements()
	_build_corner_watchtowers_and_roof()
	_build_grand_entrance_gatehouse()
	_build_throne_hall_and_interiors()
	_build_grand_royal_courtyard()
	_build_lighting_and_atmosphere()

	return _zones


func get_royal_zones() -> Dictionary:
	return _zones.duplicate(true)


func get_castle_center_xz() -> Vector2:
	return CASTLE_CENTER_XZ


func get_floor_y() -> float:
	return _base_y


func _init_shared_materials() -> void:
	# 1. Medieval Brick Stone (LastWizard PBR BaseColor + Normal) — Triplanar so zero stretching
	var wall_mat := StandardMaterial3D.new()
	var wall_bc: Texture2D = load(INT_DIR + "SM_Wall_Bricks_T_Wall_Bricks_Plain_BC.png") as Texture2D
	var wall_n: Texture2D = load(INT_DIR + "SM_Wall_Bricks_T_Wall_Bricks_Plain_N.png") as Texture2D
	if wall_bc != null:
		wall_mat.albedo_texture = wall_bc
	if wall_n != null:
		wall_mat.normal_enabled = true
		wall_mat.normal_texture = wall_n
		wall_mat.normal_scale = 0.85
	wall_mat.albedo_color = Color("#e3dac8")
	wall_mat.roughness = 0.86
	wall_mat.uv1_triplanar = true
	wall_mat.uv1_scale = Vector3(0.36, 0.36, 0.36)
	_mats["wall_stone"] = wall_mat

	# 2. Carved Ashlar Trim Stone (Foundation, Cornices, Battlements, Arch, Stairs, Dais)
	var trim_mat := StandardMaterial3D.new()
	var trim_bc: Texture2D = load("res://assets/models/ruins/mossback_ruins/textures/MR_Stone_Albedo.png") as Texture2D
	if trim_bc != null:
		trim_mat.albedo_texture = trim_bc
	if wall_n != null:
		trim_mat.normal_enabled = true
		trim_mat.normal_texture = wall_n
		trim_mat.normal_scale = 0.55
	trim_mat.albedo_color = Color("#cfc5b0")
	trim_mat.roughness = 0.80
	trim_mat.uv1_triplanar = true
	trim_mat.uv1_scale = Vector3(0.42, 0.42, 0.42)
	_mats["trim_stone"] = trim_mat

	# 3. Flagstone Floor PBR (LastWizard Rock Floor BaseColor + Normal)
	var floor_mat := StandardMaterial3D.new()
	var fl_bc: Texture2D = load(INT_DIR + "SM_Floor_T_Floor_Rocks_A_BC.png") as Texture2D
	var fl_n: Texture2D = load(INT_DIR + "SM_Floor_T_Floor_Rocks_A_N.png") as Texture2D
	if fl_bc != null:
		floor_mat.albedo_texture = fl_bc
	if fl_n != null:
		floor_mat.normal_enabled = true
		floor_mat.normal_texture = fl_n
		floor_mat.normal_scale = 0.70
	floor_mat.albedo_color = Color("#dcd5c5")
	floor_mat.roughness = 0.82
	floor_mat.uv1_triplanar = true
	floor_mat.uv1_scale = Vector3(0.40, 0.40, 0.40)
	_mats["floor_stone"] = floor_mat

	# 4. Darker Slate Courtyard Inlay Border
	var border_mat: StandardMaterial3D = floor_mat.duplicate() as StandardMaterial3D
	border_mat.albedo_color = Color("#8f959a")
	border_mat.roughness = 0.76
	_mats["courtyard_border"] = border_mat

	# 5. Medieval Oak Wood (Doors, Beams, Roof Eaves)
	var wood_mat := StandardMaterial3D.new()
	var wd_bc: Texture2D = load(INT_DIR + "SM_Door_T_Door_BC.png") as Texture2D
	var wd_n: Texture2D = load(INT_DIR + "SM_Door_T_Door_N.png") as Texture2D
	if wd_bc != null:
		wood_mat.albedo_texture = wd_bc
	if wd_n != null:
		wood_mat.normal_enabled = true
		wood_mat.normal_texture = wd_n
		wood_mat.normal_scale = 0.80
	wood_mat.albedo_color = Color("#bfa07a")
	wood_mat.roughness = 0.74
	wood_mat.uv1_triplanar = true
	wood_mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	_mats["wood"] = wood_mat

	# 6. Royal Slate Roof Tiles (Great Hall & Gatehouse Pitched Roofs)
	var roof_mat := StandardMaterial3D.new()
	var rf_bc: Texture2D = load(INT_DIR + "SM_Ceiling_T_Ceiling_BC.png") as Texture2D
	var rf_n: Texture2D = load(INT_DIR + "SM_Ceiling_T_Ceiling_N.png") as Texture2D
	if rf_bc != null:
		roof_mat.albedo_texture = rf_bc
	if rf_n != null:
		roof_mat.normal_enabled = true
		roof_mat.normal_texture = rf_n
		roof_mat.normal_scale = 0.85
	roof_mat.albedo_color = Color("#2f4f59")
	roof_mat.roughness = 0.66
	roof_mat.metallic = 0.10
	roof_mat.uv1_triplanar = true
	roof_mat.uv1_scale = Vector3(0.50, 0.50, 0.50)
	_mats["slate_roof"] = roof_mat

	# 7. Royal Gold Metal Trim & Insignia
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#d9b45a")
	gold_mat.metallic = 0.86
	gold_mat.roughness = 0.28
	_mats["gold"] = gold_mat

	# 8. Royal Emerald Fabric (Carpet, Tapestries, Crest Gem)
	var emerald_mat := StandardMaterial3D.new()
	emerald_mat.albedo_color = Color("#1b6b4e")
	emerald_mat.roughness = 0.86
	_mats["emerald"] = emerald_mat

	# 9. Emerald Crystal Accent (Rich Jewel Tone — Zero White Blowout)
	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = Color("#128f68")
	crystal_mat.roughness = 0.22
	crystal_mat.metallic = 0.35
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color("#107a58")
	crystal_mat.emission_energy_multiplier = 0.28
	_mats["emerald_glow"] = crystal_mat

	# 10. Warm Lantern Glass
	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.albedo_color = Color("#ffebc0")
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color("#ffbe5c")
	lantern_mat.emission_energy_multiplier = 1.6
	lantern_mat.roughness = 0.25
	_mats["lantern_glass"] = lantern_mat

	# 11. Fountain Water
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.18, 0.62, 0.68, 0.82)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.12
	water_mat.metallic = 0.10
	_mats["fountain_water"] = water_mat

	# 12. Garden Soil & Foliage
	var soil_mat := StandardMaterial3D.new()
	soil_mat.albedo_color = Color("#4a3a2a")
	soil_mat.roughness = 0.95
	_mats["soil"] = soil_mat

	var bush_mat := StandardMaterial3D.new()
	bush_mat.albedo_color = Color("#2f6e3a")
	bush_mat.roughness = 0.85
	_mats["foliage"] = bush_mat

	var flower_gold := StandardMaterial3D.new()
	flower_gold.albedo_color = Color("#f0c84b")
	flower_gold.roughness = 0.72
	_mats["flower_gold"] = flower_gold

	var flower_rose := StandardMaterial3D.new()
	flower_rose.albedo_color = Color("#d9536f")
	flower_rose.roughness = 0.72
	_mats["flower_rose"] = flower_rose


func _build_foundations_and_floors() -> void:
	var floor_mat: Material = _mats["floor_stone"] as Material
	var trim_mat: Material = _mats["trim_stone"] as Material

	# Deep stone foundation plinth extending 4.2m down into the hillside so ZERO edges float
	_add_solid_box("CastleFoundationPlinth", Vector3(0.0, -2.20, 0.0), Vector3(19.2, 4.2, 15.2), trim_mat, true)
	# Decorative molded stone plinth skirt around exterior base
	_add_solid_box("CastleFoundationSkirt", Vector3(0.0, -0.32, 0.0), Vector3(19.6, 0.55, 15.6), trim_mat, false)

	# Modular 2m-grid AN Castle Floor upgraded with PBR flagstone material
	for gx in range(-4, 5):
		for gz in range(-3, 4):
			var fl: Node3D = _place_glb(
				AN_DIR + "SM_AN_CastleV4_CastleFloor.glb",
				"Floor_%d_%d" % [gx, gz],
				Vector3(float(gx) * 2.0, 0.0, float(gz) * 2.0),
				0.0, 1.0, false
			)
			_apply_material_recursive(fl, floor_mat)

	# Single unified walkable floor collision slab for smooth player & NPC movement
	_add_invisible_collider("CastleWalkFloorCol", Vector3(0.0, -0.25, 0.0), Vector3(18.6, 0.5, 14.6))


func _build_two_story_walls_and_battlements() -> void:
	var wall_mat: Material = _mats["wall_stone"] as Material
	var trim_mat: Material = _mats["trim_stone"] as Material
	var gold_mat: Material = _mats["gold"] as Material

	# === GROUND FLOOR PERIMETER WALLS (y = 0.0..3.0m) ===
	# North Wall (z = +7.0)
	for gx in range(-4, 5):
		var wf: String = "SM_AN_CastleV4_CastleWallWindow.glb" if (gx % 2 == 0) else "SM_AN_CastleV4_CastleWall.glb"
		var w: Node3D = _place_glb(AN_DIR + wf, "NorthWall_%d" % gx, Vector3(float(gx) * 2.0, 0.0, 7.0), 180.0, 1.0, false)
		_apply_material_recursive(w, wall_mat)

	# West Wall (x = -9.0) & East Wall (x = +9.0)
	for gz in range(-3, 4):
		var wf2: String = "SM_AN_CastleV4_CastleWallWindow.glb" if (gz % 2 == 0) else "SM_AN_CastleV4_CastleWall.glb"
		var ww: Node3D = _place_glb(AN_DIR + wf2, "WestWall_%d" % gz, Vector3(-9.0, 0.0, float(gz) * 2.0), 90.0, 1.0, false)
		var ew: Node3D = _place_glb(AN_DIR + wf2, "EastWall_%d" % gz, Vector3(9.0, 0.0, float(gz) * 2.0), -90.0, 1.0, false)
		_apply_material_recursive(ww, wall_mat)
		_apply_material_recursive(ew, wall_mat)

	# South Wall (z = -7.0) with 6m Grand Royal Entrance open at gx = -1, 0, +1
	for gx in [-4, -3, -2, 2, 3, 4]:
		var swf: String = "SM_AN_CastleV4_CastleWallWindow.glb" if (absi(gx) == 3) else "SM_AN_CastleV4_CastleWall.glb"
		var sw: Node3D = _place_glb(AN_DIR + swf, "SouthWall_%d" % gx, Vector3(float(gx) * 2.0, 0.0, -7.0), 0.0, 1.0, false)
		_apply_material_recursive(sw, wall_mat)

	# Clean solid wall collision boxes (prevents NPCs/player ghosting through walls, mobile-optimal)
	_add_invisible_collider("NorthWallCol", Vector3(0.0, 3.0, 7.0), Vector3(18.6, 6.0, 0.65))
	_add_invisible_collider("WestWallCol", Vector3(-9.0, 3.0, 0.0), Vector3(0.65, 6.0, 14.6))
	_add_invisible_collider("EastWallCol", Vector3(9.0, 3.0, 0.0), Vector3(0.65, 6.0, 14.6))
	_add_invisible_collider("SouthWallWestCol", Vector3(-6.0, 3.0, -7.0), Vector3(6.2, 6.0, 0.65))
	_add_invisible_collider("SouthWallEastCol", Vector3(6.0, 3.0, -7.0), Vector3(6.2, 6.0, 0.65))

	# === CARVED STONE BELT-COURSE CORNICE (y = 3.0m) ===
	_add_solid_box("BeltCorniceN", Vector3(0.0, 3.02, 7.05), Vector3(18.8, 0.28, 0.62), trim_mat, false)
	_add_solid_box("BeltCorniceS_W", Vector3(-6.1, 3.02, -7.05), Vector3(6.4, 0.28, 0.62), trim_mat, false)
	_add_solid_box("BeltCorniceS_E", Vector3(6.1, 3.02, -7.05), Vector3(6.4, 0.28, 0.62), trim_mat, false)
	_add_solid_box("BeltCorniceW", Vector3(-9.05, 3.02, 0.0), Vector3(0.62, 0.28, 14.8), trim_mat, false)
	_add_solid_box("BeltCorniceE", Vector3(9.05, 3.02, 0.0), Vector3(0.62, 0.28, 14.8), trim_mat, false)

	# === SECOND STORY CLERESTORY WALLS (y = 3.0..6.0m) ===
	for gx in range(-4, 5):
		var uwf: String = "SM_AN_CastleV4_CastleWallWindow.glb" if (gx % 2 != 0) else "SM_AN_CastleV4_CastleWall.glb"
		var nw2: Node3D = _place_glb(AN_DIR + uwf, "UpperNorthWall_%d" % gx, Vector3(float(gx) * 2.0, 3.0, 7.0), 180.0, 1.0, false)
		_apply_material_recursive(nw2, wall_mat)
		# South upper wall closes continuously across the entrance (with central royal window at gx=0)
		var suwf: String = "SM_AN_CastleV4_CastleWallWindow.glb" if (gx == 0 or absi(gx) == 3) else "SM_AN_CastleV4_CastleWall.glb"
		var sw2: Node3D = _place_glb(AN_DIR + suwf, "UpperSouthWall_%d" % gx, Vector3(float(gx) * 2.0, 3.0, -7.0), 0.0, 1.0, false)
		_apply_material_recursive(sw2, wall_mat)

	for gz in range(-3, 4):
		var uwf2: String = "SM_AN_CastleV4_CastleWallWindow.glb" if (gz % 2 != 0) else "SM_AN_CastleV4_CastleWall.glb"
		var ww2: Node3D = _place_glb(AN_DIR + uwf2, "UpperWestWall_%d" % gz, Vector3(-9.0, 3.0, float(gz) * 2.0), 90.0, 1.0, false)
		var ew2: Node3D = _place_glb(AN_DIR + uwf2, "UpperEastWall_%d" % gz, Vector3(9.0, 3.0, float(gz) * 2.0), -90.0, 1.0, false)
		_apply_material_recursive(ww2, wall_mat)
		_apply_material_recursive(ew2, wall_mat)

	# === UPPER PARAPET CORNICE + CRENELLATIONS / BATTLEMENTS (y = 6.0..6.9m) ===
	_add_solid_box("ParapetCapN", Vector3(0.0, 6.08, 7.0), Vector3(18.8, 0.32, 0.72), trim_mat, false)
	_add_solid_box("ParapetCapS", Vector3(0.0, 6.08, -7.0), Vector3(18.8, 0.32, 0.72), trim_mat, false)
	_add_solid_box("ParapetCapW", Vector3(-9.0, 6.08, 0.0), Vector3(0.72, 0.32, 14.8), trim_mat, false)
	_add_solid_box("ParapetCapE", Vector3(9.0, 6.08, 0.0), Vector3(0.72, 0.32, 14.8), trim_mat, false)

	# Stone battlement merlons along North & South parapets
	for mx in range(-8, 9, 2):
		_add_solid_box("MerlonN_%d" % mx, Vector3(float(mx), 6.58, 7.05), Vector3(0.95, 0.72, 0.56), trim_mat, false)
		_add_solid_box("MerlonS_%d" % mx, Vector3(float(mx), 6.58, -7.05), Vector3(0.95, 0.72, 0.56), trim_mat, false)
	for mz in range(-6, 7, 2):
		_add_solid_box("MerlonW_%d" % mz, Vector3(-9.05, 6.58, float(mz)), Vector3(0.56, 0.72, 0.95), trim_mat, false)
		_add_solid_box("MerlonE_%d" % mz, Vector3(9.05, 6.58, float(mz)), Vector3(0.56, 0.72, 0.95), trim_mat, false)

	# Exterior buttress pilasters for architectural depth (breaks up flat walls)
	for px in [-6.0, -3.2, 3.2, 6.0]:
		_add_solid_box("ButtressN_%d" % int(px * 10.0), Vector3(px, 3.0, 7.32), Vector3(0.68, 6.0, 0.42), trim_mat, false)
		_add_solid_box("ButtressS_%d" % int(px * 10.0), Vector3(px, 3.0, -7.32), Vector3(0.68, 6.0, 0.42), trim_mat, false)
	for pz in [-4.0, 0.0, 4.0]:
		_add_solid_box("ButtressW_%d" % int(pz), Vector3(-9.32, 3.0, pz), Vector3(0.42, 6.0, 0.68), trim_mat, false)
		_add_solid_box("ButtressE_%d" % int(pz), Vector3(9.32, 3.0, pz), Vector3(0.42, 6.0, 0.68), trim_mat, false)

	# Interior Structural Columns (AN Castle Columns upgraded with PBR stone + carved base/capital)
	for cx in [-3.4, 3.4]:
		for cz in [-6.4, -2.8, 1.2, 5.2]:
			var col_inst: Node3D = _place_glb(
				AN_DIR + "SM_AN_CastleV4_CastleColumn.glb",
				"Column_%d_%d" % [int(cx), int(cz)],
				Vector3(cx, 0.0, cz), 0.0, 1.0, false
			)
			_apply_material_recursive(col_inst, trim_mat)
			# Upper column extension to meet the ceiling beams
			var col_hi: Node3D = _place_glb(
				AN_DIR + "SM_AN_CastleV4_CastleColumn.glb",
				"ColumnUpper_%d_%d" % [int(cx), int(cz)],
				Vector3(cx, 3.0, cz), 0.0, 1.0, false
			)
			_apply_material_recursive(col_hi, trim_mat)
			# Carved stone base plinth + gold capital ring
			_add_solid_box("ColBase_%d_%d" % [int(cx), int(cz)], Vector3(cx, 0.14, cz), Vector3(0.96, 0.28, 0.96), trim_mat, true)
			_add_solid_box("ColCap_%d_%d" % [int(cx), int(cz)], Vector3(cx, 2.95, cz), Vector3(0.92, 0.16, 0.92), gold_mat, false)


func _build_corner_watchtowers_and_roof() -> void:
	var roof_mat: Material = _mats["slate_roof"] as Material
	var trim_mat: Material = _mats["trim_stone"] as Material
	var wood_mat: Material = _mats["wood"] as Material
	var gold_mat: Material = _mats["gold"] as Material

	# 1. Four Corner Medieval Watchtowers (Granite_Legion_Watchtower_III.glb — complete PBR stonework & tiled roofs)
	var tower_corners: Array[Dictionary] = [
		{"name": "CastleTowerSW", "pos": Vector3(-9.8, -0.35, -7.6), "yaw": 45.0},
		{"name": "CastleTowerSE", "pos": Vector3(9.8, -0.35, -7.6), "yaw": -45.0},
		{"name": "CastleTowerNW", "pos": Vector3(-9.8, -0.35, 7.6), "yaw": 135.0},
		{"name": "CastleTowerNE", "pos": Vector3(9.8, -0.35, 7.6), "yaw": -135.0},
	]
	for tc in tower_corners:
		var t_pos: Vector3 = tc["pos"] as Vector3
		_place_glb(BLD_DIR + "Granite_Legion_Watchtower_III.glb", str(tc["name"]), t_pos, float(tc["yaw"]), 0.78, false)
		# Solid stone tower footing extending into hillside so towers never float
		_add_solid_box(str(tc["name"]) + "_Footing", Vector3(t_pos.x, -2.25, t_pos.z), Vector3(5.6, 4.2, 5.6), trim_mat, true)

	# 2. Great Hall Pitched Slate Roof (East-West ridge at y = 8.4m, overhanging eaves at y = 6.1m)
	var roof_l := MeshInstance3D.new()
	roof_l.name = "GreatHallRoofNorthSlope"
	var slope_mesh := BoxMesh.new()
	slope_mesh.size = Vector3(17.8, 0.34, 8.2)
	roof_l.mesh = slope_mesh
	roof_l.material_override = roof_mat
	roof_l.position = Vector3(0.0, 7.35, 3.65)
	roof_l.rotation_degrees = Vector3(20.0, 0.0, 0.0)
	add_child(roof_l)

	var roof_r := MeshInstance3D.new()
	roof_r.name = "GreatHallRoofSouthSlope"
	roof_r.mesh = slope_mesh
	roof_r.material_override = roof_mat
	roof_r.position = Vector3(0.0, 7.35, -3.65)
	roof_r.rotation_degrees = Vector3(-20.0, 0.0, 0.0)
	add_child(roof_r)

	# Ornamental Gold Roof Ridge Beam & Royal Finials
	_add_solid_box("GreatHallRoofRidge", Vector3(0.0, 8.78, 0.0), Vector3(18.2, 0.32, 0.42), gold_mat, false)
	for fx in [-7.5, 0.0, 7.5]:
		_add_solid_cylinder("RoofFinial_%d" % int(fx), Vector3(fx, 9.35, 0.0), 0.08, 0.24, 1.1, gold_mat, false)

	# East & West Gable Pediment Walls closing the pitched roof triangles cleanly
	var gable_mesh := PrismMesh.new()
	gable_mesh.size = Vector3(14.6, 2.75, 0.55)
	for side_x in [-8.95, 8.95]:
		var gmi := MeshInstance3D.new()
		gmi.name = "RoofGable_%s" % ("W" if side_x < 0.0 else "E")
		gmi.mesh = gable_mesh
		gmi.material_override = trim_mat
		gmi.position = Vector3(side_x, 7.38, 0.0)
		gmi.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		add_child(gmi)

	# Interior Medieval Timber Ceiling Beams (cathedral hall framing)
	for bz in [-5.2, -2.6, 0.0, 2.6, 5.2]:
		_add_solid_box("HallBeam_%d" % int(bz * 10.0), Vector3(0.0, 5.75, bz), Vector3(17.8, 0.38, 0.42), wood_mat, false)
	for bx in [-3.4, 3.4]:
		_add_solid_box("HallLongBeam_%d" % int(bx), Vector3(bx, 5.55, 0.0), Vector3(0.38, 0.36, 13.8), wood_mat, false)


func _build_grand_entrance_gatehouse() -> void:
	var trim_mat: Material = _mats["trim_stone"] as Material
	var wood_mat: Material = _mats["wood"] as Material
	var gold_mat: Material = _mats["gold"] as Material
	var emerald_mat: Material = _mats["emerald"] as Material
	var emerald_glow: Material = _mats["emerald_glow"] as Material
	var roof_mat: Material = _mats["slate_roof"] as Material

	# Grand Entrance Flanking Stone Gate Piers (framing the 6m doorway cleanly)
	for side in [-1.0, 1.0]:
		var sx: float = side * 3.15
		_add_solid_box("GatePier_%s" % ("W" if side < 0.0 else "E"), Vector3(sx, 2.5, -7.25), Vector3(1.15, 5.0, 1.15), trim_mat, true)
		_add_solid_box("GatePierBase_%s" % ("W" if side < 0.0 else "E"), Vector3(sx, 0.25, -7.25), Vector3(1.42, 0.50, 1.42), trim_mat, false)
		_add_solid_box("GatePierCap_%s" % ("W" if side < 0.0 else "E"), Vector3(sx, 4.95, -7.25), Vector3(1.38, 0.28, 1.38), gold_mat, false)

	# Molded Arch Lintel + Keystone spanning the 6m entrance
	_add_solid_box("GateArchLintel", Vector3(0.0, 3.72, -7.28), Vector3(6.8, 0.55, 0.92), trim_mat, false)
	_add_solid_box("GateArchTrim", Vector3(0.0, 3.44, -7.35), Vector3(6.4, 0.14, 0.85), gold_mat, false)
	_add_solid_box("GateKeystone", Vector3(0.0, 3.76, -7.45), Vector3(0.82, 0.82, 0.72), trim_mat, false)

	# Royal Elyndra Crest Emblem above the Grand Entrance (Gold shield frame + faceted emerald diamond)
	_add_solid_box("GateRoyalShieldBack", Vector3(0.0, 4.78, -7.42), Vector3(1.45, 1.55, 0.22), gold_mat, false)
	_add_solid_box("GateRoyalShieldField", Vector3(0.0, 4.78, -7.52), Vector3(1.18, 1.28, 0.14), emerald_mat, false)
	var gate_gem := MeshInstance3D.new()
	gate_gem.name = "GateRoyalCrestGem"
	var ggm := BoxMesh.new()
	ggm.size = Vector3(0.42, 0.42, 0.14)
	gate_gem.mesh = ggm
	gate_gem.material_override = emerald_glow
	gate_gem.position = Vector3(0.0, 4.78, -7.60)
	gate_gem.rotation_degrees = Vector3(0.0, 0.0, 45.0)
	add_child(gate_gem)

	# Projecting Gatehouse Canopy Roof above Entrance
	var porch_roof := MeshInstance3D.new()
	porch_roof.name = "GatehousePorchRoof"
	var pm := PrismMesh.new()
	pm.size = Vector3(7.4, 1.45, 2.2)
	porch_roof.mesh = pm
	porch_roof.material_override = roof_mat
	porch_roof.position = Vector3(0.0, 6.25, -7.65)
	add_child(porch_roof)

	# Grand Medieval Oak Double Doors (hinged wide open at ±68° for welcoming walkthrough)
	for side in [-1.0, 1.0]:
		var door_pivot := Node3D.new()
		door_pivot.name = "GrandDoor_%s" % ("W" if side < 0.0 else "E")
		door_pivot.position = Vector3(side * 2.55, 0.0, -6.95)
		door_pivot.rotation_degrees = Vector3(0.0, side * -68.0, 0.0)
		add_child(door_pivot)

		var leaf := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(1.75, 3.35, 0.16)
		leaf.mesh = lm
		leaf.material_override = wood_mat
		leaf.position = Vector3(-side * 0.88, 1.68, 0.0)
		door_pivot.add_child(leaf)

		# Gold ironwork door bands
		for by in [0.65, 1.68, 2.72]:
			var band := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.78, 0.12, 0.20)
			band.mesh = bm
			band.material_override = gold_mat
			band.position = Vector3(-side * 0.88, by, 0.0)
			door_pivot.add_child(band)

	# Entrance Royal Banner Stands
	for bx in [-4.2, 4.2]:
		_place_glb(AN_DIR + "SM_AN_CastleV4_BannerStand.glb", "EntranceBanner_%d" % int(bx), Vector3(bx, 0.0, -5.8), 0.0, 1.0, false)
		_place_glb(AN_DIR + "SM_AN_CastleV4_BannerStand.glb", "ThroneBanner_%d" % int(bx), Vector3(bx, 0.0, 3.8), 0.0, 1.0, false)


func _build_throne_hall_and_interiors() -> void:
	var trim_mat: Material = _mats["trim_stone"] as Material
	var gold_mat: Material = _mats["gold"] as Material
	var emerald_mat: Material = _mats["emerald"] as Material
	var emerald_glow: Material = _mats["emerald_glow"] as Material

	# 1. Grand Royal Emerald & Gold Carpet running from Entrance to Throne Dais
	_add_solid_box("RoyalCarpetBase", Vector3(0.0, 0.015, -1.2), Vector3(2.85, 0.03, 12.2), emerald_mat, false)
	_add_solid_box("RoyalCarpetTrimW", Vector3(-1.35, 0.02, -1.2), Vector3(0.14, 0.035, 12.2), gold_mat, false)
	_add_solid_box("RoyalCarpetTrimE", Vector3(1.35, 0.02, -1.2), Vector3(0.14, 0.035, 12.2), gold_mat, false)

	# 2. Stepped Elevated Stone Throne Dais with Gold Trim Edging
	_add_solid_box("ThroneDaisStep1", Vector3(0.0, 0.07, 4.3), Vector3(6.6, 0.14, 3.5), trim_mat, true)
	_add_solid_box("ThroneDais", Vector3(0.0, 0.21, 4.75), Vector3(5.8, 0.16, 2.7), trim_mat, true)
	_add_solid_box("ThroneDaisGoldEdge", Vector3(0.0, 0.295, 3.42), Vector3(5.82, 0.04, 0.10), gold_mat, false)
	_add_solid_box("ThroneDaisCarpet", Vector3(0.0, 0.298, 4.75), Vector3(4.6, 0.02, 2.2), emerald_mat, false)

	# 3. Architectural Throne Backdrop Arch & Royal Tapestry (North Throne Wall)
	_add_solid_box("ThroneBackdropPillarW", Vector3(-2.3, 2.35, 6.45), Vector3(0.55, 4.2, 0.55), trim_mat, false)
	_add_solid_box("ThroneBackdropPillarE", Vector3(2.3, 2.35, 6.45), Vector3(0.55, 4.2, 0.55), trim_mat, false)
	_add_solid_box("ThroneBackdropLintel", Vector3(0.0, 4.45, 6.45), Vector3(5.3, 0.45, 0.62), trim_mat, false)
	_add_solid_box("ThroneBackdropGoldTrim", Vector3(0.0, 4.22, 6.38), Vector3(4.8, 0.12, 0.52), gold_mat, false)
	_add_solid_box("ThroneTapestry", Vector3(0.0, 2.55, 6.62), Vector3(3.6, 3.6, 0.08), emerald_mat, false)
	_add_solid_box("ThroneTapestryCrest", Vector3(0.0, 3.35, 6.54), Vector3(0.92, 0.92, 0.08), gold_mat, false)
	var t_gem := MeshInstance3D.new()
	t_gem.name = "ThroneTapestryGem"
	var tgm := BoxMesh.new()
	tgm.size = Vector3(0.44, 0.44, 0.10)
	t_gem.mesh = tgm
	t_gem.material_override = emerald_glow
	t_gem.position = Vector3(0.0, 3.35, 6.46)
	t_gem.rotation_degrees = Vector3(0.0, 0.0, 45.0)
	add_child(t_gem)

	# 4. Twin medieval-throne.glb seats on the elevated dais (Queen & King)
	_place_glb(RUINS_DIR + "medieval-throne.glb", "QueenMedievalThrone", Vector3(-0.95, 0.30, 5.15), 180.0, 2.05, true)
	_place_glb(RUINS_DIR + "medieval-throne.glb", "KingMedievalThrone", Vector3(0.95, 0.30, 5.15), 180.0, 2.05, true)
	_place_glb(PROPS_DIR + "SM_PoorRug.glb", "ThroneRoomRug", Vector3(0.0, 0.032, 0.6), 0.0, 1.55, false)
	_place_glb(PROPS_DIR + "SM_Container_Reliquary.glb", "RoyalReliquary", Vector3(-3.3, 0.0, 5.4), 25.0, 1.0, true)

	# 5. Royal Council Chamber (East Wing) — LastWizard SM_Table, Candlestick, GoldChalice, PhilosophersStone
	_place_glb(PROPS_DIR + "SM_Table.glb", "CouncilTable", Vector3(6.2, 0.0, 3.2), 0.0, 1.05, true)
	_place_glb(PROPS_DIR + "SM_Loot_Candlestick.glb", "CouncilCandlestick", Vector3(6.2, 0.88, 3.2), 0.0, 1.0, false)
	_place_glb(PROPS_DIR + "SM_Loot_GoldChalice.glb", "CouncilGoldChalice", Vector3(5.7, 0.88, 3.0), 18.0, 1.0, false)
	_place_glb(PROPS_DIR + "SM_Loot_PhilosophersStone.glb", "CouncilPhilosophersStone", Vector3(6.6, 0.88, 3.3), 0.0, 1.0, false)
	var candle_fx: CastleFireVFX = CastleFireVFX.create_fire("candle")
	candle_fx.position = Vector3(6.2, 1.18, 3.2)
	add_child(candle_fx)

	# 6. Royal Private Chambers (West Wing) — LastWizard SM_Fireplace + Live Fire VFX + Banners
	_place_glb(INT_DIR + "SM_Fireplace.glb", "RoyalChamberFireplace", Vector3(-8.2, 0.0, 3.2), 90.0, 0.95, true)
	var fp_fx: CastleFireVFX = CastleFireVFX.create_fire("fireplace")
	fp_fx.position = Vector3(-7.7, 0.35, 3.2)
	add_child(fp_fx)
	_place_glb(PROPS_DIR + "SM_Banner.glb", "PrivateChamberBanner", Vector3(-8.6, 2.2, 0.0), 90.0, 1.0, false)
	_place_glb(PROPS_DIR + "SM_Banner.glb", "CouncilChamberBanner", Vector3(8.6, 2.2, 0.0), -90.0, 1.0, false)

	# 7. Wall Torches with Live Fire VFX lighting the Grand Entrance & Throne Hall
	var torch_spots: Array[Dictionary] = [
		{"pos": Vector3(-3.0, 2.05, -6.5), "yaw": 0.0},
		{"pos": Vector3(3.0, 2.05, -6.5), "yaw": 0.0},
		{"pos": Vector3(-3.0, 2.15, 1.2), "yaw": 90.0},
		{"pos": Vector3(3.0, 2.15, 1.2), "yaw": -90.0},
		{"pos": Vector3(-3.0, 2.15, 5.2), "yaw": 90.0},
		{"pos": Vector3(3.0, 2.15, 5.2), "yaw": -90.0},
	]
	for idx in range(torch_spots.size()):
		var tp: Vector3 = torch_spots[idx]["pos"] as Vector3
		var ty: float = float(torch_spots[idx]["yaw"])
		_place_glb(PROPS_DIR + "SM_WallTorch.glb", "CastleWallTorch_%d" % idx, tp, ty, 1.0, false)
		var tfx: CastleFireVFX = CastleFireVFX.create_fire("torch")
		tfx.position = tp + Vector3(0.0, 0.32, 0.0)
		add_child(tfx)


func _build_grand_royal_courtyard() -> void:
	var floor_mat: Material = _mats["floor_stone"] as Material
	var border_mat: Material = _mats["courtyard_border"] as Material
	var trim_mat: Material = _mats["trim_stone"] as Material
	var water_mat: Material = _mats["fountain_water"] as Material
	var gold_mat: Material = _mats["gold"] as Material
	var soil_mat: Material = _mats["soil"] as Material
	var foliage_mat: Material = _mats["foliage"] as Material
	var flower_gold: Material = _mats["flower_gold"] as Material
	var flower_rose: Material = _mats["flower_rose"] as Material

	# 1. Courtyard Foundation Terrace & Flagstone Plaza (z = -7.5..-17.5, grounded 4.2m deep into hillside)
	_add_solid_box("CourtyardFoundation", Vector3(0.0, -2.18, -12.4), Vector3(16.6, 4.2, 10.6), trim_mat, true)
	_add_solid_box("CourtyardPaving", Vector3(0.0, -0.05, -12.4), Vector3(16.2, 0.14, 10.2), floor_mat, true)

	# Decorative slate pathway border inlays leading from stairs -> fountain -> Grand Entrance
	_add_solid_box("CourtyardPathBorderW", Vector3(-2.35, 0.025, -12.4), Vector3(0.32, 0.03, 9.8), border_mat, false)
	_add_solid_box("CourtyardPathBorderE", Vector3(2.35, 0.025, -12.4), Vector3(0.32, 0.03, 9.8), border_mat, false)
	_add_solid_box("CourtyardEdgeCurbW", Vector3(-8.05, 0.18, -12.4), Vector3(0.45, 0.42, 10.2), trim_mat, true)
	_add_solid_box("CourtyardEdgeCurbE", Vector3(8.05, 0.18, -12.4), Vector3(0.45, 0.42, 10.2), trim_mat, true)

	# Approach Causeway AN Castle Floor tiles (preserved node naming for QA & seamless threshold)
	for gz in [-4, -5]:
		for gx in [-1, 0, 1]:
			var ct: Node3D = _place_glb(
				AN_DIR + "SM_AN_CastleV4_CastleFloor.glb",
				"Causeway_%d_%d" % [gx, gz],
				Vector3(float(gx) * 2.0, 0.01, float(gz) * 2.0),
				0.0, 1.0, false
			)
			_apply_material_recursive(ct, floor_mat)

	# 2. Grand Stepped Stone Staircase descending from Courtyard (z = -17.5..-20.8) to Village Trail
	for step_i in range(6):
		var sy: float = -0.10 - float(step_i) * 0.22
		var sz_pos: float = -17.7 - float(step_i) * 0.56
		_add_solid_box("GrandStair_%d" % step_i, Vector3(0.0, sy, sz_pos), Vector3(6.4 + float(step_i) * 0.35, 0.26, 0.62), trim_mat, true)
	# Staircase low stone cheek-walls
	for sx in [-3.55, 3.55]:
		_add_solid_box("StairCheek_%s" % ("W" if sx < 0.0 else "E"), Vector3(sx, -0.35, -19.0), Vector3(0.55, 1.45, 3.4), trim_mat, true)

	# 3. Central Royal Fountain Monument (z = -12.6) — Octagonal basin + chateau-well.glb + water surface
	var f_pos := Vector3(0.0, 0.0, -12.6)
	_add_solid_cylinder("RoyalFountainBasin", f_pos + Vector3(0.0, 0.24, 0.0), 2.15, 2.35, 0.48, trim_mat, true)
	_add_solid_cylinder("RoyalFountainRimGold", f_pos + Vector3(0.0, 0.49, 0.0), 2.18, 2.18, 0.06, gold_mat, false)
	_add_solid_cylinder("RoyalFountainWater", f_pos + Vector3(0.0, 0.42, 0.0), 1.92, 1.92, 0.06, water_mat, false)
	_place_glb(RUINS_DIR + "chateau-well.glb", "CourtyardRoyalFountainWell", f_pos + Vector3(0.0, 0.36, 0.0), 0.0, 1.38, true)

	# 4. Carved Stone Courtyard Benches (4 symmetrically facing the Royal Fountain)
	var benches: Array[Dictionary] = [
		{"pos": Vector3(-4.8, 0.0, -12.6), "yaw": 90.0},
		{"pos": Vector3(4.8, 0.0, -12.6), "yaw": -90.0},
		{"pos": Vector3(-4.8, 0.0, -9.8), "yaw": 45.0},
		{"pos": Vector3(4.8, 0.0, -9.8), "yaw": -45.0},
	]
	for b_idx in range(benches.size()):
		var bp: Vector3 = benches[b_idx]["pos"] as Vector3
		var byaw: float = float(benches[b_idx]["yaw"])
		var bench_root := Node3D.new()
		bench_root.name = "CourtyardBench_%d" % b_idx
		bench_root.position = bp
		bench_root.rotation_degrees = Vector3(0.0, byaw, 0.0)
		add_child(bench_root)
		_add_child_box(bench_root, "Seat", Vector3(0.0, 0.46, 0.0), Vector3(1.65, 0.14, 0.56), trim_mat)
		_add_child_box(bench_root, "LegL", Vector3(-0.62, 0.22, 0.0), Vector3(0.22, 0.44, 0.48), trim_mat)
		_add_child_box(bench_root, "LegR", Vector3(0.62, 0.22, 0.0), Vector3(0.22, 0.44, 0.48), trim_mat)

	# 5. Raised Royal Garden Flower Beds (4 corner planters with manicured shrubs & blossoms)
	var planters: Array[Vector3] = [
		Vector3(-6.2, 0.0, -9.0),
		Vector3(6.2, 0.0, -9.0),
		Vector3(-6.2, 0.0, -15.8),
		Vector3(6.2, 0.0, -15.8),
	]
	for p_idx in range(planters.size()):
		var pp: Vector3 = planters[p_idx]
		var pl := Node3D.new()
		pl.name = "CourtyardPlanter_%d" % p_idx
		pl.position = pp
		add_child(pl)
		_add_child_box(pl, "StoneRim", Vector3(0.0, 0.24, 0.0), Vector3(2.4, 0.48, 2.0), trim_mat)
		_add_child_box(pl, "Soil", Vector3(0.0, 0.46, 0.0), Vector3(2.05, 0.08, 1.65), soil_mat)
		# Manicured hedge mounds + gold/rose blossoms
		for sx in [-0.58, 0.0, 0.58]:
			var bush := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.42 if is_equal_approx(sx, 0.0) else 0.32
			sm.height = sm.radius * 1.45
			sm.radial_segments = 10
			sm.rings = 6
			bush.mesh = sm
			bush.material_override = foliage_mat
			bush.position = Vector3(sx, 0.62, 0.0)
			pl.add_child(bush)
			var bloom := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.10
			fm.height = 0.16
			fm.radial_segments = 6
			fm.rings = 4
			bloom.mesh = fm
			bloom.material_override = flower_gold if (p_idx % 2 == 0) else flower_rose
			bloom.position = Vector3(sx + 0.12, 0.86, 0.14)
			pl.add_child(bloom)

	# 6. Ornamental Royal Lantern Posts flanking the Courtyard & Stairs
	var lantern_pts: Array[Vector3] = [
		Vector3(-3.3, 0.0, -17.2),
		Vector3(3.3, 0.0, -17.2),
		Vector3(-6.8, 0.0, -12.6),
		Vector3(6.8, 0.0, -12.6),
	]
	for l_idx in range(lantern_pts.size()):
		_build_royal_lantern("CourtyardLantern_%d" % l_idx, lantern_pts[l_idx], l_idx < 2)

	# 7. Courtyard Banners flanking the Grand Staircase
	_place_glb(AN_DIR + "SM_AN_CastleV4_BannerStand.glb", "CourtyardBannerW", Vector3(-4.2, 0.0, -16.8), 0.0, 1.0, false)
	_place_glb(AN_DIR + "SM_AN_CastleV4_BannerStand.glb", "CourtyardBannerE", Vector3(4.2, 0.0, -16.8), 0.0, 1.0, false)


func _build_royal_lantern(lname: String, pos: Vector3, with_light: bool) -> void:
	var trim_mat: Material = _mats["trim_stone"] as Material
	var gold_mat: Material = _mats["gold"] as Material
	var glass_mat: Material = _mats["lantern_glass"] as Material

	var root := Node3D.new()
	root.name = lname
	root.position = pos
	add_child(root)

	_add_child_box(root, "Pedestal", Vector3(0.0, 0.30, 0.0), Vector3(0.54, 0.60, 0.54), trim_mat)
	_add_child_box(root, "Post", Vector3(0.0, 1.38, 0.0), Vector3(0.18, 1.65, 0.18), gold_mat)
	_add_child_box(root, "Glass", Vector3(0.0, 2.38, 0.0), Vector3(0.32, 0.42, 0.32), glass_mat)
	_add_child_box(root, "Cap", Vector3(0.0, 2.66, 0.0), Vector3(0.46, 0.14, 0.46), gold_mat)

	if with_light:
		_add_royal_light(lname + "_Light", pos + Vector3(0.0, 2.45, 0.0), Color("#ffd896"), 1.35, 11.0)


func _build_lighting_and_atmosphere() -> void:
	# Warm Royal Hall Overhead Fill Lighting (balanced, no bloom blow-out)
	_add_royal_light("ThroneRoomOverhead", Vector3(0.0, 4.4, 3.6), Color("#ffe4b0"), 1.95, 16.0)
	_add_royal_light("AudienceHallOverhead", Vector3(0.0, 4.2, -2.5), Color("#ffebd0"), 1.45, 14.0)
	_add_royal_light("CourtyardFountainGlow", Vector3(0.0, 2.4, -12.6), Color("#d8f6ec"), 0.85, 10.0)

	# Subtle floating golden-emerald royal motes inside the Throne Hall (mobile-safe GPU particles)
	var motes := GPUParticles3D.new()
	motes.name = "RoyalHallMagicMotes"
	motes.position = Vector3(0.0, 2.2, 2.0)
	motes.amount = 24
	motes.lifetime = 4.5
	motes.visibility_range_end = 42.0

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(6.5, 1.8, 4.5)
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 35.0
	pmat.gravity = Vector3(0.0, 0.06, 0.0)
	pmat.initial_velocity_min = 0.08
	pmat.initial_velocity_max = 0.22
	pmat.scale_min = 0.5
	pmat.scale_max = 1.1
	motes.process_material = pmat

	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.035
	mote_mesh.height = 0.07
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 4
	var mote_mat := StandardMaterial3D.new()
	mote_mat.albedo_color = Color("#b8f5dc")
	mote_mat.emission_enabled = true
	mote_mat.emission = Color("#74e8bc")
	mote_mat.emission_energy_multiplier = 1.35
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mesh.material = mote_mat
	motes.draw_pass_1 = mote_mesh
	add_child(motes)


func _place_glb(path: String, node_name: String, pos: Vector3, yaw_deg: float, scl: float, with_collision: bool) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("RoyalCastleBuilder: missing asset %s" % path)
		return null
	var ps: PackedScene = _cache.get(path, null) as PackedScene
	if ps == null:
		ps = load(path) as PackedScene
		_cache[path] = ps
	if ps == null:
		return null
	var inst: Node3D = ps.instantiate() as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	if not is_equal_approx(scl, 1.0):
		inst.scale = Vector3.ONE * scl
	add_child(inst)
	if with_collision:
		_add_mesh_colliders_recursive(inst)
	return inst


func _apply_material_recursive(node: Node, mat: Material) -> void:
	if node == null or mat == null:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c in node.get_children():
		_apply_material_recursive(c, mat)


func _add_mesh_colliders_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			mi.create_convex_collision(true, false)
	for c in node.get_children():
		_add_mesh_colliders_recursive(c)


func _add_solid_box(bname: String, pos: Vector3, sz: Vector3, mat: Material, with_collision: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	if with_collision:
		var sb := StaticBody3D.new()
		sb.name = bname
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.position = pos
		sb.add_child(mi)
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		col.shape = bs
		sb.add_child(col)
		add_child(sb)
	else:
		mi.name = bname
		mi.position = pos
		add_child(mi)


func _add_solid_cylinder(cname: String, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material, with_collision: bool) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	if with_collision:
		var sb := StaticBody3D.new()
		sb.name = cname
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.position = pos
		sb.add_child(mi)
		var col := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = maxf(top_r, bot_r)
		cs.height = h
		col.shape = cs
		sb.add_child(col)
		add_child(sb)
	else:
		mi.name = cname
		mi.position = pos
		add_child(mi)


func _add_child_box(parent: Node3D, bname: String, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = bname
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _add_invisible_collider(cname: String, pos: Vector3, sz: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	add_child(sb)


func _add_royal_light(lname: String, pos: Vector3, col: Color, energy: float, rng_m: float) -> void:
	var l := OmniLight3D.new()
	l.name = lname
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_m
	add_child(l)
