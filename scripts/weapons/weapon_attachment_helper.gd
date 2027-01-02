class_name WeaponAttachmentHelper
extends RefCounted

## Single-source helper for attaching DragonSword to HERO_MALE / HERO_FEMALE skeletons
## via BoneAttachment3D (RightHand when drawn, UpperChest when holstered).

const DRAGON_SWORD_SCENE_PATH := "res://scenes/weapons/DragonSword.tscn"


static func find_skeleton(root_node: Node) -> Skeleton3D:
	if root_node is Skeleton3D:
		return root_node as Skeleton3D
	for c in root_node.get_children():
		var found: Skeleton3D = find_skeleton(c)
		if found != null:
			return found
	return null


static func attach_dragon_sword(hero_root: Node, is_male: bool, showcase_mode: bool = false) -> Dictionary:
	var result: Dictionary = {
		"hand_attachment": null,
		"holster_attachment": null,
		"sword": null,
		"hand_bone": "",
	}
	if hero_root == null:
		return result
	var skel: Skeleton3D = find_skeleton(hero_root)
	if skel == null:
		push_warning("WeaponAttachmentHelper: no Skeleton3D found under %s" % hero_root.name)
		return result

	var hand_bone_name: String = "RightHand"
	if skel.find_bone(hand_bone_name) < 0:
		hand_bone_name = "J_Bip_R_Hand"
	if skel.find_bone(hand_bone_name) < 0:
		push_warning("WeaponAttachmentHelper: RightHand bone not found on %s" % skel.name)
		return result

	var holster_bone_name: String = "UpperChest"
	if skel.find_bone(holster_bone_name) < 0:
		holster_bone_name = "Chest"
	if skel.find_bone(holster_bone_name) < 0:
		holster_bone_name = "Spine"

	var hand_attach := BoneAttachment3D.new()
	hand_attach.name = "RightHandWeaponAttachment"
	hand_attach.bone_name = hand_bone_name
	skel.add_child(hand_attach)

	var holster_attach := BoneAttachment3D.new()
	holster_attach.name = "BackHolsterAttachment"
	holster_attach.bone_name = holster_bone_name
	skel.add_child(holster_attach)

	var sword_packed: PackedScene = load(DRAGON_SWORD_SCENE_PATH) as PackedScene
	if sword_packed == null:
		push_warning("WeaponAttachmentHelper: failed to load %s" % DRAGON_SWORD_SCENE_PATH)
		return result
	var sword: DragonSword = sword_packed.instantiate() as DragonSword
	sword.name = "EquippedDragonSword"
	sword.showcase_high_detail = showcase_mode
	hand_attach.add_child(sword)
	apply_drawn_transform(sword, is_male)

	result["hand_attachment"] = hand_attach
	result["holster_attachment"] = holster_attach
	result["sword"] = sword
	result["hand_bone"] = hand_bone_name
	return result


static func apply_drawn_transform(sword: Node3D, is_male: bool) -> void:
	if sword == null:
		return
	# Sword blade runs along -Y, pommel along +Y; RightHand +X points forward out of palm/thumb,
	# +Y runs down fingers. Rotating +90 deg around Z aligns blade forward along +X.
	if is_male:
		sword.position = Vector3(0.0, 0.085, 0.024)
		sword.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		sword.scale = Vector3.ONE * 0.88
	else:
		sword.position = Vector3(0.0, 0.072, 0.020)
		sword.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		sword.scale = Vector3.ONE * 0.80


static func apply_holstered_transform(sword: Node3D, is_male: bool) -> void:
	if sword == null:
		return
	# Diagonal across the hero's back attached to UpperChest
	var scl: float = 0.88 if is_male else 0.80
	sword.position = Vector3(0.08, 0.06, -0.18)
	sword.rotation_degrees = Vector3(8.0, 0.0, -34.0)
	sword.scale = Vector3.ONE * scl
