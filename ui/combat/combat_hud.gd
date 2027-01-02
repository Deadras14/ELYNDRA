class_name CombatHUD
extends CanvasLayer

const SLATE_BG := Color(0.08, 0.11, 0.14, 0.80)
const GOLD_BORDER := Color("#c8a86b")
const HP_GREEN := Color("#2ecc71")
const HP_AMBER := Color("#f1b642")
const HP_CRIMSON := Color("#e74c3c")
const MP_BLUE := Color("#3498db")
const EXP_VIOLET := Color("#9b6bff")
const TRAIL_GOLD := Color(0.98, 0.88, 0.62, 0.88)
const HUD_ART_DIR := "res://assets/ui/fantasy_hud/"
const SKILL_ART_DIR := "res://assets/ui/action_buttons/"

var _player: PlayerController
var _enemy: EnemyBase
var _dummy: TrainingDummy

var _player_bar_panel: PanelContainer
var _player_name_label: Label
var _player_level_label: Label
var _player_trail_bar: ProgressBar
var _player_hp_bar: ProgressBar
var _player_hp_fill: StyleBoxFlat
var _player_hp_label: Label
var _player_mp_bar: ProgressBar
var _player_stamina_bar: ProgressBar
var _player_exp_bar: ProgressBar

var _minimap_panel: PanelContainer
var _minimap_canvas: Control
var _minimap_atlas_tex: Texture2D
var _minimap_player_tex: Texture2D
var _minimap_waystone_tex: Texture2D
var _minimap_quest_tex: Texture2D
var _compass_hud: CompassHUD
var _ancient_power_pill: PanelContainer
var _ancient_power_lbl: Label
var _dialogue_panel: PanelContainer
var _dialogue_speaker_lbl: Label
var _dialogue_body_lbl: Label
var _dialogue_choices_box: VBoxContainer
var _minimap_boss_tex: Texture2D
var _minimap_zoom: float = 1.65
var _minimap_rotate_with_camera: bool = false
var _minimap_mode_btn: Button
var _minimap_player_dot: ColorRect
var _minimap_enemy_dot: ColorRect
var _minimap_dummy_dot: ColorRect
var _quest_panel: PanelContainer
var _quest_body_label: Label
var _drawer_panel: PanelContainer
var _drawer_label: Label
var _drawer_mode: String = ""
var _inv_grid: GridContainer
var _inv_equip_lbl: Label
var _inv_detail_lbl: Label
var _inv_action_btn: Button
var _selected_item_id: String = ""
var _status_panel: PanelContainer
var _status_body_label: Label
var _pause_menu_panel: PanelContainer
var _adventure_menu: AdventurePauseMenu
var _lore_panel: PanelContainer
var _lore_title_label: Label
var _lore_body_label: Label
var _region_banner_panel: PanelContainer
var _region_title_label: Label
var _region_sub_label: Label
var _notif_label: Label
var _notif_timer: float = 0.0
var _discovery_panel: PanelContainer
var _discovery_title: Label
var _discovery_sub: Label
var _discovery_timer: float = 0.0

var _player_level: int = 1
var _player_exp: float = 20.0
var _player_exp_max: float = 100.0
var _player_mp: float = 100.0
var _player_mp_max: float = 100.0
var _scout_defeated_count: int = 0

var _enemy_bar_panel: PanelContainer
var _enemy_name_label: Label
var _enemy_state_tag: Label
var _enemy_trail_bar: ProgressBar
var _enemy_hp_bar: ProgressBar

var _utility_row: HBoxContainer
var _reset_dummy_btn: Button
var _debug_btn: Button
var _debug_panel: PanelContainer
var _debug_label: Label
var _debug_visible: bool = false
var _ability_row: HBoxContainer
var _ability_buttons: Dictionary = {}
var _ability_frames: Dictionary = {}
var _ability_cd_labels: Dictionary = {}
var _ability_cd_fills: Dictionary = {}
var _slot_empty_tex: Texture2D = null
var _slot_selected_tex: Texture2D = null

var _player_trail_val: float = 100.0
var _enemy_trail_val: float = 80.0
var _player_target_hp: float = 100.0
var _enemy_target_hp: float = 80.0


func _ready() -> void:
	_build_player_bar()
	_build_enemy_bar()
	_build_utility_pill()
	_build_minimap_and_quest()
	_build_drawer_and_notifications()
	_build_lore_and_region_panels()
	_build_ability_bar()
	_build_debug_overlay()


func bind_actors(player_node: PlayerController, enemy_node: EnemyBase, dummy_node: TrainingDummy = null) -> void:
	_unbind_actors()
	_player = player_node
	_enemy = enemy_node
	_dummy = dummy_node
	if _player != null:
		if _adventure_menu != null:
			_adventure_menu.bind_player(_player)
		if _compass_hud != null:
			_compass_hud.bind_player(_player)
		_refresh_hero_name(_player.get_active_hero_name())
		if not _player.hero_changed.is_connected(_refresh_hero_name):
			_player.hero_changed.connect(_refresh_hero_name)
		var ab_ctrl: PlayerAbilityController = _player.get_ability_controller()
		if ab_ctrl != null:
			if not ab_ctrl.ability_cast_started.is_connected(_on_ability_cast_started):
				ab_ctrl.ability_cast_started.connect(_on_ability_cast_started)
			if not ab_ctrl.ability_cooldown_updated.is_connected(_on_ability_cooldown_updated):
				ab_ctrl.ability_cooldown_updated.connect(_on_ability_cooldown_updated)
			if not ab_ctrl.ward_state_changed.is_connected(_on_ward_state_changed):
				ab_ctrl.ward_state_changed.connect(_on_ward_state_changed)
		if _player.get_combat_controller() != null and _player.get_combat_controller().health != null:
			var p_cbt: PlayerCombatController = _player.get_combat_controller()
			var p_hp: HealthComponent = p_cbt.health
			_player_trail_val = p_hp.current_health
			_on_player_health_changed(p_hp.current_health, p_hp.max_health)
			if not p_hp.health_changed.is_connected(_on_player_health_changed):
				p_hp.health_changed.connect(_on_player_health_changed)
			if not p_cbt.parry_succeeded.is_connected(_on_parry_succeeded):
				p_cbt.parry_succeeded.connect(_on_parry_succeeded)
			if not p_cbt.perfect_dodge_triggered.is_connected(_on_perfect_dodge_triggered):
				p_cbt.perfect_dodge_triggered.connect(_on_perfect_dodge_triggered)
		var p_lock: LockOnController = _player.get_lock_on_controller()
		if p_lock != null and not p_lock.lock_on_changed.is_connected(_on_lock_on_changed):
			p_lock.lock_on_changed.connect(_on_lock_on_changed)
		var p_stam: StaminaComponent = _player.get_stamina_component()
		if p_stam != null:
			_on_player_stamina_changed(p_stam.current_stamina, p_stam.max_stamina)
			if not p_stam.stamina_changed.is_connected(_on_player_stamina_changed):
				p_stam.stamina_changed.connect(_on_player_stamina_changed)
		var p_aether: AetherEnergyComponent = _player.get_aether_energy_component()
		if p_aether != null:
			_on_aether_energy_changed(p_aether.current_energy, p_aether.max_energy)
			if not p_aether.energy_changed.is_connected(_on_aether_energy_changed):
				p_aether.energy_changed.connect(_on_aether_energy_changed)
		var p_ap: AncientPowersController = _player.get_ancient_powers_controller()
		if p_ap != null:
			_on_ancient_power_selected(p_ap.get_selected_power_id(), p_ap.get_power_data(p_ap.get_selected_power_id()))
			if not p_ap.power_selected_changed.is_connected(_on_ancient_power_selected):
				p_ap.power_selected_changed.connect(_on_ancient_power_selected)
			if not p_ap.power_cooldown_updated.is_connected(_on_ancient_power_cd):
				p_ap.power_cooldown_updated.connect(_on_ancient_power_cd)
	if _enemy != null:
		_enemy_name_label.text = _enemy.enemy_name
		if _enemy.health != null:
			_enemy_trail_val = _enemy.health.current_health
			_enemy_target_hp = _enemy.health.current_health
			_enemy_hp_bar.max_value = _enemy.health.max_health
			_enemy_hp_bar.value = _enemy.health.current_health
			_enemy_trail_bar.max_value = _enemy.health.max_health
			_enemy_trail_bar.value = _enemy.health.current_health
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


func set_active_target(enemy_node: EnemyBase) -> void:
	if enemy_node == null or not is_instance_valid(enemy_node) or enemy_node == _enemy:
		return
	if _enemy != null and is_instance_valid(_enemy):
		if _enemy.health != null and _enemy.health.health_changed.is_connected(_on_enemy_health_changed):
			_enemy.health.health_changed.disconnect(_on_enemy_health_changed)
		if _enemy.engaged_changed.is_connected(_on_enemy_engaged_changed):
			_enemy.engaged_changed.disconnect(_on_enemy_engaged_changed)
		if _enemy.defeated.is_connected(_on_enemy_defeated):
			_enemy.defeated.disconnect(_on_enemy_defeated)
	_enemy = enemy_node
	if _enemy_name_label != null:
		var is_boss: bool = _enemy.is_in_group("bosses")
		_enemy_name_label.text = ("BOSS · " + _enemy.enemy_name) if is_boss else _enemy.enemy_name
	if _enemy.health != null:
		_enemy_trail_val = _enemy.health.current_health
		_enemy_target_hp = _enemy.health.current_health
		_enemy_hp_bar.max_value = _enemy.health.max_health
		_enemy_hp_bar.value = _enemy.health.current_health
		_enemy_trail_bar.max_value = _enemy.health.max_health
		_enemy_trail_bar.value = _enemy.health.current_health
		if not _enemy.health.health_changed.is_connected(_on_enemy_health_changed):
			_enemy.health.health_changed.connect(_on_enemy_health_changed)
	if not _enemy.engaged_changed.is_connected(_on_enemy_engaged_changed):
		_enemy.engaged_changed.connect(_on_enemy_engaged_changed)
	if not _enemy.defeated.is_connected(_on_enemy_defeated):
		_enemy.defeated.connect(_on_enemy_defeated)
	if _enemy_bar_panel != null:
		_enemy_bar_panel.visible = _enemy.is_engaged() or _enemy.is_in_group("bosses")


