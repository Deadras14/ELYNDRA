class_name InfernalDemonLordBoss
extends EnemyBase

## Infernal Demon Lord — Boss encounter using infernal_demon_lord.glb (65-bone Mixamo skeleton, 17 clips)
## integrated with VFXKit Boss Arsenal's guillotine_crown attack (VFXBoss.cast + resolved -> player damage).

signal boss_attack_started(attack_id: StringName)
signal boss_attack_resolved(attack_id: StringName, outcome: int, pos: Vector3)

@export var special_attack_cooldown: float = 8.5
@export var special_attack_range: float = 12.5
@export var guillotine_damage: float = 28.0

var _special_cd_timer: float = 2.5
var _active_boss_attack: VfxBossAttack = null
var _warmed_up: bool = false


func _init() -> void:
	enemy_name = "Infernal Demon Lord"
	model_path = "res://assets/enemies/infernal_demon_lord/infernal_demon_lord.glb"
	max_health = 240.0
	detection_range = 14.0
	lose_aggro_range = 22.0
	attack_range = 3.2
	preferred_attack_distance = 2.6
	patrol_speed = 2.0
	chase_speed = 4.0
	attack_damage = 24.0
	attack_knockback = 6.0
	telegraph_duration = 0.72
	attack_cooldown = 1.45
	hurt_cooldown = 1.40
	body_radius = 0.78
	body_height = 3.1
	hitbox_size = Vector3(2.4, 2.2, 3.0)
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
	if DisplayServer.get_name() != "headless":
		call_deferred("_warm_up_boss_vfx")


func _warm_up_boss_vfx() -> void:
	if _warmed_up or not is_inside_tree():
		return
	_warmed_up = true
	await VFXBoss.warm_up([&"guillotine_crown"])


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _is_defeated or not _engaged:
		return
	if _active_boss_attack != null and not is_instance_valid(_active_boss_attack):
		_active_boss_attack = null
	if _active_boss_attack != null:
		return
	if _special_cd_timer > 0.0:
		_special_cd_timer = maxf(_special_cd_timer - delta, 0.0)
		return
	var target: Node3D = get_target()
	if target != null and is_instance_valid(target) and distance_to_target() <= special_attack_range:
		cast_guillotine_crown(target)


func cast_guillotine_crown(target: Node3D) -> VfxBossAttack:
	if _is_defeated or target == null or not is_instance_valid(target):
		return null
	if _active_boss_attack != null and is_instance_valid(_active_boss_attack):
		return null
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
				knock = knock.normalized() * 6.5 if knock.length() > 0.01 else Vector3.BACK * 6.5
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
		fb.add_trauma(0.65)
		if fb.get_vfx_hub() != null:
			fb.get_vfx_hub().spawn_vefects_shockwave(parent_node, pos, 1.15)
			fb.get_vfx_hub().spawn_kroma(ElyndraVFXHub.KROMA_ROCK_BURST, parent_node, pos, 1.1)


func _on_guillotine_finished() -> void:
	_active_boss_attack = null


func disable_for_defeat() -> void:
	if _active_boss_attack != null and is_instance_valid(_active_boss_attack):
		_active_boss_attack.queue_free()
		_active_boss_attack = null
	super.disable_for_defeat()
