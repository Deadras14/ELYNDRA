extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots")
	DisplayServer.window_set_size(Vector2i(1280, 720))

	var store: CharacterProfileStore = root.get_node_or_null("CharacterStore") as CharacterProfileStore
	var orig_profiles: Array[Dictionary] = []
	var orig_active: String = ""
	if store != null:
		for p in store.profiles:
			orig_profiles.append(p.duplicate(true))
		orig_active = store.active_character_id
		store.discover_location("whispering_brook")
		store.discover_location("forgotten_shrine")
		store.unlock_waystone("shrine_waystone")

	# 1. Title Screen with Continue Adventure / New Adventure
	var mm: Node = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(mm)
	for _i in range(26):
		await process_frame
	var img_mm: Image = root.get_texture().get_image()
	if img_mm != null:
		img_mm.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/phase3_title_screen_1280x720.png")
		print("SAVED: phase3_title_screen_1280x720.png")
	mm.queue_free()
	await process_frame

	# 2. Full-Screen Adventure Pause Menu — World Map & Journal
	var vr: VerdantReachRuntime = (load("res://scenes/world/verdant_reach.tscn") as PackedScene).instantiate() as VerdantReachRuntime
	root.add_child(vr)
	for _i in range(18):
		await process_frame
	var hud: CombatHUD = vr.get_node_or_null("CombatHUD") as CombatHUD
	hud.open_adventure_menu("Map")
	for _i in range(14):
		await process_frame
	var img_map: Image = root.get_texture().get_image()
	if img_map != null:
		img_map.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/phase3_world_map_1280x720.png")
		print("SAVED: phase3_world_map_1280x720.png")

	hud.open_adventure_menu("Journal")
	for _i in range(12):
		await process_frame
	var img_j: Image = root.get_texture().get_image()
	if img_j != null:
		img_j.save_png("/Users/emerson/development/ELYNDRA/docs/ui_overhaul/screenshots/phase3_journal_1280x720.png")
		print("SAVED: phase3_journal_1280x720.png")

	vr.queue_free()
	await process_frame

	if store != null:
		store.profiles = orig_profiles
		store.active_character_id = orig_active
		store.save_store()
	quit(0)
