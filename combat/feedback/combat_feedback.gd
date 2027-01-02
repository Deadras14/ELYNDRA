class_name CombatFeedback
extends Node

## Lightweight, mobile-safe combat feedback:
## - Hit-stop (freeze frame) with ignore_time_scale timer + _busy guard
## - Trauma-based 3D camera shake (FastNoiseLite, squared trauma, accessibility toggle)
## - Brief self-cleaning impact puff (bounded pool / single-shot Tween)
## - Clean audio event signals ready for future SFX assets

signal sfx_swing(attack_id: String)
signal sfx_hit_light(position: Vector3)
signal sfx_hit_heavy(position: Vector3)
signal sfx_block(position: Vector3)
signal sfx_dodge()
signal sfx_hurt(position: Vector3)
signal sfx_enemy_defeated(enemy_name: String, position: Vector3)

@export var hit_stop_enabled: bool = true
@export var light_hit_stop_duration: float = 0.04
@export var heavy_hit_stop_duration: float = 0.08
@export var hit_stop_time_scale: float = 0.05

@export var camera_shake_enabled: bool = true
@export var shake_decay: float = 2.6
@export var shake_max_offset: float = 0.14
@export var light_shake_trauma: float = 0.25
@export var heavy_shake_trauma: float = 0.50

const MAX_ACTIVE_PUFFS: int = 6
const MAX_DAMAGE_NUMBERS: int = 10
const SLASH_VFX_SCENE: PackedScene = preload("res://assets/vfx/slash_hit_lite/scenes/SlashLiteVfx.tscn")
const IMPACT_VFX_SCENE: PackedScene = preload("res://assets/vfx/slash_hit_lite/scenes/ImpactLiteVfx.tscn")

var _player_ref: PlayerController = null
var _slash_scene: PackedScene = SLASH_VFX_SCENE
var _impact_scene: PackedScene = IMPACT_VFX_SCENE
var _camera: Camera3D = null
var _noise: FastNoiseLite
var _noise_time: float = 0.0
var _trauma: float = 0.0
var _hit_stop_busy: bool = false
var _active_puffs: int = 0
var _active_dmg_numbers: int = 0
var _puff_mesh: SphereMesh
var _puff_mat: StandardMaterial3D
var _vfx_hub: ElyndraVFXHub


func _ready() -> void:
	_vfx_hub = ElyndraVFXHub.new()
	_vfx_hub.name = "ElyndraVFXHub"
	add_child(_vfx_hub)

	_noise = FastNoiseLite.new()
	_noise.seed = 404
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.8

	_puff_mesh = SphereMesh.new()
	_puff_mesh.radius = 0.14
	_puff_mesh.height = 0.28
	_puff_mesh.radial_segments = 8
	_puff_mesh.rings = 4

	_puff_mat = StandardMaterial3D.new()
	_puff_mat.albedo_color = Color(1.0, 0.90, 0.65, 0.85)
	_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func get_vfx_hub() -> ElyndraVFXHub:
	return _vfx_hub


func bind_camera(cam: Camera3D) -> void:
	_camera = cam
	if _camera != null:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


func bind_player(player: PlayerController) -> void:
	if player == null:
		return
	_player_ref = player
	var cam: Camera3D = player.get_node_or_null("CameraPivot/SpringArm3D/PlayerCamera") as Camera3D
	if cam != null:
		bind_camera(cam)
	var combat: PlayerCombatController = player.get_combat_controller()
	if combat == null:
		return
	if not combat.attack_started.is_connected(_on_player_attack_started):
		combat.attack_started.connect(_on_player_attack_started)
	if not combat.hit_landed.is_connected(_on_player_hit_landed):
		combat.hit_landed.connect(_on_player_hit_landed)
	if not combat.block_changed.is_connected(_on_player_block_changed):
		combat.block_changed.connect(_on_player_block_changed)
	if not combat.combat_state_changed.is_connected(_on_player_combat_state_changed):
		combat.combat_state_changed.connect(_on_player_combat_state_changed)
	if combat.health != null and not combat.health.damaged.is_connected(_on_player_damaged):
		combat.health.damaged.connect(_on_player_damaged)
	var ab: PlayerAbilityController = player.get_ability_controller()
	if ab != null and not ab.ability_hit.is_connected(_on_ability_hit):
		ab.ability_hit.connect(_on_ability_hit)


func bind_enemy(enemy: EnemyBase) -> void:
	if enemy == null:
		return
	if not enemy.defeated.is_connected(_on_enemy_defeated):
		enemy.defeated.connect(_on_enemy_defeated)


