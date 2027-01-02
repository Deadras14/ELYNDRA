class_name QualitySettings
extends RefCounted

## 3-Tier Mobile & Desktop Graphics Presets:
## - PERFORMANCE: 30 FPS fallback / low-end mobile (reduced shadows, vegetation, particles, VFX cap)
## - BALANCED (alias MOBILE_BALANCED): standard mobile 30-60 FPS target
## - HIGH (alias HIGH_QUALITY): flagship mobile / desktop visual fidelity

enum Profile {
	PERFORMANCE = 0,
	BALANCED = 1,
	HIGH = 2,
	MOBILE_BALANCED = 1,
	HIGH_QUALITY = 2,
}

static var active_profile: Profile = Profile.HIGH


static func detect_default_profile() -> Profile:
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		active_profile = Profile.BALANCED
	else:
		active_profile = Profile.HIGH
	return active_profile


static func set_profile(profile: Profile) -> void:
	active_profile = profile
	if active_profile == Profile.PERFORMANCE:
		Engine.max_fps = 30
	else:
		Engine.max_fps = 0


static func get_profile_name() -> String:
	match active_profile:
		Profile.PERFORMANCE:
			return "Performance (30 FPS)"
		Profile.BALANCED:
			return "Balanced"
		_:
			return "High"


static func get_grass_density_scale() -> float:
	match active_profile:
		Profile.PERFORMANCE:
			return 0.28
		Profile.BALANCED:
			return 0.55
		_:
			return 1.0


static func get_shadow_max_distance() -> float:
	match active_profile:
		Profile.PERFORMANCE:
			return 32.0
		Profile.BALANCED:
			return 48.0
		_:
			return 85.0


static func get_glow_intensity() -> float:
	match active_profile:
		Profile.PERFORMANCE:
			return 0.10
		Profile.BALANCED:
			return 0.16
		_:
			return 0.24


static func use_depth_water_shader() -> bool:
	return active_profile == Profile.HIGH


static func use_ssao() -> bool:
	return false


static func get_ambient_particle_count() -> int:
	match active_profile:
		Profile.PERFORMANCE:
			return 6
		Profile.BALANCED:
			return 12
		_:
			return 24


static func get_undergrowth_visibility_end() -> float:
	match active_profile:
		Profile.PERFORMANCE:
			return 20.0
		Profile.BALANCED:
			return 30.0
		_:
			return 48.0


static func get_max_concurrent_vfx() -> int:
	match active_profile:
		Profile.PERFORMANCE:
			return 4
		Profile.BALANCED:
			return 6
		_:
			return 8
