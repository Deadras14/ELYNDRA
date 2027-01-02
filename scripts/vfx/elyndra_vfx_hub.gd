class_name ElyndraVFXHub
extends Node

## ELYNDRA — Unified Stylized VFX Hub
## Integrates KromaFX3D, Vulnalux, Cinelux, Glyphlux, Arcflux (merged), and Vefects
## with strict mobile-safe instance budgets, zero per-frame allocations, and clean auto-cleanup.

const KROMA_DIR := "res://addons/kromafx3d/effects/"
const KROMA_SWORD_SLASH := KROMA_DIR + "sword_slash_arc.tscn"
const KROMA_ICE_SPIKE := KROMA_DIR + "ice_spike_eruption.tscn"
const KROMA_ROCK_BURST := KROMA_DIR + "earth_rock_burst.tscn"
const KROMA_EXPLOSION := KROMA_DIR + "big_explosion.tscn"
const KROMA_LIGHTNING := KROMA_DIR + "lightning_strike.tscn"
const KROMA_HEALING_WAVE := KROMA_DIR + "healing_wave.tscn"
const KROMA_GREEN_AURA := KROMA_DIR + "green_magic_aura.tscn"
const KROMA_MAGIC_PROJ := KROMA_DIR + "magic_projectile.tscn"
const KROMA_CAMPFIRE := KROMA_DIR + "campfire_flame.tscn"
const KROMA_SMOKE_PLUME := KROMA_DIR + "smoke_plume.tscn"
const KROMA_TORNADO := KROMA_DIR + "tornado.tscn"
const KROMA_WATER_SPLASH := KROMA_DIR + "water_fountain_splash.tscn"

const ARCFLUX_BOLT := "res://addons/arcflux_fx/presets/3d/bolt_blue.tscn"
const ARCFLUX_EMP_SMALL := "res://addons/arcflux_fx/presets/3d/emp_pulse_small.tscn"
const ARCFLUX_LASER := "res://addons/arcflux_fx/presets/3d/laser_red.tscn"

const GLYPHLUX_HOLY := "res://addons/glyphlux_fx/presets/3d/holy_circle_summon.tscn"
const GLYPHLUX_WARD := "res://addons/glyphlux_fx/presets/3d/arcane_circle_ward.tscn"
const GLYPHLUX_DARK := "res://addons/glyphlux_fx/presets/3d/dark_circle_summon.tscn"

const VULNALUX_WHITE := "res://addons/vulnalux_fx/presets/3d/hit_flash_white.tscn"
const VULNALUX_DAMAGE := "res://addons/vulnalux_fx/presets/3d/hit_flash_damage.tscn"

const CINELUX_CINDER := "res://addons/cinelux_fx/presets/3d/dissolve_lite_cinder.tscn"

const VEFECTS_SHOCKWAVE_SMALL := "res://Vefects/Easy Shockwaves VFX/VFX/Shockwaves/Particles/VFX_Shockwave_01_White_Small_1s.tscn"

const MAX_CONCURRENT_ONE_SHOTS: int = 8
const MAX_CONCURRENT_SHOCKWAVES: int = 2

var _flash_white: VulnaluxFlash3D
var _flash_damage: VulnaluxFlash3D
var _scene_cache: Dictionary = {}
var _active_one_shots: int = 0
var _active_shockwaves: int = 0


func _ready() -> void:
	_init_vulnalux_flashes()


func _init_vulnalux_flashes() -> void:
	var ps_w: PackedScene = _get_scene(VULNALUX_WHITE)
	if ps_w != null:
		_flash_white = ps_w.instantiate() as VulnaluxFlash3D
		if _flash_white != null:
			_flash_white.name = "VulnaluxHitFlashWhite"
			add_child(_flash_white)
	var ps_d: PackedScene = _get_scene(VULNALUX_DAMAGE)
	if ps_d != null:
		_flash_damage = ps_d.instantiate() as VulnaluxFlash3D
		if _flash_damage != null:
			_flash_damage.name = "VulnaluxHitFlashDamage"
			add_child(_flash_damage)


func _get_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	_scene_cache[path] = ps
	return ps


func spawn_kroma(effect_path: String, parent: Node, world_pos: Vector3, vfx_scale: float = 1.0, tint: Color = Color.WHITE, yaw_rad: float = 0.0) -> Node3D:
	if parent == null or _active_one_shots >= QualitySettings.get_max_concurrent_vfx():
		return null
	var ps: PackedScene = _get_scene(effect_path)
	if ps == null:
		return null
	var inst: Node3D = VFXEffect.spawn(ps, parent, world_pos, vfx_scale, tint)
	if inst != null:
		inst.global_position = world_pos
		inst.rotation.y = yaw_rad
		if not bool(inst.get("is_looping")):
			_active_one_shots += 1
			inst.tree_exited.connect(func() -> void:
				_active_one_shots = maxi(_active_one_shots - 1, 0)
			)
	return inst


func spawn_ambient_kroma(effect_path: String, parent: Node, world_pos: Vector3, vfx_scale: float = 1.0) -> Node3D:
	if parent == null:
		return null
	var ps: PackedScene = _get_scene(effect_path)
	if ps == null:
		return null
	var inst: Node3D = ps.instantiate() as Node3D
	if inst == null:
		return null
	inst.set("is_looping", true)
	inst.set("auto_free", false)
	inst.set("effect_scale", vfx_scale)
	parent.add_child(inst)
	inst.global_position = world_pos
	return inst


