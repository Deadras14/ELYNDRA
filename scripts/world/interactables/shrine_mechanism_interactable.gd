class_name ShrineMechanismInteractable
extends InteractableProp

signal mechanism_activated()
signal sfx_shrine_activated()

var crystal_node: Node3D = null
var activation_light: OmniLight3D = null

var _is_activated: bool = false
var _time: float = 0.0
var _crystal_base_y: float = 1.92


func _ready() -> void:
	super._ready()
	prompt_text = "Activate Shrine Seal"
	description = "An ancient dormant seal carved with teal runes."


func bind_visuals(crystal: Node3D, light: OmniLight3D) -> void:
	crystal_node = crystal
	activation_light = light
	if crystal_node != null:
		_crystal_base_y = crystal_node.position.y


func is_activated() -> bool:
	return _is_activated


func _process(delta: float) -> void:
	_time += delta
	if crystal_node != null and is_instance_valid(crystal_node):
		var spin_speed: float = 2.4 if _is_activated else 0.55
		var lift: float = 0.32 if _is_activated else 0.0
		var bob_amp: float = 0.08 if _is_activated else 0.03
		crystal_node.rotate_y(spin_speed * delta)
		crystal_node.position.y = _crystal_base_y + lift + sin(_time * 2.4) * bob_amp


func get_interaction_prompt() -> String:
	return "Inspect Awakened Seal" if _is_activated else "Activate Shrine Seal"


func interact(player: Node) -> String:
	if _is_activated:
		var steady_msg: String = "The Shrine Seal hums with awakened emerald-teal light."
		activated.emit(player, steady_msg)
		return steady_msg

	_is_activated = true
	prompt_text = "Inspect Awakened Seal"

	if activation_light != null and is_instance_valid(activation_light):
		var tw: Tween = create_tween()
		tw.tween_property(activation_light, "light_energy", 4.2, 0.65).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(activation_light, "omni_range", 12.0, 0.65).set_ease(Tween.EASE_OUT)

	_spawn_activation_pulse()
	sfx_shrine_activated.emit()
	mechanism_activated.emit()

	var msg: String = "Shrine Seal Awakened — the Ancient Gate unseals!"
	activated.emit(player, msg)
	return msg


func _spawn_activation_pulse() -> void:
	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "ShrinePulseRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.96
	torus.rings = 16
	torus.ring_segments = 12
	ring_mi.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.95, 0.88, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.28, 0.92, 0.86)
	mat.emission_energy_multiplier = 2.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mi.material_override = mat
	ring_mi.position = Vector3(0.0, 0.45, 0.0)
	add_child(ring_mi)

	var tw: Tween = ring_mi.create_tween()
	tw.tween_property(ring_mi, "scale", Vector3(6.5, 1.0, 6.5), 0.75).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.75)
	tw.tween_callback(ring_mi.queue_free)
