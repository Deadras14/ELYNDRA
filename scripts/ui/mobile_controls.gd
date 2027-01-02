class_name MobileControls
extends CanvasLayer

const SLATE_BG := Color(0.08, 0.11, 0.14, 0.72)
const GOLD_RIM := Color("#c8a86b")
const ART_DIR := "res://assets/ui/action_buttons/"
const CD_RADIAL_PATH := "res://assets/ui/fantasy_hud/cooldown_radial.png"

var _player: PlayerController
var _joystick_bg: Control
var _joystick_knob: Control
var _joystick_touch_id: int = -1
var _joystick_mouse_active: bool = false
var _joystick_center: Vector2 = Vector2.ZERO
var _joystick_radius: float = 58.0

var _look_touch_id: int = -1
var _last_look_pos: Vector2 = Vector2.ZERO

var _controls_panel: PanelContainer
var _status_label: Label
var _controls_visible: bool = false
var _message_label: Label
var _interact_btn: Button
var _climb_btn: Button
var _glide_btn: Button
var _sprint_btn: TextureButton
var _sprint_active_ring: Panel
var _sprint_badge: Label
var _block_btn: TextureButton
var _dodge_cd_overlay: TextureRect
var _dodge_cd_timer: float = 0.0
var _action_controls: Array[Control] = []
var _message_timer: float = 0.0
var _sprint_toggled: bool = false


func bind_player(player: PlayerController) -> void:
	if _player != null and is_instance_valid(_player):
		if _player.state_changed.is_connected(_on_status_updated):
			_player.state_changed.disconnect(_on_status_updated)
		if _player.hero_changed.is_connected(_on_status_updated):
			_player.hero_changed.disconnect(_on_status_updated)
		if _player.interaction_target_changed.is_connected(_on_interaction_target_changed):
			_player.interaction_target_changed.disconnect(_on_interaction_target_changed)
		if _player.interacted.is_connected(_on_interacted):
			_player.interacted.disconnect(_on_interacted)
		var old_trav: PlayerTraversalController = _player.get_traversal_controller()
		if old_trav != null and old_trav.context_availability_changed.is_connected(_on_traversal_context_changed):
			old_trav.context_availability_changed.disconnect(_on_traversal_context_changed)
	_player = player
	if _player != null:
		if not _player.state_changed.is_connected(_on_status_updated):
			_player.state_changed.connect(_on_status_updated)
		if not _player.hero_changed.is_connected(_on_status_updated):
			_player.hero_changed.connect(_on_status_updated)
		if not _player.interaction_target_changed.is_connected(_on_interaction_target_changed):
			_player.interaction_target_changed.connect(_on_interaction_target_changed)
		if not _player.interacted.is_connected(_on_interacted):
			_player.interacted.connect(_on_interacted)
		var trav: PlayerTraversalController = _player.get_traversal_controller()
		if trav != null and not trav.context_availability_changed.is_connected(_on_traversal_context_changed):
			trav.context_availability_changed.connect(_on_traversal_context_changed)
	_refresh_status()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_joystick_touch_id = -1
		_joystick_mouse_active = false
		_look_touch_id = -1
		if _joystick_knob != null and _joystick_bg != null and _player != null:
			_reset_joystick()
		if _sprint_btn != null and _sprint_btn.button_pressed:
			_sprint_btn.button_pressed = false
		_sprint_toggled = false
		if _player != null and _player.get_combat_controller() != null:
			_player.get_combat_controller().set_block_held(false)


func _ready() -> void:
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			_controls_visible = not _controls_visible
			if _controls_panel != null:
				_controls_panel.visible = _controls_visible


func _process(delta: float) -> void:
	if _message_timer > 0.0:
		_message_timer -= delta
		if _message_timer <= 0.0 and _message_label != null:
			_message_label.text = ""
	if _dodge_cd_timer > 0.0:
		_dodge_cd_timer = maxf(_dodge_cd_timer - delta, 0.0)
		if _dodge_cd_overlay != null:
			_dodge_cd_overlay.visible = _dodge_cd_timer > 0.02
	if _controls_visible and _player != null:
		_refresh_status()


