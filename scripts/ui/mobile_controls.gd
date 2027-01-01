class_name MobileControls
extends CanvasLayer

var _player: PlayerController
var _joystick_bg: Panel
var _joystick_knob: Panel
var _joystick_touch_id := -1
var _joystick_center := Vector2.ZERO
var _joystick_radius := 58.0

var _look_touch_id := -1
var _last_look_pos := Vector2.ZERO

var _status_label: Label
var _message_label: Label
var _interact_btn: Button
var _sprint_btn: Button
var _message_timer := 0.0
var _sprint_toggled := false


func bind_player(player: PlayerController) -> void:
	_player = player
	_player.state_changed.connect(_on_status_updated)
	_player.hero_changed.connect(_on_status_updated)
	_player.interaction_target_changed.connect(_on_interaction_target_changed)
	_player.interacted.connect(_on_interacted)
	_refresh_status()


func _ready() -> void:
	_build_ui()


func _process(delta: float) -> void:
	if _message_timer > 0.0:
		_message_timer -= delta
		if _message_timer <= 0.0 and _message_label != null:
			_message_label.text = ""
	if _player != null:
		_refresh_status()


func _build_ui() -> void:
	# Status HUD (top-left) inside dark translucent panel for sky readability
	var hud_panel := PanelContainer.new()
	hud_panel.position = Vector2(14.0, 12.0)
	var hud_style := StyleBoxFlat.new()
	hud_style.bg_color = Color(0.0, 0.0, 0.0, 0.5)
	hud_style.set_corner_radius_all(6)
	hud_style.content_margin_left = 8.0
	hud_style.content_margin_right = 8.0
	hud_style.content_margin_top = 8.0
	hud_style.content_margin_bottom = 8.0
	hud_panel.add_theme_stylebox_override("panel", hud_style)
	add_child(hud_panel)

	_status_label = Label.new()
	_status_label.text = "ELYNDRA"
	_status_label.add_theme_constant_override("outline_size", 3)
	_status_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_status_label.add_theme_color_override("font_color", Color.WHITE)
	hud_panel.add_child(_status_label)

	# Context feedback banner (top-center)
	_message_label = Label.new()
	_message_label.anchor_left = 0.5
	_message_label.anchor_right = 0.5
	_message_label.offset_left = -260.0
	_message_label.offset_right = 260.0
	_message_label.offset_top = 44.0
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_message_label)

	# Virtual Joystick (bottom-left)
	_joystick_bg = Panel.new()
	_joystick_bg.anchor_top = 1.0
	_joystick_bg.anchor_bottom = 1.0
	_joystick_bg.offset_left = 28.0
	_joystick_bg.offset_top = -170.0
	_joystick_bg.offset_right = 168.0
	_joystick_bg.offset_bottom = -30.0
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.08, 0.12, 0.18, 0.42)
	bg_style.set_corner_radius_all(70)
	bg_style.border_color = Color(1.0, 1.0, 1.0, 0.35)
	bg_style.set_border_width_all(2)
	_joystick_bg.add_theme_stylebox_override("panel", bg_style)
	add_child(_joystick_bg)

	_joystick_knob = Panel.new()
	_joystick_knob.size = Vector2(54.0, 54.0)
	_joystick_knob.position = Vector2(43.0, 43.0)
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.88, 0.94, 1.0, 0.72)
	knob_style.set_corner_radius_all(27)
	_joystick_knob.add_theme_stylebox_override("panel", knob_style)
	_joystick_bg.add_child(_joystick_knob)

	# Action Buttons (bottom-right)
	var jump_btn := _make_action_button("Jump", Vector2(-120.0, -108.0), Vector2(96.0, 72.0))
	jump_btn.pressed.connect(func():
		if _player != null:
			_player.trigger_jump()
	)

	_sprint_btn = _make_action_button("Sprint", Vector2(-228.0, -108.0), Vector2(96.0, 72.0))
	_sprint_btn.toggle_mode = true
	_sprint_btn.toggled.connect(func(pressed: bool):
		_sprint_toggled = pressed
		if _player != null:
			_player.set_touch_sprint(pressed)
	)

	_interact_btn = Button.new()
	_interact_btn.text = "Inspect"
	_interact_btn.anchor_left = 1.0
	_interact_btn.anchor_right = 1.0
	_interact_btn.anchor_top = 1.0
	_interact_btn.anchor_bottom = 1.0
	_interact_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_interact_btn.offset_right = -24.0
	_interact_btn.offset_left = -204.0
	_interact_btn.offset_top = -172.0
	_interact_btn.offset_bottom = -124.0
	_interact_btn.custom_minimum_size = Vector2(180.0, 48.0)
	_interact_btn.visible = false
	_interact_btn.pressed.connect(func():
		if _player != null:
			_player.trigger_interact()
	)
	add_child(_interact_btn)

	var dodge_btn := _make_action_button("Dodge", Vector2(-336.0, -108.0), Vector2(96.0, 72.0))
	dodge_btn.pressed.connect(func():
		if _player != null:
			_player.trigger_dodge()
	)

	var hero_btn := _make_action_button("Swap Hero", Vector2(-132.0, 14.0), Vector2(114.0, 40.0), true)
	hero_btn.pressed.connect(func():
		if _player != null:
			_player.toggle_character()
	)


func _make_action_button(label_text: String, offset: Vector2, btn_size: Vector2, top_right := false) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.anchor_top = 0.0 if top_right else 1.0
	btn.anchor_bottom = 0.0 if top_right else 1.0
	btn.offset_left = offset.x
	btn.offset_top = offset.y
	btn.offset_right = offset.x + btn_size.x
	btn.offset_bottom = offset.y + btn_size.y
	add_child(btn)
	return btn


func _input(event: InputEvent) -> void:
	if _player == null or _joystick_bg == null:
		return

	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		var stick_rect := _joystick_bg.get_global_rect()
		if e.pressed:
			if stick_rect.has_point(e.position) and _joystick_touch_id == -1:
				_joystick_touch_id = e.index
				_joystick_center = stick_rect.get_center()
				_update_joystick(e.position)
			elif _look_touch_id == -1 and e.position.x > get_viewport().get_visible_rect().size.x * 0.4:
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


func _update_joystick(touch_pos: Vector2) -> void:
	var offset := (touch_pos - _joystick_center).limit_length(_joystick_radius)
	var half_knob := _joystick_knob.size * 0.5
	_joystick_knob.position = (_joystick_bg.size * 0.5) + offset - half_knob
	var norm := offset / _joystick_radius
	if norm.length() < 0.12:
		norm = Vector2.ZERO
	_player.set_touch_move(norm)


func _reset_joystick() -> void:
	_joystick_knob.position = (_joystick_bg.size * 0.5) - (_joystick_knob.size * 0.5)
	_player.set_touch_move(Vector2.ZERO)


func _on_status_updated(_value: String) -> void:
	_refresh_status()


func _refresh_status() -> void:
	if _status_label == null or _player == null:
		return
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	_status_label.text = "%s | State: %s | Speed: %.1f m/s\nWASD Move | Shift Sprint | Ctrl Dodge | Alt Walk | Space Jump | RMB Look | E Interact | Tab Swap" % [
		_player.get_active_hero_name(),
		_player.get_current_state(),
		speed,
	]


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
