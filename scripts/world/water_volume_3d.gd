class_name WaterVolume3D
extends Area3D

## ELYNDRA Phase 2 — Reusable Swimmable Water Volume
## Notifies PlayerTraversalController when the protagonist enters or exits deep water.

@export var water_surface_y: float = -0.30
@export var water_floor_y: float = -3.0


func _ready() -> void:
	add_to_group("water_volume")
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		var trav: PlayerTraversalController = (body as PlayerController).get_traversal_controller()
		if trav != null:
			trav.enter_water_volume(water_surface_y, water_floor_y)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		var trav: PlayerTraversalController = (body as PlayerController).get_traversal_controller()
		if trav != null:
			trav.exit_water_volume()