func _build_ui() -> void:
	# Collapsible F3 debug/controls panel (hidden by default)
	_controls_panel = PanelContainer.new()
	_controls_panel.name = "ControlsDebugPanel"
	_controls_panel.position = Vector2(16.0, 210.0)
	_controls_panel.visible = false
	var hud_style := StyleBoxFlat.new()
	hud_style.bg_color = SLATE_BG
	hud_style.border_color = GOLD_RIM
	hud_style.set_border_width_all(1)
	hud_style.set_corner_radius_all(8)
	hud_style.content_margin_left = 10.0
	hud_style.content_margin_right = 10.0
	hud_style.content_margin_top = 8.0
	hud_style.content_margin_bottom = 8.0
	_controls_panel.add_theme_stylebox_override("panel", hud_style)
	add_child(_controls_panel)

	_status_label = Label.new()
	_status_label.text = "[F3] Controls & State"
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84))
	_controls_panel.add_child(_status_label)

	# Subtle bottom-center developer watermark
	var credit_label := Label.new()
	credit_label.name = "DeveloperCredit"
	credit_label.text = "ELYNDRA · Developed by Ralph Emerson Almarez"
	credit_label.anchor_left = 0.5
	credit_label.anchor_right = 0.5
	credit_label.anchor_top = 1.0
	credit_label.anchor_bottom = 1.0
	credit_label.offset_left = -220.0
	credit_label.offset_right = 220.0
	credit_label.offset_top = -22.0
	credit_label.offset_bottom = -6.0
	credit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credit_label.add_theme_font_size_override("font_size", 11)
	credit_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.55))
	credit_label.add_theme_constant_override("outline_size", 2)
	credit_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.65))
	add_child(credit_label)

	# Context feedback banner
	_message_label = Label.new()
	_message_label.anchor_left = 0.5
	_message_label.anchor_right = 0.5
	_message_label.offset_left = -260.0
	_message_label.offset_right = 260.0
	_message_label.offset_top = 74.0
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.add_theme_font_size_override("font_size", 14)
	_message_label.add_theme_color_override("font_color", Color(0.98, 0.95, 0.84))
	_message_label.add_theme_constant_override("outline_size", 3)
	_message_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.09, 0.88))
	add_child(_message_label)

	# Ornamental Virtual Joystick (bottom-left)
	var joy_ring_tex: Texture2D = load(ART_DIR + "joystick_ring.svg") as Texture2D
	var joy_knob_tex: Texture2D = load(ART_DIR + "joystick_knob.svg") as Texture2D

	var joy_bg := TextureRect.new()
	joy_bg.name = "VirtualJoystickRing"
	joy_bg.texture = joy_ring_tex
	joy_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	joy_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	joy_bg.anchor_top = 1.0
	joy_bg.anchor_bottom = 1.0
	joy_bg.offset_left = 26.0
	joy_bg.offset_top = -172.0
	joy_bg.offset_right = 170.0
	joy_bg.offset_bottom = -28.0
	add_child(joy_bg)
	_joystick_bg = joy_bg

	var joy_knob := TextureRect.new()
	joy_knob.name = "VirtualJoystickKnob"
	joy_knob.texture = joy_knob_tex
	joy_knob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	joy_knob.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	joy_knob.size = Vector2(58.0, 58.0)
	joy_knob.position = Vector2(43.0, 43.0)
	joy_bg.add_child(joy_knob)
	_joystick_knob = joy_knob

	# Ornamental Fantasy Action-RPG Thumb Arc (bottom-right)
	var atk_btn: TextureButton = _make_medallion_button("ActionAttackBtn", ART_DIR + "btn_atk.svg", Vector2(-118.0, -120.0), 92.0, Color(1.22, 1.14, 0.90))
	atk_btn.button_down.connect(func() -> void:
		if _player != null and _player.get_combat_controller() != null:
			_player.get_combat_controller().request_light_attack()
	)

	var hvy_btn: TextureButton = _make_medallion_button("ActionHeavyBtn", ART_DIR + "btn_hvy.svg", Vector2(-194.0, -166.0), 64.0, Color(1.22, 1.05, 0.85))
	hvy_btn.button_down.connect(func() -> void:
		if _player != null and _player.get_combat_controller() != null:
			_player.get_combat_controller().request_heavy_attack()
	)

	_block_btn = _make_medallion_button("ActionBlockBtn", ART_DIR + "btn_blk.svg", Vector2(-202.0, -86.0), 64.0, Color(0.88, 1.18, 1.24))
	_block_btn.button_down.connect(func() -> void:
		if _player != null and _player.get_combat_controller() != null:
			_player.get_combat_controller().set_block_held(true)
	)
	_block_btn.button_up.connect(func() -> void:
		if _player != null and _player.get_combat_controller() != null:
			_player.get_combat_controller().set_block_held(false)
	)

	var dodge_btn: TextureButton = _make_medallion_button("ActionDodgeBtn", ART_DIR + "btn_dodge.svg", Vector2(-112.0, -194.0), 64.0, Color(0.88, 1.15, 1.28))
	var cd_tex: Texture2D = load(CD_RADIAL_PATH) as Texture2D
	if cd_tex != null:
		_dodge_cd_overlay = TextureRect.new()
		_dodge_cd_overlay.texture = cd_tex
		_dodge_cd_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_dodge_cd_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_dodge_cd_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_dodge_cd_overlay.modulate = Color(0.05, 0.12, 0.22, 0.72)
		_dodge_cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dodge_cd_overlay.visible = false
		dodge_btn.add_child(_dodge_cd_overlay)
	dodge_btn.button_down.connect(func() -> void:
		if _player != null:
			_player.trigger_dodge()
			if _player.get_current_state() == "dodge":
				_dodge_cd_timer = _player.dodge_duration + _player.dodge_cooldown
	)

	var jump_btn: TextureButton = _make_medallion_button("ActionJumpBtn", ART_DIR + "btn_jump.svg", Vector2(-274.0, -98.0), 60.0, Color(1.05, 1.22, 0.92))
	jump_btn.button_down.connect(func() -> void:
		if _player != null:
			_player.trigger_jump()
	)
	jump_btn.button_up.connect(func() -> void:
		if _player != null:
			_player.release_jump()
	)

	_sprint_btn = _make_medallion_button("ActionSprintBtn", ART_DIR + "btn_sprint.svg", Vector2(-272.0, -162.0), 54.0, Color(1.10, 1.25, 0.88))
	_sprint_btn.toggle_mode = true

	_sprint_active_ring = Panel.new()
	_sprint_active_ring.name = "SprintActiveRing"
	_sprint_active_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sprint_active_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sprint_active_ring.visible = false
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0.24, 0.88, 0.48, 0.20)
	ring_style.border_color = Color("#7cf29c")
	ring_style.set_border_width_all(3)
	ring_style.set_corner_radius_all(27)
	_sprint_active_ring.add_theme_stylebox_override("panel", ring_style)
	_sprint_btn.add_child(_sprint_active_ring)

	_sprint_badge = Label.new()
	_sprint_badge.name = "SprintActiveBadge"
	_sprint_badge.text = "ON"
	_sprint_badge.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sprint_badge.offset_top = -15.0
	_sprint_badge.offset_bottom = 2.0
	_sprint_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sprint_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sprint_badge.visible = false
	_sprint_badge.add_theme_font_size_override("font_size", 9)
	_sprint_badge.add_theme_color_override("font_color", Color("#d8ffd2"))
	_sprint_badge.add_theme_constant_override("outline_size", 2)
	_sprint_badge.add_theme_color_override("font_outline_color", Color(0.05, 0.14, 0.08, 0.95))
	_sprint_btn.add_child(_sprint_badge)

	_sprint_btn.toggled.connect(func(pressed: bool) -> void:
		_sprint_toggled = pressed
		_sprint_btn.modulate = Color(1.28, 1.35, 0.94) if pressed else Color.WHITE
		if _sprint_active_ring != null:
			_sprint_active_ring.visible = pressed
		if _sprint_badge != null:
			_sprint_badge.visible = pressed
		if _message_label != null:
			_message_label.text = "Sprint: ON" if pressed else "Sprint: OFF"
			_message_timer = 1.6
		if _player != null:
			_player.set_touch_sprint(pressed)
			if pressed:
				_player.trigger_sprint_burst(0.28)
	)

	# Contextual Interact pill
	_interact_btn = _make_pill_button("Inspect", Vector2(-204.0, -242.0), Vector2(174.0, 40.0))
	_interact_btn.visible = false
	_interact_btn.pressed.connect(func() -> void:
		if _player != null:
			_player.trigger_interact()
	)

	# Contextual Phase 7 Traversal pills (Climb / Glide) — visible only when eligible
	_climb_btn = _make_pill_button("Climb [F]", Vector2(-204.0, -290.0), Vector2(128.0, 38.0))
	_climb_btn.name = "ContextClimbBtn"
	_climb_btn.visible = false
	_climb_btn.pressed.connect(func() -> void:
		if _player != null:
			_player.trigger_climb_toggle()
	)

	_glide_btn = _make_pill_button("Glide [Space]", Vector2(-204.0, -290.0), Vector2(138.0, 38.0))
	_glide_btn.name = "ContextGlideBtn"
	_glide_btn.visible = false
	_glide_btn.pressed.connect(func() -> void:
		if _player != null:
			_player.trigger_glide_toggle()
	)