func _unbind_actors() -> void:
	if _player != null and is_instance_valid(_player):
		if _player.hero_changed.is_connected(_refresh_hero_name):
			_player.hero_changed.disconnect(_refresh_hero_name)
		var old_ab: PlayerAbilityController = _player.get_ability_controller()
		if old_ab != null:
			if old_ab.ability_cast_started.is_connected(_on_ability_cast_started):
				old_ab.ability_cast_started.disconnect(_on_ability_cast_started)
			if old_ab.ability_cooldown_updated.is_connected(_on_ability_cooldown_updated):
				old_ab.ability_cooldown_updated.disconnect(_on_ability_cooldown_updated)
			if old_ab.ward_state_changed.is_connected(_on_ward_state_changed):
				old_ab.ward_state_changed.disconnect(_on_ward_state_changed)
		if _player.get_combat_controller() != null and _player.get_combat_controller().health != null:
			var old_php: HealthComponent = _player.get_combat_controller().health
			if old_php.health_changed.is_connected(_on_player_health_changed):
				old_php.health_changed.disconnect(_on_player_health_changed)
		var old_stam: StaminaComponent = _player.get_stamina_component()
		if old_stam != null and old_stam.stamina_changed.is_connected(_on_player_stamina_changed):
			old_stam.stamina_changed.disconnect(_on_player_stamina_changed)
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
		elif event.keycode == KEY_ESCAPE:
			if is_lore_panel_open():
				hide_lore_panel()
			elif _adventure_menu != null and _adventure_menu.visible:
				_adventure_menu.close_menu()
			elif _drawer_panel != null and _drawer_panel.visible:
				_drawer_panel.visible = false
			elif _status_panel != null and _status_panel.visible:
				_status_panel.visible = false
			elif _adventure_menu != null:
				_adventure_menu.open_tab("Map")
		elif event.keycode == KEY_M:
			open_adventure_menu("Map")
		elif event.keycode == KEY_J:
			open_adventure_menu("Journal")
		elif event.keycode == KEY_I:
			_toggle_drawer("Inventory")
		elif event.keycode == KEY_C:
			_toggle_drawer("Equipment")
		elif event.keycode == KEY_P:
			_toggle_status_panel()


func set_debug_visible(enabled: bool) -> void:
	_debug_visible = enabled
	if _debug_panel != null:
		_debug_panel.visible = _debug_visible
	if _enemy_state_tag != null:
		_enemy_state_tag.visible = _debug_visible
	if _player != null and _player.get_combat_controller() != null:
		_player.get_combat_controller().set_debug_visible(_debug_visible)
	if _enemy != null:
		_enemy.set_debug_visible(_debug_visible)
	if _dummy != null:
		_dummy.set_debug_visible(_debug_visible)


func is_debug_visible() -> bool:
	return _debug_visible


func _process(delta: float) -> void:
	# Smooth delayed damage-drain trail bars
	if _player_trail_bar != null:
		if _player_trail_val > _player_target_hp:
			_player_trail_val = move_toward(_player_trail_val, _player_target_hp, delta * 38.0)
		else:
			_player_trail_val = _player_target_hp
		_player_trail_bar.value = _player_trail_val

	if _enemy_trail_bar != null:
		if _enemy_trail_val > _enemy_target_hp:
			_enemy_trail_val = move_toward(_enemy_trail_val, _enemy_target_hp, delta * 34.0)
		else:
			_enemy_trail_val = _enemy_target_hp
		_enemy_trail_bar.value = _enemy_trail_val

	# Passive MP regeneration
	if _player_mp < _player_mp_max:
		_player_mp = minf(_player_mp + delta * 9.0, _player_mp_max)
		if _player_mp_bar != null:
			_player_mp_bar.value = _player_mp

	if _notif_timer > 0.0:
		_notif_timer = maxf(_notif_timer - delta, 0.0)
		if _notif_timer <= 0.0 and _notif_label != null:
			_notif_label.visible = false
	if _discovery_timer > 0.0:
		_discovery_timer = maxf(_discovery_timer - delta, 0.0)
		if _discovery_panel != null:
			if _discovery_timer <= 0.0:
				_discovery_panel.visible = false
			elif _discovery_timer < 0.6:
				_discovery_panel.modulate.a = clampf(_discovery_timer / 0.6, 0.0, 1.0)
			else:
				_discovery_panel.modulate.a = 1.0

	_update_minimap()

	if _debug_visible:
		if _debug_label != null:
			_refresh_debug_text()
		if _enemy_state_tag != null and _enemy != null:
			_enemy_state_tag.text = "[%s]" % _enemy.get_current_state_name().to_upper()


func _make_fantasy_panel_style(border_color: Color = GOLD_BORDER, radius: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = SLATE_BG
	s.border_color = border_color
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10.0
	s.content_margin_right = 10.0
	s.content_margin_top = 7.0
	s.content_margin_bottom = 7.0
	return s


func _make_bar_bg_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.03, 0.04, 0.06, 0.90)
	s.set_corner_radius_all(5)
	return s


func _make_pill_button(text_val: String) -> Button:
	var btn := Button.new()
	btn.text = text_val
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84))
	var normal := StyleBoxFlat.new()
	normal.bg_color = SLATE_BG
	normal.border_color = GOLD_BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 4.0
	normal.content_margin_bottom = 4.0
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.18, 0.22, 0.26, 0.92)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", pressed)
	btn.add_theme_stylebox_override("pressed", pressed)
	return btn


func _build_player_bar() -> void:
	_player_bar_panel = PanelContainer.new()
	_player_bar_panel.name = "PlayerHealthPanel"
	_player_bar_panel.anchor_left = 0.0
	_player_bar_panel.anchor_right = 0.0
	_player_bar_panel.offset_left = 16.0
	_player_bar_panel.offset_right = 310.0
	_player_bar_panel.offset_top = 14.0
	_player_bar_panel.offset_bottom = 96.0
	_player_bar_panel.add_theme_stylebox_override("panel", _make_fantasy_panel_style())
	add_child(_player_bar_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_player_bar_panel.add_child(row)

	var logo_tex: Texture2D = load("res://assets/ui/branding/elyndra_hud_emblem.png") as Texture2D
	if logo_tex != null:
		var badge := TextureRect.new()
		badge.texture = logo_tex
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.custom_minimum_size = Vector2(42.0, 42.0)
		row.add_child(badge)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 3)
	row.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	_player_level_label = Label.new()
	_player_level_label.text = "Lv.1"
	_player_level_label.add_theme_font_size_override("font_size", 11)
	_player_level_label.add_theme_color_override("font_color", GOLD_BORDER)
	header.add_child(_player_level_label)

	_player_name_label = Label.new()
	_player_name_label.text = "ELYNDRA"
	_player_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_name_label.add_theme_font_size_override("font_size", 12)
	_player_name_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.80))
	header.add_child(_player_name_label)

	_player_hp_label = Label.new()
	_player_hp_label.text = "100 / 100"
	_player_hp_label.add_theme_font_size_override("font_size", 11)
	_player_hp_label.add_theme_color_override("font_color", Color(0.90, 0.94, 0.90))
	header.add_child(_player_hp_label)

	# Layered HP bar (delayed drain trail behind emerald fill)
	var bar_stack := Control.new()
	bar_stack.custom_minimum_size = Vector2(204.0, 12.0)
	vbox.add_child(bar_stack)

	_player_trail_bar = ProgressBar.new()
	_player_trail_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player_trail_bar.min_value = 0.0
	_player_trail_bar.max_value = 100.0
	_player_trail_bar.value = 100.0
	_player_trail_bar.show_percentage = false
	var p_trail_fill := StyleBoxFlat.new()
	p_trail_fill.bg_color = TRAIL_GOLD
	p_trail_fill.set_corner_radius_all(4)
	_player_trail_bar.add_theme_stylebox_override("background", _make_bar_bg_style())
	_player_trail_bar.add_theme_stylebox_override("fill", p_trail_fill)
	bar_stack.add_child(_player_trail_bar)

	_player_hp_bar = ProgressBar.new()
	_player_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player_hp_bar.min_value = 0.0
	_player_hp_bar.max_value = 100.0
	_player_hp_bar.value = 100.0
	_player_hp_bar.show_percentage = false
	var empty_bg := StyleBoxEmpty.new()
	_player_hp_fill = StyleBoxFlat.new()
	_player_hp_fill.bg_color = HP_GREEN
	_player_hp_fill.set_corner_radius_all(4)
	_player_hp_bar.add_theme_stylebox_override("background", empty_bg)
	_player_hp_bar.add_theme_stylebox_override("fill", _player_hp_fill)
	bar_stack.add_child(_player_hp_bar)

	# MP Bar (sapphire blue)
	_player_mp_bar = ProgressBar.new()
	_player_mp_bar.min_value = 0.0
	_player_mp_bar.max_value = _player_mp_max
	_player_mp_bar.value = _player_mp
	_player_mp_bar.show_percentage = false
	_player_mp_bar.custom_minimum_size = Vector2(204.0, 8.0)
	var mp_fill := StyleBoxFlat.new()
	mp_fill.bg_color = MP_BLUE
	mp_fill.set_corner_radius_all(3)
	_player_mp_bar.add_theme_stylebox_override("background", _make_bar_bg_style())
	_player_mp_bar.add_theme_stylebox_override("fill", mp_fill)
	vbox.add_child(_player_mp_bar)

	# Stamina Bar (warm amber gold)
	_player_stamina_bar = ProgressBar.new()
	_player_stamina_bar.min_value = 0.0
	_player_stamina_bar.max_value = 100.0
	_player_stamina_bar.value = 100.0
	_player_stamina_bar.show_percentage = false
	_player_stamina_bar.custom_minimum_size = Vector2(204.0, 5.0)
	var stam_fill := StyleBoxFlat.new()
	stam_fill.bg_color = HP_AMBER
	stam_fill.set_corner_radius_all(2)
	_player_stamina_bar.add_theme_stylebox_override("background", _make_bar_bg_style())
	_player_stamina_bar.add_theme_stylebox_override("fill", stam_fill)
	vbox.add_child(_player_stamina_bar)

	# Slim EXP Bar
	_player_exp_bar = ProgressBar.new()
	_player_exp_bar.min_value = 0.0
	_player_exp_bar.max_value = _player_exp_max
	_player_exp_bar.value = _player_exp
	_player_exp_bar.show_percentage = false
	_player_exp_bar.custom_minimum_size = Vector2(204.0, 5.0)
	var exp_fill := StyleBoxFlat.new()
	exp_fill.bg_color = EXP_VIOLET
	exp_fill.set_corner_radius_all(2)
	_player_exp_bar.add_theme_stylebox_override("background", _make_bar_bg_style())
	_player_exp_bar.add_theme_stylebox_override("fill", exp_fill)
	vbox.add_child(_player_exp_bar)


