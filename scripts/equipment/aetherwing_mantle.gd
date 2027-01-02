class_name AetherwingMantle
extends Node3D

## Original ELYNDRA gliding device (Blender 5.3.1 AETHERWING_MANTLE.glb).
## Attaches cleanly to the protagonist's UpperChest bone via BoneAttachment3D,
## unfolds smoothly on glide deployment, flutters gently in flight, and folds/hides cleanly.

const MODEL_PATH := "res://assets/equipment/aetherwing_mantle/AETHERWING_MANTLE.glb"

var _model_root: Node3D
var _wing_left: Node3D
var _wing_right: Node3D
var _glide_light: OmniLight3D
var _deployed: bool = false
var _deploy_amount: float = 0.0
var _flight_time: float = 0.0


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
	_glide_light.omni_range = 3.2
	_glide_light.position = Vector3(0.0, 0.12, -0.18)
	add_child(_glide_light)


func set_deployed(active: bool, immediate: bool = false) -> void:
	_deployed = active
	if active:
		visible = true
	if immediate:
		_deploy_amount = 1.0 if active else 0.0
		_apply_deploy_pose(0.0)
		visible = active


func is_deployed() -> bool:
	return _deployed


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
	_apply_deploy_pose(delta)

	if not _deployed and _deploy_amount <= 0.02:
		visible = false


func _apply_deploy_pose(_delta: float) -> void:
	var eased: float = smoothstep(0.0, 1.0, _deploy_amount)
	var s: float = lerpf(0.05, 1.0, eased)
	scale = Vector3(s, s, s)
	var flutter: float = sin(_flight_time * 7.5) * 0.055 * eased
	var fold_yaw: float = lerpf(1.15, 0.0, eased)
	if _wing_left != null:
		_wing_left.rotation = Vector3(0.0, fold_yaw, flutter)
	if _wing_right != null:
		_wing_right.rotation = Vector3(0.0, -fold_yaw, -flutter)
	if _glide_light != null:
		_glide_light.light_energy = 0.85 * eased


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
