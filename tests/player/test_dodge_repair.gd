extends SceneTree

## Regression tests for the bounded dodge lifecycle, animation, mobile button and HUD.
## Run: Godot --headless --path <project> --script res://tests/player/test_dodge_repair.gd

const WORLD_SCENE := "res://scenes/world/forest_movement_test.tscn"
const LAB_SCENE := "res://scenes/player/animation_lab.tscn"
const DODGE_CLIPS := ["ANIM_DODGE_FORWARD", "ANIM_DODGE_LEFT", "ANIM_DODGE_RIGHT"]
const FORWARD_CLIP := "ANIM_DODGE_FORWARD"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _touch_index: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String, detail: String = "") -> void:
	if condition:
		_passed += 1
		print("PASS: %s%s" % [label, " [%s]" % detail if not detail.is_empty() else ""])
	else:
		_failed += 1
		_failures.append(label)
		print("FAIL: %s%s" % [label, " [%s]" % detail if not detail.is_empty() else ""])


func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _find_buttons(node: Node, out: Array) -> void:
	if node is Button:
		out.append(node)
	for child in node.get_children():
		_find_buttons(child, out)


func _find_button(node: Node, label_text: String) -> Button:
	var buttons: Array = []
	_find_buttons(node, buttons)
	for b in buttons:
		var btn := b as Button
		if btn != null and btn.text == label_text:
			return btn
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _hips_pose(skel: Skeleton3D) -> Dictionary:
	if skel == null:
		return {}
	var idx: int = skel.find_bone("J_Bip_C_Hips")
	if idx < 0:
		idx = 0
	return {
		"pos": skel.get_bone_pose_position(idx),
		"rot": skel.get_bone_pose_rotation(idx),
	}


func _pose_delta(a: Dictionary, b: Dictionary) -> float:
	if a.is_empty() or b.is_empty():
		return 0.0
	var pa := a["pos"] as Vector3
	var pb := b["pos"] as Vector3
	var ra := a["rot"] as Quaternion
	var rb := b["rot"] as Quaternion
	return maxf(pa.distance_to(pb), ra.angle_to(rb))


func _hud_line(hud: MobileControls) -> String:
	if hud == null or hud._status_label == null:
		return ""
	return hud._status_label.text.split("\n")[0]


func _hud_state_is(hud: MobileControls, expected: String) -> bool:
	return _hud_line(hud).contains("State: %s |" % expected)


