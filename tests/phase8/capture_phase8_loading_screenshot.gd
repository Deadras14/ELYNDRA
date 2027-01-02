extends SceneTree

## Captures a live Metal 4.0 GPU screenshot of ELYNDRA's Threaded Loading Screen.

const OUT_DIR := "/Users/emerson/development/ELYNDRA/docs/phase8/screenshots"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var ls_ps: PackedScene = load("res://scenes/ui/loading_screen.tscn") as PackedScene
	var ls: LoadingScreen = ls_ps.instantiate() as LoadingScreen
	LoadingScreen.pending_target_path = ""
	LoadingScreen.pending_title = "The Verdant Reach"
	root.add_child(ls)
	ls._error_label.visible = false
	ls._retry_btn.visible = false
	ls._title_label.text = "ENTERING THE VERDANT REACH"
	ls._update_progress(0.68)
	for _i in range(10):
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/1_loading_screen.png")
		print("Saved screenshot: ", OUT_DIR + "/1_loading_screen.png")
	quit(0)
