class_name RoyalCastleBuilder
extends Node3D

## Phases 2, 3, 7, 8 — Modular Royal Castle of Elyndra.
## Built using the supplied AN Castle Environment Vol4 2m modular kit (CastleFloor, CastleWall,
## CastleWallWindow, CastleColumn, BannerStand), medieval-throne.glb, LastWizard modular
## interior props (SM_Fireplace, SM_Table, SM_Loot_Candlestick, SM_Loot_GoldChalice,
## SM_Loot_PhilosophersStone, SM_Container_Reliquary, SM_PoorRug, SM_Banner, SM_WallTorch),
## and live CastleFireVFX flames. Zero untextured flat-gray placeholder blocks.

const CASTLE_CENTER_XZ := Vector2(2.0, 32.5)
const CASTLE_RADIUS: float = 13.5

const AN_DIR := "res://assets/environment/castle/"
const RUINS_DIR := "res://assets/environment/ruins/"
const INT_DIR := "res://assets/environment/interiors/"
const PROPS_DIR := "res://assets/props/"

var _base_y: float = 0.0
var _zones: Dictionary = {}
var _cache: Dictionary = {}


func build_castle(height_sampler: Callable) -> Dictionary:
	name = "RoyalCastleOfElyndra"
	_base_y = float(height_sampler.call(CASTLE_CENTER_XZ.x, CASTLE_CENTER_XZ.y)) if height_sampler.is_valid() else 0.0
	position = Vector3(CASTLE_CENTER_XZ.x, _base_y, CASTLE_CENTER_XZ.y)

	_zones = {
		QueenResidenceController.ZONE_THRONE_ROOM: CASTLE_CENTER_XZ + Vector2(0.0, 2.2),
		QueenResidenceController.ZONE_AUDIENCE_CHAMBER: CASTLE_CENTER_XZ + Vector2(0.0, -1.6),
		QueenResidenceController.ZONE_PRIVATE_CHAMBER: CASTLE_CENTER_XZ + Vector2(-6.0, 2.4),
		QueenResidenceController.ZONE_COUNCIL_CHAMBER: CASTLE_CENTER_XZ + Vector2(6.0, 2.2),
		QueenResidenceController.ZONE_ROYAL_GARDEN: CASTLE_CENTER_XZ + Vector2(6.0, -2.0),
		QueenResidenceController.ZONE_ROYAL_BALCONY: CASTLE_CENTER_XZ + Vector2(0.0, -5.0),
	}

	# 1. Modular 2m-grid AN Castle Floor (CastleFloor origin is its top walking surface at y=0.0)
	for gx in range(-4, 5):
		for gz in range(-3, 4):
			_place_glb(AN_DIR + "SM_AN_CastleV4_CastleFloor.glb", "Floor_%d_%d" % [gx, gz], Vector3(float(gx) * 2.0, 0.0, float(gz) * 2.0), 0.0, 1.0, false)
	# Approach Causeway (2m modular floor tiles leading into the Grand South Entrance)
	for gz in [-4, -5]:
		for gx in [-1, 0, 1]:
			_place_glb(AN_DIR + "SM_AN_CastleV4_CastleFloor.glb", "Causeway_%d_%d" % [gx, gz], Vector3(float(gx) * 2.0, -0.02, float(gz) * 2.0), 0.0, 1.0, false)
	# Single solid walkable floor collision slab matching the modular floor footprint
	_add_invisible_collider("CastleWalkFloorCol", Vector3(0.0, -0.25, -0.5), Vector3(18.5, 0.5, 16.5))

	# 2. Modular 2m-grid AN Castle Perimeter Walls & Windowed Walls (bottom-center origin y=0.0)
	# North Wall (z = +7.0)
	for gx in range(-4, 5):
		var wall_file: String = "SM_AN_CastleV4_CastleWallWindow.glb" if (gx % 2 == 0) else "SM_AN_CastleV4_CastleWall.glb"
		_place_glb(AN_DIR + wall_file, "NorthWall_%d" % gx, Vector3(float(gx) * 2.0, 0.0, 7.0), 180.0, 1.0, true)
	# West Wall (x = -9.0) & East Wall (x = +9.0)
	for gz in range(-3, 4):
		var wf: String = "SM_AN_CastleV4_CastleWallWindow.glb" if (gz % 2 == 0) else "SM_AN_CastleV4_CastleWall.glb"
		_place_glb(AN_DIR + wf, "WestWall_%d" % gz, Vector3(-9.0, 0.0, float(gz) * 2.0), 90.0, 1.0, true)
		_place_glb(AN_DIR + wf, "EastWall_%d" % gz, Vector3(9.0, 0.0, float(gz) * 2.0), -90.0, 1.0, true)
	# South Wall (z = -7.0) with wide 6m Grand Royal Entrance open at gx = -1, 0, +1
	for gx in [-4, -3, -2, 2, 3, 4]:
		var swf: String = "SM_AN_CastleV4_CastleWallWindow.glb" if (absi(gx) == 3) else "SM_AN_CastleV4_CastleWall.glb"
		_place_glb(AN_DIR + swf, "SouthWall_%d" % gx, Vector3(float(gx) * 2.0, 0.0, -7.0), 0.0, 1.0, true)

	# 3. AN Castle Columns & Banner Stands framing Entrance, Corridors & Throne Room
	for cx in [-3.4, 3.4]:
		for cz in [-6.4, -2.8, 1.2, 5.2]:
			_place_glb(AN_DIR + "SM_AN_CastleV4_CastleColumn.glb", "Column_%d_%d" % [int(cx), int(cz)], Vector3(cx, 0.0, cz), 0.0, 1.0, true)
	for bx in [-4.2, 4.2]:
		_place_glb(AN_DIR + "SM_AN_CastleV4_BannerStand.glb", "EntranceBanner_%d" % int(bx), Vector3(bx, 0.0, -5.8), 0.0, 1.0, false)
		_place_glb(AN_DIR + "SM_AN_CastleV4_BannerStand.glb", "ThroneBanner_%d" % int(bx), Vector3(bx, 0.0, 3.8), 0.0, 1.0, false)

	# 4. Royal Throne Room — Elevated Stone Dais + medieval-throne.glb (Queen & King) + Reliquary + Rug
	var stone_tex: Texture2D = load("res://assets/models/ruins/mossback_ruins/textures/MR_Stone_Albedo.png") as Texture2D
	var dais_mat := StandardMaterial3D.new()
	if stone_tex != null:
		dais_mat.albedo_texture = stone_tex
		dais_mat.uv1_triplanar = true
		dais_mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	dais_mat.albedo_color = Color("#949084")
	dais_mat.roughness = 0.84
	_add_solid_textured_box("ThroneDais", Vector3(0.0, 0.14, 4.6), Vector3(5.8, 0.28, 2.8), dais_mat)
	# Twin medieval-throne.glb seats on dais
	_place_glb(RUINS_DIR + "medieval-throne.glb", "QueenMedievalThrone", Vector3(-0.95, 0.28, 4.9), 180.0, 2.05, true)
	_place_glb(RUINS_DIR + "medieval-throne.glb", "KingMedievalThrone", Vector3(0.95, 0.28, 4.9), 180.0, 2.05, true)
	_place_glb(PROPS_DIR + "SM_PoorRug.glb", "ThroneRoomRug", Vector3(0.0, 0.02, 0.6), 0.0, 1.6, false)
	_place_glb(PROPS_DIR + "SM_Container_Reliquary.glb", "RoyalReliquary", Vector3(-3.0, 0.0, 5.2), 25.0, 1.0, true)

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
		{"pos": Vector3(-3.0, 1.9, -6.5), "yaw": 0.0},
		{"pos": Vector3(3.0, 1.9, -6.5), "yaw": 0.0},
		{"pos": Vector3(-3.0, 2.0, 1.2), "yaw": 90.0},
		{"pos": Vector3(3.0, 2.0, 1.2), "yaw": -90.0},
	]
	for idx in range(torch_spots.size()):
		var tp: Vector3 = torch_spots[idx]["pos"] as Vector3
		var ty: float = float(torch_spots[idx]["yaw"])
		_place_glb(PROPS_DIR + "SM_WallTorch.glb", "CastleWallTorch_%d" % idx, tp, ty, 1.0, false)
		var tfx: CastleFireVFX = CastleFireVFX.create_fire("torch")
		tfx.position = tp + Vector3(0.0, 0.32, 0.0)
		add_child(tfx)

	# 8. Warm Royal Hall Overhead Fill Lighting
	_add_royal_light("ThroneRoomOverhead", Vector3(0.0, 4.2, 2.4), Color("#ffe4b0"), 1.85, 16.0)
	_add_royal_light("AudienceHallOverhead", Vector3(0.0, 3.8, -2.8), Color("#ffebd0"), 1.45, 14.0)

	return _zones


func get_royal_zones() -> Dictionary:
	return _zones.duplicate(true)


func get_castle_center_xz() -> Vector2:
	return CASTLE_CENTER_XZ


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


func _add_mesh_colliders_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			mi.create_convex_collision(true, false)
	for c in node.get_children():
		_add_mesh_colliders_recursive(c)


func _add_solid_textured_box(bname: String, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.name = bname
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	add_child(sb)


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
