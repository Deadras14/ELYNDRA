class_name CombatHUD
extends CanvasLayer

var _player: PlayerController
var _enemy: EnemyBase
var _dummy: TrainingDummy

var _player_bar_panel: PanelContainer
var _player_hp_bar: ProgressBar
var _player_hp_fill: StyleBoxFlat
var _player_hp_label: Label
var _enemy_bar_panel: PanelContainer
var _enemy_name_label: Label
var _enemy_hp_bar: ProgressBar
var _reset_dummy_btn: Button
var _debug_panel: PanelContainer
var _debug_label: Label
var _debug_visible: bool = false


func _ready() -> void:
	_build_player_bar()
	_build_enemy_bar()
	_build_debug_overlay()


func bind_actors(player_node: PlayerController, enemy_node: EnemyBase, dummy_node: TrainingDummy = null) -> void:
	_unbind_actors()
	_player = player_node
	_enemy = enemy_node
	_dummy = dummy_node
	if _player != null and _player.get_combat_controller() != null and _player.get_combat_controller().health != null:
		var p_hp: HealthComponent = _player.get_combat_controller().health
		_on_player_health_changed(p_hp.current_health, p_hp.max_health)
		if not p_hp.health_changed.is_connected(_on_player_health_changed):
			p_hp.health_changed.connect(_on_player_health_changed)
	if _enemy != null:
		_enemy_name_label.text = _enemy.enemy_name
		if _enemy.health != null:
			_enemy_hp_bar.max_value = _enemy.health.max_health
			_enemy_hp_bar.value = _enemy.health.current_health
			if not _enemy.health.health_changed.is_connected(_on_enemy_health_changed):
				_enemy.health.health_changed.connect(_on_enemy_health_changed)
		if not _enemy.engaged_changed.is_connected(_on_enemy_engaged_changed):
			_enemy.engaged_changed.connect(_on_enemy_engaged_changed)
		if not _enemy.defeated.is_connected(_on_enemy_defeated):
			_enemy.defeated.connect(_on_enemy_defeated)
		_enemy_bar_panel.visible = _enemy.is_engaged()
	if _dummy != null:
		if not _dummy.dummy_hit.is_connected(_on_dummy_hit):
			_dummy.dummy_hit.connect(_on_dummy_hit)
		if not _dummy.dummy_defeated.is_connected(_on_dummy_defeated):
			_dummy.dummy_defeated.connect(_on_dummy_defeated)
		if not _dummy.dummy_reset.is_connected(_on_dummy_reset):
			_dummy.dummy_reset.connect(_on_dummy_reset)
	if _reset_dummy_btn != null:
		_reset_dummy_btn.visible = _dummy != null


func _unbind_actors() -> void:
	if _player != null and is_instance_valid(_player) and _player.get_combat_controller() != null and _player.get_combat_controller().health != null:
		var old_php: HealthComponent = _player.get_combat_controller().health
		if old_php.health_changed.is_connected(_on_player_health_changed):
			old_php.health_changed.disconnect(_on_player_health_changed)
	if _enemy != null and is_instance_valid(_enemy):
		if _enemy.health != null and _enemy.health.health_changed.is_connected(_on_enemy_health_changed):
			_enemy.health.health_changed.disconnect(_on_enemy_health_changed)
		if _enemy.engaged_changed.is_connected(_on_enemy_engaged_changed):
			_enemy.engaged_changed.disconnect(_on_enemy_engaged_changed)
		if _enemy.defeated.is_connected(_on_enemy_defeated):
			_enemy.defeated.disconnect(_on_enemy_defeated)
	if _dummy != null and is_instance_valid(_dummy):
		if _dummy.dummy_hit.is_connected(_on_dummy_hit):
			_dummy.dummy_hit.disconnect(_on_dummy_hit)
		if _dummy.dummy_defeated.is_connected(_on_dummy_defeated):
			_dummy.dummy_defeated.disconnect(_on_dummy_defeated)
		if _dummy.dummy_reset.is_connected(_on_dummy_reset):
			_dummy.dummy_reset.disconnect(_on_dummy_reset)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F2:
			set_debug_visible(not _debug_visible)
		elif event.keycode == KEY_R and _dummy != null and is_instance_valid(_dummy):
			_dummy.reset_dummy()


func set_debug_visible(enabled: bool) -> void:
	_debug_visible = enabled
	if _debug_panel != null:
		_debug_panel.visible = _debug_visible
	if _player != null and _player.get_combat_controller() != null:
		_player.get_combat_controller().set_debug_visible(_debug_visible)
	if _enemy != null:
		_enemy.set_debug_visible(_debug_visible)
	if _dummy != null:
		_dummy.set_debug_visible(_debug_visible)


