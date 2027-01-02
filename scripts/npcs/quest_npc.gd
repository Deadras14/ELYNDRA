class_name QuestNPC
extends InteractableProp

## ELYNDRA Phase 8 — Friendly Quest-Giver & Escort-Capable NPC
## Uses stylized mobile-safe 3D silhouette with subtle idle breathing,
## contextual quest marker indicator, and reusable obstacle-aware escort following.

signal npc_talked(npc_id: String, npc_name: String)
signal escort_reached_destination(npc_id: String)

@export var npc_id: String = "elder_rowan"
@export var npc_name: String = "Elder Rowan"
@export var cloak_color: Color = Color("#3a5a4e")
@export var can_escort: bool = false
@export var escort_destination: Vector3 = Vector3(0.0, 0.0, -6.0)
@export var escort_speed: float = 3.2

var is_escorting: bool = false
var _escort_player: Node3D = null
var _height_sampler: Callable
var _body_pivot: Node3D
var _quest_beacon: MeshInstance3D
var _clock: float = 0.0


func _ready() -> void:
	category = Category.INSPECTABLE
	interact_priority = 4
	prompt_text = "Talk to %s [E]" % npc_name
	super._ready()
	add_to_group("quest_npc")
	_build_npc_visual()


func setup_escort_terrain(height_sampler: Callable) -> void:
	_height_sampler = height_sampler


func start_escort(player: Node3D) -> void:
	if not can_escort:
		return
	_escort_player = player
	is_escorting = true
	prompt_text = "Escorting %s" % npc_name


func stop_escort() -> void:
	is_escorting = false
	_escort_player = null
	prompt_text = "Talk to %s [E]" % npc_name


func set_quest_beacon_visible(show: bool) -> void:
	if _quest_beacon != null:
		_quest_beacon.visible = show


func interact(player: Node) -> String:
	npc_talked.emit(npc_id, npc_name)
	var msg: String = "Speaking with %s" % npc_name
	activated.emit(player, msg)
	return msg


func _build_npc_visual() -> void:
	_body_pivot = Node3D.new()
	add_child(_body_pivot)

	var cloak_mat := StandardMaterial3D.new()
	cloak_mat.albedo_color = cloak_color
	cloak_mat.roughness = 0.82

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color("#e8c8a8")
	skin_mat.roughness = 0.72

	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.28
	tm.height = 1.25
	torso.mesh = tm
	torso.material_override = cloak_mat
	torso.position = Vector3(0.0, 0.75, 0.0)
	_body_pivot.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.21
	hm.height = 0.42
	head.mesh = hm
	head.material_override = skin_mat
	head.position = Vector3(0.0, 1.56, 0.0)
	_body_pivot.add_child(head)

	_quest_beacon = MeshInstance3D.new()
	var bm := PrismMesh.new()
	bm.size = Vector3(0.22, 0.32, 0.22)
	_quest_beacon.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#ffd54f")
	bmat.emission_enabled = true
	bmat.emission = Color("#ffd54f")
	bmat.emission_energy_multiplier = 2.2
	_quest_beacon.material_override = bmat
	_quest_beacon.position = Vector3(0.0, 2.18, 0.0)
	_body_pivot.add_child(_quest_beacon)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.4
	col.shape = sph
	add_child(col)


func _process(delta: float) -> void:
	_clock += delta
	if _body_pivot != null:
		_body_pivot.position.y = sin(_clock * 2.2) * 0.025
	if _quest_beacon != null and _quest_beacon.visible:
		_quest_beacon.rotation.y += delta * 1.6

	if is_escorting and _escort_player != null and is_instance_valid(_escort_player):
		var cur_xz := Vector2(global_position.x, global_position.z)
		var dest_xz := Vector2(escort_destination.x, escort_destination.z)
		var player_xz := Vector2(_escort_player.global_position.x, _escort_player.global_position.z)
		if cur_xz.distance_to(dest_xz) <= 2.6:
			is_escorting = false
			prompt_text = "Talk to %s [E]" % npc_name
			escort_reached_destination.emit(npc_id)
			return
		# Follow toward destination when player is within reasonable escort range
		if cur_xz.distance_to(player_xz) <= 12.0:
			var target_xz: Vector2 = dest_xz if player_xz.distance_to(dest_xz) < cur_xz.distance_to(dest_xz) + 3.0 else player_xz
			if cur_xz.distance_to(target_xz) > 1.8:
				var next_xz: Vector2 = cur_xz.move_toward(target_xz, escort_speed * delta)
				var move_d: Vector2 = next_xz - cur_xz
				if move_d.length() > 0.001:
					rotation.y = lerp_angle(rotation.y, atan2(move_d.x, move_d.y), clampf(delta * 8.0, 0.0, 1.0))
				var gy: float = float(_height_sampler.call(next_xz.x, next_xz.y)) if _height_sampler.is_valid() else global_position.y
				global_position = Vector3(next_xz.x, gy, next_xz.y)
