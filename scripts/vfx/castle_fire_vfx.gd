class_name CastleFireVFX
extends Node3D

## Phase 8 — Optimized Godot 4.8 Fire, Torch & Candle VFX using LastWizard VFX assets
## (SM_VFX_CandleFlame.glb, T_VFX_Fire_Flame_Free.png, T_VFX_Fire_Smoke_Free.png).

const CANDLE_FLAME_GLB := "res://assets/vfx/castle_fire/SM_VFX_CandleFlame.glb"
const FIRE_FLAME_TEX := "res://assets/vfx/castle_fire/T_VFX_Fire_Flame_Free.png"
const FIRE_SMOKE_TEX := "res://assets/vfx/castle_fire/T_VFX_Fire_Smoke_Free.png"

var _light: OmniLight3D = null
var _base_energy: float = 1.4
var _clock: float = 0.0
var _phase: float = 0.0


static func create_fire(kind: String = "torch") -> CastleFireVFX:
	var fx := CastleFireVFX.new()
	fx.name = "CastleFire_" + kind
	fx._phase = randf_range(0.0, TAU)
	fx._build(kind)
	return fx


func _build(kind: String) -> void:
	var is_candle: bool = (kind == "candle")
	var is_fireplace: bool = (kind == "fireplace")
	_base_energy = 0.65 if is_candle else (2.1 if is_fireplace else 1.35)
	var light_range: float = 3.5 if is_candle else (10.5 if is_fireplace else 7.5)

	# 1. Flame billboard / mesh
	if is_candle and ResourceLoader.exists(CANDLE_FLAME_GLB):
		var ps: PackedScene = load(CANDLE_FLAME_GLB) as PackedScene
		if ps != null:
			var inst: Node3D = ps.instantiate() as Node3D
			inst.scale = Vector3.ONE * 0.85
			add_child(inst)
	else:
		var flame_tex: Texture2D = load(FIRE_FLAME_TEX) as Texture2D if ResourceLoader.exists(FIRE_FLAME_TEX) else null
		var flame_p := GPUParticles3D.new()
		flame_p.name = "FireFlameParticles"
		flame_p.amount = 16 if is_fireplace else 10
		flame_p.lifetime = 0.75 if is_fireplace else 0.55
		flame_p.emitting = true
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.28 if is_fireplace else 0.08
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 18.0
		pm.initial_velocity_min = 0.45
		pm.initial_velocity_max = 1.10 if is_fireplace else 0.80
		pm.gravity = Vector3(0.0, 0.35, 0.0)
		pm.scale_min = 0.35 if is_fireplace else 0.18
		pm.scale_max = 0.72 if is_fireplace else 0.34
		flame_p.process_material = pm

		var qm := QuadMesh.new()
		qm.size = Vector2(0.55, 0.75) if is_fireplace else Vector2(0.28, 0.38)
		var qmat := StandardMaterial3D.new()
		if flame_tex != null:
			qmat.albedo_texture = flame_tex
		qmat.albedo_color = Color(1.0, 0.78, 0.36, 0.88)
		qmat.emission_enabled = true
		qmat.emission = Color(1.0, 0.62, 0.18)
		qmat.emission_energy_multiplier = 1.65
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.material = qmat
		flame_p.draw_pass_1 = qm
		add_child(flame_p)

		# Subtle rising smoke for fireplace/torches
		if ResourceLoader.exists(FIRE_SMOKE_TEX):
			var smoke_tex: Texture2D = load(FIRE_SMOKE_TEX) as Texture2D
			var smoke_p := GPUParticles3D.new()
			smoke_p.name = "FireSmokeParticles"
			smoke_p.amount = 6 if is_fireplace else 4
			smoke_p.lifetime = 1.5
			smoke_p.position = Vector3(0.0, 0.35, 0.0)
			var spm := ParticleProcessMaterial.new()
			spm.direction = Vector3(0.0, 1.0, 0.0)
			spm.spread = 22.0
			spm.initial_velocity_min = 0.25
			spm.initial_velocity_max = 0.50
			spm.gravity = Vector3(0.0, 0.1, 0.0)
			smoke_p.process_material = spm
			var sqm := QuadMesh.new()
			sqm.size = Vector2(0.45, 0.45) if is_fireplace else Vector2(0.22, 0.22)
			var smat := StandardMaterial3D.new()
			smat.albedo_texture = smoke_tex
			smat.albedo_color = Color(0.35, 0.33, 0.32, 0.28)
			smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sqm.material = smat
			smoke_p.draw_pass_1 = sqm
			add_child(smoke_p)

	# 2. Warm flickering OmniLight3D
	_light = OmniLight3D.new()
	_light.name = "FireOmniLight"
	_light.light_color = Color("#ffba6b")
	_light.light_energy = _base_energy
	_light.omni_range = light_range
	_light.position = Vector3(0.0, 0.25, 0.0)
	add_child(_light)


func _process(delta: float) -> void:
	if _light == null:
		return
	_clock += delta
	_light.light_energy = _base_energy * (0.92 + sin(_clock * 7.5 + _phase) * 0.08 + sin(_clock * 13.0) * 0.04)