func _build_utility_pill() -> void:
	_utility_row = HBoxContainer.new()
	_utility_row.name = "ArenaUtilityPill"
	_utility_row.anchor_left = 1.0
	_utility_row.anchor_right = 1.0
	_utility_row.anchor_top = 0.0
	_utility_row.anchor_bottom = 0.0
	_utility_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_utility_row.offset_right = -16.0
	_utility_row.offset_left = -380.0
	_utility_row.offset_top = 16.0
	_utility_row.offset_bottom = 48.0
	_utility_row.alignment = BoxContainer.ALIGNMENT_END
	_utility_row.add_theme_constant_override("separation", 6)
	_utility_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_utility_row)

	var bag_btn: Button = _make_pill_button("Bag [I]")
	bag_btn.name = "BagButton"
	bag_btn.pressed.connect(func() -> void: _toggle_drawer("Inventory"))
	_utility_row.add_child(bag_btn)

	var gear_btn: Button = _make_pill_button("Gear [C]")
	gear_btn.name = "GearButton"
	gear_btn.pressed.connect(func() -> void: _toggle_drawer("Equipment"))
	_utility_row.add_child(gear_btn)

	var status_btn: Button = _make_pill_button("Status [P]")
	status_btn.name = "StatusButton"
	status_btn.pressed.connect(_toggle_status_panel)
	_utility_row.add_child(status_btn)

	var menu_btn: Button = _make_pill_button("Menu")
	menu_btn.name = "SettingsMenuButton"
	menu_btn.pressed.connect(func() -> void:
		if _adventure_menu != null:
			if _adventure_menu.visible:
				_adventure_menu.close_menu()
			else:
				_adventure_menu.open_tab("Map")
		elif _pause_menu_panel != null:
			_pause_menu_panel.visible = not _pause_menu_panel.visible
	)
	_utility_row.add_child(menu_btn)

	_reset_dummy_btn = _make_pill_button("Reset [R]")
	_reset_dummy_btn.name = "ResetDummyButton"
	_reset_dummy_btn.visible = false
	_reset_dummy_btn.pressed.connect(func() -> void:
		if _dummy != null and is_instance_valid(_dummy):
			_dummy.reset_dummy()
	)
	_utility_row.add_child(_reset_dummy_btn)

	_debug_btn = _make_pill_button("Debug [F2]")
	_debug_btn.name = "DebugToggleButton"
	_debug_btn.visible = false
	_debug_btn.pressed.connect(func() -> void:
		set_debug_visible(not _debug_visible)
	)
	_utility_row.add_child(_debug_btn)


func _build_enemy_bar() -> void:
	_enemy_bar_panel = PanelContainer.new()
	_enemy_bar_panel.name = "EnemyHealthPanel"
	_enemy_bar_panel.anchor_left = 0.5
	_enemy_bar_panel.anchor_right = 0.5
	_enemy_bar_panel.offset_left = -190.0
	_enemy_bar_panel.offset_right = 190.0
	_enemy_bar_panel.offset_top = 14.0
	_enemy_bar_panel.offset_bottom = 68.0
	_enemy_bar_panel.visible = false
	_enemy_bar_panel.add_theme_stylebox_override("panel", _make_fantasy_panel_style())
	add_child(_enemy_bar_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_enemy_bar_panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	_enemy_name_label = Label.new()
	_enemy_name_label.text = "Forest Scout"
	_enemy_name_label.add_theme_font_size_override("font_size", 12)
	_enemy_name_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.78))
	header.add_child(_enemy_name_label)

	_enemy_state_tag = Label.new()
	_enemy_state_tag.text = "[IDLE]"
	_enemy_state_tag.visible = false
	_enemy_state_tag.add_theme_font_size_override("font_size", 10)
	_enemy_state_tag.add_theme_color_override("font_color", GOLD_BORDER)
	header.add_child(_enemy_state_tag)

	var bar_stack := Control.new()
	bar_stack.custom_minimum_size = Vector2(340.0, 14.0)
	vbox.add_child(bar_stack)

	_enemy_trail_bar = ProgressBar.new()
	_enemy_trail_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enemy_trail_bar.min_value = 0.0
	_enemy_trail_bar.max_value = 80.0
	_enemy_trail_bar.value = 80.0
	_enemy_trail_bar.show_percentage = false
	var e_trail_fill := StyleBoxFlat.new()
	e_trail_fill.bg_color = TRAIL_GOLD
	e_trail_fill.set_corner_radius_all(5)
	_enemy_trail_bar.add_theme_stylebox_override("background", _make_bar_bg_style())
	_enemy_trail_bar.add_theme_stylebox_override("fill", e_trail_fill)
	bar_stack.add_child(_enemy_trail_bar)

	_enemy_hp_bar = ProgressBar.new()
	_enemy_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enemy_hp_bar.min_value = 0.0
	_enemy_hp_bar.max_value = 80.0
	_enemy_hp_bar.value = 80.0
	_enemy_hp_bar.show_percentage = false
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = HP_CRIMSON
	fill_style.set_corner_radius_all(5)
	_enemy_hp_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	_enemy_hp_bar.add_theme_stylebox_override("fill", fill_style)
	bar_stack.add_child(_enemy_hp_bar)