func _key_event(key: Key, pressed: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = pressed
	ev.echo = false
	return ev


func _send_key(key: Key) -> void:
	Input.parse_input_event(_key_event(key, true))
	await process_frame
	Input.parse_input_event(_key_event(key, false))
	await process_frame


func _touch(position: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = _touch_index
	ev.position = position
	ev.pressed = pressed
	ev.canceled = false
	Input.parse_input_event(ev)


func _tap_button(btn: Button) -> void:
	var center: Vector2 = btn.get_global_rect().get_center()
	_touch_index = 0
	_touch(center, true)
	await process_frame
	_touch(center, false)
	await process_frame


func _clip_length(player: PlayerController, clip: String) -> float:
	var ap := _find_animation_player(player)
	if ap == null:
		return 0.0
	var anim := ap.get_animation(clip)
	if anim == null:
		return 0.0
	return anim.length


func _clip_loop_mode(player: PlayerController, clip: String) -> int:
	var ap := _find_animation_player(player)
	if ap == null:
		return -1
	var anim := ap.get_animation(clip)
	if anim == null:
		return -1
	return anim.loop_mode


func _wait_until_not_dodge(player: PlayerController, max_frames: int = 180) -> int:
	var frames: int = 0
	while frames < max_frames and player.get_current_state() == "dodge":
		await physics_frame
		frames += 1
	return frames


func _wait_ready(player: PlayerController, hud: MobileControls, extra: int = 26) -> void:
	await _frames(extra)
	var guard: int = 0
	while guard < 120 and (not player.is_on_floor() or player.get_current_state() == "dodge"):
		await physics_frame
		guard += 1


func _reset_player_to_spawn(player: PlayerController) -> void:
	player.set_touch_move(Vector2.ZERO)
	player.set_touch_sprint(false)
	var visual := player.get_node("VisualRoot") as Node3D
	if visual != null:
		visual.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(0.0, 0.06, 3.5)
	await _frames(30)


func _test_lab() -> void:
	var lab_scene := load(LAB_SCENE) as PackedScene
	_check(lab_scene != null, "lab scene loads", LAB_SCENE)
	if lab_scene == null:
		return
	var lab := lab_scene.instantiate()
	root.add_child(lab)
	await process_frame
	await process_frame
	var ap := _find_animation_player(lab)
	_check(ap != null, "lab AnimationPlayer exists")
	if ap != null:
		for clip in DODGE_CLIPS:
			var anim := ap.get_animation(clip)
			_check(anim != null and anim.length > 0.2, "lab male clip %s exists" % clip, "length=%.3f" % (anim.length if anim != null else 0.0))
			_check(anim != null and anim.loop_mode == Animation.LOOP_NONE, "lab male clip %s is one-shot" % clip)
	# Swap to female protagonist in the lab
	lab._load_hero(false)
	await process_frame
	await process_frame
	ap = _find_animation_player(lab)
	_check(ap != null, "lab female AnimationPlayer exists after swap")
	if ap != null:
		for clip in DODGE_CLIPS:
			var anim := ap.get_animation(clip)
			_check(anim != null and anim.length > 0.2, "lab female clip %s exists" % clip, "length=%.3f" % (anim.length if anim != null else 0.0))
			_check(anim != null and anim.loop_mode == Animation.LOOP_NONE, "lab female clip %s is one-shot" % clip)
	lab.queue_free()
	await process_frame


func _run() -> void:
	root.size = Vector2i(1152, 648)
	await process_frame

	await _test_lab()

	var world_scene := load(WORLD_SCENE) as PackedScene
	_check(world_scene != null, "movement test scene loads", WORLD_SCENE)
	if world_scene == null:
		_finish()
		return
	var world := world_scene.instantiate()
	root.add_child(world)
	await _frames(45)

	var player := world.get_node_or_null("Player") as PlayerController
	var hud := world.get_node_or_null("MobileControls") as MobileControls
	_check(player != null, "Player node exists")
	_check(hud != null, "MobileControls HUD exists")
	if player == null or hud == null:
		_finish()
		return

	var dodge_btn := _find_button(hud, "Dodge")
	_check(dodge_btn != null, "mobile Dodge button exists")
	if dodge_btn == null:
		_finish()
		return
	_check(dodge_btn.button_down.get_connections().size() == 1 and dodge_btn.pressed.get_connections().is_empty(), "mobile Dodge button has exactly one press connection (button_down), none on release", "down=%d pressed=%d" % [dodge_btn.button_down.get_connections().size(), dodge_btn.pressed.get_connections().size()])

	var anim_controller := player.get_animation_controller()
	var resolved: Dictionary = anim_controller.get_resolved_clips()
	_check(resolved.has("dodge_fwd") and resolved.has("dodge_left") and resolved.has("dodge_right"), "male dodge clips resolved", str(resolved.keys()))
	_check(_clip_loop_mode(player, FORWARD_CLIP) == Animation.LOOP_NONE, "gameplay ANIM_DODGE_FORWARD is LOOP_NONE")
	var forward_clip_len: float = _clip_length(player, FORWARD_CLIP)
	var left_clip_len: float = _clip_length(player, "ANIM_DODGE_LEFT")
	print("INFO: male clip lengths forward=%.3f left=%.3f right=%.3f" % [forward_clip_len, left_clip_len, _clip_length(player, "ANIM_DODGE_RIGHT")])

	# --- 1. Dodge once while idle (desktop Ctrl path) ---
	await _wait_ready(player, hud)
	_check(player.get_current_state() == "idle", "T1 starts idle")
	_check(_hud_state_is(hud, "idle"), "T1 HUD starts idle", _hud_line(hud))
	var visual := player.get_node("VisualRoot") as Node3D
	var facing: Vector3 = visual.global_basis.z
	facing.y = 0.0
	facing = facing.normalized()
	var start_pos: Vector3 = player.global_position
	var skel := _find_skeleton(player)
	var pose_before := _hips_pose(skel)
	Input.parse_input_event(_key_event(KEY_CTRL, true))
	await process_frame
	Input.parse_input_event(_key_event(KEY_CTRL, false))
	await physics_frame
	_check(player.get_current_state() == "dodge", "T1 Ctrl press starts dodge", player.get_current_state())
	_check(_hud_state_is(hud, "dodge"), "T1 HUD shows dodge while active", _hud_line(hud))
	_check(anim_controller.get_state_name().begins_with("Dodge"), "T1 dodge animation state engaged", anim_controller.get_state_name())
	await _frames(8)
	var pose_mid := _hips_pose(skel)
	var dodge_frames: int = 8 + await _wait_until_not_dodge(player)
	var dodge_duration: float = float(dodge_frames) / 60.0
	var dodge_displacement: Vector3 = player.global_position - start_pos
	var forward_dist: float = dodge_displacement.dot(facing)
	_check(dodge_frames > 0 and dodge_frames < 180, "T1 dodge ends in finite time", "frames=%d" % dodge_frames)
	_check(absf(dodge_duration - forward_clip_len) <= 0.12, "T1 active duration matches ANIM_DODGE_FORWARD length", "measured=%.3f clip=%.3f" % [dodge_duration, forward_clip_len])
	_check(_pose_delta(pose_before, pose_mid) > 0.02, "T1 dodge animation actually poses skeleton", "delta=%.4f" % _pose_delta(pose_before, pose_mid))
	_check(forward_dist > 0.3, "T1 idle dodge moves along character facing", "forward=%.3f" % forward_dist)
	_check(_hud_state_is(hud, "idle"), "T1 HUD returns to idle after dodge", _hud_line(hud))
	await _frames(3)
	_check(player.get_current_state() == "idle", "T1 player state idle after dodge", player.get_current_state())
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	_check(speed < 0.2, "T1 speed settles after dodge", "speed=%.2f" % speed)
	await _frames(26)

	# --- 6. Repeated inputs during active dodge do not stack or restart ---
	await _wait_ready(player, hud)
	start_pos = player.global_position
	var speeds: Array[float] = []
	player.trigger_dodge()
	await physics_frame
	_check(player.get_current_state() == "dodge", "T6 dodge starts")
	var repeat_frames: int = 0
	while player.get_current_state() == "dodge" and repeat_frames < 180:
		speeds.append(Vector2(player.velocity.x, player.velocity.z).length())
		if repeat_frames % 2 == 0:
			player.trigger_dodge()
			Input.parse_input_event(_key_event(KEY_CTRL, true))
		await physics_frame
		repeat_frames += 1
	var monotonic: bool = true
	for i in range(1, speeds.size()):
		if speeds[i] > speeds[i - 1] + 0.05:
			monotonic = false
			break
	var repeat_disp: float = (player.global_position - start_pos).length()
	_check(monotonic, "T6 repeated dodge inputs never reset dodge speed curve", "samples=%d" % speeds.size())
	_check(absf(float(repeat_frames) / 60.0 - dodge_duration) <= 0.08, "T6 repeated inputs do not extend active duration", "frames=%d vs %d" % [repeat_frames, dodge_frames])
	_check(absf(repeat_disp - dodge_displacement.length()) < 0.35, "T6 repeated inputs do not stack impulse/distance", "disp=%.3f vs %.3f" % [repeat_disp, dodge_displacement.length()])
	Input.parse_input_event(_key_event(KEY_CTRL, false))
	player.trigger_dodge()
	await _frames(2)
	_check(player.get_current_state() != "dodge", "T6 cooldown blocks immediate retrigger after active ends", player.get_current_state())
	await _frames(16)
	player.trigger_dodge()
	await _frames(2)
	_check(player.get_current_state() == "dodge", "T6 dodge is available again after cooldown", player.get_current_state())
	await _wait_until_not_dodge(player)
	await _frames(8)
	await _frames(28)

	# --- 2. Dodge while moving: forward / left / right correct direction and animation ---
	await _wait_ready(player, hud)
	player.set_touch_move(Vector2(0.0, -1.0))
	await _frames(20)
	_check(player.get_current_state() == "run", "T2 forward run active before dodge", player.get_current_state())
	start_pos = player.global_position
	player.trigger_dodge()
	await _frames(2)
	_check(player.get_current_state() == "dodge", "T2 moving forward dodge starts")
	_check(anim_controller.get_state_name() == "DodgeForward", "T2 forward dodge uses DodgeForward anim", anim_controller.get_state_name())
	var fwd_dodge_frames: int = 2 + await _wait_until_not_dodge(player)
	var fwd_disp: Vector3 = player.global_position - start_pos
	_check(fwd_disp.z < -0.3, "T2 forward dodge travels in movement direction", "dz=%.3f" % fwd_disp.z)
	await _frames(12)
	_check(player.get_current_state() == "run", "T8 HUD/state returns to run after moving dodge", player.get_current_state())
	_check(_hud_state_is(hud, "run"), "T8 HUD shows run after moving dodge", _hud_line(hud))
	_check(fwd_dodge_frames < 150, "T2 forward dodge finite", "frames=%d" % fwd_dodge_frames)
	player.set_touch_move(Vector2.ZERO)
	await _frames(26)
	await _frames(12)
	await _frames(10)

	# Lateral quick-step: input perpendicular to current facing uses left/right clips and keeps facing.
	await _reset_player_to_spawn(player)
	await _frames(10)
	player.set_touch_move(Vector2(-1.0, 0.0))
	start_pos = player.global_position
	player.trigger_dodge()
	await _frames(2)
	_check(anim_controller.get_state_name() == "DodgeLeft", "T2 left dodge uses DodgeLeft anim", anim_controller.get_state_name())
	var left_frames: int = 2 + await _wait_until_not_dodge(player)
	var left_disp: Vector3 = player.global_position - start_pos
	_check(left_disp.x < -0.25, "T2 left dodge travels left", "dx=%.3f" % left_disp.x)
	_check(absf(float(left_frames) / 60.0 - left_clip_len) <= 0.12, "T2 left dodge duration matches ANIM_DODGE_LEFT length", "measured=%.3f clip=%.3f" % [float(left_frames) / 60.0, left_clip_len])
	player.set_touch_move(Vector2.ZERO)
	await _frames(30)
	await _frames(10)

	await _reset_player_to_spawn(player)
	await _frames(10)
	player.set_touch_move(Vector2(1.0, 0.0))
	start_pos = player.global_position
	player.trigger_dodge()
	await _frames(2)
	_check(anim_controller.get_state_name() == "DodgeRight", "T2 right dodge uses DodgeRight anim", anim_controller.get_state_name())
	var right_frames: int = 2 + await _wait_until_not_dodge(player)
	var right_disp: Vector3 = player.global_position - start_pos
	_check(right_disp.x > 0.25, "T2 right dodge travels right", "dx=%.3f" % right_disp.x)
	_check(absf(float(right_frames) / 60.0 - left_clip_len) <= 0.12, "T2 right dodge duration matches ANIM_DODGE_RIGHT length", "measured=%.3f clip=%.3f" % [float(right_frames) / 60.0, left_clip_len])
	player.set_touch_move(Vector2.ZERO)
	await _frames(30)
	await _frames(10)

	# --- 8. Walk resume (Alt + move) ---
	await _reset_player_to_spawn(player)
	await _frames(10)
	Input.parse_input_event(_key_event(KEY_ALT, true))
	await process_frame
	player.set_touch_move(Vector2(0.0, -1.0))
	await _frames(18)
	_check(player.get_current_state() == "walk", "T8 walk state active before dodge", player.get_current_state())
	player.trigger_dodge()
	await _frames(2)
	_check(player.get_current_state() == "dodge", "T8 dodge starts from walk")
	await _wait_until_not_dodge(player)
	await _frames(10)
	_check(player.get_current_state() == "walk", "T8 returns to walk after dodge", player.get_current_state())
	player.set_touch_move(Vector2.ZERO)
	Input.parse_input_event(_key_event(KEY_ALT, false))
	await process_frame
	await _frames(26)
	await _frames(10)

	# --- 9. Sprint resume ---
	await _wait_ready(player, hud)
	player.set_touch_sprint(true)
	player.set_touch_move(Vector2(0.0, -1.0))
	await _frames(24)
	_check(player.get_current_state() == "sprint", "T9 sprint state active before dodge", player.get_current_state())
	player.trigger_dodge()
	await _frames(2)
	_check(player.get_current_state() == "dodge", "T9 dodge starts from sprint")
	await _wait_until_not_dodge(player)
	await _frames(12)
	_check(player.get_current_state() == "sprint", "T9 returns to sprint after dodge", player.get_current_state())
	_check(_hud_state_is(hud, "sprint"), "T9 HUD shows sprint after dodge", _hud_line(hud))
	player.set_touch_move(Vector2.ZERO)
	player.set_touch_sprint(false)
	await _frames(30)
	await _frames(12)

	# --- 3. Mobile tap and immediate release ---
	await _reset_player_to_spawn(player)
	await _frames(10)
	var state_log: Array[String] = []
	var on_state := func(new_state: String) -> void:
		state_log.append(new_state)
	player.state_changed.connect(on_state)
	await _tap_button(dodge_btn)
	await _frames(2)
	_check(player.get_current_state() == "dodge", "T3 mobile tap starts dodge", player.get_current_state())
	_check(_hud_state_is(hud, "dodge"), "T3 HUD shows dodge after mobile tap", _hud_line(hud))
	var tap_frames: int = 2 + await _wait_until_not_dodge(player)
	await _frames(8)
	_check(state_log.count("dodge") == 1, "T3 mobile tap starts exactly one dodge", str(state_log))
	_check(player.get_current_state() == "idle", "T3 mobile tap dodge completes to idle", player.get_current_state())
	_check(absf(float(tap_frames) / 60.0 - dodge_duration) <= 0.08, "T3 mobile tap dodge has bounded duration", "frames=%d" % tap_frames)
	player.state_changed.disconnect(on_state)
	await _frames(28)
	await _frames(8)

	# --- 4. Holding mobile dodge triggers once and never repeats ---
	state_log.clear()
	player.state_changed.connect(on_state)
	var center: Vector2 = dodge_btn.get_global_rect().get_center()
	_touch_index = 0
	_touch(center, true)
	await _frames(4)
	_check(player.get_current_state() == "dodge", "T4 pressing Dodge button starts dodge immediately", player.get_current_state())
	# Hold for longer than active duration + cooldown; holding must never retrigger.
	for _i in range(95):
		await physics_frame
	_check(state_log.count("dodge") == 1, "T4 holding Dodge does not retrigger after active/cooldown", str(state_log))
	_check(player.get_current_state() == "idle", "T4 dodge completes while finger is still held", player.get_current_state())
	_touch(center, false)
	await _frames(20)
	_check(state_log.count("dodge") == 1, "T4 releasing held Dodge does not trigger a second dodge", str(state_log))
	_check(player.get_current_state() == "idle", "T4 remains idle after release", player.get_current_state())
	player.state_changed.disconnect(on_state)
	await _frames(10)

	# --- 5. Pointer hover without pressing ---
	state_log.clear()
	player.state_changed.connect(on_state)
	var hover := InputEventMouseMotion.new()
	hover.position = center
	hover.global_position = center
	Input.parse_input_event(hover)
	await _frames(20)
	_check(player.get_current_state() == "idle" and state_log.is_empty(), "T5 hovering Dodge button does not trigger dodge", str(state_log))
	player.state_changed.disconnect(on_state)

	# --- 10. Near a wall: no clipping / teleport ---
	await _reset_player_to_spawn(player)
	await _frames(10)
	facing = visual.global_basis.z
	facing.y = 0.0
	facing = facing.normalized()
	var wall := StaticBody3D.new()
	wall.name = "TestDodgeWall"
	wall.collision_layer = 1
	wall.collision_mask = 0
	var wall_col := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(4.0, 4.0, 0.6)
	wall_col.shape = wall_shape
	wall.add_child(wall_col)
	world.add_child(wall)
	wall.global_position = player.global_position + facing * 1.25 + Vector3(0.0, 1.0, 0.0)
	await _frames(3)
	start_pos = player.global_position
	player.trigger_dodge()
	await _frames(2)
	var wall_frames: int = 2 + await _wait_until_not_dodge(player)
	var wall_disp: Vector3 = player.global_position - start_pos
	var along: float = wall_disp.dot(facing)
	_check(wall_frames > 0 and wall_frames < 180, "T10 wall dodge completes", "frames=%d" % wall_frames)
	_check(along <= 0.72, "T10 player is stopped by wall (no clipping/teleport)", "travel=%.3f" % along)
	_check(player.is_on_floor(), "T10 grounded after wall dodge", str(player.is_on_floor()))
	wall.queue_free()
	await _frames(4)
	await _frames(28)
	await _frames(8)

	# --- 11. On a slope: remains safely grounded ---
	await _reset_player_to_spawn(player)
	await _frames(8)
	var slope := StaticBody3D.new()
	slope.name = "TestDodgeSlope"
	slope.collision_layer = 1
	slope.collision_mask = 0
	var slope_col := CollisionShape3D.new()
	var slope_shape := BoxShape3D.new()
	slope_shape.size = Vector3(8.0, 0.4, 8.0)
	slope_col.shape = slope_shape
	slope.add_child(slope_col)
	world.add_child(slope)
	slope.global_position = Vector3(0.0, 0.55, 3.5)
	slope.rotation = Vector3(0.18, 0.0, 0.0)
	await _frames(2)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(0.0, 1.8, 3.5)
	var landed: bool = false
	for _i in range(100):
		await physics_frame
		if player.is_on_floor():
			landed = true
			break
	_check(landed, "T11 player lands on slope", str(player.global_position))
	await _frames(15)
	player.trigger_dodge()
	await _frames(2)
	_check(player.get_current_state() == "dodge", "T11 dodge starts on slope", player.get_current_state())
	var grounded_frames: int = 0
	var total_frames: int = 0
	while player.get_current_state() == "dodge" and total_frames < 180:
		await physics_frame
		total_frames += 1
		if player.is_on_floor():
			grounded_frames += 1
	_check(total_frames > 0 and total_frames < 180, "T11 slope dodge finite", "frames=%d" % total_frames)
	_check(total_frames > 0 and float(grounded_frames) / float(total_frames) >= 0.9, "T11 remains safely grounded during slope dodge", "grounded=%d/%d" % [grounded_frames, total_frames])
	_check(player.is_on_floor(), "T11 grounded after slope dodge", str(player.is_on_floor()))
	_check(is_finite(player.global_position.y), "T11 player position finite on slope", str(player.global_position))
	slope.queue_free()
	await _frames(4)
	await _reset_player_to_spawn(player)
	await _frames(10)
	await _frames(20)

	# --- 12. Swap male/female mid-dodge and dodge as female ---
	await _reset_player_to_spawn(player)
	await _frames(10)
	_check(player.get_active_hero_name() == "HERO_MALE", "T12 starts as HERO_MALE")
	player.trigger_dodge()
	await _frames(4)
	_check(player.get_current_state() == "dodge", "T12 male dodge active before swap")
	player.toggle_character()
	await _frames(2)
	_check(player.get_active_hero_name() == "HERO_FEMALE", "T12 swapped to HERO_FEMALE", player.get_active_hero_name())
	_check(player.get_current_state() != "dodge", "T12 swap clears active dodge state", player.get_current_state())
	_check(not _hud_state_is(hud, "dodge"), "T12 HUD not stuck on dodge after swap", _hud_line(hud))
	_check(not anim_controller.get_state_name().begins_with("Dodge"), "T12 animation dodge cleared on swap", anim_controller.get_state_name())
	await _frames(30)
	_check(player.get_current_state() == "idle", "T12 female settles idle after swap", player.get_current_state())
	await _frames(10)
	var resolved_female: Dictionary = anim_controller.get_resolved_clips()
	_check(resolved_female.has("dodge_fwd"), "T12 female dodge clips resolved", str(resolved_female.keys()))
	var female_skel := _find_skeleton(player)
	_check(female_skel != null and female_skel.get_bone_count() > 0, "T12 female skeleton present", "bones=%d" % (female_skel.get_bone_count() if female_skel != null else 0))
	var female_pose_before := _hips_pose(female_skel)
	player.trigger_dodge()
	await _frames(2)
	_check(player.get_current_state() == "dodge", "T12 female dodge starts", player.get_current_state())
	_check(anim_controller.get_state_name() == "DodgeForward", "T12 female uses DodgeForward", anim_controller.get_state_name())
	await _frames(8)
	var female_pose_mid := _hips_pose(female_skel)
	var female_frames: int = 8 + await _wait_until_not_dodge(player)
	_check(female_frames > 0 and female_frames < 180, "T12 female dodge finishes in finite time", "frames=%d" % female_frames)
	_check(_pose_delta(female_pose_before, female_pose_mid) > 0.02, "T12 female dodge animation poses skeleton", "delta=%.4f" % _pose_delta(female_pose_before, female_pose_mid))
	await _frames(5)
	_check(player.get_current_state() == "idle", "T12 female returns idle after dodge", player.get_current_state())
	_check(_hud_state_is(hud, "idle"), "T12 HUD back to idle after female dodge", _hud_line(hud))
	await _frames(28)
	await _frames(10)
	player.toggle_character()
	await _frames(25)
	_check(player.get_active_hero_name() == "HERO_MALE", "T12 swapped back to HERO_MALE")
	player.trigger_dodge()
	await _frames(2)
	_check(player.get_current_state() == "dodge", "T12 male dodge works after swap back")
	await _wait_until_not_dodge(player)
	await _frames(5)
	_check(player.get_current_state() == "idle", "T12 male returns idle after dodge", player.get_current_state())
	await _frames(28)
	await _frames(10)

	# --- 14. Jump / fall / landing and camera ---
	await _reset_player_to_spawn(player)
	await _frames(10)
	var jump_log: Array[String] = []
	var on_jump_state := func(new_state: String) -> void:
		jump_log.append(new_state)
	player.state_changed.connect(on_jump_state)
	var pivot := player.get_node("CameraPivot") as Node3D
	var cam := player.get_node_or_null("CameraPivot/SpringArm3D/PlayerCamera") as Camera3D
	var spring := player.get_node_or_null("CameraPivot/SpringArm3D") as SpringArm3D
	_check(pivot != null and spring != null and cam != null and cam.current, "T14 camera rig present and current")
	var yaw_before: float = pivot.rotation.y if pivot != null else 0.0
	player.add_touch_look(Vector2(80.0, 0.0))
	await _frames(2)
	_check(pivot != null and absf(pivot.rotation.y - yaw_before) > 0.01, "T14 camera look input rotates camera", "dyaw=%.3f" % (absf(pivot.rotation.y - yaw_before) if pivot != null else 0.0))
	player.add_touch_look(Vector2(-80.0, 0.0))
	await _frames(2)
	player.trigger_jump()
	await _frames(3)
	_check(player.get_current_state() == "jump" and not player.is_on_floor(), "T14 jump starts and leaves floor", player.get_current_state())
	var landed_jump: bool = false
	for _i in range(140):
		await physics_frame
		if player.is_on_floor() and player.velocity.y <= 0.01:
			landed_jump = true
			break
	_check(landed_jump, "T14 jump lands back on floor")
	_check(jump_log.has("jump") and jump_log.has("fall"), "T14 jump->fall transitions observed", str(jump_log))
	await _frames(30)
	_check(player.get_current_state() == "idle", "T14 returns idle after landing", player.get_current_state())
	player.state_changed.disconnect(on_jump_state)

	# --- 15. Focus loss / interruption cancels active dodge cleanly ---
	await _reset_player_to_spawn(player)
	await _frames(10)
	player.trigger_dodge()
	await _frames(3)
	_check(player.get_current_state() == "dodge", "T15 dodge active before focus loss")
	player.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	hud.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(2)
	_check(player.get_current_state() != "dodge", "T15 focus loss cancels active dodge state", player.get_current_state())
	_check(not _hud_state_is(hud, "dodge"), "T15 HUD not stuck on dodge after focus loss", _hud_line(hud))
	_check(not anim_controller.get_state_name().begins_with("Dodge"), "T15 animation returns to locomotion after focus loss", anim_controller.get_state_name())
	var combat := player.get_combat_controller()
	_check(combat != null and combat.get_state_name() != "DODGING", "T15 combat dodge state cleared on focus loss", combat.get_state_name() if combat != null else "null")
	_check(combat == null or combat.health == null or not combat.health.is_invulnerable, "T15 invulnerability cleared on focus loss")
	await _frames(15)
	_check(player.get_current_state() == "idle", "T15 player settles idle after focus loss", player.get_current_state())
	await _frames(5)
	player.trigger_dodge()
	await _frames(2)
	_check(player.get_current_state() == "dodge", "T15 dodge available again after focus loss cleanup")
	await _wait_until_not_dodge(player)
	await _frames(5)
	_check(player.get_current_state() == "idle", "T15 post-focus dodge completes idle", player.get_current_state())
	await _frames(20)

	# --- 13. Exit / re-enter scene: no stale state or duplicate connections ---
	var conn_before: int = player.state_changed.get_connections().size()
	hud.bind_player(player)
	await _frames(2)
	var conn_after: int = player.state_changed.get_connections().size()
	_check(conn_after == conn_before, "T13 bind_player is idempotent (no duplicate signal connections)", "%d -> %d" % [conn_before, conn_after])
	world.queue_free()
	await process_frame
	await process_frame
	await _frames(3)
	var world2 := world_scene.instantiate()
	root.add_child(world2)
	await _frames(45)
	var player2 := world2.get_node_or_null("Player") as PlayerController
	var hud2 := world2.get_node_or_null("MobileControls") as MobileControls
	_check(player2 != null and hud2 != null, "T13 re-entered scene has new Player/HUD")
	if player2 != null and hud2 != null:
		var dodge_btn2 := _find_button(hud2, "Dodge")
		_check(dodge_btn2 != null and dodge_btn2.button_down.get_connections().size() == 1 and dodge_btn2.pressed.get_connections().is_empty(), "T13 re-entered Dodge button has one press connection, none on release")
		_check(player2.get_current_state() == "idle" and not _hud_state_is(hud2, "dodge"), "T13 re-entered scene starts idle (no stale dodge)", _hud_line(hud2))
		var state2_log: Array[String] = []
		var on_state2 := func(new_state: String) -> void:
			state2_log.append(new_state)
		player2.state_changed.connect(on_state2)
		player2.trigger_dodge()
		await _frames(2)
		_check(player2.get_current_state() == "dodge", "T13 dodge works after re-enter")
		await _wait_until_not_dodge(player2)
		await _frames(5)
		_check(state2_log.count("dodge") == 1, "T13 exactly one dodge start after re-enter", str(state2_log))
		_check(player2.get_current_state() == "idle" and _hud_state_is(hud2, "idle"), "T13 returns idle after re-enter dodge", _hud_line(hud2))
		player2.state_changed.disconnect(on_state2)
		world2.queue_free()
		await process_frame
		await process_frame

	_finish()


func _finish() -> void:
	print("DODGE_REPAIR_TEST_SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	if _failed > 0:
		print("DODGE_REPAIR_TEST_FAILURES: %s" % ", ".join(_failures))
	print("DODGE_REPAIR_TEST: %s" % ("PASS" if _failed == 0 else "FAIL"))
	quit(0 if _failed == 0 else 1)
