class_name AmbientWildlifeController
extends Node3D

## ELYNDRA Phase 3 — Lightweight Ambient Wildlife System
## Spawns a capped set of non-combat stylized forest birds and meadow critters
## with distance-based activation, gentle wandering, and player-proximity fleeing.

@export var max_wildlife: int = 8
@export var activation_radius: float = 30.0
@export var flee_radius: float = 5.2

var _player: Node3D
var _height_sampler: Callable
var _birds: Array[Dictionary] = []
var _critters: Array[Dictionary] = []
var _clock: float = 0.0


func setup(player: Node3D, height_sampler: Callable) -> void:
	_player = player
	_height_sampler = height_sampler
	_spawn_wildlife()


func get_wildlife_count() -> int:
	return _birds.size() + _critters.size()


func get_critter_states() -> Array[String]:
	var out: Array[String] = []
	for c in _critters:
		out.append(str(c.get("state", "idle")))
	return out


func _spawn_wildlife() -> void:
	var bird_anchors: Array[Vector3] = [
		Vector3(-4.0, 7.5, 16.0),
		Vector3(-14.0, 8.2, -12.0),
		Vector3(6.0, 8.8, -18.0),
		Vector3(-25.0, 10.5, -23.0),
	]
	var critter_anchors: Array[Vector2] = [
		Vector2(5.5, 14.0),
		Vector2(-8.5, 6.0),
		Vector2(-19.5, -6.5),
		Vector2(9.0, 4.5),
	]

	var bird_mat := StandardMaterial3D.new()
	bird_mat.albedo_color = Color("#e8eef4")
	bird_mat.roughness = 0.65

	var wing_mat := StandardMaterial3D.new()
	wing_mat.albedo_color = Color("#587a96")
	wing_mat.roughness = 0.7

	var spawned: int = 0
	for i in range(bird_anchors.size()):
		if spawned >= max_wildlife:
			break
		var root := Node3D.new()
		root.name = "ForestBird_%d" % i
		var body := MeshInstance3D.new()
		var bmesh := CapsuleMesh.new()
		bmesh.radius = 0.09
		bmesh.height = 0.34
		body.mesh = bmesh
		body.rotation_degrees.x = 90.0
		body.material_override = bird_mat
		root.add_child(body)

		var lw := MeshInstance3D.new()
		var wmesh := BoxMesh.new()
		wmesh.size = Vector3(0.42, 0.03, 0.16)
		lw.mesh = wmesh
		lw.position = Vector3(-0.22, 0.02, 0.0)
		lw.material_override = wing_mat
		root.add_child(lw)

		var rw := MeshInstance3D.new()
		rw.mesh = wmesh
		rw.position = Vector3(0.22, 0.02, 0.0)
		rw.material_override = wing_mat
		root.add_child(rw)

		root.position = bird_anchors[i]
		add_child(root)
		_birds.append({
			"node": root,
			"lw": lw,
			"rw": rw,
			"center": bird_anchors[i],
			"radius": 5.5 + float(i) * 1.2,
			"speed": 0.45 + float(i) * 0.08,
			"phase": float(i) * 1.7,
		})
		spawned += 1

	var fur_mat := StandardMaterial3D.new()
	fur_mat.albedo_color = Color("#a87b52")
	fur_mat.roughness = 0.88

	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color("#f0e6d8")
	tail_mat.roughness = 0.9

	for j in range(critter_anchors.size()):
		if spawned >= max_wildlife:
			break
		var home_xz: Vector2 = critter_anchors[j]
		var gy: float = _sample_ground_y(home_xz.x, home_xz.y)
		var root := Node3D.new()
		root.name = "MeadowCritter_%d" % j
		var torso := MeshInstance3D.new()
		var tmesh := CapsuleMesh.new()
		tmesh.radius = 0.18
		tmesh.height = 0.56
		torso.mesh = tmesh
		torso.rotation_degrees.x = 90.0
		torso.position = Vector3(0.0, 0.28, 0.0)
		torso.material_override = fur_mat
		root.add_child(torso)

		var head := MeshInstance3D.new()
		var hmesh := SphereMesh.new()
		hmesh.radius = 0.13
		hmesh.height = 0.26
		head.mesh = hmesh
		head.position = Vector3(0.0, 0.44, 0.28)
		head.material_override = fur_mat
		root.add_child(head)

		var tail := MeshInstance3D.new()
		var tail_m := SphereMesh.new()
		tail_m.radius = 0.07
		tail_m.height = 0.14
		tail.mesh = tail_m
		tail.position = Vector3(0.0, 0.30, -0.30)
		tail.material_override = tail_mat
		root.add_child(tail)

		root.position = Vector3(home_xz.x, gy, home_xz.y)
		add_child(root)
		_critters.append({
			"node": root,
			"home": home_xz,
			"target": home_xz,
			"state": "idle",
			"timer": 1.5 + float(j) * 0.7,
		})
		spawned += 1