func _build_minimap_and_quest() -> void:
	# Compact top-right radar minimap
	_minimap_panel = PanelContainer.new()
	_minimap_panel.name = "MinimapPanel"
	_minimap_panel.anchor_left = 1.0
	_minimap_panel.anchor_right = 1.0
	_minimap_panel.anchor_top = 0.0
	_minimap_panel.anchor_bottom = 0.0
	_minimap_panel.offset_left = -102.0
	_minimap_panel.offset_right = -16.0
	_minimap_panel.offset_top = 52.0
	_minimap_panel.offset_bottom = 136.0
	_minimap_panel.add_theme_stylebox_override("panel", _make_fantasy_panel_style(GOLD_BORDER, 14, 2))
	add_child(_minimap_panel)

	_minimap_atlas_tex = load("res://assets/ui/world_map/verdant_reach_atlas.png") as Texture2D
	_minimap_player_tex = load("res://assets/ui/world_map/markers/player.png") as Texture2D
	_minimap_waystone_tex = load("res://assets/ui/world_map/markers/waypoint.png") as Texture2D
	_minimap_quest_tex = load("res://assets/ui/world_map/markers/quest-available.png") as Texture2D
	_minimap_boss_tex = load("res://assets/ui/world_map/markers/boss.png") as Texture2D

	var canvas := Control.new()
	canvas.name = "LiveMinimapCanvas"
	canvas.clip_contents = true
	canvas.custom_minimum_size = Vector2(72.0, 72.0)
	canvas.draw.connect(_draw_live_minimap)
	_minimap_panel.add_child(canvas)
	_minimap_canvas = canvas

	# Compact Minimap Controls: Mode (N / R), Zoom, Expand World Map
	_minimap_mode_btn = Button.new()
	_minimap_mode_btn.name = "MinimapModeBtn"
	_minimap_mode_btn.text = "N"
	_minimap_mode_btn.focus_mode = Control.FOCUS_NONE
	_minimap_mode_btn.position = Vector2(2.0, 2.0)
	_minimap_mode_btn.size = Vector2(20.0, 18.0)
	_minimap_mode_btn.add_theme_font_size_override("font_size", 9)
	_minimap_mode_btn.add_theme_stylebox_override("normal", _make_fantasy_panel_style(GOLD_BORDER, 4, 1))
	_minimap_mode_btn.pressed.connect(func() -> void:
		_minimap_rotate_with_camera = not _minimap_rotate_with_camera
		_minimap_mode_btn.text = "R" if _minimap_rotate_with_camera else "N"
	)
	canvas.add_child(_minimap_mode_btn)

	var zoom_btn := Button.new()
	zoom_btn.name = "MinimapZoomBtn"
	zoom_btn.text = "+"
	zoom_btn.focus_mode = Control.FOCUS_NONE
	zoom_btn.position = Vector2(2.0, 52.0)
	zoom_btn.size = Vector2(18.0, 18.0)
	zoom_btn.add_theme_font_size_override("font_size", 9)
	zoom_btn.add_theme_stylebox_override("normal", _make_fantasy_panel_style(GOLD_BORDER, 4, 1))
	zoom_btn.pressed.connect(func() -> void:
		_minimap_zoom = 2.4 if _minimap_zoom < 2.0 else 1.35
		zoom_btn.text = "−" if _minimap_zoom > 2.0 else "+"
	)
	canvas.add_child(zoom_btn)

	var expand_btn := Button.new()
	expand_btn.name = "MinimapExpandBtn"
	expand_btn.text = "M"
	expand_btn.focus_mode = Control.FOCUS_NONE
	expand_btn.position = Vector2(50.0, 52.0)
	expand_btn.size = Vector2(20.0, 18.0)
	expand_btn.add_theme_font_size_override("font_size", 9)
	expand_btn.add_theme_stylebox_override("normal", _make_fantasy_panel_style(GOLD_BORDER, 4, 1))
	expand_btn.pressed.connect(func() -> void: open_adventure_menu("Map"))
	canvas.add_child(expand_btn)

	_minimap_player_dot = ColorRect.new()
	_minimap_player_dot.visible = false
	canvas.add_child(_minimap_player_dot)
	_minimap_enemy_dot = ColorRect.new()
	_minimap_enemy_dot.visible = false
	canvas.add_child(_minimap_enemy_dot)
	_minimap_dummy_dot = ColorRect.new()
	_minimap_dummy_dot.visible = false
	canvas.add_child(_minimap_dummy_dot)

	# Compact Quest Tracker below minimap (safe above mobile action buttons on 390px tall phones)
	_quest_panel = PanelContainer.new()
	_quest_panel.name = "QuestTrackerPanel"
	_quest_panel.anchor_left = 1.0
	_quest_panel.anchor_right = 1.0
	_quest_panel.anchor_top = 0.0
	_quest_panel.anchor_bottom = 0.0
	_quest_panel.offset_left = -216.0
	_quest_panel.offset_right = -16.0
	_quest_panel.offset_top = 142.0
	_quest_panel.offset_bottom = 194.0
	_quest_panel.add_theme_stylebox_override("panel", _make_fantasy_panel_style(Color(0.78, 0.66, 0.42, 0.7), 8, 1))
	add_child(_quest_panel)

	var qbox := VBoxContainer.new()
	qbox.add_theme_constant_override("separation", 2)
	_quest_panel.add_child(qbox)

	var qheader := HBoxContainer.new()
	qheader.add_theme_constant_override("separation", 5)
	qbox.add_child(qheader)

	var qicon_tex: Texture2D = load(HUD_ART_DIR + "quest_marker.png") as Texture2D
	if qicon_tex != null:
		var qicon := TextureRect.new()
		qicon.name = "QuestMarkerArt"
		qicon.texture = qicon_tex
		qicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		qicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		qicon.custom_minimum_size = Vector2(18.0, 18.0)
		qheader.add_child(qicon)

	var qtitle := Label.new()
	qtitle.text = "QUEST · Echoes of the Clearing"
	qtitle.add_theme_font_size_override("font_size", 10)
	qtitle.add_theme_color_override("font_color", GOLD_BORDER)
	qheader.add_child(qtitle)

	_quest_body_label = Label.new()
	_quest_body_label.text = "• Defeat Forest Scout (0/1)"
	_quest_body_label.add_theme_font_size_override("font_size", 11)
	_quest_body_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.90))
	qbox.add_child(_quest_body_label)