func _process(delta: float) -> void:
	if _trauma <= 0.0:
		return
	_trauma = maxf(_trauma - shake_decay * delta, 0.0)
	if _camera == null or not is_instance_valid(_camera):
		return
	if not camera_shake_enabled or _trauma <= 0.0:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
		return
	_noise_time += delta * 24.0
	var shake: float = _trauma * _trauma
	var ox: float = _noise.get_noise_2d(_noise_time, 0.0) * shake_max_offset * shake
	var oy: float = _noise.get_noise_2d(0.0, _noise_time) * shake_max_offset * shake
	# Use Camera3D h_offset/v_offset so SpringArm3D's child position.z is NEVER overwritten to 0!
	_camera.h_offset = ox
	_camera.v_offset = oy


func trigger_hit_stop(duration: float) -> void:
	if not hit_stop_enabled or _hit_stop_busy or duration <= 0.0:
		return
	_hit_stop_busy = true
	Engine.time_scale = hit_stop_time_scale
	var timer: SceneTreeTimer = get_tree().create_timer(duration, true, false, true)
	timer.timeout.connect(_end_hit_stop, CONNECT_ONE_SHOT)


func _end_hit_stop() -> void:
	Engine.time_scale = 1.0
	_hit_stop_busy = false


func add_trauma(amount: float) -> void:
	if not camera_shake_enabled:
		return
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func spawn_impact_puff(world_pos: Vector3) -> void:
	if _active_puffs >= MAX_ACTIVE_PUFFS:
		return
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	_active_puffs += 1
	var puff := MeshInstance3D.new()
	puff.mesh = _puff_mesh
	puff.material_override = _puff_mat
	puff.position = world_pos
	puff.scale = Vector3.ONE * 0.4
	parent_node.add_child(puff)

	var tween: Tween = puff.create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_property(puff, "scale", Vector3.ONE * 1.6, 0.16)
	tween.finished.connect(func() -> void:
		_active_puffs = maxi(_active_puffs - 1, 0)
		if is_instance_valid(puff):
			puff.queue_free()
	)


func _exit_tree() -> void:
	if _hit_stop_busy or Engine.time_scale != 1.0:
		Engine.time_scale = 1.0
		_hit_stop_busy = false
	if _camera != null and is_instance_valid(_camera):
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


func _on_player_attack_started(attack_id: String, combo_step: int) -> void:
	sfx_swing.emit(attack_id)
	if _player_ref != null and is_instance_valid(_player_ref):
		var visual: Node3D = _player_ref.get_node_or_null("VisualRoot") as Node3D
		if visual != null and _vfx_hub != null and get_parent() != null:
			var fwd: Vector3 = visual.global_basis.z.normalized()
			var slash_pos: Vector3 = _player_ref.global_position + Vector3(0.0, 1.05, 0.0) + fwd * 0.55
			var slash_tint: Color = Color(1.0, 0.78, 0.34) if attack_id == "heavy_1" else Color(0.74, 0.96, 1.0)
			_vfx_hub.spawn_kroma(ElyndraVFXHub.KROMA_SWORD_SLASH, get_parent(), slash_pos, 1.15 if attack_id == "heavy_1" else 0.85, slash_tint, visual.global_rotation.y)
		if _slash_scene != null and visual != null and _active_puffs < MAX_ACTIVE_PUFFS:
			var fx: Node3D = _slash_scene.instantiate() as Node3D
			if fx != null:
				fx.set("autoplay", false)
				fx.set("free_on_finish", true)
				fx.set("size", 1.85 if attack_id == "heavy_1" else 1.45)
				fx.set("mirror_flip", combo_step == 1)
				fx.set("yaw_deg", 180.0)
				visual.add_child(fx)
				fx.position = Vector3(0.0, 1.05, 0.35)
				if fx.has_method("play"):
					fx.call("play")