func _process(delta: float) -> void:
	_clock += delta
	var player_pos: Vector3 = _player.global_position if (_player != null and is_instance_valid(_player)) else Vector3.ZERO
	var has_player: bool = _player != null and is_instance_valid(_player)

	# Birds: gentle aerial circling with wing flap, hidden beyond activation_radius
	for b in _birds:
		var node: Node3D = b["node"] as Node3D
		var center: Vector3 = b["center"] as Vector3
		var active: bool = (not has_player) or (player_pos.distance_to(center) <= activation_radius + 10.0)
		node.visible = active
		if not active:
			continue
		var angle: float = _clock * float(b["speed"]) + float(b["phase"])
		var r: float = float(b["radius"])
		var next_pos := Vector3(
			center.x + cos(angle) * r,
			center.y + sin(angle * 2.0) * 0.55,
			center.z + sin(angle) * r
		)
		var dir: Vector3 = (next_pos - node.position)
		if dir.length() > 0.001:
			node.rotation.y = atan2(dir.x, dir.z)
		node.position = next_pos
		var flap: float = sin(_clock * 11.0 + float(b["phase"])) * 0.42
		(b["lw"] as Node3D).rotation.z = flap
		(b["rw"] as Node3D).rotation.z = -flap

	# Critters: idle -> wander -> flee when player approaches
	for c in _critters:
		var node: Node3D = c["node"] as Node3D
		var home: Vector2 = c["home"] as Vector2
		var active: bool = (not has_player) or (Vector2(player_pos.x, player_pos.z).distance_to(home) <= activation_radius)
		node.visible = active
		if not active:
			continue

		var pos2 := Vector2(node.position.x, node.position.z)
		var p2 := Vector2(player_pos.x, player_pos.z)
		var state: String = str(c["state"])
		var timer: float = float(c["timer"]) - delta

		if has_player and pos2.distance_to(p2) < flee_radius:
			var away: Vector2 = (pos2 - p2).normalized()
			if away.length() < 0.01:
				away = Vector2(1.0, 0.0)
			c["target"] = home + away * 5.5
			state = "flee"
			timer = 2.2
		elif state == "flee" and timer <= 0.0:
			state = "idle"
			timer = 2.0
		elif state == "idle" and timer <= 0.0:
			var angle: float = fposmod(_clock * 1.3 + home.x, TAU)
			c["target"] = home + Vector2(cos(angle), sin(angle)) * 3.2
			state = "wander"
			timer = 3.5
		elif state == "wander" and (pos2.distance_to(c["target"] as Vector2) < 0.35 or timer <= 0.0):
			state = "idle"
			timer = 2.4

		c["state"] = state
		c["timer"] = timer

		if state == "wander" or state == "flee":
			var tgt: Vector2 = c["target"] as Vector2
			var spd: float = 3.8 if state == "flee" else 1.25
			var step_pos: Vector2 = pos2.move_toward(tgt, spd * delta)
			var delta_v: Vector2 = step_pos - pos2
			if delta_v.length() > 0.002:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(delta_v.x, delta_v.y), clampf(delta * 8.0, 0.0, 1.0))
			var hop: float = absf(sin(_clock * (12.0 if state == "flee" else 6.0))) * (0.14 if state == "flee" else 0.05)
			node.position = Vector3(step_pos.x, _sample_ground_y(step_pos.x, step_pos.y) + hop, step_pos.y)


func _sample_ground_y(x: float, z: float) -> float:
	if _height_sampler.is_valid():
		return float(_height_sampler.call(x, z))
	return 0.0