func _build_drawer_and_notifications() -> void:
	# Interactive Fantasy Inventory & Equipment Window (connected to CharacterStore)
	_drawer_panel = PanelContainer.new()
	_drawer_panel.name = "QuickDrawerPanel"
	_drawer_panel.anchor_left = 0.5
	_drawer_panel.anchor_right = 0.5
	_drawer_panel.anchor_top = 0.5
	_drawer_panel.anchor_bottom = 0.5
	_drawer_panel.offset_left = -220.0
	_drawer_panel.offset_right = 220.0
	_drawer_panel.offset_top = -150.0
	_drawer_panel.offset_bottom = 140.0
	_drawer_panel.visible = false
	var inv_style: StyleBoxFlat = _make_fantasy_panel_style(GOLD_BORDER, 12, 2)
	inv_style.bg_color = Color(0.06, 0.09, 0.12, 0.94)
	_drawer_panel.add_theme_stylebox_override("panel", inv_style)
	add_child(_drawer_panel)

	var ivbox := VBoxContainer.new()
	ivbox.add_theme_constant_override("separation", 6)
	_drawer_panel.add_child(ivbox)

	var hdr_row := HBoxContainer.new()
	ivbox.add_child(hdr_row)
	_drawer_label = Label.new()
	_drawer_label.text = "INVENTORY & EQUIPMENT"
	_drawer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_label.add_theme_font_size_override("font_size", 13)
	_drawer_label.add_theme_color_override("font_color", Color("#f4dc96"))
	hdr_row.add_child(_drawer_label)

	var close_inv: Button = _make_pill_button("✕")
	close_inv.custom_minimum_size = Vector2(28.0, 24.0)
	close_inv.pressed.connect(func() -> void: _drawer_panel.visible = false)
	hdr_row.add_child(close_inv)

	_inv_equip_lbl = Label.new()
	_inv_equip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inv_equip_lbl.add_theme_font_size_override("font_size", 10)
	_inv_equip_lbl.add_theme_color_override("font_color", Color("#8ff0b8"))
	ivbox.add_child(_inv_equip_lbl)

	_inv_grid = GridContainer.new()
	_inv_grid.name = "InventoryGrid"
	_inv_grid.columns = 4
	_inv_grid.add_theme_constant_override("h_separation", 6)
	_inv_grid.add_theme_constant_override("v_separation", 6)
	ivbox.add_child(_inv_grid)

	_inv_detail_lbl = Label.new()
	_inv_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inv_detail_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inv_detail_lbl.add_theme_font_size_override("font_size", 10)
	_inv_detail_lbl.add_theme_color_override("font_color", Color(0.92, 0.91, 0.86))
	ivbox.add_child(_inv_detail_lbl)

	_inv_action_btn = _make_pill_button("Equip Selected")
	_inv_action_btn.name = "EquipActionButton"
	_inv_action_btn.visible = false
	_inv_action_btn.pressed.connect(_on_equip_selected_pressed)
	ivbox.add_child(_inv_action_btn)

	# Character Status Window ([P])
	_status_panel = PanelContainer.new()
	_status_panel.name = "CharacterStatusPanel"
	_status_panel.anchor_left = 0.5
	_status_panel.anchor_right = 0.5
	_status_panel.anchor_top = 0.5
	_status_panel.anchor_bottom = 0.5
	_status_panel.offset_left = -180.0
	_status_panel.offset_right = 180.0
	_status_panel.offset_top = -135.0
	_status_panel.offset_bottom = 135.0
	_status_panel.visible = false
	_status_panel.add_theme_stylebox_override("panel", inv_style)
	add_child(_status_panel)

	var svbox := VBoxContainer.new()
	svbox.add_theme_constant_override("separation", 8)
	_status_panel.add_child(svbox)

	var shdr := HBoxContainer.new()
	svbox.add_child(shdr)
	var stitle := Label.new()
	stitle.text = "CHARACTER STATUS"
	stitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stitle.add_theme_font_size_override("font_size", 13)
	stitle.add_theme_color_override("font_color", Color("#f4dc96"))
	shdr.add_child(stitle)
	var sclose: Button = _make_pill_button("✕")
	sclose.custom_minimum_size = Vector2(28.0, 24.0)
	sclose.pressed.connect(func() -> void: _status_panel.visible = false)
	shdr.add_child(sclose)

	_status_body_label = Label.new()
	_status_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_body_label.add_theme_font_size_override("font_size", 11)
	_status_body_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.88))
	svbox.add_child(_status_body_label)

	# In-Game Menu & Settings Overlay
	_pause_menu_panel = PanelContainer.new()
	_pause_menu_panel.name = "InGameMenuPanel"
	_pause_menu_panel.anchor_left = 0.5
	_pause_menu_panel.anchor_right = 0.5
	_pause_menu_panel.anchor_top = 0.5
	_pause_menu_panel.anchor_bottom = 0.5
	_pause_menu_panel.offset_left = -140.0
	_pause_menu_panel.offset_right = 140.0
	_pause_menu_panel.offset_top = -112.0
	_pause_menu_panel.offset_bottom = 112.0
	_pause_menu_panel.visible = false
	_pause_menu_panel.add_theme_stylebox_override("panel", inv_style)
	add_child(_pause_menu_panel)

	var mvbox := VBoxContainer.new()
	mvbox.add_theme_constant_override("separation", 8)
	_pause_menu_panel.add_child(mvbox)

	var mtitle := Label.new()
	mtitle.text = "ELYNDRA MENU"
	mtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mtitle.add_theme_font_size_override("font_size", 14)
	mtitle.add_theme_color_override("font_color", Color("#f4dc96"))
	mvbox.add_child(mtitle)

	var resume_btn: Button = _make_pill_button("Resume Adventure")
	resume_btn.pressed.connect(func() -> void: _pause_menu_panel.visible = false)
	mvbox.add_child(resume_btn)

	var char_btn: Button = _make_pill_button("Character Selection")
	char_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/ui/character_select.tscn"))
	mvbox.add_child(char_btn)

	var main_btn: Button = _make_pill_button("Return to Main Menu")
	main_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	mvbox.add_child(main_btn)

	# Full-screen Zelda-inspired Adventure Pause Menu (Map, Inventory, Journal, Status, Abilities, System)
	_adventure_menu = AdventurePauseMenu.new()
	_adventure_menu.z_index = 40
	_adventure_menu.game_saved.connect(func() -> void: show_notification("ADVENTURE SAVED!", 2.2))
	add_child(_adventure_menu)

	_compass_hud = CompassHUD.new()
	add_child(_compass_hud)

	# Compact Ancient Power Selector Pill (Phase 6 — shows active Ancient Power + [V]/[T])
	_ancient_power_pill = PanelContainer.new()
	_ancient_power_pill.name = "AncientPowerPill"
	_ancient_power_pill.anchor_left = 0.0
	_ancient_power_pill.anchor_top = 0.0
	_ancient_power_pill.offset_left = 14.0
	_ancient_power_pill.offset_top = 96.0
	_ancient_power_pill.offset_right = 248.0
	_ancient_power_pill.offset_bottom = 122.0
	_ancient_power_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ap_style := StyleBoxFlat.new()
	ap_style.bg_color = Color(0.06, 0.09, 0.13, 0.80)
	ap_style.border_color = Color("#46ece0")
	ap_style.set_border_width_all(1)
	ap_style.set_corner_radius_all(6)
	ap_style.content_margin_left = 10.0
	ap_style.content_margin_right = 10.0
	_ancient_power_pill.add_theme_stylebox_override("panel", ap_style)
	_ancient_power_lbl = Label.new()
	_ancient_power_lbl.text = "POWER: ETHER GRIP  [V] Switch · [T] Cast"
	_ancient_power_lbl.add_theme_font_size_override("font_size", 10)
	_ancient_power_lbl.add_theme_color_override("font_color", Color("#98f6ee"))
	_ancient_power_pill.add_child(_ancient_power_lbl)
	add_child(_ancient_power_pill)

	# NPC Dialogue Panel (Phase 8 — Branching Choices & Quest Givers)
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "DialoguePanel"
	_dialogue_panel.anchor_left = 0.5
	_dialogue_panel.anchor_right = 0.5
	_dialogue_panel.anchor_top = 1.0
	_dialogue_panel.anchor_bottom = 1.0
	_dialogue_panel.offset_left = -280.0
	_dialogue_panel.offset_right = 280.0
	_dialogue_panel.offset_top = -220.0
	_dialogue_panel.offset_bottom = -28.0
	var dlg_style := StyleBoxFlat.new()
	dlg_style.bg_color = Color(0.06, 0.09, 0.13, 0.94)
	dlg_style.border_color = Color("#d8b66c")
	dlg_style.set_border_width_all(2)
	dlg_style.set_corner_radius_all(10)
	dlg_style.set_content_margin_all(14)
	_dialogue_panel.add_theme_stylebox_override("panel", dlg_style)
	var dlg_vb := VBoxContainer.new()
	dlg_vb.add_theme_constant_override("separation", 8)
	_dialogue_panel.add_child(dlg_vb)
	_dialogue_speaker_lbl = Label.new()
	_dialogue_speaker_lbl.add_theme_font_size_override("font_size", 15)
	_dialogue_speaker_lbl.add_theme_color_override("font_color", Color("#f6dc90"))
	dlg_vb.add_child(_dialogue_speaker_lbl)
	_dialogue_body_lbl = Label.new()
	_dialogue_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_body_lbl.add_theme_font_size_override("font_size", 12)
	_dialogue_body_lbl.add_theme_color_override("font_color", Color("#eef2f6"))
	dlg_vb.add_child(_dialogue_body_lbl)
	_dialogue_choices_box = VBoxContainer.new()
	_dialogue_choices_box.add_theme_constant_override("separation", 5)
	dlg_vb.add_child(_dialogue_choices_box)
	_dialogue_panel.visible = false
	add_child(_dialogue_panel)
	var store_pref: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store_pref != null:
		var mprefs: Dictionary = store_pref.get_map_preferences()
		_minimap_rotate_with_camera = bool(mprefs.get("rotate_minimap", false))
		_minimap_zoom = float(mprefs.get("minimap_zoom", 1.0))

	_notif_label = Label.new()
	_notif_label.name = "CombatNotificationLabel"
	_notif_label.anchor_left = 0.5
	_notif_label.anchor_right = 0.5
	_notif_label.offset_left = -220.0
	_notif_label.offset_right = 220.0
	_notif_label.offset_top = 78.0
	_notif_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notif_label.add_theme_font_size_override("font_size", 14)
	_notif_label.add_theme_color_override("font_color", Color("#ffe08a"))
	_notif_label.add_theme_constant_override("outline_size", 3)
	_notif_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_notif_label.visible = false
	add_child(_notif_label)

	# Atmospheric Exploration Discovery Banner (Phase 3 — Landmarks, Hidden Locations & Regions)
	_discovery_panel = PanelContainer.new()
	_discovery_panel.name = "DiscoveryBanner"
	_discovery_panel.anchor_left = 0.5
	_discovery_panel.anchor_right = 0.5
	_discovery_panel.offset_left = -240.0
	_discovery_panel.offset_right = 240.0
	_discovery_panel.offset_top = 104.0
	_discovery_panel.offset_bottom = 162.0
	_discovery_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d_style := StyleBoxFlat.new()
	d_style.bg_color = Color(0.06, 0.09, 0.13, 0.86)
	d_style.border_color = Color("#d8b66c")
	d_style.set_border_width_all(2)
	d_style.set_corner_radius_all(8)
	d_style.content_margin_left = 18.0
	d_style.content_margin_right = 18.0
	d_style.content_margin_top = 6.0
	d_style.content_margin_bottom = 6.0
	_discovery_panel.add_theme_stylebox_override("panel", d_style)
	var d_vb := VBoxContainer.new()
	d_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	d_vb.add_theme_constant_override("separation", 2)
	_discovery_panel.add_child(d_vb)
	_discovery_title = Label.new()
	_discovery_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_discovery_title.add_theme_font_size_override("font_size", 17)
	_discovery_title.add_theme_color_override("font_color", Color("#f6dc90"))
	d_vb.add_child(_discovery_title)
	_discovery_sub = Label.new()
	_discovery_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_discovery_sub.add_theme_font_size_override("font_size", 12)
	_discovery_sub.add_theme_color_override("font_color", Color("#d4e2ea"))
	d_vb.add_child(_discovery_sub)
	_discovery_panel.visible = false
	add_child(_discovery_panel)


func _toggle_drawer(mode: String) -> void:
	if _drawer_panel == null or _drawer_label == null:
		return
	if _status_panel != null:
		_status_panel.visible = false
	if _drawer_panel.visible and _drawer_mode == mode:
		_drawer_panel.visible = false
		_drawer_mode = ""
	else:
		_drawer_mode = mode
		_drawer_label.text = "%s [%s]" % [mode.to_upper(), "I" if mode == "Inventory" else "C"]
		_refresh_inventory_ui()
		_drawer_panel.visible = true


func _refresh_inventory_ui() -> void:
	if _inv_grid == null:
		return
	for c in _inv_grid.get_children():
		c.queue_free()
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store == null:
		_inv_equip_lbl.text = "Equipment Store unavailable."
		return
	var p: Dictionary = store.get_active_profile()
	var eq: Dictionary = p.get("equipped", {}) as Dictionary
	var w_item: Dictionary = store.get_item_by_id(p, str(eq.get("weapon", "")))
	var a_item: Dictionary = store.get_item_by_id(p, str(eq.get("armor", "")))
	var acc_item: Dictionary = store.get_item_by_id(p, str(eq.get("accessory", "")))
	_inv_equip_lbl.text = "Weapon: %s  |  Armor: %s\nAccessory: %s" % [
		str(w_item.get("name", "None")),
		str(a_item.get("name", "None")),
		str(acc_item.get("name", "None")),
	]
	var inv: Array = p.get("inventory", []) as Array
	for entry in inv:
		if not (entry is Dictionary):
			continue
		var item: Dictionary = entry as Dictionary
		var iid: String = str(item.get("id", ""))
		var slot: String = str(item.get("slot", ""))
		var is_eq: bool = str(eq.get(slot, "")) == iid
		var rarity: String = str(item.get("rarity", "Common"))
		var ibtn := Button.new()
		ibtn.name = "InvItem_" + iid
		ibtn.focus_mode = Control.FOCUS_NONE
		ibtn.custom_minimum_size = Vector2(96.0, 44.0)
		ibtn.text = "%s%s" % ["[E] " if is_eq else "", str(item.get("name", "Item")).left(12)]
		ibtn.add_theme_font_size_override("font_size", 9)
		ibtn.add_theme_color_override("font_color", store.get_rarity_color(rarity))
		var bcol: Color = Color("#7cf29c") if iid == _selected_item_id else (GOLD_BORDER if is_eq else Color(0.45, 0.42, 0.34, 0.85))
		ibtn.add_theme_stylebox_override("normal", _make_fantasy_panel_style(bcol, 6, 2 if (iid == _selected_item_id or is_eq) else 1))
		ibtn.pressed.connect(func() -> void:
			_selected_item_id = iid
			_refresh_inventory_ui()
		)
		_inv_grid.add_child(ibtn)

	if not _selected_item_id.is_empty():
		var sel: Dictionary = store.get_item_by_id(p, _selected_item_id)
		if not sel.is_empty():
			var slot_s: String = str(sel.get("slot", ""))
			var cur_eq: Dictionary = store.get_item_by_id(p, str(eq.get(slot_s, "")))
			var is_cur: bool = str(eq.get(slot_s, "")) == _selected_item_id
			var d_atk: int = int(sel.get("atk", 0)) - int(cur_eq.get("atk", 0))
			var d_def: int = int(sel.get("def", 0)) - int(cur_eq.get("def", 0))
			var d_hp: int = int(sel.get("hp", 0)) - int(cur_eq.get("hp", 0))
			_inv_detail_lbl.text = "%s [%s · %s]\n%s\nStats: +%d ATK, +%d DEF, +%d HP, +%d%% CRIT  (vs Equipped: %+d ATK / %+d DEF / %+d HP)" % [
				str(sel.get("name", "")),
				str(sel.get("rarity", "Common")),
				slot_s.capitalize(),
				str(sel.get("desc", "")),
				int(sel.get("atk", 0)),
				int(sel.get("def", 0)),
				int(sel.get("hp", 0)),
				int(sel.get("crit", 0)),
				d_atk, d_def, d_hp,
			]
			_inv_action_btn.text = "Unequip" if is_cur else "Equip Item"
			_inv_action_btn.visible = true
			return
	_inv_detail_lbl.text = "Select an item above to view rarity, stats, comparison, and equip."
	_inv_action_btn.visible = false