func _make_medallion_button(node_name: String, tex_path: String, btn_offset: Vector2, diameter: float, active_tint: Color) -> TextureButton:
	var btn := TextureButton.new()
	btn.name = node_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	var tex: Texture2D = load(tex_path) as Texture2D
	if tex != null:
		btn.texture_normal = tex
		btn.texture_pressed = tex
		btn.texture_hover = tex
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.anchor_top = 1.0
	btn.anchor_bottom = 1.0
	btn.offset_left = btn_offset.x
	btn.offset_top = btn_offset.y
	btn.offset_right = btn_offset.x + diameter
	btn.offset_bottom = btn_offset.y + diameter
	btn.pivot_offset = Vector2(diameter * 0.5, diameter * 0.5)

	btn.button_down.connect(func() -> void:
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(16)
		var tw: Tween = btn.create_tween()
		tw.tween_property(btn, "scale", Vector2(0.90, 0.90), 0.06).set_ease(Tween.EASE_OUT)
		if not btn.toggle_mode:
			tw.parallel().tween_property(btn, "modulate", active_tint, 0.06)
	)
	btn.button_up.connect(func() -> void:
		var tw: Tween = btn.create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE, 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		if not btn.toggle_mode:
			tw.parallel().tween_property(btn, "modulate", Color.WHITE, 0.10)
	)
	add_child(btn)
	_action_controls.append(btn)
	return btn


