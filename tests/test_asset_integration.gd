extends SceneTree

var _failures: int = 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS: %s" % msg)
	else:
		print("  FAIL: %s" % msg)
		_failures += 1

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== ASSET INTEGRATION RUNTIME VERIFICATION ===")
	# 1. Verify Main Playable Scene (Forgotten Forest)
	var forest_packed: PackedScene = load("res://scenes/world/forest_movement_test.tscn") as PackedScene
	_check(forest_packed != null, "forest_movement_test.tscn loads")
	if forest_packed != null:
		var forest: Node3D = forest_packed.instantiate() as Node3D
		root.add_child(forest)
		await process_frame
		_check(forest.get_node_or_null("MossbackGateway") != null, "Mossback Ruins Gateway present in main scene")
		_check(forest.get_node_or_null("MossbackDais") != null, "Mossback Ruins Dais present in main scene")
		_check(forest.get_node_or_null("MossbackColL") != null, "Mossback Ruins Column L present in main scene")
		var wind_grass: MultiMeshInstance3D = forest.get_node_or_null("StylizedWindGrassMM") as MultiMeshInstance3D
		_check(wind_grass != null and wind_grass.multimesh != null and wind_grass.multimesh.instance_count > 100, "StylizedWindGrassMM active (%d instances)" % (wind_grass.multimesh.instance_count if (wind_grass != null and wind_grass.multimesh != null) else 0))
		var water: MeshInstance3D = forest.get_node_or_null("ForestStreamWater") as MeshInstance3D
		_check(water != null and water.material_override is ShaderMaterial, "ForestStreamWater ShaderMaterial active")
		var riverbed: MeshInstance3D = forest.get_node_or_null("ForestRiverbed") as MeshInstance3D
		_check(riverbed != null and riverbed.material_override is ShaderMaterial, "Renka ForestRiverbed ShaderMaterial active")
		forest.queue_free()
		await process_frame

	# 2. Verify Combat Arena + Mossback Ruins + VFX scenes
	var arena_packed: PackedScene = load("res://scenes/combat/combat_test_arena.tscn") as PackedScene
	_check(arena_packed != null, "combat_test_arena.tscn loads")
	if arena_packed != null:
		var arena: Node3D = arena_packed.instantiate() as Node3D
		root.add_child(arena)
		await process_frame
		_check(arena.get_node_or_null("RuinPillar_0/MossbackColumnMesh") != null, "Mossback Column replaces pillar 0 in combat arena")
		_check(arena.get_node_or_null("MR_Gateway_Small") != null, "Mossback Gateway Small present in combat arena")
		_check(arena.get_node_or_null("CombatSFXBank") != null, "CombatSFXBank active in combat arena")
		var hud: Node = arena.get_node_or_null("CombatHUD")
		_check(hud != null and hud.find_child("CompassFrameArt", true, false) != null, "Fantasy HUD compass_minimap_frame.png active in CombatHUD")
		_check(hud != null and hud.find_child("QuestMarkerArt", true, false) != null, "Fantasy HUD quest_marker.png active in CombatHUD")
		_check(hud != null and hud.find_child("SlotFrameArt_ember_bolt", true, false) != null, "Fantasy HUD inventory_slot_empty.png active on AbilityBar")
		arena.queue_free()
		await process_frame

	# 3. Verify QualitySettings Mobile Balanced vs High Quality
	QualitySettings.set_profile(QualitySettings.Profile.MOBILE_BALANCED)
	_check(QualitySettings.get_grass_density_scale() < 0.5 and not QualitySettings.use_depth_water_shader(), "Mobile Balanced reduces grass density & switches to mobile water")
	QualitySettings.set_profile(QualitySettings.Profile.HIGH_QUALITY)
	_check(is_equal_approx(QualitySettings.get_grass_density_scale(), 1.0) and QualitySettings.use_depth_water_shader(), "High Quality restores full grass & depth water")

	# 4. Verify Imported VFX Scenes instantiate cleanly
	for p in [
		"res://assets/vfx/slash_hit_lite/scenes/SlashLiteVfx.tscn",
		"res://assets/vfx/slash_hit_lite/scenes/ImpactLiteVfx.tscn",
		"res://assets/vfx/elemental_spells/fireball/fireball.tscn",
		"res://assets/vfx/elemental_spells/ice_impact/ice_impact.tscn",
	]:
		var ps: PackedScene = load(p) as PackedScene
		_check(ps != null, "VFX PackedScene loads: %s" % p.get_file())

	if _failures == 0:
		print("ASSET_INTEGRATION_TEST: PASS (0 failure(s))")
		quit(0)
	else:
		print("ASSET_INTEGRATION_TEST: FAIL (%d failure(s))" % _failures)
		quit(1)