func _on_equip_selected_pressed() -> void:
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store == null or _selected_item_id.is_empty():
		return
	var p: Dictionary = store.get_active_profile()
	var sel: Dictionary = store.get_item_by_id(p, _selected_item_id)
	if sel.is_empty():
		return
	var slot_s: String = str(sel.get("slot", ""))
	var eq: Dictionary = p.get("equipped", {}) as Dictionary
	if str(eq.get(slot_s, "")) == _selected_item_id:
		store.unequip_slot(slot_s)
		show_notification("Unequipped %s" % str(sel.get("name", "")), 1.6)
	else:
		store.equip_item(_selected_item_id)
		show_notification("Equipped %s" % str(sel.get("name", "")), 1.6)
	_refresh_inventory_ui()
	_refresh_status_panel()


func _toggle_status_panel() -> void:
	if _status_panel == null:
		return
	if _drawer_panel != null:
		_drawer_panel.visible = false
	_status_panel.visible = not _status_panel.visible
	if _status_panel.visible:
		_refresh_status_panel()


func _refresh_status_panel() -> void:
	if _status_body_label == null:
		return
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	var p: Dictionary = store.get_active_profile() if store != null else {}
	var stats: Dictionary = store.get_total_stats(p) if store != null else {"hp": 100, "mp": 100, "atk": 16, "def": 8, "crit": 10, "bonus_hp": 0, "bonus_atk": 0, "bonus_def": 0, "bonus_crit": 0}
	var cur_hp: float = _player_target_hp
	_status_body_label.text = (
		"Hero: %s\n"
		+ "Archetype: %s  |  Level: %d\n"
		+ "EXP: %.0f / %.0f\n\n"
		+ "HP: %.0f / %d  (Gear +%d)\n"
		+ "MP: %.0f / %d\n"
		+ "Attack: %d  (Gear +%d)\n"
		+ "Defense: %d  (Gear +%d)\n"
		+ "Crit Chance: %d%%  (Gear +%d%%)"
	) % [
		str(p.get("name", _player.get_active_hero_name() if _player != null else "Kaelen")),
		str(p.get("archetype", "Warden")),
		int(p.get("level", _player_level)),
		_player_exp,
		_player_exp_max,
		cur_hp,
		int(stats.get("hp", 100)),
		int(stats.get("bonus_hp", 0)),
		_player_mp,
		int(stats.get("mp", 100)),
		int(stats.get("atk", 16)),
		int(stats.get("bonus_atk", 0)),
		int(stats.get("def", 8)),
		int(stats.get("bonus_def", 0)),
		int(stats.get("crit", 10)),
		int(stats.get("bonus_crit", 0)),
	]


func show_notification(msg: String, duration: float = 2.2) -> void:
	if _notif_label == null:
		return
	_notif_label.text = msg
	_notif_label.visible = true
	_notif_timer = duration


func show_discovery_banner(title: String, subtitle: String = "", accent_color: Color = Color("#f6dc90"), duration: float = 3.6) -> void:
	if _discovery_panel == null or _discovery_title == null or _discovery_sub == null:
		return
	_discovery_title.text = title
	_discovery_title.add_theme_color_override("font_color", accent_color)
	_discovery_sub.text = subtitle
	_discovery_sub.visible = not subtitle.is_empty()
	_discovery_panel.modulate.a = 1.0
	_discovery_panel.visible = true
	_discovery_timer = duration


func show_dialogue_panel(speaker: String, body_text: String, choices: Array, on_choice: Callable) -> void:
	if _dialogue_panel == null or _dialogue_speaker_lbl == null or _dialogue_body_lbl == null or _dialogue_choices_box == null:
		return
	_dialogue_speaker_lbl.text = speaker
	_dialogue_body_lbl.text = body_text
	for c in _dialogue_choices_box.get_children():
		c.queue_free()
	for ch in choices:
		if not (ch is Dictionary):
			continue
		var cd: Dictionary = ch as Dictionary
		var cid: String = str(cd.get("id", "close"))
		var btn := _make_pill_button(str(cd.get("label", "Continue")))
		btn.pressed.connect(func() -> void:
			_dialogue_panel.visible = false
			if on_choice.is_valid():
				on_choice.call(cid)
		)
		_dialogue_choices_box.add_child(btn)
	_dialogue_panel.visible = true


func hide_dialogue_panel() -> void:
	if _dialogue_panel != null:
		_dialogue_panel.visible = false


func _on_aether_energy_changed(cur: float, max_v: float) -> void:
	_player_mp = cur
	_player_mp_max = max_v
	if _player_mp_bar != null:
		_player_mp_bar.max_value = max_v
		_player_mp_bar.value = cur


func _on_ancient_power_selected(power_id: String, data: AncientPowerData) -> void:
	if _ancient_power_lbl == null or data == null:
		return
	var ap_ctrl: AncientPowersController = _player.get_ancient_powers_controller() if _player != null else null
	var lvl: int = ap_ctrl.get_power_level(power_id) if ap_ctrl != null else 1
	_ancient_power_lbl.text = "POWER: %s Lv.%d  [V] Next · [T] Cast" % [data.display_name.to_upper(), lvl]
	_ancient_power_lbl.add_theme_color_override("font_color", data.accent_color)


func _on_ancient_power_cd(power_id: String, remaining: float, _total: float) -> void:
	if _ancient_power_lbl == null or _player == null:
		return
	var ap_ctrl: AncientPowersController = _player.get_ancient_powers_controller()
	if ap_ctrl == null or ap_ctrl.get_selected_power_id() != power_id:
		return
	var data: AncientPowerData = ap_ctrl.get_power_data(power_id)
	if data == null:
		return
	if remaining > 0.05:
		_ancient_power_lbl.text = "POWER: %s (%.1fs)" % [data.display_name.to_upper(), remaining]
	else:
		_on_ancient_power_selected(power_id, data)


func _on_parry_succeeded(_attacker: Node) -> void:
	show_notification("PARRY! COUNTERATTACK READY!", 1.8)


func _on_perfect_dodge_triggered(_attacker: Node) -> void:
	show_notification("PERFECT DODGE! +15 STAMINA · COUNTER READY!", 1.8)


func _on_lock_on_changed(target: EnemyBase) -> void:
	if target != null and is_instance_valid(target):
		set_active_target(target)
		show_notification("LOCKED ON: %s" % target.enemy_name.to_upper(), 1.4)


func _update_minimap() -> void:
	if _minimap_canvas != null and _player != null and is_instance_valid(_player):
		_minimap_canvas.queue_redraw()


