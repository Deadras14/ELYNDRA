class_name EmberBoltProjectile
extends Area3D

signal impacted(hit_target: Node, hit_position: Vector3, actual_damage: float)

const FIREBALL_VFX_SCENE: PackedScene = preload("res://assets/vfx/elemental_spells/fireball/fireball.tscn")

static var _shared_shape: SphereShape3D = null
static var _shared_core_mesh: SphereMesh = null
static var _shared_trail_mesh: CylinderMesh = null
static var _shared_spark_mesh: BoxMesh = null
static var _shared_burst_mesh: SphereMesh = null

var source_node: Node = null
var damage_amount: float = 22.0
var speed: float = 18.0
var max_range: float = 18.0
var max_lifetime: float = 1.2
var direction: Vector3 = Vector3.FORWARD

var _traveled: float = 0.0
var _elapsed: float = 0.0
var _has_hit: bool = false
var _core_mesh: MeshInstance3D


func _ready() -> void:
	collision_layer = 1 << 4       # Player attack hitbox layer
	collision_mask = 1 | (1 << 3)  # World geometry + Enemy hurtboxes
	monitoring = true
	monitorable = false

	_ensure_shared_resources()
	var col := CollisionShape3D.new()
	col.shape = _shared_shape
	add_child(col)

	_build_visuals()
	_attach_elemental_vfx()
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


static func _ensure_shared_resources() -> void:
	if _shared_shape == null:
		_shared_shape = SphereShape3D.new()
		_shared_shape.radius = 0.28
	if _shared_core_mesh == null:
		_shared_core_mesh = SphereMesh.new()
		_shared_core_mesh.radius = 0.20
		_shared_core_mesh.height = 0.40
		_shared_core_mesh.radial_segments = 10
		_shared_core_mesh.rings = 6
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.65, 0.18)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.42, 0.08)
		mat.emission_energy_multiplier = 2.8
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_core_mesh.material = mat
	if _shared_trail_mesh == null:
		_shared_trail_mesh = CylinderMesh.new()
		_shared_trail_mesh.top_radius = 0.04
		_shared_trail_mesh.bottom_radius = 0.18
		_shared_trail_mesh.height = 0.75
		_shared_trail_mesh.radial_segments = 8
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(1.0, 0.45, 0.10, 0.58)
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tmat.emission_enabled = true
		tmat.emission = Color(1.0, 0.55, 0.12)
		tmat.emission_energy_multiplier = 1.6
		tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_trail_mesh.material = tmat
	if _shared_spark_mesh == null:
		_shared_spark_mesh = BoxMesh.new()
		_shared_spark_mesh.size = Vector3(0.06, 0.06, 0.14)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(1.0, 0.85, 0.35)
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.68, 0.18)
		smat.emission_energy_multiplier = 2.4
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_spark_mesh.material = smat
	if _shared_burst_mesh == null:
		_shared_burst_mesh = SphereMesh.new()
		_shared_burst_mesh.radius = 0.25
		_shared_burst_mesh.height = 0.50
		_shared_burst_mesh.radial_segments = 8
		_shared_burst_mesh.rings = 4


func _attach_elemental_vfx() -> void:
	if FIREBALL_VFX_SCENE == null:
		return
	var fx: Node3D = FIREBALL_VFX_SCENE.instantiate() as Node3D
	if fx == null:
		return
	fx.name = "ElementalFireballFX"
	fx.set("auto_free", false)
	fx.scale = Vector3.ONE * 0.55
	if DisplayServer.get_name() == "headless":
		for c in fx.get_children():
			if c is AudioStreamPlayer3D:
				(c as AudioStreamPlayer3D).volume_db = -80.0
	add_child(fx)


func _build_visuals() -> void:
	_core_mesh = MeshInstance3D.new()
	_core_mesh.mesh = _shared_core_mesh
	add_child(_core_mesh)

	var trail := MeshInstance3D.new()
	trail.mesh = _shared_trail_mesh
	trail.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	trail.position = Vector3(0.0, 0.0, 0.36)
	add_child(trail)

	for sp_pos in [Vector3(0.16, 0.08, 0.30), Vector3(-0.14, -0.09, 0.42), Vector3(0.05, -0.15, 0.56)]:
		var sp := MeshInstance3D.new()
		sp.mesh = _shared_spark_mesh
		sp.position = sp_pos
		add_child(sp)


func launch(origin: Vector3, dir: Vector3, owner_ref: Node, dmg: float, spd: float, range_lim: float, life_lim: float) -> void:
	global_position = origin
	direction = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	look_at(origin + direction, Vector3.UP)
	source_node = owner_ref
	damage_amount = dmg
	speed = spd
	max_range = range_lim
	max_lifetime = life_lim


func _physics_process(delta: float) -> void:
	if _has_hit:
		return
	var step: float = speed * delta
	global_position += direction * step
	_traveled += step
	_elapsed += delta
	if _traveled >= max_range or _elapsed >= max_lifetime:
		queue_free()


func _on_area_entered(area: Area3D) -> void:
	if _has_hit:
		return
	if not (area is HurtboxComponent):
		return
	var hb: HurtboxComponent = area as HurtboxComponent
	if hb.team == "player" or hb.owner_node == source_node:
		return
	_has_hit = true
	var info: DamageInfo = DamageInfo.create(damage_amount, &"ember_bolt", source_node, &"fire", direction * 3.8)
	var actual: float = hb.receive_hit(info)
	impacted.emit(hb.owner_node, global_position, actual)
	_spawn_burst_and_free()


func _on_body_entered(body: Node3D) -> void:
	if _has_hit:
		return
	if body == source_node or body.is_in_group("player") or body.is_in_group("enemies") or body.get_node_or_null("HurtboxComponent") != null:
		return
	_has_hit = true
	impacted.emit(body, global_position, 0.0)
	_spawn_burst_and_free()


func _spawn_burst_and_free() -> void:
	set_deferred("monitoring", false)
	var parent_n: Node = get_parent()
	if parent_n != null:
		var burst := MeshInstance3D.new()
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(1.0, 0.72, 0.24, 0.75)
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		burst.mesh = _shared_burst_mesh
		burst.material_override = bmat
		parent_n.add_child(burst)
		burst.global_position = global_position
		var tw: Tween = burst.create_tween()
		tw.tween_property(burst, "scale", Vector3.ONE * 2.4, 0.16)
		tw.parallel().tween_property(bmat, "albedo_color:a", 0.0, 0.16)
		tw.finished.connect(burst.queue_free)
	queue_free()
