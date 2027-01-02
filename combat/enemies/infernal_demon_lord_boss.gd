class_name InfernalDemonLordBoss
extends EnemyBase

## Infernal Demon Lord — Dedicated Boss Encounter (4.32m imposing height: 3.2m * 1.35 scale).
## Synchronizes visual scale, collision capsule, hitbox, navigation footprint, and ground contact.
## Full Boss State Lifecycle: Dormant -> Intro -> Combat (Phase 1 & Phase 2 Enrage) -> Staggered -> Defeated.
## Integrates VFXKit Boss Arsenal guillotine_crown via documented VFXBoss.cast() & resolved signal.

signal boss_intro_started(boss_name: String, boss_title: String)
signal boss_phase_changed(phase_num: int)
signal boss_attack_started(attack_id: StringName)
signal boss_attack_resolved(attack_id: StringName, outcome: int, pos: Vector3)

enum BossPhase { DORMANT, INTRO, PHASE_1, PHASE_2, DEFEATED }

@export var boss_title: String = "Sovereign of the Ashen Sanctum"
@export var arena_trigger_radius: float = 15.0
@export var special_attack_cooldown: float = 7.5
@export var special_attack_range: float = 14.0
@export var guillotine_damage: float = 28.0

var boss_phase: BossPhase = BossPhase.DORMANT
var _intro_timer: float = 0.0
var _special_cd_timer: float = 2.2
var _active_boss_attack: VfxBossAttack = null
var _warmed_up: bool = false


func _init() -> void:
	enemy_name = "Infernal Demon Lord"
	model_path = "res://assets/enemies/infernal_demon_lord/infernal_demon_lord.glb"
	region_name = "Corrupted Boss Sanctum"
	max_health = 320.0
	detection_range = 15.0
	lose_aggro_range = 24.0
	territory_radius = 22.0
	attack_range = 4.2
	preferred_attack_distance = 3.5
	patrol_speed = 2.1
	chase_speed = 4.2
	attack_damage = 26.0
	attack_knockback = 7.0
	telegraph_duration = 0.78
	attack_cooldown = 1.45
	hurt_cooldown = 1.80
	# Imposing 4.32m presentation height (3.2m * 1.35) with synchronized collision & hitbox
	model_scale = 1.35
	body_radius = 1.05
	body_height = 4.25
	hitbox_size = Vector3(3.2, 3.0, 3.9)
	strip_hips_root_motion = true
	anim_map = {
		"ANIM_IDLE": "idle",
		"ANIM_PATROL": "walk",
		"ANIM_CHASE": "run",
		"ANIM_ALERT": "roar_01",
		"ANIM_TELEGRAPH": "special_cast",
		"ANIM_ATTACK": "attack_01",
		"ANIM_HURT": "hit_01",
		"ANIM_DEFEATED": "death",
	}


func _ready() -> void:
	super._ready()
	add_to_group("bosses")
	if nav_agent != null:
		nav_agent.radius = body_radius + 0.15
	if DisplayServer.get_name() != "headless":
		call_deferred("_warm_up_boss_vfx")


func get_presentation_height() -> float:
	return 3.2 * model_scale


func get_boss_phase_name() -> String:
	match boss_phase:
		BossPhase.DORMANT:
			return "dormant"
		BossPhase.INTRO:
			return "intro"
		BossPhase.PHASE_1:
			return "phase_1"
		BossPhase.PHASE_2:
			return "phase_2"
		_:
			return "defeated"


func _warm_up_boss_vfx() -> void:
	if _warmed_up or not is_inside_tree():
		return
	_warmed_up = true
	await VFXBoss.warm_up([&"guillotine_crown"])


func _physics_process(delta: float) -> void:
	if _is_defeated:
		super._physics_process(delta)
		return

	var target: Node3D = get_target()
	if boss_phase == BossPhase.DORMANT:
		play_anim("ANIM_IDLE", 0.2)
		if target != null and is_instance_valid(target) and distance_to_target() <= arena_trigger_radius:
			_begin_boss_intro()
		return

	if boss_phase == BossPhase.INTRO:
		if target != null and is_instance_valid(target):
			face_position(target.global_position, delta)
		_intro_timer = maxf(_intro_timer - delta, 0.0)
		if _intro_timer <= 0.0:
			boss_phase = BossPhase.PHASE_1
			set_engaged(true)
			boss_phase_changed.emit(1)
		return

	# Phase 2 Enrage transition at <= 50% HP
	if boss_phase == BossPhase.PHASE_1 and health != null and health.current_health <= health.max_health * 0.50:
		_trigger_phase_two()

	super._physics_process(delta)

	if not _engaged:
		return
	if _active_boss_attack != null and not is_instance_valid(_active_boss_attack):
		_active_boss_attack = null
	if _active_boss_attack != null:
		return
	if _special_cd_timer > 0.0:
		_special_cd_timer = maxf(_special_cd_timer - delta, 0.0)
		return
	if target != null and is_instance_valid(target) and distance_to_target() <= special_attack_range:
		cast_guillotine_crown(target)