func _draw_live_minimap() -> void:
	if _minimap_canvas == null or _player == null or not is_instance_valid(_player):
		return
	var sz: Vector2 = _minimap_canvas.size
	var center: Vector2 = sz * 0.5
	var px: float = _player.global_position.x
	var pz: float = _player.global_position.z
	var atlas_side: float = 160.0 * _minimap_zoom
	var px_per_m: float = atlas_side / 96.0
	var rot_ang: float = 0.0
	if _minimap_rotate_with_camera:
		var cam_pivot: Node3D = _player.get_node_or_null("CameraPivot") as Node3D
		if cam_pivot != null:
			rot_ang = -cam_pivot.rotation.y

	_minimap_canvas.draw_set_transform(center, rot_ang, Vector2.ONE)
	if _minimap_atlas_tex != null:
		var offset: Vector2 = Vector2(-(px + 48.0) * px_per_m, -(pz + 48.0) * px_per_m)
		_minimap_canvas.draw_texture_rect(_minimap_atlas_tex, Rect2(offset, Vector2(atlas_side, atlas_side)), false)

	# Nearby Waystones, Discovered Landmarks, Custom Markers & Tracked Destination
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		var wp: Dictionary = store.ensure_world_progress(store.get_active_profile())
		var disc_locs: Array = wp.get("discovered_locations", []) as Array
		var unlocked_ws: Array = wp.get("unlocked_waystones", ["arrival_waystone"]) as Array
		for loc_id in CharacterProfileStore.VERDANT_LOCATIONS.keys():
			var lid: String = String(loc_id)
			var info: Dictionary = CharacterProfileStore.VERDANT_LOCATIONS[lid] as Dictionary
			var lpos: Vector2 = info.get("pos", Vector2.ZERO) as Vector2
			var rel: Vector2 = (lpos - Vector2(px, pz)) * px_per_m
			if rel.length() >= sz.x * 0.65:
				continue
			if info.has("waystone_id") and unlocked_ws.has(str(info.get("waystone_id", ""))) and _minimap_waystone_tex != null:
				_minimap_canvas.draw_texture_rect(_minimap_waystone_tex, Rect2(rel - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), false)
			elif disc_locs.has(lid):
				_minimap_canvas.draw_circle(rel, 3.0, Color("#7ae8dc"))

		for cm in store.get_custom_markers():
			if cm is Dictionary:
				var cmd: Dictionary = cm as Dictionary
				var cpos := Vector2(float(cmd.get("x", 0.0)), float(cmd.get("z", 0.0)))
				var crel: Vector2 = (cpos - Vector2(px, pz)) * px_per_m
				if crel.length() < sz.x * 0.65:
					_minimap_canvas.draw_circle(crel, 3.6, Color("#ff9f43"))

		var qt: Dictionary = store.get_tracked_quest_target()
		if not qt.is_empty() and _minimap_quest_tex != null:
			var qrel: Vector2 = ((qt.get("pos", Vector2.ZERO) as Vector2) - Vector2(px, pz)) * px_per_m
			var qclamped: Vector2 = qrel.limit_length(sz.x * 0.42)
			_minimap_canvas.draw_texture_rect(_minimap_quest_tex, Rect2(qclamped - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), false)

		var td: Dictionary = store.get_tracked_destination()
		if not td.is_empty() and td.has("x") and td.has("z"):
			var trel: Vector2 = (Vector2(float(td["x"]), float(td["z"])) - Vector2(px, pz)) * px_per_m
			var tclamped: Vector2 = trel.limit_length(sz.x * 0.44)
			_minimap_canvas.draw_circle(tclamped, 4.2, Color("#3ce896"))
			_minimap_canvas.draw_arc(tclamped, 5.8, 0.0, TAU, 14, Color("#ffffff"), 1.2)

	# Live Enemy marker
	if _enemy != null and is_instance_valid(_enemy) and not _enemy.is_defeated():
		var erel: Vector2 = Vector2(_enemy.global_position.x - px, _enemy.global_position.z - pz) * px_per_m
		if erel.length() < sz.x * 0.55:
			if _minimap_boss_tex != null:
				_minimap_canvas.draw_texture_rect(_minimap_boss_tex, Rect2(erel - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), false)
			else:
				_minimap_canvas.draw_circle(erel, 3.5, HP_CRIMSON)

	# Center Player direction marker
	_minimap_canvas.draw_set_transform(center, 0.0, Vector2.ONE)
	if _minimap_player_tex != null:
		_minimap_canvas.draw_texture_rect(_minimap_player_tex, Rect2(Vector2(-7.0, -7.0), Vector2(14.0, 14.0)), false)
	else:
		_minimap_canvas.draw_circle(Vector2.ZERO, 4.0, HP_GREEN)


func _on_ability_cast_started(ability: AbilityDefinition) -> void:
	if ability == null:
		return
	_player_mp = maxf(_player_mp - 18.0, 0.0)
	if _player_mp_bar != null:
		_player_mp_bar.value = _player_mp
	show_notification("%s!" % ability.display_name.to_upper(), 1.2)


func _build_ability_bar() -> void:
	_slot_empty_tex = load(HUD_ART_DIR + "inventory_slot_empty.png") as Texture2D
	_slot_selected_tex = load(HUD_ART_DIR + "inventory_slot_selected.png") as Texture2D
	var cd_radial_tex: Texture2D = load(HUD_ART_DIR + "cooldown_radial.png") as Texture2D

	_ability_row = HBoxContainer.new()
	_ability_row.name = "AbilityBar"
	_ability_row.anchor_left = 0.5
	_ability_row.anchor_right = 0.5
	_ability_row.anchor_top = 1.0
	_ability_row.anchor_bottom = 1.0
	_ability_row.offset_left = -126.0
	_ability_row.offset_right = 126.0
	_ability_row.offset_top = -94.0
	_ability_row.offset_bottom = -28.0
	_ability_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_ability_row.add_theme_constant_override("separation", 10)
	_ability_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ability_row)

	var defs: Array = [
		[&"ember_bolt", "skill_ember.svg", "1", Color(1.22, 1.04, 0.86)],
		[&"frost_pulse", "skill_frost.svg", "2", Color(0.86, 1.18, 1.28)],
		[&"aegis_ward", "skill_aegis.svg", "3", Color(1.24, 1.18, 0.90)],
	]
	for entry in defs:
		var aid: StringName = entry[0] as StringName
		var icon_file: String = String(entry[1])
		var key_txt: String = String(entry[2])
		var press_tint: Color = entry[3] as Color

		var slot := Control.new()
		slot.custom_minimum_size = Vector2(68.0, 68.0)
		_ability_row.add_child(slot)

		if _slot_empty_tex != null:
			var frame_rect := TextureRect.new()
			frame_rect.name = "SlotFrameArt_%s" % String(aid)
			frame_rect.texture = _slot_empty_tex
			frame_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			frame_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			frame_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
			frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(frame_rect)
			_ability_frames[aid] = frame_rect

		var btn := TextureButton.new()
		btn.name = "SkillBtn_%s" % String(aid)
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.focus_mode = Control.FOCUS_NONE
		btn.ignore_texture_size = true
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.pivot_offset = Vector2(34.0, 34.0)
		var skill_tex: Texture2D = load(SKILL_ART_DIR + icon_file) as Texture2D
		if skill_tex != null:
			btn.texture_normal = skill_tex
			btn.texture_pressed = skill_tex
			btn.texture_hover = skill_tex
		btn.button_down.connect(func() -> void:
			var tw: Tween = btn.create_tween()
			tw.tween_property(btn, "scale", Vector2(0.90, 0.90), 0.06)
			tw.parallel().tween_property(btn, "modulate", press_tint, 0.06)
			if _player != null and _player.get_ability_controller() != null:
				_player.get_ability_controller().try_cast(aid)
		)
		btn.button_up.connect(func() -> void:
			var tw: Tween = btn.create_tween()
			tw.tween_property(btn, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK)
			tw.parallel().tween_property(btn, "modulate", Color.WHITE, 0.10)
		)
		slot.add_child(btn)
		_ability_buttons[aid] = btn

		var key_badge := Label.new()
		key_badge.text = key_txt
		key_badge.position = Vector2(52.0, 48.0)
		key_badge.add_theme_font_size_override("font_size", 11)
		key_badge.add_theme_color_override("font_color", Color("#ffe6a0"))
		key_badge.add_theme_constant_override("outline_size", 3)
		key_badge.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
		key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(key_badge)

		var cd_overlay: Control
		if cd_radial_tex != null:
			var cd_rect := TextureRect.new()
			cd_rect.texture = cd_radial_tex
			cd_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			cd_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			cd_rect.modulate = Color(0.05, 0.08, 0.12, 0.72)
			cd_overlay = cd_rect
		else:
			var cr := ColorRect.new()
			cr.color = Color(0.0, 0.0, 0.0, 0.58)
			cd_overlay = cr
		cd_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_overlay.visible = false
		slot.add_child(cd_overlay)
		_ability_cd_fills[aid] = cd_overlay

		var cd_label := Label.new()
		cd_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_label.add_theme_font_size_override("font_size", 14)
		cd_label.add_theme_color_override("font_color", Color.WHITE)
		cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_label.visible = false
		slot.add_child(cd_label)
		_ability_cd_labels[aid] = cd_label


func _on_ability_cooldown_updated(ability_id: StringName, remaining: float, _duration: float) -> void:
	var overlay: Control = _ability_cd_fills.get(ability_id) as Control
	var lbl: Label = _ability_cd_labels.get(ability_id) as Label
	var active: bool = remaining > 0.05
	if overlay != null:
		overlay.visible = active
	if lbl != null:
		lbl.visible = active
		if active:
			lbl.text = "%.1f" % remaining


func _on_ward_state_changed(active: bool, _remaining: float) -> void:
	var btn: Control = _ability_buttons.get(&"aegis_ward") as Control
	if btn != null:
		btn.modulate = Color(1.20, 1.14, 0.88) if active else Color.WHITE
	var frame_rect: TextureRect = _ability_frames.get(&"aegis_ward") as TextureRect
	if frame_rect != null and _slot_empty_tex != null and _slot_selected_tex != null:
		frame_rect.texture = _slot_selected_tex if active else _slot_empty_tex


func _build_debug_overlay() -> void:
	_debug_panel = PanelContainer.new()
	_debug_panel.name = "DebugOverlayPanel"
	_debug_panel.anchor_left = 0.0
	_debug_panel.anchor_right = 0.0
	_debug_panel.offset_left = 16.0
	_debug_panel.offset_top = 82.0
	_debug_panel.offset_right = 410.0
	_debug_panel.visible = false
	_debug_panel.add_theme_stylebox_override("panel", _make_fantasy_panel_style(Color(0.55, 0.48, 0.34, 0.8), 8, 1))
	add_child(_debug_panel)

	_debug_label = Label.new()
	_debug_label.text = "[F2] Combat Debug"
	_debug_label.add_theme_font_size_override("font_size", 11)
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


