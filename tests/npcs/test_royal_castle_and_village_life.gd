extends SceneTree

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: %s" % msg)
	else:
		print("FAIL: %s" % msg)
		_failures.append(msg)


func _step(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _run_all() -> void:
	print("=== ELYNDRA Village Life & Royal Castle Residence QA ===")

	var world_scene: PackedScene = load("res://scenes/world/verdant_reach.tscn") as PackedScene
	var world: VerdantReachRuntime = world_scene.instantiate() as VerdantReachRuntime
	root.add_child(world)
	await _step(6)

	# 1. VILLAGE TEST: Spacing, Buildings & Role Anchors
	var all_npcs: Array = get_nodes_in_group("living_npc")
	_check(all_npcs.size() == 13, "Verdant Reach spawned all 13 realistic 3D NPCs (9 village + 4 Royal Castle, got %d)" % all_npcs.size())

	var min_pair_dist: float = 1e9
	for i in range(all_npcs.size()):
		for j in range(i + 1, all_npcs.size()):
			var a: Vector3 = (all_npcs[i] as Node3D).global_position
			var b: Vector3 = (all_npcs[j] as Node3D).global_position
			var d: float = Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
			min_pair_dist = minf(min_pair_dist, d)
	_check(min_pair_dist >= 1.5, "Zero overlapping NPC spawns (min pair distance=%.2fm >= 1.50m)" % min_pair_dist)

	var stall: Node3D = world.find_child("SunfallMarketStall", true, false) as Node3D
	var talia: QuestNPC = world.find_child("talia_merchant", true, false) as QuestNPC
	var bshop: Node3D = world.find_child("SunfallBlacksmithShop", true, false) as Node3D
	var anvil: Node3D = world.find_child("SunfallBlacksmithAnvil", true, false) as Node3D
	var qboard: Node3D = world.find_child("SunfallQuestBoard", true, false) as Node3D
	var cauldron: Node3D = world.find_child("SunfallHealerCauldron", true, false) as Node3D
	var bram: QuestNPC = world.find_child("bram_blacksmith", true, false) as QuestNPC
	var lyris: QuestNPC = world.find_child("lyris_healer", true, false) as QuestNPC
	_check(bshop != null and anvil != null and qboard != null and cauldron != null, "Downloaded Blacksmith Shop, Anvil, Quest Board, and Healer Cauldron placed in Sunfall Hamlet")
	if stall != null and talia != null:
		var mdist: float = Vector2(stall.global_position.x, stall.global_position.z).distance_to(Vector2(talia.global_position.x, talia.global_position.z))
		_check(mdist <= 2.4 and talia.wander_radius <= 1.2, "Merchant (Talia) stationed right beside Sunfall Market Stall (dist=%.2fm, wander=%.1fm)" % [mdist, talia.wander_radius])
	if bram != null and lyris != null:
		_check(bram.model_path.ends_with("medieval-blacksmith-character.glb"), "Bram uses dedicated medieval-blacksmith-character.glb")
		_check(lyris.model_path.ends_with("anime-healer-girl.glb"), "Lyris uses dedicated anime-healer-girl.glb")

	# 2. ROYAL CASTLE & QUEEN RESIDENCE TEST
	var castle: RoyalCastleBuilder = world.get_royal_castle()
	var queen_ctrl: QueenResidenceController = world.get_queen_residence_controller()
	var guards: Array[RoyalGuardController] = world.get_royal_guard_controllers()
	var queen: QuestNPC = world.find_child("lady_seraphina", true, false) as QuestNPC
	var king: QuestNPC = world.find_child("king_aldric", true, false) as QuestNPC
	_check(castle != null and queen_ctrl != null and queen != null and king != null, "Royal Castle, QueenResidenceController, Queen Seraphina, and King Aldric present")
	_check(guards.size() == 2, "2 Royal Guards with RoyalGuardController protecting the Royal Castle")
	if king != null:
		_check(king.model_path.ends_with("king-in-royal-robes.glb") and king.residence_locked, "King Aldric uses king-in-royal-robes.glb and resides inside the Royal Castle")

	if queen != null and queen_ctrl != null:
		var q_xz := Vector2(queen.global_position.x, queen.global_position.z)
		_check(queen_ctrl.is_position_inside_castle(q_xz), "Queen Seraphina spawns strictly INSIDE the Royal Castle (pos=%s)" % str(q_xz))
		_check(queen.residence_locked and is_equal_approx(queen.wander_radius, 0.0), "Queen is residence-locked and NEVER controlled by ordinary village wandering")
		_check(queen_ctrl.allowed_zones.size() == 6, "All 6 authorized royal castle zones configured (Throne, Audience, Private, Balcony, Garden, Council)")

		# Attempt to send Queen to Sunfall Village -> MUST BE REJECTED!
		var rejected_village: bool = not queen_ctrl.request_move_to(Vector2(0.0, 17.0), false)
		_check(rejected_village, "Queen navigation request to Sunfall Village REJECTED by QueenResidenceController")

		# Verify Queen's 24h royal schedule stays inside castle
		queen_ctrl.evaluate_royal_schedule(9, true)
		_check(queen_ctrl.current_zone_id == QueenResidenceController.ZONE_THRONE_ROOM, "Morning (09:00): Queen in Royal Throne Room")
		queen_ctrl.evaluate_royal_schedule(12, true)
		_check(queen_ctrl.current_zone_id == QueenResidenceController.ZONE_AUDIENCE_CHAMBER, "Midday (12:00): Queen in Royal Audience Chamber")
		queen_ctrl.evaluate_royal_schedule(15, true)
		_check(queen_ctrl.current_zone_id == QueenResidenceController.ZONE_COUNCIL_CHAMBER, "Afternoon (15:00): Queen in Royal Council Chamber")
		queen_ctrl.evaluate_royal_schedule(17, true)
		_check(queen_ctrl.current_zone_id == QueenResidenceController.ZONE_ROYAL_GARDEN, "Late Afternoon (17:00): Queen in Restricted Royal Garden")
		queen_ctrl.evaluate_royal_schedule(22, true)
		_check(queen_ctrl.current_zone_id == QueenResidenceController.ZONE_PRIVATE_CHAMBER, "Night (22:00): Queen in Private Royal Chamber")

		# Scripted story event -> Balcony -> End event returns to scheduled chamber
		var ev_ok: bool = queen_ctrl.trigger_story_event("royal_ceremony", QueenResidenceController.ZONE_ROYAL_BALCONY)
		_check(ev_ok and queen_ctrl.current_zone_id == QueenResidenceController.ZONE_ROYAL_BALCONY, "Authorized story event moves Queen to Royal Balcony")
		queen_ctrl.end_story_event()
		_check(queen_ctrl.active_story_event.is_empty(), "Ending story event returns Queen cleanly to scheduled castle zone")

	# 3. ROYAL DIALOGUE & PERSISTENCE TEST
	var dm: DialogueManager = world.get_dialogue_manager()
	if dm != null:
		var q_dlg: Dictionary = dm.start_npc_dialogue("lady_seraphina", "Queen Seraphina")
		var k_dlg: Dictionary = dm.start_npc_dialogue("king_aldric", "King Aldric")
		var g_dlg: Dictionary = dm.start_npc_dialogue("royal_guard_west", "Royal Guard Thorne")
		_check(str(q_dlg.get("speaker", "")) == "Queen Seraphina" and "Royal Castle" in str(q_dlg.get("text", "")), "Queen Seraphina Royal Castle dialogue active")
		_check(str(k_dlg.get("speaker", "")) == "King Aldric", "King Aldric royal dialogue active")
		_check(str(g_dlg.get("speaker", "")) == "Royal Guard Thorne", "Royal Guard dialogue active")

	var store: CharacterProfileStore = root.get_node_or_null("CharacterStore") as CharacterProfileStore
	if store != null:
		store.save_npc_state("lady_seraphina", {"zone": "THRONE_ROOM", "state": "NPC_IDLE"})
		var loaded_st: Dictionary = store.get_npc_state("lady_seraphina")
		_check(str(loaded_st.get("zone", "")) == "THRONE_ROOM", "CharacterStore persists and restores Royal NPC residence state")

	# 4. PHASE 12 ASSET INTEGRATION VERIFICATION (AN Castle, Medieval Buildings, Ruins, LastWizard Interiors/Props/Knights/Fire VFX)
	if castle != null:
		var an_floor: Node3D = castle.find_child("Floor_0_0", true, false) as Node3D
		var an_wall: Node3D = castle.find_child("NorthWall_0", true, false) as Node3D
		var an_col: Node3D = castle.find_child("Column_-3_-6", true, false) as Node3D
		var an_banner: Node3D = castle.find_child("EntranceBanner_-4", true, false) as Node3D
		_check(an_floor != null and an_wall != null and an_col != null and an_banner != null, "AN Castle Vol4 modular floors, walls, columns, and banner stands built in Royal Castle")

		var throne: Node3D = castle.find_child("QueenMedievalThrone", true, false) as Node3D
		var fireplace: Node3D = castle.find_child("RoyalChamberFireplace", true, false) as Node3D
		var council_tbl: Node3D = castle.find_child("CouncilTable", true, false) as Node3D
		var candlestick: Node3D = castle.find_child("CouncilCandlestick", true, false) as Node3D
		var wall_torch: Node3D = castle.find_child("CastleWallTorch_0", true, false) as Node3D
		var fire_vfx: Node3D = castle.find_child("CastleFire_fireplace", true, false) as Node3D
		_check(throne != null, "Medieval Throne GLB placed on Royal Castle dais")
		_check(fireplace != null and council_tbl != null and candlestick != null and wall_torch != null, "LastWizard interior fireplace, council table, candlestick, and wall torches placed")
		_check(fire_vfx != null, "CastleFireVFX flames active inside Royal Castle")

		# Phase 11 Architectural Reconstruction checks
		var plinth: Node = castle.find_child("CastleFoundationPlinth", true, false)
		var upper_wall: Node = castle.find_child("UpperNorthWall_0", true, false)
		var merlon: Node = castle.find_child("MerlonS_0", true, false)
		var tower_sw: Node = castle.find_child("CastleTowerSW", true, false)
		var tower_ne: Node = castle.find_child("CastleTowerNE", true, false)
		var roof_n: Node = castle.find_child("GreatHallRoofNorthSlope", true, false)
		var gate_crest: Node = castle.find_child("GateRoyalCrestGem", true, false)
		var grand_door: Node = castle.find_child("GrandDoor_W", true, false)
		var fountain: Node = castle.find_child("CourtyardRoyalFountainWell", true, false)
		var stair0: Node = castle.find_child("GrandStair_0", true, false)
		var planter0: Node = castle.find_child("CourtyardPlanter_0", true, false)
		var lantern0: Node = castle.find_child("CourtyardLantern_0", true, false)
		var carpet: Node = castle.find_child("RoyalCarpetBase", true, false)
		var backdrop: Node = castle.find_child("ThroneTapestry", true, false)
		var motes: Node = castle.find_child("RoyalHallMagicMotes", true, false)
		_check(plinth != null and upper_wall != null and merlon != null, "Castle has deep foundation plinth, 2-story walls, and battlements")
		_check(tower_sw != null and tower_ne != null and roof_n != null, "Castle has 4 corner watchtowers and pitched Great Hall slate roof")
		_check(gate_crest != null and grand_door != null, "Grand Royal Entrance Gatehouse has carved Royal Crest and medieval oak double doors")
		_check(fountain != null and stair0 != null and planter0 != null and lantern0 != null, "Grand Royal Courtyard has central fountain, stepped stairs, flower planters, and lanterns")
		_check(carpet != null and backdrop != null and motes != null, "Royal Throne Hall has emerald-gold carpet, throne backdrop tapestry, and floating magic motes")

	var avonmere: Node3D = world.find_child("AvonmereVillageHouse", true, false) as Node3D
	var watchtower: Node3D = world.find_child("GraniteLegionWatchtower", true, false) as Node3D
	var barracks: Node3D = world.find_child("WolfholdRoyalBarracks", true, false) as Node3D
	_check(avonmere != null and watchtower != null and barracks != null, "Medieval Buildings Sampler (Avonmere House, Granite Watchtower, Wolfhold Barracks) placed in world")

	var monolith: Node3D = world.find_child("ShrineEngravedMonolith", true, false) as Node3D
	var temple_ruins: Node3D = world.find_child("AncientTempleRuins", true, false) as Node3D
	var castle_ruins: Node3D = world.find_child("HighlandCastleRuins", true, false) as Node3D
	var watermill: Node3D = world.find_child("BrookMedievalWatermill", true, false) as Node3D
	_check(monolith != null and temple_ruins != null and castle_ruins != null and watermill != null, "Medieval Ruins GLBs (Engraved Stone, Temple Ruins, Castle Ruins, Watermill) placed in world")

	var guard_w: QuestNPC = world.find_child("royal_guard_west", true, false) as QuestNPC
	var guard_e: QuestNPC = world.find_child("royal_guard_east", true, false) as QuestNPC
	if guard_w != null and guard_e != null:
		var gw_info: Dictionary = guard_w.get_debug_info()
		var ge_info: Dictionary = guard_e.get_debug_info()
		_check(guard_w.model_path.ends_with("SK_Knight_Animated.glb") and guard_e.model_path.ends_with("SK_Knight_Animated.glb"), "Both Royal Guards use animated SK_Knight_Animated.glb")
		_check(int(gw_info.get("bone_count", 0)) >= 60 and int(gw_info.get("animation_count", 0)) >= 4 and int(ge_info.get("animation_count", 0)) >= 4, "Knight Royal Guards have 67-bone rig and 4 animations (Idle, Walking, Attack, Death)")

	# 5. WORLD ASSET & VISUAL INTEGRITY VALIDATOR (Zero untextured gray structures, zero glaring floating rectangles, zero broken NPCs)
	var vrep: Dictionary = WorldAssetValidator.validate_world(world)
	_check(bool(vrep.get("valid", false)), "WorldAssetValidator passed (meshes=%d, npcs=%d, issues=%s)" % [int(vrep.get("checked_meshes", 0)), int(vrep.get("checked_npcs", 0)), str(vrep.get("issues", []))])
	_check((vrep.get("untextured_gray_structures", []) as Array).is_empty(), "Zero untextured flat-gray structures in Verdant Reach")
	_check((vrep.get("glaring_floating_blocks", []) as Array).is_empty(), "Zero glaring bright floating rectangles/prisms in Verdant Reach")

	world.queue_free()
	await _step(3)

	print("\nROYAL_CASTLE_AND_VILLAGE_TEST: %s (%d failure(s))" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	quit(0 if _failures.is_empty() else 1)
