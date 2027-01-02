class_name BlueSlimeEnemy
extends EnemyBase

## Blue Slime — Agile woodland slime using Slime_Blue.glb (7 bones, 9 in-place clips)
## with real bundled WAV audio events (attack, hit, death).

const SFX_ATTACK := "res://assets/enemies/blue_slime/audio/Slime_Attack_Voice.wav"
const SFX_HIT := "res://assets/enemies/blue_slime/audio/Slime_Hit.wav"
const SFX_DEATH := "res://assets/enemies/blue_slime/audio/Slime_Death.wav"

var _audio: AudioStreamPlayer3D


func _init() -> void:
	enemy_name = "Azure Slime"
	model_path = "res://assets/enemies/blue_slime/Slime_Blue.glb"
	max_health = 45.0
	detection_range = 9.5
	lose_aggro_range = 14.0
	attack_range = 1.85
	preferred_attack_distance = 1.45
	patrol_speed = 1.9
	chase_speed = 3.8
	attack_damage = 8.0
	attack_cooldown = 1.05
	telegraph_duration = 0.45
	body_radius = 0.45
	body_height = 0.95
	hitbox_size = Vector3(1.15, 0.95, 1.55)
	strip_hips_root_motion = false
	anim_map = {
		"ANIM_IDLE": "Idle",
		"ANIM_PATROL": "Walk",
		"ANIM_CHASE": "Run",
		"ANIM_ALERT": "Roar",
		"ANIM_TELEGRAPH": "Special",
		"ANIM_ATTACK": "Attack",
		"ANIM_HURT": "Hit",
		"ANIM_DEFEATED": "Death",
	}


func _ready() -> void:
	super._ready()
	_audio = AudioStreamPlayer3D.new()
	_audio.name = "SlimeAudio"
	_audio.max_distance = 18.0
	add_child(_audio)


func activate_melee_hitbox() -> void:
	super.activate_melee_hitbox()
	_play_sfx(SFX_ATTACK)


func _on_damaged(info: DamageInfo) -> void:
	super._on_damaged(info)
	_play_sfx(SFX_HIT)


func disable_for_defeat() -> void:
	_play_sfx(SFX_DEATH)
	super.disable_for_defeat()


func _play_sfx(path: String) -> void:
	if _audio == null or DisplayServer.get_name() == "headless":
		return
	if ResourceLoader.exists(path):
		var stream: AudioStream = load(path) as AudioStream
		if stream != null:
			_audio.stream = stream
			_audio.play()
