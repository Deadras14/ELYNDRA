class_name ResonanceNodeInteractable
extends InteractableProp

## Puzzle One node: Ancient Resonance Pylon with clear visual state feedback
## (DORMANT, ACTIVE, ERROR, SOLVED) and accidental double-activation guard.

signal node_triggered(node: ResonanceNodeInteractable)

enum NodeState { DORMANT, ACTIVE, ERROR, SOLVED }

@export var node_index: int = 1
@export var rune_tier_label: String = "I"

var state: NodeState = NodeState.DORMANT
var _crystal_mesh: MeshInstance3D = null
var _light: OmniLight3D = null
var _mat_override: StandardMaterial3D = null
var _pulse_t: float = 0.0


func _ready() -> void:
	super._ready()
	prompt_text = "Resonate Pylon %s" % rune_tier_label


func bind_visuals(crystal_mesh: MeshInstance3D, omni: OmniLight3D) -> void:
	_crystal_mesh = crystal_mesh
	_light = omni
	_mat_override = StandardMaterial3D.new()
	_mat_override.roughness = 0.20
	_mat_override.emission_enabled = true
	if _crystal_mesh != null:
		_crystal_mesh.material_override = _mat_override
	set_node_state(NodeState.DORMANT)


func set_node_state(next_state: NodeState) -> void:
	state = next_state
	var col: Color
	var energy: float
	match state:
		NodeState.ACTIVE:
			col = Color("#3cf2d0")
			energy = 2.4
		NodeState.ERROR:
			col = Color("#ff8a3d")
			energy = 2.8
		NodeState.SOLVED:
			col = Color("#62ffb8")
			energy = 3.0
		_:
			col = Color("#3a5a68")
			energy = 0.35
	if _mat_override != null:
		_mat_override.albedo_color = col
		_mat_override.emission = col
		_mat_override.emission_energy_multiplier = energy
	if _light != null:
		_light.light_color = col
		_light.light_energy = energy * 0.75


func _process(delta: float) -> void:
	_pulse_t += delta
	if _crystal_mesh != null and is_instance_valid(_crystal_mesh):
		var spin: float = 2.2 if (state == NodeState.ACTIVE or state == NodeState.SOLVED) else 0.45
		_crystal_mesh.rotate_y(spin * delta)


func get_interaction_prompt() -> String:
	if state == NodeState.SOLVED:
		return "Resonance Pylon %s (Harmonized)" % rune_tier_label
	if state == NodeState.ACTIVE:
		return "Resonance Pylon %s (Active)" % rune_tier_label
	return "Resonate Pylon %s" % rune_tier_label


func interact(player: Node) -> String:
	if state == NodeState.SOLVED:
		return "Pylon %s hums in steady harmonic resonance." % rune_tier_label
	if state == NodeState.ACTIVE or state == NodeState.ERROR:
		return "Pylon %s is already resonating." % rune_tier_label
	node_triggered.emit(self)
	var msg: String = "Pylon %s resonates!" % rune_tier_label
	activated.emit(player, msg)
	return msg