func _make_pill_button(label_text: String, btn_offset: Vector2, btn_size: Vector2, top_right: bool = false) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.anchor_top = 0.0 if top_right else 1.0
	btn.anchor_bottom = 0.0 if top_right else 1.0
	btn.offset_left = btn_offset.x
	btn.offset_top = btn_offset.y
	btn.offset_right = btn_offset.x + btn_size.x
	btn.offset_bottom = btn_offset.y + btn_size.y
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84))

	var normal := StyleBoxFlat.new()
	normal.bg_color = SLATE_BG
	normal.border_color = GOLD_RIM
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(12)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.24, 0.22, 0.16, 0.90)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", pressed)
	btn.add_theme_stylebox_override("pressed", pressed)
	add_child(btn)
	_action_controls.append(btn)
	return btn


func _is_touch_on_action_button(touch_pos: Vector2) -> bool:
	for ctrl in _action_controls:
		if ctrl != null and ctrl.visible and ctrl.get_global_rect().has_point(touch_pos):
			return true
	return false


func _input(event: InputEvent) -> void:
	if _player == null or _joystick_bg == null:
		return

	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		var stick_rect := _joystick_bg.get_global_rect()
		if e.pressed and not e.canceled:
			if stick_rect.has_point(e.position) and _joystick_touch_id == -1:
				_joystick_touch_id = e.index
				_joystick_center = stick_rect.get_center()
				_update_joystick(e.position)
			elif _look_touch_id == -1 and not _is_touch_on_action_button(e.position) and e.position.x > get_viewport().get_visible_rect().size.x * 0.4:
				_look_touch_id = e.index
				_last_look_pos = e.position
		else:
			if e.index == _joystick_touch_id:
				_joystick_touch_id = -1
				_reset_joystick()
			elif e.index == _look_touch_id:
				_look_touch_id = -1

	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _joystick_touch_id:
			_update_joystick(d.position)
		elif d.index == _look_touch_id:
			_player.add_touch_look(d.position - _last_look_pos)
			_last_look_pos = d.position

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var stick_rect := _joystick_bg.get_global_rect()
			if mb.pressed:
				if stick_rect.has_point(mb.position) and _joystick_touch_id == -1:
					_joystick_mouse_active = true
					_joystick_center = stick_rect.get_center()
					_update_joystick(mb.position)
					get_viewport().set_input_as_handled()
			elif _joystick_mouse_active:
				_joystick_mouse_active = false
				_reset_joystick()
				get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion and _joystick_mouse_active:
		var mm := event as InputEventMouseMotion
		_update_joystick(mm.position)
		get_viewport().set_input_as_handled()


