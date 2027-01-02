class_name PuzzleHintStone
extends InteractableProp

## ELYNDRA Phase 7 — 3-Level Gradual Puzzle Hint & Accessibility Stone
## Delivers progressive Level 1 (subtle clue) -> Level 2 (mechanism cue) -> Level 3 (clear instruction)
## hints without ever auto-solving the puzzle.

signal hint_revealed(level: int, hint_text: String)

@export var puzzle_title: String = "Ancient Trial"
@export_multiline var hint_level_1: String = "Observe how the ancient stones align."
@export_multiline var hint_level_2: String = "Interact with the marked pedestals to redirect the energy."
@export_multiline var hint_level_3: String = "Rotate each mirror until the golden beam strikes the crystal receiver."

var _current_level: int = 0


func _ready() -> void:
	category = Category.INSPECTABLE
	interact_priority = 1
	prompt_text = "Consult Hint Stone [E]"
	super._ready()
	_build_visual()


func _build_visual() -> void:
	var pillar := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.24
	pm.bottom_radius = 0.34
	pm.height = 1.15
	pillar.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#5d6870")
	mat.roughness = 0.85
	pillar.material_override = mat
	pillar.position = Vector3(0.0, 0.575, 0.0)
	add_child(pillar)

	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	orb.mesh = sm
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color("#ffe08a")
	omat.emission_enabled = true
	omat.emission = Color("#ffd54f")
	omat.emission_energy_multiplier = 1.6
	orb.material_override = omat
	orb.position = Vector3(0.0, 1.32, 0.0)
	add_child(orb)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.0
	col.shape = sph
	add_child(col)


func get_current_hint_level() -> int:
	return _current_level


func interact(player: Node) -> String:
	_current_level = mini(_current_level + 1, 3)
	var text: String = hint_level_1
	if _current_level == 2:
		text = hint_level_2
	elif _current_level >= 3:
		text = hint_level_3
	var formatted: String = "[%s · Hint %d/3] %s" % [puzzle_title, _current_level, text]
	prompt_text = "Consult Hint Stone (%d/3) [E]" % mini(_current_level + 1, 3)
	hint_revealed.emit(_current_level, formatted)
	activated.emit(player, formatted)
	return formatted
