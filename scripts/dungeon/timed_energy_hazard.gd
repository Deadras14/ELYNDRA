class_name TimedEnergyHazard
extends Node3D

## Fair, readable timed ancient energy floor panel hazard.
## Cycles: SAFE (1.8s) -> TELEGRAPH amber pulse (1.1s) -> ACTIVE crimson surge (0.9s).
## Deals damage strictly through the player's existing HurtboxComponent (respects dodge i-frames & Aegis Ward).

signal hazard_hit_player(damage: float)

enum Phase { SAFE, TELEGRAPH, ACTIVE }

@export var panel_size: Vector2 = Vector2(3.6, 3.2)
@export var safe_duration: float = 1.8
@export var telegraph_duration: float = 1.1
@export var active_duration: float = 0.9
@export var phase_offset: float = 0.0
@export var hazard_damage: float = 15.0

var current_phase: Phase = Phase.SAFE
var _clock: float = 0.0
var _hit_cooldown: float = 0.0
var _panel_mat: StandardMaterial3D
var _area: Area3D
var _player_inside: PlayerController = null


func _ready() -> void:
	_clock = phase_offset
	_build_panel()
	_update_phase_visuals()


func _build_panel() -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(panel_size.x, 0.12, panel_size.y)
	mi.mesh = box
	_panel_mat = StandardMaterial3D.new()
	_panel_mat.albedo_color = Color(0.24, 0.30, 0.34)
	_panel_mat.emission_enabled = true
	_panel_mat.emission = Color(0.18, 0.42, 0.46)
	_panel_mat.emission_energy_multiplier = 0.35
	_panel_mat.roughness = 0.65
	mi.material_override = _panel_mat
	mi.position = Vector3(0.0, 0.06, 0.0)
	add_child(mi)

	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 1
	_area.monitoring = true
	_area.monitorable = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(panel_size.x * 0.92, 1.2, panel_size.y * 0.92)
	col.shape = shape
	col.position = Vector3(0.0, 0.65, 0.0)
	_area.add_child(col)
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	add_child(_area)


func reset_cycle() -> void:
	_clock = phase_offset
	_hit_cooldown = 0.0
	current_phase = Phase.SAFE
	_update_phase_visuals()


func force_active_for_test() -> void:
	_clock = safe_duration + telegraph_duration + 0.05
	current_phase = Phase.ACTIVE
	_hit_cooldown = 0.0
	_update_phase_visuals()


func _physics_process(delta: float) -> void:
	if _hit_cooldown > 0.0:
		_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)

	var total: float = safe_duration + telegraph_duration + active_duration
	_clock = fposmod(_clock + delta, maxf(total, 0.1))
	var next_phase: Phase = Phase.SAFE
	if _clock >= safe_duration + telegraph_duration:
		next_phase = Phase.ACTIVE
	elif _clock >= safe_duration:
		next_phase = Phase.TELEGRAPH

	if next_phase != current_phase:
		current_phase = next_phase
		_update_phase_visuals()

	if current_phase == Phase.ACTIVE and _player_inside != null and is_instance_valid(_player_inside) and _hit_cooldown <= 0.0:
		_apply_hazard_damage(_player_inside)


func _apply_hazard_damage(player: PlayerController) -> void:
	var combat: PlayerCombatController = player.get_combat_controller()
	if combat == null or combat.hurtbox == null:
		return
	var info: DamageInfo = DamageInfo.create(hazard_damage, &"hollowlight_hazard", self, &"arcane_surge", Vector3(0.0, 1.5, 2.5))
	var actual: float = combat.hurtbox.receive_hit(info)
	if actual > 0.0:
		_hit_cooldown = 0.85
		hazard_hit_player.emit(actual)


func _update_phase_visuals() -> void:
	if _panel_mat == null:
		return
	match current_phase:
		Phase.SAFE:
			_panel_mat.albedo_color = Color(0.24, 0.30, 0.34)
			_panel_mat.emission = Color(0.18, 0.42, 0.46)
			_panel_mat.emission_energy_multiplier = 0.30
		Phase.TELEGRAPH:
			_panel_mat.albedo_color = Color(0.86, 0.62, 0.20)
			_panel_mat.emission = Color("#f5b041")
			_panel_mat.emission_energy_multiplier = 1.65
		Phase.ACTIVE:
			_panel_mat.albedo_color = Color(0.95, 0.26, 0.22)
			_panel_mat.emission = Color("#ff4238")
			_panel_mat.emission_energy_multiplier = 3.2


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		_player_inside = body as PlayerController


func _on_body_exited(body: Node3D) -> void:
	if body == _player_inside:
		_player_inside = null
