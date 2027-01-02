class_name DestructibleProp3D
extends StaticBody3D

## ELYNDRA Phase 5 — Controlled Destructible World Prop (Ancient Urn / Fragile Crate)
## Breaks on melee/skill damage (via HurtboxComponent) OR thrown PhysicsPropBody impact.
## Persists destroyed state in CharacterStore to prevent duplicate loot drops.

signal prop_destroyed(prop_id: String, reward_exp: int)

@export var prop_id: String = ""
@export var display_name: String = "Ancient Clay Urn"
@export var max_health: float = 20.0
@export var reward_exp: int = 10
@export var persist_destruction: bool = true

var is_destroyed: bool = false
var _health: HealthComponent
var _hurtbox: HurtboxComponent
var _visual: MeshInstance3D
var _col: CollisionShape3D


func _ready() -> void:
	add_to_group("destructible_prop")
	collision_layer = 1
	collision_mask = 0
	_build_visual()

	_health = HealthComponent.new()
	_health.name = "PropHealth"
	_health.max_health = max_health
	add_child(_health)
	_health.died.connect(_on_broken)

	_hurtbox = HurtboxComponent.new()
	_hurtbox.name = "PropHurtbox"
	_hurtbox.team = "enemy"
	_hurtbox.owner_node = self
	_hurtbox.health_component = _health
	var hcol := CollisionShape3D.new()
	var hsph := SphereShape3D.new()
	hsph.radius = 0.62
	hcol.shape = hsph
	hcol.position = Vector3(0.0, 0.48, 0.0)
	_hurtbox.add_child(hcol)
	add_child(_hurtbox)

	var store: Node = get_node_or_null("/root/CharacterStore")
	if persist_destruction and store != null and not prop_id.is_empty() and store.has_method("is_prop_destroyed"):
		if bool(store.is_prop_destroyed(prop_id)):
			_apply_destroyed_state(false)


func _build_visual() -> void:
	_visual = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.36
	cyl.height = 0.85
	_visual.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#8c5c3e")
	mat.roughness = 0.84
	_visual.material_override = mat
	_visual.position = Vector3(0.0, 0.425, 0.0)
	add_child(_visual)

	_col = CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.36
	cs.height = 0.85
	_col.shape = cs
	_col.position = Vector3(0.0, 0.425, 0.0)
	add_child(_col)


func receive_impact(impact_damage: float, source: Node = null) -> void:
	if is_destroyed or _health == null:
		return
	var dmg: DamageInfo = DamageInfo.create(maxf(impact_damage, max_health), &"physics_impact", source, &"physics")
	_health.apply_damage(dmg)


func _on_broken() -> void:
	if is_destroyed:
		return
	var store: Node = get_node_or_null("/root/CharacterStore")
	var granted: bool = true
	if persist_destruction and store != null and not prop_id.is_empty() and store.has_method("mark_prop_destroyed"):
		granted = bool(store.mark_prop_destroyed(prop_id))
	if granted and store != null and reward_exp > 0 and store.has_method("add_exploration_exp"):
		store.add_exploration_exp(reward_exp)
	_apply_destroyed_state(true)
	if granted:
		prop_destroyed.emit(prop_id, reward_exp)


func _apply_destroyed_state(spawn_burst: bool) -> void:
	is_destroyed = true
	if _visual != null:
		_visual.visible = false
	if _col != null:
		_col.set_deferred("disabled", true)
	if _hurtbox != null:
		_hurtbox.set_deferred("monitorable", false)
	if spawn_burst and is_inside_tree():
		var burst := GPUParticles3D.new()
		burst.amount = 10
		burst.lifetime = 0.55
		burst.one_shot = true
		burst.explosiveness = 0.92
		burst.position = Vector3(0.0, 0.45, 0.0)
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 65.0
		pm.initial_velocity_min = 2.0
		pm.initial_velocity_max = 4.2
		pm.gravity = Vector3(0.0, -9.8, 0.0)
		burst.process_material = pm
		var sm := BoxMesh.new()
		sm.size = Vector3(0.11, 0.11, 0.11)
		burst.draw_pass_1 = sm
		add_child(burst)
		burst.emitting = true
		var t: SceneTreeTimer = get_tree().create_timer(0.8)
		t.timeout.connect(func() -> void:
			if is_instance_valid(burst):
				burst.queue_free()
		)
