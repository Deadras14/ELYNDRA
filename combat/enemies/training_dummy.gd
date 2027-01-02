class_name TrainingDummy
extends StaticBody3D

signal dummy_hit(actual_damage: float, current_hp: float, max_hp: float)
signal dummy_defeated()
signal dummy_reset()

@export var dummy_name: String = "Training Dummy"
@export var max_health: float = 60.0
@export var auto_reset_delay: float = 3.0

var health: HealthComponent
var hurtbox: HurtboxComponent

var _visual_root: Node3D
var _body_mesh: MeshInstance3D
var _flash_material: StandardMaterial3D
var _flash_timer: float = 0.0
var _recoil_timer: float = 0.0
var _reset_timer: float = 0.0
var _is_defeated: bool = false


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("training_dummies")

	_build_collision()
	_build_visuals()
	_build_combat_components()


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	col.name = "BodyCollision"
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.36
	cyl.height = 1.85
	col.shape = cyl
	col.position = Vector3(0.0, 0.925, 0.0)
	add_child(col)


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.46, 0.32, 0.18)
	wood_mat.roughness = 0.85
	wood_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON

	var target_mat := StandardMaterial3D.new()
	target_mat.albedo_color = Color(0.78, 0.68, 0.50)
	target_mat.roughness = 0.88
	target_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON

	_flash_material = StandardMaterial3D.new()
	_flash_material.albedo_color = Color(1.0, 0.92, 0.78)
	_flash_material.emission_enabled = true
	_flash_material.emission = Color(1.0, 0.82, 0.55)
	_flash_material.emission_energy_multiplier = 1.3
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Post
	var post := MeshInstance3D.new()
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.11
	post_mesh.bottom_radius = 0.15
	post_mesh.height = 1.70
	post_mesh.material = wood_mat
	post.mesh = post_mesh
	post.position = Vector3(0.0, 0.85, 0.0)
	_visual_root.add_child(post)

	# Torso target barrel
	_body_mesh = MeshInstance3D.new()
	var torso_mesh := CylinderMesh.new()
	torso_mesh.top_radius = 0.30
	torso_mesh.bottom_radius = 0.28
	torso_mesh.height = 0.78
	torso_mesh.material = target_mat
	_body_mesh.mesh = torso_mesh
	_body_mesh.position = Vector3(0.0, 1.15, 0.0)
	_visual_root.add_child(_body_mesh)

	# Crossbar arms
	var bar := MeshInstance3D.new()
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(1.15, 0.12, 0.12)
	bar_mesh.material = wood_mat
	bar.mesh = bar_mesh
	bar.position = Vector3(0.0, 1.30, 0.0)
	_visual_root.add_child(bar)


func _build_combat_components() -> void:
	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_health = max_health
	add_child(health)
	health.died.connect(_on_died)

	hurtbox = HurtboxComponent.new()
	hurtbox.name = "HurtboxComponent"
	hurtbox.team = "enemy"
	hurtbox.owner_node = self
	hurtbox.health_component = health
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.44
	cap.height = 1.85
	col.shape = cap
	col.position = Vector3(0.0, 0.925, 0.0)
	hurtbox.add_child(col)
	hurtbox.hit_received.connect(_on_hit_received)
	add_child(hurtbox)


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(_flash_timer - delta, 0.0)
		if _flash_timer <= 0.0 and _body_mesh != null:
			_body_mesh.material_overlay = null

	if _recoil_timer > 0.0:
		_recoil_timer = maxf(_recoil_timer - delta, 0.0)
		var tilt: float = sin((_recoil_timer / 0.22) * PI) * 0.22
		if _visual_root != null and not _is_defeated:
			_visual_root.rotation.x = tilt
	elif _visual_root != null and not _is_defeated:
		_visual_root.rotation.x = 0.0

	if _is_defeated and auto_reset_delay > 0.0:
		_reset_timer = maxf(_reset_timer - delta, 0.0)
		if _reset_timer <= 0.0:
			reset_dummy()


func is_defeated() -> bool:
	return _is_defeated


func set_debug_visible(enabled: bool) -> void:
	if hurtbox != null:
		hurtbox.set_debug_visible(enabled)


func reset_dummy() -> void:
	_is_defeated = false
	_flash_timer = 0.0
	_recoil_timer = 0.0
	_reset_timer = 0.0
	if _body_mesh != null:
		_body_mesh.material_overlay = null
	if _visual_root != null:
		_visual_root.rotation = Vector3.ZERO
	if health != null:
		health.reset()
	if hurtbox != null:
		hurtbox.monitorable = true
	dummy_reset.emit()


func _on_hit_received(_info: DamageInfo, actual_damage: float) -> void:
	if _is_defeated:
		return
	_flash_timer = 0.12
	_recoil_timer = 0.22
	if _body_mesh != null:
		_body_mesh.material_overlay = _flash_material
	dummy_hit.emit(actual_damage, health.current_health, health.max_health)


func _on_died() -> void:
	_is_defeated = true
	_flash_timer = 0.0
	_reset_timer = auto_reset_delay
	if _body_mesh != null:
		_body_mesh.material_overlay = null
	if _visual_root != null:
		_visual_root.rotation.x = -1.25
	if hurtbox != null:
		hurtbox.set_deferred("monitorable", false)
	dummy_defeated.emit()


func _exit_tree() -> void:
	if _body_mesh != null:
		_body_mesh.material_overlay = null
