class_name AetherwingMantle
extends Node3D

## Original ELYNDRA 3D Gliding Device (Blender 5.3.1 AETHERWING_MANTLE.glb, 448 tris).
## Features smooth wing unfold/fold, aerodynamic banking, Shift-boost flare,
## and mobile-safe luminous wingtip wind/magic particle trails.

const MODEL_PATH := "res://assets/equipment/aetherwing_mantle/AETHERWING_MANTLE.glb"

var _model_root: Node3D
var _wing_left: Node3D
var _wing_right: Node3D
var _glide_light: OmniLight3D
var _trail_left: GPUParticles3D
var _trail_right: GPUParticles3D
var _deployed: bool = false
var _deploy_amount: float = 0.0
var _flight_time: float = 0.0
var _bank_angle: float = 0.0
var _is_boosting: bool = false


func _ready() -> void:
	_build_visual()
	visible = false
	scale = Vector3.ONE * 0.01


func _build_visual() -> void:
	var packed: PackedScene = load(MODEL_PATH) as PackedScene
	if packed == null:
		push_warning("AetherwingMantle: failed to load %s" % MODEL_PATH)
		return
	_model_root = packed.instantiate() as Node3D
	_model_root.name = "AetherwingModel"
	add_child(_model_root)
	_disable_collision_descendants(_model_root)

	_wing_left = _find_node_by_name(_model_root, "WingLeft") as Node3D
	_wing_right = _find_node_by_name(_model_root, "WingRight") as Node3D

	_glide_light = OmniLight3D.new()
	_glide_light.name = "AetherwingGlow"
	_glide_light.light_color = Color("#46ece0")
	_glide_light.light_energy = 0.0
	_glide_light.omni_range = 3.6
	_glide_light.position = Vector3(0.0, 0.12, -0.18)
	add_child(_glide_light)

	_trail_left = _make_wingtip_trail("WingTrailLeft")
	_trail_right = _make_wingtip_trail("WingTrailRight")
	if _wing_left != null:
		_trail_left.position = Vector3(-1.42, 0.05, 0.32)
		_wing_left.add_child(_trail_left)
	if _wing_right != null:
		_trail_right.position = Vector3(1.42, 0.05, 0.32)
		_wing_right.add_child(_trail_right)


func _make_wingtip_trail(node_name: String) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.amount = 14 if OS.has_feature("mobile") else 22
	p.lifetime = 0.45
	p.emitting = false
	p.local_coords = false

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 0.05, -1.0)
	pmat.spread = 12.0
	pmat.initial_velocity_min = 0.6
	pmat.initial_velocity_max = 1.4
	pmat.gravity = Vector3(0.0, 0.15, 0.0)
	pmat.scale_min = 0.04
	pmat.scale_max = 0.10
	pmat.color = Color(0.42, 0.96, 0.90, 0.78)
	p.process_material = pmat

	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	mesh.radial_segments = 6
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.98, 0.92, 0.75)
	mat.emission_enabled = true
	mat.emission = Color("#46ece0")
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	p.draw_pass_1 = mesh
	return p


func set_deployed(active: bool, immediate: bool = false) -> void:
	_deployed = active
	if active:
		visible = true
	if immediate:
		_deploy_amount = 1.0 if active else 0.0
		_apply_deploy_pose()
		visible = active
	_update_trails()


func set_flight_state(bank_angle: float, is_boosting: bool) -> void:
	_bank_angle = bank_angle
	_is_boosting = is_boosting
	_update_trails()


func is_deployed() -> bool:
	return _deployed


func _update_trails() -> void:
	var emit_now: bool = _deployed and _deploy_amount > 0.45
	if _trail_left != null:
		_trail_left.emitting = emit_now
		_trail_left.speed_scale = 1.65 if _is_boosting else 1.0
	if _trail_right != null:
		_trail_right.emitting = emit_now
		_trail_right.speed_scale = 1.65 if _is_boosting else 1.0


func _process(delta: float) -> void:
	var target: float = 1.0 if _deployed else 0.0
	if is_equal_approx(_deploy_amount, target) and not _deployed:
		if visible:
			visible = false
		return

	var rate: float = 9.0 if _deployed else 11.0
	_deploy_amount = move_toward(_deploy_amount, target, rate * delta)
	if _deploy_amount > 0.01:
		_flight_time += delta
	_apply_deploy_pose()
	_update_trails()

	if not _deployed and _deploy_amount <= 0.02:
		visible = false


func _apply_deploy_pose() -> void:
	var eased: float = smoothstep(0.0, 1.0, _deploy_amount)
	var s: float = lerpf(0.05, 1.0, eased)
	scale = Vector3(s, s, s)
	var freq: float = 11.0 if _is_boosting else 7.2
	var flutter: float = sin(_flight_time * freq) * (0.075 if _is_boosting else 0.050) * eased
	var fold_yaw: float = lerpf(1.15, 0.12 if _is_boosting else 0.0, eased)
	if _wing_left != null:
		_wing_left.rotation = Vector3(0.0, fold_yaw, flutter + _bank_angle * 0.25)
	if _wing_right != null:
		_wing_right.rotation = Vector3(0.0, -fold_yaw, -flutter + _bank_angle * 0.25)
	if _glide_light != null:
		_glide_light.light_energy = (1.25 if _is_boosting else 0.85) * eased


func _find_node_by_name(node: Node, target_name: String) -> Node:
	if node.name == target_name:
		return node
	for c in node.get_children():
		var found: Node = _find_node_by_name(c, target_name)
		if found != null:
			return found
	return null


func _disable_collision_descendants(node: Node) -> void:
	if node is CollisionObject3D:
		var col_obj: CollisionObject3D = node as CollisionObject3D
		col_obj.collision_layer = 0
		col_obj.collision_mask = 0
	for c in node.get_children():
		_disable_collision_descendants(c)