func is_debug_visible() -> bool:
	return _debug_visible


func _process(_delta: float) -> void:
	if _debug_visible and _debug_label != null:
		_refresh_debug_text()


func _build_player_bar() -> void:
	_player_bar_panel = PanelContainer.new()
	_player_bar_panel.name = "PlayerHealthPanel"
	_player_bar_panel.anchor_left = 0.0
	_player_bar_panel.anchor_right = 0.0
	_player_bar_panel.offset_left = 14.0
	_player_bar_panel.offset_right = 274.0
	_player_bar_panel.offset_top = 86.0
	_player_bar_panel.offset_bottom = 132.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.09, 0.72)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	_player_bar_panel.add_theme_stylebox_override("panel", style)
	add_child(_player_bar_panel)

	var vbox := VBoxContainer.new()
	_player_bar_panel.add_child(vbox)

	_player_hp_label = Label.new()
	_player_hp_label.text = "HP 100 / 100"
	_player_hp_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_player_hp_label)

	_player_hp_bar = ProgressBar.new()
	_player_hp_bar.min_value = 0.0
	_player_hp_bar.max_value = 100.0
	_player_hp_bar.value = 100.0
	_player_hp_bar.show_percentage = false
	_player_hp_bar.custom_minimum_size = Vector2(240.0, 12.0)
	_player_hp_fill = StyleBoxFlat.new()
	_player_hp_fill.bg_color = Color(0.22, 0.78, 0.52)
	_player_hp_fill.set_corner_radius_all(3)
	_player_hp_bar.add_theme_stylebox_override("fill", _player_hp_fill)
	vbox.add_child(_player_hp_bar)

	# Compact Reset Dummy button (top-right below Swap Hero)
	_reset_dummy_btn = Button.new()
	_reset_dummy_btn.name = "ResetDummyButton"
	_reset_dummy_btn.text = "Reset Dummy [R]"
	_reset_dummy_btn.focus_mode = Control.FOCUS_NONE
	_reset_dummy_btn.anchor_left = 1.0
	_reset_dummy_btn.anchor_right = 1.0
	_reset_dummy_btn.anchor_top = 0.0
	_reset_dummy_btn.anchor_bottom = 0.0
	_reset_dummy_btn.offset_left = -152.0
	_reset_dummy_btn.offset_right = -18.0
	_reset_dummy_btn.offset_top = 62.0
	_reset_dummy_btn.offset_bottom = 96.0
	_reset_dummy_btn.visible = false
	_reset_dummy_btn.pressed.connect(func() -> void:
		if _dummy != null and is_instance_valid(_dummy):
			_dummy.reset_dummy()
	)
	add_child(_reset_dummy_btn)


func _build_enemy_bar() -> void:
	_enemy_bar_panel = PanelContainer.new()
	_enemy_bar_panel.name = "EnemyHealthPanel"
	_enemy_bar_panel.anchor_left = 0.5
	_enemy_bar_panel.anchor_right = 0.5
	_enemy_bar_panel.offset_left = -190.0
	_enemy_bar_panel.offset_right = 190.0
	_enemy_bar_panel.offset_top = 18.0
	_enemy_bar_panel.offset_bottom = 68.0
	_enemy_bar_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.09, 0.72)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	_enemy_bar_panel.add_theme_stylebox_override("panel", style)
	add_child(_enemy_bar_panel)

	var vbox := VBoxContainer.new()
	_enemy_bar_panel.add_child(vbox)

	_enemy_name_label = Label.new()
	_enemy_name_label.text = "Forest Scout"
	_enemy_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_enemy_name_label)

	_enemy_hp_bar = ProgressBar.new()
	_enemy_hp_bar.min_value = 0.0
	_enemy_hp_bar.max_value = 80.0
	_enemy_hp_bar.value = 80.0
	_enemy_hp_bar.show_percentage = false
	_enemy_hp_bar.custom_minimum_size = Vector2(340.0, 14.0)
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(0.84, 0.24, 0.20)
	fill_style.set_corner_radius_all(3)
	_enemy_hp_bar.add_theme_stylebox_override("fill", fill_style)
	vbox.add_child(_enemy_hp_bar)


