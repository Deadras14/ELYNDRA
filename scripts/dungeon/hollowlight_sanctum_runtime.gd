class_name HollowlightSanctumRuntime
extends Node3D

## ELYNDRA — Phase 8 Dungeon Vertical Slice: The Hollowlight Sanctum
## 8 Connected Rooms: Entrance Vestibule, Central Atrium, Resonance Chamber (Puzzle 1),
## Sunken Passage (Timed Hazards + Climb Bypass), Guardian Hall (Stone Sentinel),
## Seal Chamber (Puzzle 2), Heart Chamber (Heart of Hollowlight Reward) & Return Route.

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const SENTINEL_SCENE_PATH := "res://scenes/enemies/stone_sentinel.tscn"
const OVERWORLD_SCENE_PATH := "res://scenes/world/verdant_reach.tscn"

const PYLON_GLB := "res://assets/dungeons/hollowlight_sanctum/HOLLOWLIGHT_RESONANCE_PYLON.glb"
const DIAL_GLB := "res://assets/dungeons/hollowlight_sanctum/HOLLOWLIGHT_SEAL_DIAL.glb"
const HEART_GLB := "res://assets/dungeons/hollowlight_sanctum/HOLLOWLIGHT_HEART_CORE.glb"
const RUIN_ARCH_GLB := "res://assets/environments/hand_painted_ruins/Ruin_Arch_Intact.glb"
const RUIN_ALTAR_GLB := "res://assets/environments/hand_painted_ruins/Ruin_Altar.glb"
const CRYSTAL_SPIRE_GLB := "res://assets/environments/hand_painted_ruins/Crystal_Spire_Large.glb"
const CRYSTAL_CLUSTER_GLB := "res://assets/environments/hand_painted_ruins/Crystal_Cluster_Medium_A.glb"

var respawn_position: Vector3 = Vector3(0.0, 0.15, 31.0)

var _player: PlayerController
var _guardian: EnemyBase
var _mobile_controls: MobileControls
var _combat_hud: CombatHUD
var _combat_feedback: CombatFeedback
var _sfx_bank: CombatSFXBank

var _puzzle_one: ResonanceArrayPuzzle
var _puzzle_two: SealAlignmentPuzzle
var _atrium_gate_mesh: MeshInstance3D
var _atrium_gate_col: CollisionShape3D
var _heart_gate_mesh: MeshInstance3D
var _heart_gate_col: CollisionShape3D
var _heart_core_visual: Node3D
var _heart_relic: HeartRelicInteractable
var _entrance_portal: DungeonPortalInteractable
var _heart_return_portal: DungeonPortalInteractable
var _hazards: Array[TimedEnergyHazard] = []

var _stone_mat: StandardMaterial3D
var _floor_mat: StandardMaterial3D
var _gold_mat: StandardMaterial3D
var _gate_mat: StandardMaterial3D
var _anim_t: float = 0.0


func _ready() -> void:
	QualitySettings.detect_default_profile()
	_init_shared_materials()
	_setup_environment()
	_build_dungeon_architecture()
	_build_puzzle_one_resonance()
	_build_sunken_passage_hazards()
	_build_guardian_hall()
	_build_puzzle_two_seal()
	_build_heart_chamber()
	_build_portals_and_lore()
	_spawn_player_and_hud()
	_restore_persisted_state()


func _process(delta: float) -> void:
	_anim_t += delta
	if _heart_core_visual != null and is_instance_valid(_heart_core_visual):
		var outer: Node3D = _heart_core_visual.find_child("AstrolabeRingOuter", true, false) as Node3D
		var inner: Node3D = _heart_core_visual.find_child("AstrolabeRingInner", true, false) as Node3D
		var crystal: Node3D = _heart_core_visual.find_child("HeartCrystalCenter", true, false) as Node3D
		if outer != null:
			outer.rotate_y(0.55 * delta)
		if inner != null:
			inner.rotate_z(-0.85 * delta)
		if crystal != null:
			crystal.rotate_y(1.2 * delta)