func _begin_boss_intro() -> void:
	boss_phase = BossPhase.INTRO
	_intro_timer = 1.45
	play_anim("ANIM_ALERT", 0.12)
	boss_intro_started.emit(enemy_name, boss_title)
	var parent_node: Node = get_parent()
	if parent_node != null:
		var hud: CombatHUD = parent_node.get_node_or_null("CombatHUD") as CombatHUD
		if hud != null:
			hud.show_region_banner(enemy_name.to_upper(), boss_title)
		var fb: CombatFeedback = parent_node.get_node_or_null("CombatFeedback") as CombatFeedback
		if fb != null:
			fb.add_trauma(0.55)
			if fb.get_vfx_hub() != null:
				fb.get_vfx_hub().spawn_arcflux_emp(parent_node, global_position, 6.0)


func _trigger_phase_two() -> void:
	boss_phase = BossPhase.PHASE_2
	special_attack_cooldown = 5.5
	chase_speed = 4.9
	play_anim("ANIM_ALERT", 0.10)
	boss_phase_changed.emit(2)
	var parent_node: Node = get_parent()
	if parent_node != null:
		var hud: CombatHUD = parent_node.get_node_or_null("CombatHUD") as CombatHUD
		if hud != null:
			hud.show_notification("INFERNAL DEMON LORD ENRAGED — PHASE II!", 2.8)
		var fb: CombatFeedback = parent_node.get_node_or_null("CombatFeedback") as CombatFeedback
		if fb != null:
			fb.add_trauma(0.70)
			if fb.get_vfx_hub() != null:
				fb.get_vfx_hub().spawn_arcflux_emp(parent_node, global_position, 7.5)
				fb.get_vfx_hub().spawn_kroma(ElyndraVFXHub.KROMA_EXPLOSION, parent_node, global_position + Vector3(0.0, 1.4, 0.0), 1.35, Color(1.0, 0.35, 0.12))


func cast_guillotine_crown(target: Node3D) -> VfxBossAttack:
	if _is_defeated or target == null or not is_instance_valid(target):
		return null
	if _active_boss_attack != null and is_instance_valid(_active_boss_attack):
		return null
	if boss_phase == BossPhase.DORMANT:
		boss_phase = BossPhase.PHASE_1
		set_engaged(true)
	play_anim("ANIM_TELEGRAPH", 0.12)
	var fx: VfxBossAttack = VFXBoss.cast(&"guillotine_crown", global_position, target)
	if fx == null:
		return null
	_active_boss_attack = fx
	_special_cd_timer = special_attack_cooldown
	fx.resolved.connect(_on_guillotine_resolved)
	fx.strike.connect(_on_guillotine_strike)
	fx.finished.connect(_on_guillotine_finished)
	boss_attack_started.emit(&"guillotine_crown")
	return fx


func _on_guillotine_resolved(outcome: int, pos: Vector3) -> void:
	boss_attack_resolved.emit(&"guillotine_crown", outcome, pos)
	var parent_node: Node = get_parent()
	var hud: CombatHUD = parent_node.get_node_or_null("CombatHUD") as CombatHUD if parent_node != null else null
	if outcome == VfxBossAttack.Outcome.HIT:
		var target: Node3D = get_target()
		if target != null and is_instance_valid(target):
			var hb: HurtboxComponent = null
			if target is PlayerController and (target as PlayerController).get_combat_controller() != null:
				hb = (target as PlayerController).get_combat_controller().hurtbox
			if hb == null:
				hb = target.get_node_or_null("HurtboxComponent") as HurtboxComponent
			if hb != null:
				var knock: Vector3 = (target.global_position - global_position)
				knock.y = 0.0
				knock = knock.normalized() * 7.5 if knock.length() > 0.01 else Vector3.BACK * 7.5
				var info: DamageInfo = DamageInfo.create(guillotine_damage, &"guillotine_crown", self, &"boss_special", knock)
				hb.receive_hit(info)
	elif outcome == VfxBossAttack.Outcome.DODGED and hud != null:
		hud.show_notification("DODGED EXECUTIONER'S BLADE!", 2.0)


func _on_guillotine_strike(pos: Vector3) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var fb: CombatFeedback = parent_node.get_node_or_null("CombatFeedback") as CombatFeedback
	if fb != null:
		fb.add_trauma(0.75)
		if fb.get_vfx_hub() != null:
			fb.get_vfx_hub().spawn_vefects_shockwave(parent_node, pos, 1.35)
			fb.get_vfx_hub().spawn_kroma(ElyndraVFXHub.KROMA_ROCK_BURST, parent_node, pos, 1.25)


func _on_guillotine_finished() -> void:
	_active_boss_attack = null


func disable_for_defeat() -> void:
	boss_phase = BossPhase.DEFEATED
	if _active_boss_attack != null and is_instance_valid(_active_boss_attack):
		_active_boss_attack.queue_free()
		_active_boss_attack = null
	var parent_node: Node = get_parent()
	if parent_node != null:
		var hud: CombatHUD = parent_node.get_node_or_null("CombatHUD") as CombatHUD
		if hud != null:
			hud.show_notification("BOSS VANQUISHED: INFERNAL DEMON LORD! (+250 EXP)", 3.5)
	super.disable_for_defeat()