func _refresh_hero_name(hero_name: String) -> void:
	if _player_name_label == null:
		return
	var store: CharacterProfileStore = get_node_or_null("/root/CharacterStore") as CharacterProfileStore
	if store != null:
		var p: Dictionary = store.get_active_profile()
		var custom_name: String = str(p.get("name", ""))
		if not custom_name.is_empty():
			_player_name_label.text = custom_name
			return
	_player_name_label.text = hero_name if not hero_name.is_empty() else "ELYNDRA"


func _on_player_stamina_changed(cur: float, max_val: float) -> void:
	if _player_stamina_bar != null:
		_player_stamina_bar.max_value = maxf(max_val, 1.0)
		_player_stamina_bar.value = clampf(cur, 0.0, max_val)


func _on_player_health_changed(current: float, maximum: float) -> void:
	_player_target_hp = current
	if _player_hp_bar != null:
		_player_hp_bar.max_value = maximum
		_player_hp_bar.value = current
	if _player_trail_bar != null:
		_player_trail_bar.max_value = maximum
	if _player_hp_fill != null and maximum > 0.0:
		var ratio: float = current / maximum
		if ratio <= 0.30:
			_player_hp_fill.bg_color = HP_CRIMSON
		elif ratio <= 0.60:
			_player_hp_fill.bg_color = HP_AMBER
		else:
			_player_hp_fill.bg_color = HP_GREEN
	if _player_hp_label != null:
		_player_hp_label.text = "%.0f / %.0f" % [current, maximum]
		if current <= 0.0:
			_player_hp_label.text = "DEFEATED"


func _on_enemy_health_changed(current: float, maximum: float) -> void:
	_enemy_target_hp = current
	if _enemy_hp_bar != null:
		_enemy_hp_bar.max_value = maximum
		_enemy_hp_bar.value = current
	if _enemy_trail_bar != null:
		_enemy_trail_bar.max_value = maximum


func _on_enemy_engaged_changed(is_engaged: bool) -> void:
	if _enemy_bar_panel != null and _enemy != null and not _enemy.is_defeated():
		_enemy_bar_panel.visible = is_engaged


func _on_enemy_defeated(_enemy_node: EnemyBase) -> void:
	if _enemy_bar_panel != null:
		_enemy_bar_panel.visible = false
	_scout_defeated_count += 1
	_player_exp += 40.0
	if _player_exp >= _player_exp_max:
		_player_exp -= _player_exp_max
		_player_level += 1
		if _player_level_label != null:
			_player_level_label.text = "Lv.%d" % _player_level
		show_notification("LEVEL UP! Lv.%d" % _player_level, 2.8)
	else:
		show_notification("FOREST SCOUT DEFEATED! +40 EXP", 2.4)
	if _player_exp_bar != null:
		_player_exp_bar.value = _player_exp
	if _quest_body_label != null:
		_quest_body_label.text = "• Defeat Forest Scout (1/1) ✓"
		_quest_body_label.add_theme_color_override("font_color", HP_GREEN)


func _on_dummy_hit(_actual: float, current: float, maximum: float) -> void:
	if _enemy != null and _enemy.is_engaged():
		return
	if _enemy_name_label != null and _dummy != null:
		_enemy_name_label.text = _dummy.dummy_name
	_enemy_target_hp = current
	if _enemy_hp_bar != null:
		_enemy_hp_bar.max_value = maximum
		_enemy_hp_bar.value = current
	if _enemy_trail_bar != null:
		_enemy_trail_bar.max_value = maximum
		if _enemy_trail_val < current:
			_enemy_trail_val = maximum
	if _enemy_bar_panel != null:
		_enemy_bar_panel.visible = true


func _on_dummy_defeated() -> void:
	if _enemy_name_label != null and _dummy != null and (_enemy == null or not _enemy.is_engaged()):
		_enemy_name_label.text = "%s (Defeated)" % _dummy.dummy_name
	_enemy_target_hp = 0.0
	if _enemy_hp_bar != null and (_enemy == null or not _enemy.is_engaged()):
		_enemy_hp_bar.value = 0.0


func _on_dummy_reset() -> void:
	if _enemy == null or not _enemy.is_engaged():
		if _enemy_bar_panel != null:
			_enemy_bar_panel.visible = false


func _build_lore_and_region_panels() -> void:
	# Dismissible Lore Reader Panel (centered upper-mid, safe from mobile controls)
	_lore_panel = PanelContainer.new()
	_lore_panel.name = "LoreReaderPanel"
	_lore_panel.anchor_left = 0.5
	_lore_panel.anchor_right = 0.5
	_lore_panel.anchor_top = 0.0
	_lore_panel.anchor_bottom = 0.0
	_lore_panel.offset_left = -220.0
	_lore_panel.offset_right = 220.0
	_lore_panel.offset_top = 92.0
	_lore_panel.offset_bottom = 290.0
	_lore_panel.visible = false
	var lore_style: StyleBoxFlat = _make_fantasy_panel_style(GOLD_BORDER, 10, 2)
	lore_style.bg_color = Color(0.06, 0.09, 0.12, 0.92)
	lore_style.content_margin_left = 18.0
	lore_style.content_margin_right = 18.0
	lore_style.content_margin_top = 14.0
	lore_style.content_margin_bottom = 14.0
	_lore_panel.add_theme_stylebox_override("panel", lore_style)
	add_child(_lore_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_lore_panel.add_child(vbox)

	_lore_title_label = Label.new()
	_lore_title_label.text = "Ancient Inscription"
	_lore_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lore_title_label.add_theme_font_size_override("font_size", 15)
	_lore_title_label.add_theme_color_override("font_color", Color("#f2d58b"))
	vbox.add_child(_lore_title_label)

	_lore_body_label = Label.new()
	_lore_body_label.text = ""
	_lore_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore_body_label.add_theme_font_size_override("font_size", 12)
	_lore_body_label.add_theme_color_override("font_color", Color(0.92, 0.91, 0.86))
	vbox.add_child(_lore_body_label)

	var close_btn := Button.new()
	close_btn.name = "LoreCloseButton"
	close_btn.text = "Close [ESC]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.custom_minimum_size = Vector2(116.0, 30.0)
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.add_theme_stylebox_override("normal", _make_fantasy_panel_style(GOLD_BORDER, 8, 1))
	close_btn.pressed.connect(hide_lore_panel)
	vbox.add_child(close_btn)

	# Subtle Region Title Banner (top-center, auto-fades out, safe on narrow phone screens)
	_region_banner_panel = PanelContainer.new()
	_region_banner_panel.name = "RegionBannerPanel"
	_region_banner_panel.anchor_left = 0.5
	_region_banner_panel.anchor_right = 0.5
	_region_banner_panel.anchor_top = 0.0
	_region_banner_panel.anchor_bottom = 0.0
	_region_banner_panel.offset_left = -132.0
	_region_banner_panel.offset_right = 132.0
	_region_banner_panel.offset_top = 14.0
	_region_banner_panel.offset_bottom = 60.0
	_region_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region_banner_panel.visible = false
	var banner_style: StyleBoxFlat = _make_fantasy_panel_style(GOLD_BORDER, 10, 1)
	banner_style.bg_color = Color(0.06, 0.09, 0.12, 0.72)
	_region_banner_panel.add_theme_stylebox_override("panel", banner_style)
	add_child(_region_banner_panel)

	var bvbox := VBoxContainer.new()
	bvbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bvbox.add_theme_constant_override("separation", 1)
	_region_banner_panel.add_child(bvbox)

	_region_title_label = Label.new()
	_region_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_region_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region_title_label.add_theme_font_size_override("font_size", 15)
	_region_title_label.add_theme_color_override("font_color", Color("#f4dc96"))
	bvbox.add_child(_region_title_label)

	_region_sub_label = Label.new()
	_region_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_region_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region_sub_label.add_theme_font_size_override("font_size", 10)
	_region_sub_label.add_theme_color_override("font_color", Color(0.84, 0.89, 0.86))
	bvbox.add_child(_region_sub_label)


func show_lore_panel(title: String, body: String) -> void:
	if _lore_panel == null:
		return
	_lore_title_label.text = title
	_lore_body_label.text = body
	_lore_panel.visible = true


func hide_lore_panel() -> void:
	if _lore_panel != null:
		_lore_panel.visible = false


func is_lore_panel_open() -> bool:
	return _lore_panel != null and _lore_panel.visible


func show_region_banner(region_name: String, subtitle: String = "") -> void:
	if _region_banner_panel == null:
		return
	_region_title_label.text = region_name
	_region_sub_label.text = subtitle
	_region_banner_panel.visible = true
	_region_banner_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw: Tween = create_tween()
	tw.tween_property(_region_banner_panel, "modulate:a", 1.0, 0.65)
	tw.tween_interval(2.6)
	tw.tween_property(_region_banner_panel, "modulate:a", 0.0, 0.85)
	tw.tween_callback(func() -> void:
		if _region_banner_panel != null:
			_region_banner_panel.visible = false
	)


func get_adventure_menu() -> AdventurePauseMenu:
	return _adventure_menu


func open_adventure_menu(tab_name: String = "Map") -> void:
	if _adventure_menu != null:
		_adventure_menu.open_tab(tab_name)


func set_quest_text(text: String) -> void:
	if _quest_body_label != null:
		_quest_body_label.text = text
