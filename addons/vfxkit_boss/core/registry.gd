class_name VfxBossRegistry
extends RefCounted
## Effect id -> scene path, by rule: effects/<id>/<id>.tscn. Dropping an effect folder in is all it takes to add an id.
## SCENES is only for a scene kept somewhere else.

const SCENES := {}

const RULE := "res://addons/vfxkit_boss/effects/%s/%s.tscn"

static func path_of(id: StringName) -> String:
	var path: String = SCENES.get(id, "")
	if path.is_empty():
		var by_rule := RULE % [id, id]
		if ResourceLoader.exists(by_rule):
			path = by_rule
	return path
