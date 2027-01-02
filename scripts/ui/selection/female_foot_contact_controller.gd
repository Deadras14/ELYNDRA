class_name FemaleFootContactController
extends Node

## Dedicated Foot-Contact & Grounding Controller for the FEMALE HERO (HERO_FEMALE_ANIMATED.glb).
## Independently inspects the female Skeleton3D (311 bones), captures her canonical grounded
## stance, locks lower-body bone tracks to prevent foot sliding/floating/penetration, and
## provides live foot-contact drift telemetry without sharing state with MaleFootContactController.

const FEMALE_LOWER_BONES: Array[String] = [
	"Root",
	"Hips",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"LeftToes",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
	"RightToes",
]

var _skeleton: Skeleton3D = null
var _left_foot_idx: int = -1
var _right_foot_idx: int = -1
var _grounded_pose: Dictionary = {}


func bind_skeleton(skel: Skeleton3D) -> bool:
	_skeleton = skel
	_left_foot_idx = -1
	_right_foot_idx = -1
	if _skeleton == null:
		return false
	_left_foot_idx = _skeleton.find_bone("LeftFoot")
	_right_foot_idx = _skeleton.find_bone("RightFoot")
	return _left_foot_idx >= 0 and _right_foot_idx >= 0


func capture_grounded_stance(ref_anim: Animation) -> void:
	_grounded_pose.clear()
	if ref_anim == null:
		return
	for t in range(ref_anim.get_track_count()):
		var bname: String = _bone_from_path(ref_anim.track_get_path(t))
		if not FEMALE_LOWER_BONES.has(bname):
			continue
		if ref_anim.track_get_key_count(t) <= 0:
			continue
		var tt: Animation.TrackType = ref_anim.track_get_type(t)
		if tt == Animation.TYPE_POSITION_3D:
			_grounded_pose["pos:" + bname] = ref_anim.track_get_key_value(t, 0)
		elif tt == Animation.TYPE_ROTATION_3D:
			_grounded_pose["rot:" + bname] = ref_anim.track_get_key_value(t, 0)


func lock_animation_feet(anim: Animation) -> void:
	if anim == null:
		return
	for t in range(anim.get_track_count()):
		var bname: String = _bone_from_path(anim.track_get_path(t))
		if not FEMALE_LOWER_BONES.has(bname):
			continue
		var kc: int = anim.track_get_key_count(t)
		if kc <= 0:
			continue
		var tt: Animation.TrackType = anim.track_get_type(t)
		if tt == Animation.TYPE_POSITION_3D:
			var lock_p: Vector3 = _grounded_pose.get("pos:" + bname, anim.track_get_key_value(t, 0)) as Vector3
			for k in range(kc):
				anim.track_set_key_value(t, k, lock_p)
		elif tt == Animation.TYPE_ROTATION_3D:
			var lock_q: Quaternion = _grounded_pose.get("rot:" + bname, anim.track_get_key_value(t, 0)) as Quaternion
			for k in range(kc):
				anim.track_set_key_value(t, k, lock_q)


func get_foot_world_positions() -> Dictionary:
	if _skeleton == null or not is_instance_valid(_skeleton) or _left_foot_idx < 0 or _right_foot_idx < 0:
		return {"left": Vector3.ZERO, "right": Vector3.ZERO}
	return {
		"left": _skeleton.global_transform * _skeleton.get_bone_global_pose(_left_foot_idx).origin,
		"right": _skeleton.global_transform * _skeleton.get_bone_global_pose(_right_foot_idx).origin,
	}


func _bone_from_path(np: NodePath) -> String:
	var s: String = String(np)
	var colon: int = s.rfind(":")
	return s.substr(colon + 1) if colon >= 0 else s
