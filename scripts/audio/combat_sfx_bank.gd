class_name CombatSFXBank
extends Node

## Lightweight procedural AudioStreamWAV synthesizer (zero external audio files).
## Generates short cached one-shots and plays them through a small pooled set
## of AudioStreamPlayer nodes. Automatically silent in headless runs.

@export var muted: bool = false
@export var volume_db: float = -8.0

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 6

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		muted = true
	_generate_all_streams()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPlayer_%d" % i
		p.volume_db = volume_db
		add_child(p)
		_pool.append(p)


func bind_feedback(feedback: CombatFeedback, abilities: PlayerAbilityController = null) -> void:
	if feedback != null:
		if not feedback.sfx_swing.is_connected(_on_swing):
			feedback.sfx_swing.connect(_on_swing)
		if not feedback.sfx_hit_light.is_connected(_on_hit_light):
			feedback.sfx_hit_light.connect(_on_hit_light)
		if not feedback.sfx_hit_heavy.is_connected(_on_hit_heavy):
			feedback.sfx_hit_heavy.connect(_on_hit_heavy)
		if not feedback.sfx_block.is_connected(_on_block):
			feedback.sfx_block.connect(_on_block)
		if not feedback.sfx_dodge.is_connected(_on_dodge):
			feedback.sfx_dodge.connect(_on_dodge)
		if not feedback.sfx_hurt.is_connected(_on_hurt):
			feedback.sfx_hurt.connect(_on_hurt)
		if not feedback.sfx_enemy_defeated.is_connected(_on_enemy_defeated):
			feedback.sfx_enemy_defeated.connect(_on_enemy_defeated)
	if abilities != null:
		if not abilities.sfx_ability_cast.is_connected(_on_ability_cast):
			abilities.sfx_ability_cast.connect(_on_ability_cast)
		if not abilities.ability_hit.is_connected(_on_ability_hit):
			abilities.ability_hit.connect(_on_ability_hit)
		if not abilities.ward_state_changed.is_connected(_on_ward_changed):
			abilities.ward_state_changed.connect(_on_ward_changed)


func play_sfx(id: StringName, pitch_jitter: float = 0.06) -> void:
	if muted or not _streams.has(id) or _pool.is_empty():
		return
	var player: AudioStreamPlayer = _pool[_pool_idx % _pool.size()]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	player.stream = _streams[id] as AudioStreamWAV
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()


func _generate_all_streams() -> void:
	_streams[&"swing"] = _make_sweep(0.11, 420.0, 140.0, 0.35, 0.65)
	_streams[&"hit_light"] = _make_sweep(0.09, 240.0, 75.0, 0.55, 0.45)
	_streams[&"hit_heavy"] = _make_sweep(0.18, 160.0, 48.0, 0.72, 0.35)
	_streams[&"block"] = _make_sweep(0.14, 920.0, 480.0, 0.45, 0.15)
	_streams[&"dodge"] = _make_sweep(0.12, 320.0, 180.0, 0.28, 0.85)
	_streams[&"hurt"] = _make_sweep(0.14, 190.0, 95.0, 0.48, 0.30)
	_streams[&"defeat"] = _make_sweep(0.32, 320.0, 82.0, 0.50, 0.20)
	_streams[&"ember_cast"] = _make_sweep(0.18, 520.0, 210.0, 0.42, 0.55)
	_streams[&"frost_cast"] = _make_sweep(0.26, 1180.0, 620.0, 0.40, 0.25)
	_streams[&"ward_on"] = _make_sweep(0.28, 380.0, 760.0, 0.38, 0.10)
	_streams[&"ability_hit"] = _make_sweep(0.14, 340.0, 110.0, 0.58, 0.40)


func _make_sweep(duration: float, f_start: float, f_end: float, amp: float, noise_mix: float) -> AudioStreamWAV:
	var count: int = maxi(int(duration * float(SAMPLE_RATE)), 64)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f_start + f_end * 7.0)
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(f_start, f_end, t)
		phase += (TAU * freq) / float(SAMPLE_RATE)
		var env: float = (1.0 - t) * (1.0 - t)
		var tone: float = sin(phase)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var sample: float = clampf((tone * (1.0 - noise_mix) + noise * noise_mix) * env * amp, -1.0, 1.0)
		var pcm: int = int(sample * 32767.0)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _on_swing(_attack_id: String) -> void:
	play_sfx(&"swing")

func _on_hit_light(_pos: Vector3) -> void:
	play_sfx(&"hit_light")

func _on_hit_heavy(_pos: Vector3) -> void:
	play_sfx(&"hit_heavy")

func _on_block(_pos: Vector3) -> void:
	play_sfx(&"block")

func _on_dodge() -> void:
	play_sfx(&"dodge")

func _on_hurt(_pos: Vector3) -> void:
	play_sfx(&"hurt")

func _on_enemy_defeated(_name: String, _pos: Vector3) -> void:
	play_sfx(&"defeat", 0.03)

func _on_ability_cast(ability_id: StringName) -> void:
	if ability_id == &"ember_bolt":
		play_sfx(&"ember_cast")
	elif ability_id == &"frost_pulse":
		play_sfx(&"frost_cast")
	elif ability_id == &"aegis_ward":
		play_sfx(&"ward_on", 0.02)

func _on_ability_hit(_ability_id: StringName, _target: Node, _actual: float) -> void:
	play_sfx(&"ability_hit")

func _on_ward_changed(active: bool, _remaining: float) -> void:
	if active:
		play_sfx(&"ward_on", 0.02)
