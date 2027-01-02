class_name DamageInfo
extends RefCounted

var amount: float = 0.0
var attack_id: StringName = StringName("")
var source: Node = null
var category: StringName = StringName("melee")
var knockback: Vector3 = Vector3.ZERO

static func create(p_amount: float, p_attack_id: StringName = StringName(""), p_source: Node = null, p_category: StringName = StringName("melee"), p_knockback: Vector3 = Vector3.ZERO) -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = p_amount
	info.attack_id = p_attack_id
	info.source = p_source
	info.category = p_category
	info.knockback = p_knockback
	return info