func _on_player_hit_landed(target_owner: Node, info: DamageInfo, actual_damage: float) -> void:
	if actual_damage <= 0.0:
		return
	var pos: Vector3 = Vector3.ZERO
	if target_owner is Node3D:
		pos = (target_owner as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
	var is_heavy: bool = info != null and (info.category == StringName("heavy") or info.category == StringName("light_finisher"))
	if is_heavy:
		trigger_hit_stop(heavy_hit_stop_duration)
		add_trauma(heavy_shake_trauma)
		sfx_hit_heavy.emit(pos)
		if _vfx_hub != null and get_parent() != null:
			_vfx_hub.flash_hit(pos, target_owner, true)
			_vfx_hub.spawn_vefects_shockwave(get_parent(), pos - Vector3(0.0, 0.9, 0.0), 0.75)
	else:
		trigger_hit_stop(light_hit_stop_duration)
		add_trauma(light_shake_trauma)
		sfx_hit_light.emit(pos)
		if _vfx_hub != null:
			_vfx_hub.flash_hit(pos, target_owner, false)
	if _impact_scene != null and get_parent() != null:
		var hit_fx: Node3D = _impact_scene.instantiate() as Node3D
		if hit_fx != null:
			hit_fx.set("autoplay", false)
			hit_fx.set("free_on_finish", true)
			hit_fx.set("size", 1.25 if is_heavy else 0.90)
			get_parent().add_child(hit_fx)
			hit_fx.global_position = pos
			if hit_fx.has_method("play"):
				hit_fx.call("play")
	else:
		spawn_impact_puff(pos)

	var num_text: String = "%.0f!" % actual_damage if is_heavy else "%.0f" % actual_damage
	var num_col: Color = Color(1.0, 0.84, 0.24) if is_heavy else Color(1.0, 0.98, 0.92)
	spawn_damage_number(pos + Vector3(0.0, 0.55, 0.0), num_text, num_col, is_heavy)


func _on_ability_hit(ability_id: StringName, target: Node, actual_damage: float) -> void:
	if actual_damage <= 0.0 or not (target is Node3D):
		return
	var pos: Vector3 = (target as Node3D).global_position + Vector3(0.0, 1.45, 0.0)
	var col: Color = Color(1.0, 0.56, 0.18) if ability_id == &"ember_bolt" else Color(0.46, 0.90, 1.0)
	spawn_damage_number(pos, "%.0f" % actual_damage, col, false)
	if _vfx_hub != null and get_parent() != null:
		_vfx_hub.flash_hit(pos - Vector3(0.0, 0.4, 0.0), target, ability_id == &"frost_pulse")
		if ability_id == &"ember_bolt":
			_vfx_hub.spawn_kroma(ElyndraVFXHub.KROMA_EXPLOSION, get_parent(), pos - Vector3(0.0, 0.45, 0.0), 0.55, Color(1.0, 0.55, 0.18))
		elif ability_id == &"frost_pulse":
			_vfx_hub.spawn_kroma(ElyndraVFXHub.KROMA_ICE_SPIKE, get_parent(), (target as Node3D).global_position, 0.72, Color(0.55, 0.92, 1.0))


func spawn_damage_number(world_pos: Vector3, text_val: String, color: Color, is_crit: bool = false) -> void:
	if _active_dmg_numbers >= MAX_DAMAGE_NUMBERS or get_parent() == null:
		return
	_active_dmg_numbers += 1
	var lbl := Label3D.new()
	lbl.text = text_val
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 56 if is_crit else 42
	lbl.outline_size = 10
	lbl.modulate = color
	lbl.pixel_size = 0.0085
	get_parent().add_child(lbl)
	lbl.global_position = world_pos + Vector3(randf_range(-0.22, 0.22), 0.0, randf_range(-0.22, 0.22))

	var tw: Tween = lbl.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 0.95, 0.65).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.65).set_delay(0.18)
	tw.finished.connect(func() -> void:
		_active_dmg_numbers = maxi(_active_dmg_numbers - 1, 0)
		if is_instance_valid(lbl):
			lbl.queue_free()
	)


func _on_player_block_changed(blocking: bool) -> void:
	if blocking:
		sfx_block.emit(Vector3.ZERO)


func _on_player_combat_state_changed(state_name: String) -> void:
	if state_name == "DODGING":
		sfx_dodge.emit()


func _on_player_damaged(info: DamageInfo) -> void:
	var pos: Vector3 = Vector3.ZERO
	if _player_ref != null and is_instance_valid(_player_ref):
		pos = _player_ref.global_position + Vector3(0.0, 1.0, 0.0)
		if _vfx_hub != null:
			_vfx_hub.flash_hit(pos, _player_ref.get_node_or_null("VisualRoot"), true)
	elif info != null and info.source is Node3D:
		pos = (info.source as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
	add_trauma(light_shake_trauma)
	sfx_hurt.emit(pos)


func _on_enemy_defeated(enemy: EnemyBase) -> void:
	if enemy == null:
		return
	if _vfx_hub != null:
		_vfx_hub.trigger_death_dissolve(enemy, enemy.global_position + Vector3(0.0, 0.9, 0.0))
	sfx_enemy_defeated.emit(enemy.enemy_name, enemy.global_position)