func _update_joystick(touch_pos: Vector2) -> void:
	var stick_offset: Vector2 = (touch_pos - _joystick_center).limit_length(_joystick_radius)
	var half_knob: Vector2 = _joystick_knob.size * 0.5
	_joystick_knob.position = (_joystick_bg.size * 0.5) + stick_offset - half_knob
	var norm: Vector2 = stick_offset / _joystick_radius
	if norm.length() < 0.12:
		norm = Vector2.ZERO
	_player.set_touch_move(norm)


func _reset_joystick() -> void:
	_joystick_knob.position = (_joystick_bg.size * 0.5) - (_joystick_knob.size * 0.5)
	_player.set_touch_move(Vector2.ZERO)


func _on_status_updated(_value: String) -> void:
	if _controls_visible:
		_refresh_status()


func _refresh_status() -> void:
	if _status_label == null or _player == null:
		return
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	_status_label.text = "[F3] %s | State: %s | Speed: %.1f m/s\nWASD Move | Shift Sprint | Ctrl Dodge | Alt Walk | Space Jump / Air: Glide\nF Climb | J/LMB Attack | K/Shift+LMB Heavy | Q Block | 1/2/3 Skills | E Interact" % [
		_player.get_active_hero_name(),
		_player.get_current_state(),
		speed,
	]


func _on_traversal_context_changed(can_climb: bool, can_glide: bool, active_mode: String) -> void:
	if _climb_btn != null:
		if active_mode == "climb":
			_climb_btn.visible = true
			_climb_btn.text = "Drop [F]"
		elif can_climb and active_mode == "none":
			_climb_btn.visible = true
			_climb_btn.text = "Climb [F]"
		else:
			_climb_btn.visible = false
	if _glide_btn != null:
		if active_mode == "glide":
			_glide_btn.visible = true
			_glide_btn.text = "Fold [Space]"
		elif can_glide and active_mode == "none":
			_glide_btn.visible = true
			_glide_btn.text = "Glide [Space]"
		else:
			_glide_btn.visible = false


func _on_interaction_target_changed(prompt: String) -> void:
	if _interact_btn == null:
		return
	if prompt.is_empty():
		_interact_btn.visible = false
	else:
		_interact_btn.visible = true
		_interact_btn.text = "%s [E]" % prompt


func _on_interacted(_target: Node, message: String) -> void:
	if _message_label != null:
		_message_label.text = message
		_message_timer = 3.5
