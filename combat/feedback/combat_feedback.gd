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

var _camera: Camera3D = null
var _base_cam_pos: Vector3 = Vector3.ZERO
var _noise: FastNoiseLite
var _noise_time: float = 0.0
var _trauma: float = 0.0
var _hit_stop_busy: bool = false
var _active_puffs: int = 0
var _puff_mesh: SphereMesh
var _puff_mat: StandardMaterial3D


func _ready() -> void:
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


func bind_camera(cam: Camera3D) -> void:
	_camera = cam
	if _camera != null:
		_base_cam_pos = _camera.position


func bind_player(player: PlayerController) -> void:
	if player == null:
		return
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
		_camera.position = _base_cam_pos
		return
	_noise_time += delta * 24.0
	var shake: float = _trauma * _trauma
	var ox: float = _noise.get_noise_2d(_noise_time, 0.0) * shake_max_offset * shake
	var oy: float = _noise.get_noise_2d(0.0, _noise_time) * shake_max_offset * shake
	_camera.position = _base_cam_pos + Vector3(ox, oy, 0.0)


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
		_camera.position = _base_cam_pos


func _on_player_attack_started(attack_id: String, _combo_step: int) -> void:
	sfx_swing.emit(attack_id)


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
	else:
		trigger_hit_stop(light_hit_stop_duration)
		add_trauma(light_shake_trauma)
		sfx_hit_light.emit(pos)
	spawn_impact_puff(pos)


func _on_player_block_changed(blocking: bool) -> void:
	if blocking:
		sfx_block.emit(Vector3.ZERO)


func _on_player_combat_state_changed(state_name: String) -> void:
	if state_name == "DODGING":
		sfx_dodge.emit()


func _on_player_damaged(info: DamageInfo) -> void:
	var pos: Vector3 = Vector3.ZERO
	if info != null and info.source is Node3D:
		pos = (info.source as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
	add_trauma(light_shake_trauma)
	sfx_hurt.emit(pos)


func _on_enemy_defeated(enemy: EnemyBase) -> void:
	if enemy == null:
		return
	sfx_enemy_defeated.emit(enemy.enemy_name, enemy.global_position)
