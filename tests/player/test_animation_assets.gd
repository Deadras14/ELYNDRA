extends SceneTree

const EXPECTED_CLIPS := [
	"Idle",
	"Walk",
	"Run",
	"Sprint",
	"Jump",
	"Fall",
	"ANIM_LAND_SOFT",
	"ANIM_DODGE_FORWARD",
	"ANIM_DODGE_LEFT",
	"ANIM_DODGE_RIGHT",
	"ANIM_CLIMB_IDLE",
	"ANIM_CLIMB_UP",
	"ANIM_SWIM_IDLE",
	"ANIM_SWIM_FORWARD",
]

const GLBS := [
	"res://assets/characters/male/HERO_MALE_ANIMATED.glb",
	"res://assets/characters/female/HERO_FEMALE_ANIMATED.glb",
]


func _init() -> void:
	var all_ok := true
	for path in GLBS:
		print("=== Checking %s ===" % path)
		var scene := load(path) as PackedScene
		if scene == null:
			print("  FAIL: Could not load GLB")
			all_ok = false
			continue
		var inst := scene.instantiate()
		var ap := _find_animation_player(inst)
		if ap == null:
			print("  FAIL: No AnimationPlayer found")
			all_ok = false
			inst.free()
			continue
		var clips := ap.get_animation_list()
		print("  Found %d clip(s)" % clips.size())
		for expected in EXPECTED_CLIPS:
			if not clips.has(expected):
				print("  FAIL: Missing clip '%s'" % expected)
				all_ok = false
				continue
			var anim := ap.get_animation(expected)
			if anim == null or anim.length <= 0.01:
				print("  FAIL: Clip '%s' has invalid length" % expected)
				all_ok = false
			else:
				print("  OK: %-20s %.2fs (%d tracks)" % [expected, anim.length, anim.get_track_count()])
		inst.free()

	print("ANIMATION_ASSETS_TEST: %s" % ("PASS" if all_ok else "FAIL"))
	quit(0 if all_ok else 1)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_animation_player(c)
		if f != null:
			return f
	return null