func flash_hit(hit_pos: Vector3, target_body: Node = null, is_heavy: bool = false) -> void:
	var flasher: VulnaluxFlash3D = _flash_damage if is_heavy else _flash_white
	if flasher == null or not is_instance_valid(flasher):
		return
	flasher.flash(hit_pos)
	if target_body != null and is_instance_valid(target_body):
		flasher.flash_body(target_body)


func trigger_death_dissolve(enemy_root: Node3D, hit_point: Vector3) -> bool:
	if enemy_root == null or not is_instance_valid(enemy_root):
		return false
	var skinned: MeshInstance3D = _find_primary_mesh(enemy_root)
	if skinned == null or skinned.mesh == null:
		return false
	var ps: PackedScene = _get_scene(CINELUX_CINDER)
	if ps == null:
		return false
	var dis: CineluxDissolve3D = ps.instantiate() as CineluxDissolve3D
	if dis == null:
		return false
	dis.name = "CineluxDeathDissolve"
	dis.target = skinned
	dis.dissolve_time = 1.35
	dis.flakes = 48 if (OS.has_feature("mobile") or not QualitySettings.use_ssao()) else 96
	dis.remains_mound = false
	skinned.add_child(dis)
	dis.dissolve(hit_point)
	return true


func spawn_arcflux_bolt(parent: Node, from_pos: Vector3, to_pos: Vector3) -> ArcfluxBolt3D:
	if parent == null or _active_one_shots >= MAX_CONCURRENT_ONE_SHOTS:
		return null
	var ps: PackedScene = _get_scene(ARCFLUX_BOLT)
	if ps == null:
		return null
	var bolt: ArcfluxBolt3D = ps.instantiate() as ArcfluxBolt3D
	if bolt == null:
		return null
	bolt.one_shot = true
	bolt.free_on_finish = true
	parent.add_child(bolt)
	_active_one_shots += 1
	bolt.tree_exited.connect(func() -> void:
		_active_one_shots = maxi(_active_one_shots - 1, 0)
	)
	bolt.strike(from_pos, to_pos)
	return bolt


func spawn_arcflux_emp(parent: Node, world_pos: Vector3, emp_radius: float = 4.2) -> ArcfluxEMP3D:
	if parent == null or _active_one_shots >= MAX_CONCURRENT_ONE_SHOTS:
		return null
	var ps: PackedScene = _get_scene(ARCFLUX_EMP_SMALL)
	if ps == null:
		return null
	var emp: ArcfluxEMP3D = ps.instantiate() as ArcfluxEMP3D
	if emp == null:
		return null
	emp.radius = emp_radius
	emp.one_shot = true
	emp.free_on_finish = true
	parent.add_child(emp)
	emp.global_position = world_pos
	_active_one_shots += 1
	emp.tree_exited.connect(func() -> void:
		_active_one_shots = maxi(_active_one_shots - 1, 0)
	)
	emp.pulse()
	return emp


func spawn_glyphlux_circle(preset_path: String, parent: Node, floor_pos: Vector3, circle_scale: float = 1.0, auto_release_sec: float = -1.0) -> GlyphluxCircle3D:
	if parent == null:
		return null
	var ps: PackedScene = _get_scene(preset_path)
	if ps == null:
		return null
	var circle: GlyphluxCircle3D = ps.instantiate() as GlyphluxCircle3D
	if circle == null:
		return null
	circle.scale = Vector3.ONE * circle_scale
	parent.add_child(circle)
	circle.global_position = floor_pos + Vector3(0.0, 0.04, 0.0)
	circle.draw_in(0.65)
	if auto_release_sec > 0.0:
		var t: SceneTreeTimer = get_tree().create_timer(auto_release_sec)
		t.timeout.connect(func() -> void:
			if is_instance_valid(circle):
				circle.release()
				var t2: SceneTreeTimer = get_tree().create_timer(0.85)
				t2.timeout.connect(func() -> void:
					if is_instance_valid(circle):
						circle.queue_free()
				)
		)
	return circle


func spawn_vefects_shockwave(parent: Node, world_pos: Vector3, sw_scale: float = 0.85) -> Node3D:
	if parent == null or _active_shockwaves >= MAX_CONCURRENT_SHOCKWAVES:
		return null
	var ps: PackedScene = _get_scene(VEFECTS_SHOCKWAVE_SMALL)
	if ps == null:
		return null
	var sw: Node3D = ps.instantiate() as Node3D
	if sw == null:
		return null
	sw.scale = Vector3.ONE * sw_scale
	parent.add_child(sw)
	sw.global_position = world_pos + Vector3(0.0, 0.08, 0.0)
	_active_shockwaves += 1
	sw.tree_exited.connect(func() -> void:
		_active_shockwaves = maxi(_active_shockwaves - 1, 0)
	)
	var t: SceneTreeTimer = get_tree().create_timer(1.25)
	t.timeout.connect(func() -> void:
		if is_instance_valid(sw):
			sw.queue_free()
	)
	return sw


func _find_primary_mesh(node: Node) -> MeshInstance3D:
	var best: MeshInstance3D = null
	var best_verts: int = -1
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null and not mi.is_in_group(VulnaluxFlash3D.NO_FLASH_GROUP):
				var vc: int = mi.mesh.get_surface_count()
				if mi.skin != null:
					return mi
				if vc > best_verts:
					best_verts = vc
					best = mi
		for c in cur.get_children():
			stack.append(c)
	return best
