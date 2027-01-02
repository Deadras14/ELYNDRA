class_name QualitySettings
extends RefCounted

## Runtime visual quality profiles for Android/iOS vs Desktop.
## Controls actual rendering & density parameters (grass MultiMesh count,
## directional shadow distance, glow intensity, and water shader tier).

enum Profile { MOBILE_BALANCED, HIGH_QUALITY }

static var active_profile: Profile = Profile.HIGH_QUALITY


static func detect_default_profile() -> Profile:
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		active_profile = Profile.MOBILE_BALANCED
	else:
		active_profile = Profile.HIGH_QUALITY
	return active_profile


static func set_profile(profile: Profile) -> void:
	active_profile = profile


static func get_profile_name() -> String:
	return "Mobile Balanced" if active_profile == Profile.MOBILE_BALANCED else "High Quality"


static func get_grass_density_scale() -> float:
	return 0.45 if active_profile == Profile.MOBILE_BALANCED else 1.0


static func get_shadow_max_distance() -> float:
	return 45.0 if active_profile == Profile.MOBILE_BALANCED else 85.0


static func get_glow_intensity() -> float:
	return 0.16 if active_profile == Profile.MOBILE_BALANCED else 0.25


static func use_depth_water_shader() -> bool:
	return active_profile == Profile.HIGH_QUALITY


static func use_ssao() -> bool:
	return false


static func get_ambient_particle_count() -> int:
	return 10 if active_profile == Profile.MOBILE_BALANCED else 20


static func get_undergrowth_visibility_end() -> float:
	return 28.0 if active_profile == Profile.MOBILE_BALANCED else 46.0
