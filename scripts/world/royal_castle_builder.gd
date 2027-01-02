class_name RoyalCastleBuilder
extends Node3D

## Phase 4 — Royal Castle of Elyndra Environment.
## Builds an accessible, solid-collision medieval fantasy Royal Castle overlooking Sunfall Hamlet
## with Throne Room, Audience Chamber, Private Royal Chamber, Council Chamber, Restricted Royal Garden,
## and Royal Balcony, styled in carved stone with emerald and gold royal accents.

const CASTLE_CENTER_XZ := Vector2(2.0, 32.5)
const CASTLE_RADIUS: float = 13.5

var _base_y: float = 0.0
var _zones: Dictionary = {}


func build_castle(height_sampler: Callable) -> Dictionary:
	name = "RoyalCastleOfElyndra"
	_base_y = float(height_sampler.call(CASTLE_CENTER_XZ.x, CASTLE_CENTER_XZ.y)) if height_sampler.is_valid() else 0.0
	position = Vector3(CASTLE_CENTER_XZ.x, _base_y, CASTLE_CENTER_XZ.y)

	# Define exact world-space XZ coordinates for all 6 authorized royal zones
	_zones = {
		QueenResidenceController.ZONE_THRONE_ROOM: CASTLE_CENTER_XZ + Vector2(0.0, 2.2),
		QueenResidenceController.ZONE_AUDIENCE_CHAMBER: CASTLE_CENTER_XZ + Vector2(0.0, -1.6),
		QueenResidenceController.ZONE_PRIVATE_CHAMBER: CASTLE_CENTER_XZ + Vector2(-6.0, 2.4),
		QueenResidenceController.ZONE_COUNCIL_CHAMBER: CASTLE_CENTER_XZ + Vector2(6.0, 2.2),
		QueenResidenceController.ZONE_ROYAL_GARDEN: CASTLE_CENTER_XZ + Vector2(6.0, -2.0),
		QueenResidenceController.ZONE_ROYAL_BALCONY: CASTLE_CENTER_XZ + Vector2(0.0, -5.0),
	}

	var stone_tex: Texture2D = load("res://assets/models/ruins/mossback_ruins/textures/MR_Stone_Albedo.png") as Texture2D
	var stone_mat := _make_mat(Color("#a8a498"), 0.84, 0.05, stone_tex, Vector3(0.32, 0.32, 0.32))
	var dark_stone := _make_mat(Color("#767872"), 0.86, 0.08, stone_tex, Vector3(0.38, 0.38, 0.38))
	var emerald_mat := _make_mat(Color("#1f7a56"), 0.56, 0.14)
	var gold_mat := _make_mat(Color("#d8b056"), 0.28, 0.80)
	var hedge_mat := _make_mat(Color("#2a6b3e"), 0.84, 0.0)
	var wood_mat := _make_mat(Color("#5a3b26"), 0.78, 0.05, stone_tex, Vector3(0.6, 0.6, 0.6))

	# 1. Grand Castle Stone Foundation Platform (accessible from south causeway)
	_add_solid_box("CastleFloor", Vector3(0.0, -0.25, 0.0), Vector3(19.0, 0.5, 13.0), stone_mat)
	# Approach Royal Causeway connecting Sunfall Hamlet to Royal Balcony entrance
	_add_solid_box("RoyalCauseway", Vector3(0.0, -0.30, -8.2), Vector3(4.6, 0.4, 5.2), dark_stone)

	# 2. Emerald & Gold Royal Carpet leading from Audience Chamber to Twin Thrones
	_add_visual_box("RoyalCarpet", Vector3(0.0, 0.02, -0.4), Vector3(2.4, 0.03, 8.8), emerald_mat)
	_add_visual_box("RoyalCarpetTrimL", Vector3(-1.26, 0.025, -0.4), Vector3(0.14, 0.03, 8.8), gold_mat)
	_add_visual_box("RoyalCarpetTrimR", Vector3(1.26, 0.025, -0.4), Vector3(0.14, 0.03, 8.8), gold_mat)

	# 3. Throne Dais & Twin Royal Thrones (Queen Seraphina & King Aldric)
	_add_solid_box("ThroneDais", Vector3(0.0, 0.16, 3.6), Vector3(5.6, 0.32, 2.8), dark_stone)
	_add_solid_box("QueenThroneSeat", Vector3(-0.9, 0.58, 4.1), Vector3(0.95, 0.52, 0.85), gold_mat)
	_add_solid_box("QueenThroneBack", Vector3(-0.9, 1.38, 4.45), Vector3(0.95, 1.35, 0.18), emerald_mat)
	_add_solid_box("KingThroneSeat", Vector3(0.9, 0.58, 4.1), Vector3(0.95, 0.52, 0.85), gold_mat)
	_add_solid_box("KingThroneBack", Vector3(0.9, 1.38, 4.45), Vector3(0.95, 1.35, 0.18), emerald_mat)

	# 4. Castle Perimeter Walls & Corner Towers (wide open south archway for player entry!)
	_add_solid_box("NorthCastleWall", Vector3(0.0, 2.6, 6.2), Vector3(19.0, 5.2, 0.7), stone_mat)
	_add_solid_box("WestCastleWall", Vector3(-9.2, 2.4, 0.0), Vector3(0.7, 4.8, 12.6), stone_mat)
	_add_solid_box("EastCastleWall", Vector3(9.2, 2.4, 0.0), Vector3(0.7, 4.8, 12.6), stone_mat)
	# South wall split around 4.8m wide grand entrance arch
	_add_solid_box("SouthCastleWallL", Vector3(-5.8, 2.2, -6.2), Vector3(6.8, 4.4, 0.7), stone_mat)
	_add_solid_box("SouthCastleWallR", Vector3(5.8, 2.2, -6.2), Vector3(6.8, 4.4, 0.7), stone_mat)
	_add_visual_box("SouthEntranceLintel", Vector3(0.0, 4.1, -6.2), Vector3(5.2, 0.9, 0.9), dark_stone)

	# Four Corner Castle Towers
	for tx in [-9.2, 9.2]:
		for tz in [-6.2, 6.2]:
			_add_solid_cyl("CastleTower_%d_%d" % [int(tx), int(tz)], Vector3(tx, 3.6, tz), 1.35, 7.2, dark_stone)

	# Throne Hall Colonnade Pillars & Royal Emerald/Gold Banners
	for px in [-3.4, 3.4]:
		for pz in [-2.6, 1.4]:
			_add_solid_cyl("HallPillar_%d_%d" % [int(px), int(pz)], Vector3(px, 2.2, pz), 0.38, 4.4, stone_mat)
			_add_visual_box("RoyalBanner_%d_%d" % [int(px), int(pz)], Vector3(px, 2.5, pz - 0.42), Vector3(0.65, 1.9, 0.06), emerald_mat)
			_add_visual_box("BannerTrim_%d_%d" % [int(px), int(pz)], Vector3(px, 1.52, pz - 0.43), Vector3(0.68, 0.14, 0.07), gold_mat)

	# 5. Private Royal Chamber Furnishings (West Wing)
	_add_solid_box("RoyalBedFrame", Vector3(-7.4, 0.42, 4.0), Vector3(2.2, 0.84, 1.6), wood_mat)
	_add_visual_box("RoyalBedCanopy", Vector3(-7.4, 0.92, 4.0), Vector3(2.0, 0.18, 1.45), emerald_mat)

	# 6. Royal Council Chamber Table (East Wing)
	_add_solid_cyl("CouncilTable", Vector3(6.4, 0.48, 3.2), 1.25, 0.96, wood_mat)

	# 7. Restricted Royal Garden (South-East Terrace)
	_add_solid_box("GardenHedgeN", Vector3(6.2, 0.6, -0.3), Vector3(4.2, 1.2, 0.45), hedge_mat)
	_add_solid_cyl("GardenFountain", Vector3(6.4, 0.45, -3.2), 0.85, 0.90, stone_mat)

	# 8. Warm Royal Interior Lighting (Throne Hall, Private Chamber, Council Chamber)
	_add_royal_light("ThroneRoomLight", Vector3(0.0, 3.8, 1.8), Color("#ffdfa0"), 2.1, 14.0)
	_add_royal_light("AudienceHallLight", Vector3(0.0, 3.4, -3.0), Color("#ffe4b5"), 1.6, 12.0)
	_add_royal_light("PrivateChamberLight", Vector3(-6.2, 3.0, 2.5), Color("#ffd699"), 1.3, 9.0)
	_add_royal_light("RoyalGardenLight", Vector3(6.2, 2.8, -2.2), Color("#7cf2be"), 1.2, 9.0)

	return _zones


func get_royal_zones() -> Dictionary:
	return _zones.duplicate(true)


func get_castle_center_xz() -> Vector2:
	return CASTLE_CENTER_XZ


func _make_mat(col: Color, rough: float, met: float, tex: Texture2D = null, uv_scl: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = met
	if tex != null:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = uv_scl
	return m


func _add_visual_box(bname: String, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = bname
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _add_solid_box(bname: String, pos: Vector3, sz: Vector3, mat: Material) -> void:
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


func _add_solid_cyl(cname: String, pos: Vector3, rad: float, h: float, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad * 1.06
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	sb.add_child(mi)
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = rad
	cs.height = h
	col.shape = cs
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