func _init_shared_materials() -> void:
	# Mobile-optimized shared materials (4 materials total for all dungeon stonework)
	var noise := FastNoiseLite.new()
	noise.seed = 812
	noise.frequency = 0.05
	var ntex := NoiseTexture2D.new()
	ntex.width = 256
	ntex.height = 256
	ntex.seamless = true
	ntex.noise = noise

	_floor_mat = StandardMaterial3D.new()
	_floor_mat.albedo_texture = ntex
	_floor_mat.uv1_scale = Vector3(12.0, 12.0, 12.0)
	_floor_mat.albedo_color = Color(0.28, 0.34, 0.36)
	_floor_mat.roughness = 0.86

	_stone_mat = StandardMaterial3D.new()
	_stone_mat.albedo_texture = ntex
	_stone_mat.uv1_scale = Vector3(6.0, 3.0, 6.0)
	_stone_mat.albedo_color = Color(0.36, 0.40, 0.44)
	_stone_mat.roughness = 0.88

	_gold_mat = StandardMaterial3D.new()
	_gold_mat.albedo_color = Color(0.78, 0.62, 0.32)
	_gold_mat.metallic = 0.80
	_gold_mat.roughness = 0.32

	_gate_mat = StandardMaterial3D.new()
	_gate_mat.albedo_color = Color(0.22, 0.48, 0.52)
	_gate_mat.emission_enabled = true
	_gate_mat.emission = Color("#34c8be")
	_gate_mat.emission_energy_multiplier = 0.85
	_gate_mat.roughness = 0.45


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.08, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.58, 0.64)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.14, 0.24, 0.28)
	env.fog_depth_begin = 16.0
	env.fog_depth_end = 56.0
	env.glow_enabled = true
	env.glow_intensity = minf(QualitySettings.get_glow_intensity(), 0.22)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Single shadow-casting key light for crisp mobile performance
	var sun := DirectionalLight3D.new()
	sun.name = "SanctumKeyLight"
	sun.light_color = Color("#b8f0ec")
	sun.light_energy = 0.92
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 52.0
	sun.rotation_degrees = Vector3(-52.0, -24.0, 0.0)
	add_child(sun)


