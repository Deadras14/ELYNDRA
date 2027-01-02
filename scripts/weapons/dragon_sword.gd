class_name DragonSword
extends Node3D

## Reusable Dragon Sword weapon scene with mobile-optimized LOD0–LOD3 visibility ranges.
## Never uses Dragon-Sword_LOD0_Collision.glb as a held static physics body.
## Blade extends along -Y (0.0 to -0.918m), pommel along +Y (0.0 to +0.305m).

const LOD0_PATH := "res://assets/weapons/dragon_sword/Dragon-Sword_LOD0.glb"
const LOD1_PATH := "res://assets/weapons/dragon_sword/Dragon-Sword_LOD1.glb"
const LOD2_PATH := "res://assets/weapons/dragon_sword/Dragon-Sword_LOD2.glb"
const LOD3_PATH := "res://assets/weapons/dragon_sword/Dragon-Sword_LOD3.glb"

@export var showcase_high_detail: bool = false

var blade_center_marker: Marker3D
var blade_tip_marker: Marker3D
var _lod_nodes: Array[Node3D] = []


func _ready() -> void:
	_build_lod_hierarchy()
	_build_blade_markers()


func _build_lod_hierarchy() -> void:
	var lod_specs: Array = []
	if showcase_high_detail:
		# Close-up Character Selection showcase uses full LOD0
		lod_specs = [[LOD0_PATH, "LOD0", 0.0, 0.0]]
	else:
		# Gameplay mobile-optimized LOD0 -> LOD1 -> LOD2 -> LOD3 switching
		lod_specs = [
			[LOD0_PATH, "LOD0", 0.0, 4.5],
			[LOD1_PATH, "LOD1", 4.5, 12.0],
			[LOD2_PATH, "LOD2", 12.0, 24.0],
			[LOD3_PATH, "LOD3", 24.0, 60.0],
		]

	for spec in lod_specs:
		var path: String = String(spec[0])
		var lod_name: String = String(spec[1])
		var r_begin: float = float(spec[2])
		var r_end: float = float(spec[3])
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			push_warning("DragonSword: missing LOD model %s" % path)
			continue
		var inst: Node3D = packed.instantiate() as Node3D
		inst.name = lod_name
		_configure_lod_meshes(inst, r_begin, r_end, lod_name == "LOD0" or lod_name == "LOD1")
		add_child(inst)
		_lod_nodes.append(inst)


func _configure_lod_meshes(node: Node, r_begin: float, r_end: float, cast_shadows: bool) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.add_to_group(&"vulnalux_no_flash")
		mi.visibility_range_begin = r_begin
		mi.visibility_range_end = r_end
		if r_end > 0.0:
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_configure_lod_meshes(c, r_begin, r_end, cast_shadows)


func _build_blade_markers() -> void:
	blade_center_marker = Marker3D.new()
	blade_center_marker.name = "BladeCenter"
	blade_center_marker.position = Vector3(0.0, -0.52, 0.0)
	add_child(blade_center_marker)

	blade_tip_marker = Marker3D.new()
	blade_tip_marker.name = "BladeTip"
	blade_tip_marker.position = Vector3(0.0, -0.92, 0.0)
	add_child(blade_tip_marker)


func get_lod_count() -> int:
	return _lod_nodes.size()