func _build_debug_overlay() -> void:
	_debug_panel = PanelContainer.new()
	_debug_panel.name = "DebugOverlayPanel"
	_debug_panel.anchor_left = 0.0
	_debug_panel.anchor_right = 0.0
	_debug_panel.offset_left = 14.0
	_debug_panel.offset_top = 142.0
	_debug_panel.offset_right = 410.0
	_debug_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.68)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_debug_panel.add_theme_stylebox_override("panel", style)
	add_child(_debug_panel)

	_debug_label = Label.new()
	_debug_label.text = "[F2] Combat Debug"
	_debug_panel.add_child(_debug_label)


func _refresh_debug_text() -> void:
	var p_state: String = _player.get_current_state() if _player != null else "-"
	var p_combat: String = _player.get_combat_controller().get_state_name() if (_player != null and _player.get_combat_controller() != null) else "-"
	var p_hp: float = _player.get_combat_controller().health.current_health if (_player != null and _player.get_combat_controller() != null and _player.get_combat_controller().health != null) else 0.0
	var p_max: float = _player.get_combat_controller().health.max_health if (_player != null and _player.get_combat_controller() != null and _player.get_combat_controller().health != null) else 0.0

	var e_state: String = _enemy.get_current_state_name() if _enemy != null else "-"
	var e_hp: float = _enemy.health.current_health if (_enemy != null and _enemy.health != null) else 0.0
	var e_max: float = _enemy.health.max_health if (_enemy != null and _enemy.health != null) else 0.0
	var e_dist: float = _enemy.distance_to_target() if _enemy != null else 0.0
	var e_los: bool = _enemy.has_line_of_sight_to_target() if _enemy != null else false
	var e_eng: bool = _enemy.is_engaged() if _enemy != null else false

	_debug_label.text = "[F2] Combat Debug Overlay\nPlayer: %s | Combat: %s | HP: %.0f/%.0f\nEnemy (%s): %s | Engaged: %s\nEnemy HP: %.0f/%.0f | Dist: %.2fm | LOS: %s" % [
		p_state, p_combat, p_hp, p_max,
		_enemy.enemy_name if _enemy != null else "-",
		e_state, str(e_eng), e_hp, e_max, e_dist, str(e_los),
	]


func _on_player_health_changed(current: float, maximum: float) -> void:
	if _player_hp_bar != null:
		_player_hp_bar.max_value = maximum
		_player_hp_bar.value = current
	if _player_hp_fill != null and maximum > 0.0:
		var ratio: float = current / maximum
		if ratio <= 0.30:
			_player_hp_fill.bg_color = Color(0.88, 0.24, 0.20)
		elif ratio <= 0.60:
			_player_hp_fill.bg_color = Color(0.92, 0.68, 0.18)
		else:
			_player_hp_fill.bg_color = Color(0.22, 0.78, 0.52)
	if _player_hp_label != null:
		_player_hp_label.text = "HP %.0f / %.0f" % [current, maximum]
		if current <= 0.0:
			_player_hp_label.text = "HP 0 / %.0f (DEFEATED)" % maximum


func _on_enemy_health_changed(current: float, maximum: float) -> void:
	if _enemy_hp_bar != null:
		_enemy_hp_bar.max_value = maximum
		_enemy_hp_bar.value = current


func _on_enemy_engaged_changed(is_engaged: bool) -> void:
	if _enemy_bar_panel != null and _enemy != null and not _enemy.is_defeated():
		_enemy_bar_panel.visible = is_engaged


func _on_enemy_defeated(_enemy_node: EnemyBase) -> void:
	if _enemy_bar_panel != null:
		_enemy_bar_panel.visible = false


func _on_dummy_hit(_actual: float, current: float, maximum: float) -> void:
	if _enemy != null and _enemy.is_engaged():
		return
	if _enemy_name_label != null and _dummy != null:
		_enemy_name_label.text = _dummy.dummy_name
	if _enemy_hp_bar != null:
		_enemy_hp_bar.max_value = maximum
		_enemy_hp_bar.value = current
	if _enemy_bar_panel != null:
		_enemy_bar_panel.visible = true


func _on_dummy_defeated() -> void:
	if _enemy_name_label != null and _dummy != null and (_enemy == null or not _enemy.is_engaged()):
		_enemy_name_label.text = "%s (Defeated)" % _dummy.dummy_name
	if _enemy_hp_bar != null and (_enemy == null or not _enemy.is_engaged()):
		_enemy_hp_bar.value = 0.0


func _on_dummy_reset() -> void:
	if _enemy == null or not _enemy.is_engaged():
		if _enemy_bar_panel != null:
			_enemy_bar_panel.visible = false