func _add_solid_box(parent: Node, box_name: String, pos: Vector3, size: Vector3, mat: Material, is_climbable: bool = false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = box_name
	body.collision_layer = (1 | 32) if is_climbable else 1
	body.collision_mask = 0
	if is_climbable:
		body.add_to_group("climbable_surface")
	body.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


func _place_glb(parent: Node, path: String, node_name: String, pos: Vector3, rot_y_deg: float, scl: float) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		return null
	var inst: Node3D = ps.instantiate() as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees.y = rot_y_deg
	inst.scale = Vector3.ONE * scl
	parent.add_child(inst)
	return inst


func _build_dungeon_architecture() -> void:
	var arch_root := Node3D.new()
	arch_root.name = "SanctumArchitecture"
	add_child(arch_root)

	# Continuous stepped stone floor spanning all 8 connected rooms (x: -26..+26, z: -36..+36)
	_add_solid_box(arch_root, "SanctumFloor", Vector3(0.0, -0.5, 0.0), Vector3(56.0, 1.0, 76.0), _floor_mat)

	var h: float = 7.5
	var hy: float = h * 0.5
	# Outer perimeter walls enclosing the entire dungeon cleanly
	_add_solid_box(arch_root, "WallSouthOuter", Vector3(0.0, hy, 35.5), Vector3(16.0, h, 1.0), _stone_mat)
	_add_solid_box(arch_root, "WallNorthOuter", Vector3(0.0, hy, -34.5), Vector3(20.0, h, 1.0), _stone_mat)
	_add_solid_box(arch_root, "WallWestOuter", Vector3(-24.5, hy, 0.0), Vector3(1.0, h, 46.0), _stone_mat)
	_add_solid_box(arch_root, "WallEastOuter", Vector3(24.5, hy, -10.0), Vector3(1.0, h, 20.0), _stone_mat)

	# Entrance Vestibule side walls (z: +24..+35, x: +-7.5)
	_add_solid_box(arch_root, "VestibuleWallW", Vector3(-7.5, hy, 29.5), Vector3(1.0, h, 11.0), _stone_mat)
	_add_solid_box(arch_root, "VestibuleWallE", Vector3(7.5, hy, 29.5), Vector3(1.0, h, 11.0), _stone_mat)

	# Central Atrium walls (East solid wall at x=+9.5, South/North dividers with open doorways)
	_add_solid_box(arch_root, "AtriumWallE", Vector3(9.5, hy, 16.0), Vector3(1.0, h, 16.0), _stone_mat)
	_add_solid_box(arch_root, "AtriumNorthDivW", Vector3(-6.5, hy, 8.0), Vector3(6.5, h, 1.0), _stone_mat)
	_add_solid_box(arch_root, "AtriumNorthDivE", Vector3(6.5, hy, 8.0), Vector3(6.5, h, 1.0), _stone_mat)

	# Resonance Chamber North & South walls (x: -24..-9, z: +9.5 and +22.5)
	_add_solid_box(arch_root, "ResonanceWallS", Vector3(-16.5, hy, 22.5), Vector3(16.0, h, 1.0), _stone_mat)
	_add_solid_box(arch_root, "ResonanceWallN", Vector3(-16.5, hy, 9.5), Vector3(16.0, h, 1.0), _stone_mat)

	# Sunken Passage side walls (x: +-6.0, z: -2..+8)
	_add_solid_box(arch_root, "PassageWallW", Vector3(-6.0, hy, 3.0), Vector3(1.0, h, 10.0), _stone_mat)
	_add_solid_box(arch_root, "PassageWallE", Vector3(6.0, hy, 3.0), Vector3(1.0, h, 10.0), _stone_mat)

	# Seal Chamber (West) & Guardian Hall (East) North/South walls (z: -18.5 and -1.5)
	_add_solid_box(arch_root, "SealWallN", Vector3(-15.5, hy, -18.5), Vector3(18.0, h, 1.0), _stone_mat)
	_add_solid_box(arch_root, "SealWallS", Vector3(-15.5, hy, -1.5), Vector3(18.0, h, 1.0), _stone_mat)
	_add_solid_box(arch_root, "GuardianWallN", Vector3(15.5, hy, -18.5), Vector3(18.0, h, 1.0), _stone_mat)
	_add_solid_box(arch_root, "GuardianWallS", Vector3(15.5, hy, -1.5), Vector3(18.0, h, 1.0), _stone_mat)

	# Heart Chamber side walls (x: +-9.5, z: -34..-18)
	_add_solid_box(arch_root, "HeartWallW", Vector3(-9.5, hy, -26.5), Vector3(1.0, h, 16.0), _stone_mat)
	_add_solid_box(arch_root, "HeartWallE", Vector3(9.5, hy, -26.5), Vector3(1.0, h, 16.0), _stone_mat)

	# Decorative Hand-Painted Ruin Archways & Crystal Clusters giving memorable scale & landmark readability
	_place_glb(arch_root, RUIN_ARCH_GLB, "AtriumSouthArch", Vector3(0.0, 0.0, 24.0), 0.0, 1.45)
	_place_glb(arch_root, RUIN_ARCH_GLB, "AtriumWestArch", Vector3(-9.2, 0.0, 16.0), 90.0, 1.35)
	_place_glb(arch_root, RUIN_ARCH_GLB, "AtriumNorthArch", Vector3(0.0, 0.0, 8.0), 0.0, 1.45)
	_place_glb(arch_root, RUIN_ARCH_GLB, "HeartEntranceArch", Vector3(0.0, 0.0, -18.0), 0.0, 1.45)
	_place_glb(arch_root, CRYSTAL_CLUSTER_GLB, "AtriumCrystalW", Vector3(-6.2, 0.0, 20.5), 25.0, 1.1)
	_place_glb(arch_root, CRYSTAL_CLUSTER_GLB, "AtriumCrystalE", Vector3(6.2, 0.0, 20.5), -35.0, 1.1)

	# Gate 1: Atrium North Gate (opened by Puzzle One: Resonance Array)
	var g1_body := StaticBody3D.new()
	g1_body.name = "AtriumNorthGate"
	g1_body.collision_layer = 1
	g1_body.position = Vector3(0.0, 2.4, 8.0)
	_atrium_gate_mesh = MeshInstance3D.new()
	var g1_bm := BoxMesh.new()
	g1_bm.size = Vector3(5.8, 4.8, 0.6)
	_atrium_gate_mesh.mesh = g1_bm
	_atrium_gate_mesh.material_override = _gate_mat
	g1_body.add_child(_atrium_gate_mesh)
	_atrium_gate_col = CollisionShape3D.new()
	var g1_sh := BoxShape3D.new()
	g1_sh.size = g1_bm.size
	_atrium_gate_col.shape = g1_sh
	g1_body.add_child(_atrium_gate_col)
	arch_root.add_child(g1_body)

	# Gate 2: Heart Chamber Gate (opened by Puzzle Two: Seal Alignment)
	var g2_body := StaticBody3D.new()
	g2_body.name = "HeartChamberGate"
	g2_body.collision_layer = 1
	g2_body.position = Vector3(0.0, 2.4, -18.0)
	_heart_gate_mesh = MeshInstance3D.new()
	var g2_bm := BoxMesh.new()
	g2_bm.size = Vector3(5.8, 4.8, 0.6)
	_heart_gate_mesh.mesh = g2_bm
	_heart_gate_mesh.material_override = _gate_mat
	g2_body.add_child(_heart_gate_mesh)
	_heart_gate_col = CollisionShape3D.new()
	var g2_sh := BoxShape3D.new()
	g2_sh.size = g2_bm.size
	_heart_gate_col.shape = g2_sh
	g2_body.add_child(_heart_gate_col)
	arch_root.add_child(g2_body)


func _build_puzzle_one_resonance() -> void:
	_puzzle_one = ResonanceArrayPuzzle.new()
	_puzzle_one.name = "ResonanceArrayPuzzle"
	add_child(_puzzle_one)
	_puzzle_one.puzzle_solved.connect(_on_puzzle_one_solved)
	_puzzle_one.wrong_sequence.connect(_on_puzzle_one_wrong)
	_puzzle_one.progress_updated.connect(_on_puzzle_one_progress)

	# 3 Pylons in Resonance Chamber (West Wing) with visual golden band clues (1, 2, 3 bands)
	var specs: Array = [
		[1, "I", Vector3(-13.5, 0.0, 13.0)],
		[2, "II", Vector3(-19.5, 0.0, 16.0)],
		[3, "III", Vector3(-13.5, 0.0, 19.0)],
	]
	for sp in specs:
		var idx: int = int(sp[0])
		var lbl: String = String(sp[1])
		var pos: Vector3 = sp[2] as Vector3

		var vis: Node3D = _place_glb(self, PYLON_GLB, "ResonancePylonVisual_%d" % idx, pos, 0.0, 1.0)
		var crystal: MeshInstance3D = vis.find_child("ResonanceCrystal", true, false) as MeshInstance3D if vis != null else null
		# Visual clue: add `idx` golden horizontal clue rings around the plinth so order is readable without text!
		if vis != null:
			for b in range(idx):
				var ring := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.44
				cyl.bottom_radius = 0.44
				cyl.height = 0.06
				ring.mesh = cyl
				ring.material_override = _gold_mat
				ring.position = Vector3(0.0, 0.55 + float(b) * 0.24, 0.0)
				vis.add_child(ring)

		var omni := OmniLight3D.new()
		omni.position = pos + Vector3(0.0, 2.3, 0.0)
		omni.omni_range = 6.5
		add_child(omni)

		var node := ResonanceNodeInteractable.new()
		node.name = "ResonanceNode_%d" % idx
		node.node_index = idx
		node.rune_tier_label = lbl
		node.position = pos
		node.add_child(_make_interact_sphere(2.2, 1.1))
		node.bind_visuals(crystal, omni)
		add_child(node)
		_puzzle_one.register_node(node)


func _build_sunken_passage_hazards() -> void:
	_hazards.clear()
	for spec in [[Vector3(0.0, 0.0, 2.8), 0.0], [Vector3(0.0, 0.0, -3.5), 1.9]]:
		var hz := TimedEnergyHazard.new()
		hz.name = "TimedEnergyPanel_%d" % _hazards.size()
		hz.position = spec[0] as Vector3
		hz.phase_offset = float(spec[1])
		add_child(hz)
		_hazards.append(hz)

	# Optional Phase 7 climbable side-ledge bypass along the West Sunken Passage wall
	_add_solid_box(self, "PassageClimbBypassWall", Vector3(-5.15, 1.5, 0.0), Vector3(0.45, 3.0, 10.0), _gold_mat, true)


func _build_guardian_hall() -> void:
	# NavigationMesh covering the Guardian Hall so existing Stone Sentinel navigates smoothly
	var nav_reg := NavigationRegion3D.new()
	nav_reg.name = "GuardianHallNavRegion"
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([
		Vector3(6.5, 0.0, -17.5),
		Vector3(23.5, 0.0, -17.5),
		Vector3(23.5, 0.0, -2.5),
		Vector3(6.5, 0.0, -2.5),
	])
	nm.add_polygon(PackedInt32Array([0, 1, 2]))
	nm.add_polygon(PackedInt32Array([0, 2, 3]))
	nav_reg.navigation_mesh = nm
	add_child(nav_reg)

	if ResourceLoader.exists(SENTINEL_SCENE_PATH):
		var ps: PackedScene = load(SENTINEL_SCENE_PATH) as PackedScene
		if ps != null:
			_guardian = ps.instantiate() as EnemyBase
			_guardian.name = "SanctumStoneGuardian"
			_guardian.region_name = "Guardian Hall"
			_guardian.position = Vector3(15.5, 0.1, -10.0)
			_guardian.patrol_waypoints = [
				Vector3(12.0, 0.0, -13.0),
				Vector3(19.0, 0.0, -7.0),
			]
			add_child(_guardian)


func _build_puzzle_two_seal() -> void:
	_puzzle_two = SealAlignmentPuzzle.new()
	_puzzle_two.name = "SealAlignmentPuzzle"
	add_child(_puzzle_two)
	_puzzle_two.puzzle_solved.connect(_on_puzzle_two_solved)
	_puzzle_two.progress_changed.connect(_on_puzzle_two_progress)

	# Central Seal Receiver Altar in the Seal Chamber (North-West Wing)
	var center := Vector3(-15.5, 0.0, -10.0)
	_place_glb(self, RUIN_ALTAR_GLB, "SealCenterReceiver", center, 0.0, 1.15)

	var dial_specs: Array = [
		["North Conduit Dial", Vector3(-15.5, 0.0, -14.8), 0, 1],
		["West Conduit Dial", Vector3(-20.3, 0.0, -10.0), 1, 2],
		["South Conduit Dial", Vector3(-15.5, 0.0, -5.2), 2, 3],
	]
	for i in range(dial_specs.size()):
		var ds: Array = dial_specs[i]
		var d_label: String = String(ds[0])
		var pos: Vector3 = ds[1] as Vector3
		var target_s: int = int(ds[2])
		var init_s: int = int(ds[3])

		var vis: Node3D = _place_glb(self, DIAL_GLB, "SealDialVisual_%d" % i, pos, 0.0, 1.0)
		var turret: Node3D = vis.find_child("DialTurret", true, false) as Node3D if vis != null else null
		var beam_mi := MeshInstance3D.new()
		beam_mi.name = "ConduitBeam"
		var beam_box := BoxMesh.new()
		beam_box.size = Vector3(0.14, 0.10, 4.1)
		beam_mi.mesh = beam_box
		beam_mi.position = Vector3(0.0, 0.22, 2.35)
		if turret != null:
			turret.add_child(beam_mi)

		var dial := SealDialInteractable.new()
		dial.name = "SealDial_%d" % i
		dial.dial_label = d_label
		dial.target_step = target_s
		dial.initial_step = init_s
		dial.position = pos
		dial.add_child(_make_interact_sphere(2.2, 1.1))
		dial.bind_visuals(turret, beam_mi)
		add_child(dial)
		_puzzle_two.register_dial(dial)


func _build_heart_chamber() -> void:
	var heart_pos := Vector3(0.0, 0.0, -26.0)
	_heart_core_visual = _place_glb(self, HEART_GLB, "HeartOfHollowlightCenterpiece", heart_pos, 0.0, 1.25)
	_place_glb(self, CRYSTAL_SPIRE_GLB, "HeartCrystalW", Vector3(-6.2, 0.0, -29.5), 20.0, 1.2)
	_place_glb(self, CRYSTAL_SPIRE_GLB, "HeartCrystalE", Vector3(6.2, 0.0, -29.5), -20.0, 1.2)

	var heart_light := OmniLight3D.new()
	heart_light.name = "HeartChamberLight"
	heart_light.light_color = Color("#46f4e4")
	heart_light.light_energy = 2.6
	heart_light.omni_range = 16.0
	heart_light.position = heart_pos + Vector3(0.0, 2.6, 0.0)
	add_child(heart_light)

	_heart_relic = HeartRelicInteractable.new()
	_heart_relic.name = "HeartOfHollowlightRelic"
	_heart_relic.position = heart_pos
	_heart_relic.add_child(_make_interact_sphere(2.6, 1.2))
	_heart_relic.heart_claimed.connect(_on_heart_claimed)
	add_child(_heart_relic)


func _build_portals_and_lore() -> void:
	# 1. Permanent Entrance Return Portal back to The Verdant Reach
	_entrance_portal = DungeonPortalInteractable.new()
	_entrance_portal.name = "EntranceReturnPortal"
	_entrance_portal.target_scene_path = OVERWORLD_SCENE_PATH
	_entrance_portal.destination_title = "The Verdant Reach"
	_entrance_portal.portal_prompt = "Return to The Verdant Reach"
	_entrance_portal.locked = false
	_entrance_portal.position = Vector3(0.0, 0.0, 33.8)
	_entrance_portal.add_child(_make_interact_sphere(2.4, 1.2))
	add_child(_entrance_portal)

	# 2. Heart Chamber Return Waygate (unlocks upon claiming the Heart of Hollowlight)
	_heart_return_portal = DungeonPortalInteractable.new()
	_heart_return_portal.name = "HeartReturnPortal"
	_heart_return_portal.target_scene_path = OVERWORLD_SCENE_PATH
	_heart_return_portal.destination_title = "The Verdant Reach"
	_heart_return_portal.portal_prompt = "Return to The Verdant Reach (Waygate)"
	_heart_return_portal.locked = true
	_heart_return_portal.locked_message = "Claim the Heart of Hollowlight to awaken this return waygate."
	_heart_return_portal.position = Vector3(0.0, 0.0, -31.8)
	_heart_return_portal.add_child(_make_interact_sphere(2.4, 1.2))
	add_child(_heart_return_portal)

	# 3. Resonance Chamber Floor Clue Tablet
	var clue := LoreTabletInteractable.new()
	clue.name = "ResonanceClueTablet"
	clue.lore_title = "Inscription of the Three Echoes"
	clue.lore_body = "Those who seek the Heart of Hollowlight must sound the western pylons in ascending resonance: One Band, Two Bands, Three Bands (I -> II -> III)."
	clue.position = Vector3(-9.5, 0.0, 16.0)
	clue.add_child(_make_interact_sphere(2.2, 1.0))
	clue.lore_requested.connect(_on_lore_requested)
	add_child(clue)

	# 4. Phase 7 Gradual 3-Level Hint Stone + Sanctum Bronze Key + Locked Side Vault Door + Bonus Chest
	var res_hint := PuzzleHintStone.new()
	res_hint.name = "ResonanceHintStone"
	res_hint.puzzle_title = "Resonance Array"
	res_hint.hint_level_1 = "Each pylon in this western hall bears carved stone bands."
	res_hint.hint_level_2 = "Count the glowing bands on each pylon—one, two, and three."
	res_hint.hint_level_3 = "Activate the Resonance Pylons in ascending order: I -> II -> III."
	res_hint.position = Vector3(-7.0, 0.0, 14.5)
	res_hint.hint_revealed.connect(func(_lvl: int, htxt: String) -> void:
		if _combat_hud != null:
			_combat_hud.show_notification(htxt, 4.0)
	)
	add_child(res_hint)

	var bronze_key := DungeonKeyInteractable.new()
	bronze_key.name = "SanctumBronzeKey"
	bronze_key.key_id = "hollowlight_bronze_key"
	bronze_key.key_name = "Sanctum Bronze Key"
	bronze_key.position = Vector3(-13.5, 0.0, 18.0)
	bronze_key.key_collected.connect(func(_kid: String, kname: String) -> void:
		if _combat_hud != null:
			_combat_hud.show_notification("OBTAINED: %s" % kname.to_upper(), 2.8)
	)
	add_child(bronze_key)

	var vault_door := LockedDungeonDoor.new()
	vault_door.name = "HollowlightSideVaultDoor"
	vault_door.door_id = "hollowlight_vault_door"
	vault_door.required_key_id = "hollowlight_bronze_key"
	vault_door.required_key_name = "Sanctum Bronze Key"
	vault_door.position = Vector3(7.2, 0.0, 22.0)
	vault_door.rotation_degrees.y = 90.0
	vault_door.door_unlocked.connect(func(_did: String) -> void:
		if _combat_hud != null:
			_combat_hud.show_notification("SIDE VAULT UNLOCKED!", 2.8)
	)
	add_child(vault_door)

	var vault_chest := TreasureChestInteractable.new()
	vault_chest.name = "HollowlightVaultChest"
	vault_chest.chest_id = "chest_hollowlight_vault"
	vault_chest.reward_item_id = "hollowlight_warden_band"
	vault_chest.reward_name = "Hollowlight Warden's Band"
	vault_chest.reward_slot = "accessory"
	vault_chest.reward_rarity = "Relic"
	vault_chest.reward_atk = 5
	vault_chest.reward_def = 6
	vault_chest.reward_hp = 30
	vault_chest.reward_crit = 6
	vault_chest.reward_exp = 45
	vault_chest.reward_desc = "An ancient relic band hidden inside the locked side vault of Hollowlight Sanctum."
	vault_chest.position = Vector3(9.4, 0.0, 22.0)
	vault_chest.rotation_degrees.y = -90.0
	vault_chest.add_child(_make_interact_sphere(2.3, 0.6))
	add_child(vault_chest)


func _spawn_player_and_hud() -> void:
	var ps: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	if ps == null:
		return
	_player = ps.instantiate() as PlayerController
	_player.name = "Player"
	_player.position = respawn_position
	add_child(_player)

	if _guardian != null:
		_guardian.set_target(_player)
		_player.exclude_camera_collider(_guardian.get_rid())

	if _player.get_combat_controller() != null and _player.get_combat_controller().health != null:
		_player.get_combat_controller().health.died.connect(_on_player_died)

	_mobile_controls = MobileControls.new()
	_mobile_controls.name = "MobileControls"
	add_child(_mobile_controls)
	_mobile_controls.bind_player(_player)

	_combat_hud = CombatHUD.new()
	_combat_hud.name = "CombatHUD"
	add_child(_combat_hud)
	_combat_hud.bind_actors(_player, _guardian, null)
	_combat_hud.show_region_banner("THE HOLLOWLIGHT SANCTUM", "Ancient Temple of the Forgotten Realm")
	_refresh_dungeon_quest()

	_combat_feedback = CombatFeedback.new()
	_combat_feedback.name = "CombatFeedback"
	add_child(_combat_feedback)
	_combat_feedback.bind_player(_player)
	if _guardian != null:
		_combat_feedback.bind_enemy(_guardian)

	if _combat_feedback.get_vfx_hub() != null:
		_combat_feedback.get_vfx_hub().spawn_glyphlux_circle(ElyndraVFXHub.GLYPHLUX_HOLY, self, Vector3(0.0, 0.0, -26.0), 2.0)

	_sfx_bank = CombatSFXBank.new()
	_sfx_bank.name = "CombatSFXBank"
	add_child(_sfx_bank)
	_sfx_bank.bind_feedback(_combat_feedback, _player.get_ability_controller())


func _restore_persisted_state() -> void:
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store == null:
		return
	if store.get_world_flag("hollowlight_puzzle1_solved"):
		_puzzle_one.restore_solved()
		_open_gate(_atrium_gate_mesh, _atrium_gate_col, true)
	if store.get_world_flag("hollowlight_puzzle2_solved"):
		_puzzle_two.restore_solved()
		_open_gate(_heart_gate_mesh, _heart_gate_col, true)
	if store.get_world_flag("hollowlight_sanctum_cleared"):
		_heart_relic.restore_claimed()
		_heart_return_portal.unlock_portal()
	_refresh_dungeon_quest()


func _open_gate(mesh_node: MeshInstance3D, col_node: CollisionShape3D, immediate: bool = false) -> void:
	if col_node != null:
		col_node.set_deferred("disabled", true)
	if mesh_node != null and is_instance_valid(mesh_node):
		if immediate:
			mesh_node.position.y = 5.4
			mesh_node.visible = false
		else:
			var tw: Tween = create_tween()
			tw.tween_property(mesh_node, "position:y", 5.4, 0.85).set_ease(Tween.EASE_OUT)
			tw.finished.connect(func() -> void:
				if is_instance_valid(mesh_node):
					mesh_node.visible = false
			)


func _on_puzzle_one_progress(step: int, total: int) -> void:
	if _combat_hud != null and step > 0 and step < total:
		_combat_hud.show_notification("RESONANCE ARRAY: %d / %d" % [step, total], 1.6)


func _on_puzzle_one_wrong(_fails: int, hint_text: String) -> void:
	if _combat_hud != null:
		_combat_hud.show_notification(hint_text, 2.8)


func _on_puzzle_one_solved() -> void:
	_open_gate(_atrium_gate_mesh, _atrium_gate_col, false)
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.set_world_flag("hollowlight_puzzle1_solved", true)
	if _combat_hud != null:
		_combat_hud.show_notification("RESONANCE ARRAY SOLVED — SUNKEN PASSAGE UNSEALED!", 3.2)
	if _combat_feedback != null and _combat_feedback.get_vfx_hub() != null:
		_combat_feedback.get_vfx_hub().spawn_kroma(ElyndraVFXHub.KROMA_HEALING_WAVE, self, Vector3(0.0, 0.1, 8.0), 1.3)
	_refresh_dungeon_quest()


func _on_puzzle_two_progress(aligned: int, total: int) -> void:
	if _combat_hud != null and aligned < total:
		_combat_hud.show_notification("SEAL CONDUITS ALIGNED: %d / %d" % [aligned, total], 1.8)


func _on_puzzle_two_solved() -> void:
	_open_gate(_heart_gate_mesh, _heart_gate_col, false)
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		store.set_world_flag("hollowlight_puzzle2_solved", true)
	if _combat_hud != null:
		_combat_hud.show_notification("SEAL ALIGNED — HEART CHAMBER UNSEALED!", 3.2)
	if _combat_feedback != null and _combat_feedback.get_vfx_hub() != null:
		_combat_feedback.get_vfx_hub().spawn_kroma(ElyndraVFXHub.KROMA_HEALING_WAVE, self, Vector3(0.0, 0.1, -18.0), 1.35)
	_refresh_dungeon_quest()


func _on_heart_claimed(_id: StringName, rname: String) -> void:
	if _heart_return_portal != null:
		_heart_return_portal.unlock_portal()
	if _combat_hud != null:
		_combat_hud.show_notification("SANCTUM CLEARED — CLAIMED %s!" % rname.to_upper(), 4.0)
	if _combat_feedback != null and _combat_feedback.get_vfx_hub() != null:
		_combat_feedback.get_vfx_hub().spawn_kroma(ElyndraVFXHub.KROMA_HEALING_WAVE, self, Vector3(0.0, 0.2, -26.0), 1.6, Color("#56ffe6"))
	_refresh_dungeon_quest()


func _on_lore_requested(title: String, body: String) -> void:
	if _combat_hud != null:
		_combat_hud.show_lore_panel(title, body)


func _on_player_died() -> void:
	if _combat_hud != null:
		_combat_hud.show_notification("RETURNING TO SANCTUM VESTIBULE...", 2.0)
	var t: SceneTreeTimer = get_tree().create_timer(2.0)
	t.timeout.connect(_respawn_in_vestibule)


func _respawn_in_vestibule() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_player.global_position = respawn_position
	_player.velocity = Vector3.ZERO
	if _player.get_combat_controller() != null and _player.get_combat_controller().health != null:
		_player.get_combat_controller().health.reset_full()
	if _player.get_animation_controller() != null:
		_player.get_animation_controller().reset_from_death()
	_player.reset_camera_effects()
	for hz in _hazards:
		if hz != null and is_instance_valid(hz):
			hz.reset_cycle()


func _refresh_dungeon_quest() -> void:
	if _combat_hud == null:
		return
	var l1: String = "• Solve Resonance Array (1/1) ✓" if (_puzzle_one != null and _puzzle_one.is_solved()) else "• Solve Resonance Array (0/1)"
	var l2: String = "• Align Ancient Seal (1/1) ✓" if (_puzzle_two != null and _puzzle_two.is_solved()) else "• Align Ancient Seal (0/1)"
	var l3: String = "• Claim Heart of Hollowlight (1/1) ✓" if (_heart_relic != null and _heart_relic.is_claimed()) else "• Claim Heart of Hollowlight (0/1)"
	_combat_hud.set_quest_text("%s\n%s\n%s" % [l1, l2, l3])


func _make_interact_sphere(radius: float, y_offset: float) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = radius
	cs.shape = sp
	cs.position = Vector3(0.0, y_offset, 0.0)
	return cs
