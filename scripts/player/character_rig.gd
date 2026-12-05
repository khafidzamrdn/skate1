@tool
class_name CharacterRig
extends Node3D

## Rig transform berbasis Node3D untuk Tahap 1.
##
## Struktur ini sengaja memakai joint Node3D (bukan Skeleton3D skinned) agar
## model primitif bisa dibuka tanpa pipeline impor. Nama joint dipertahankan
## agar scene bisa diganti dengan model GLB/Skeleton3D di tahap berikutnya.
##
## Root karakter berada di titik kontak kaki (y = 0) dan menghadap -Z.

const JOINT_PATHS := {
	"Hips": "Hips",
	"Spine": "Hips/Spine",
	"Chest": "Hips/Spine/Chest",
	"Neck": "Hips/Spine/Chest/Neck",
	"Head": "Hips/Spine/Chest/Neck/Head",
	"Shoulder.L": "Hips/Spine/Chest/Shoulder.L",
	"UpperArm.L": "Hips/Spine/Chest/Shoulder.L/UpperArm.L",
	"LowerArm.L": "Hips/Spine/Chest/Shoulder.L/UpperArm.L/LowerArm.L",
	"Hand.L": "Hips/Spine/Chest/Shoulder.L/UpperArm.L/LowerArm.L/Hand.L",
	"Shoulder.R": "Hips/Spine/Chest/Shoulder.R",
	"UpperArm.R": "Hips/Spine/Chest/Shoulder.R/UpperArm.R",
	"LowerArm.R": "Hips/Spine/Chest/Shoulder.R/UpperArm.R/LowerArm.R",
	"Hand.R": "Hips/Spine/Chest/Shoulder.R/UpperArm.R/LowerArm.R/Hand.R",
	"Thigh.L": "Hips/Thigh.L",
	"Shin.L": "Hips/Thigh.L/Shin.L",
	"Foot.L": "Hips/Thigh.L/Shin.L/Foot.L",
	"Thigh.R": "Hips/Thigh.R",
	"Shin.R": "Hips/Thigh.R/Shin.R",
	"Foot.R": "Hips/Thigh.R/Shin.R/Foot.R",
}

const MANTLE_BONE_PATHS := {
	"MantleRoot": "Hips/Spine/Chest/Mantle/MantleRoot",
	"MantleMid": "Hips/Spine/Chest/Mantle/MantleRoot/MantleMid",
	"MantleEnd": "Hips/Spine/Chest/Mantle/MantleRoot/MantleMid/MantleEnd",
}

const MANTLE_PATH := "Hips/Spine/Chest/Mantle"


func get_joint(joint_name: StringName) -> Node3D:
	var path: String = JOINT_PATHS.get(String(joint_name), "")
	if path.is_empty():
		return null
	return get_node_or_null(NodePath(path)) as Node3D


func get_joints() -> Array[Node3D]:
	var joints: Array[Node3D] = []
	for joint_name in JOINT_PATHS:
		var joint := get_joint(joint_name)
		if joint != null:
			joints.append(joint)
	return joints


func get_mantle_node() -> Node3D:
	return get_node_or_null(NodePath(MANTLE_PATH)) as Node3D


func get_mantle_bone(bone_name: StringName) -> Node3D:
	var path: String = MANTLE_BONE_PATHS.get(String(bone_name), "")
	if path.is_empty():
		return null
	return get_node_or_null(NodePath(path)) as Node3D


func get_mantle_bones() -> Array[Node3D]:
	var bones: Array[Node3D] = []
	for bone_name in MANTLE_BONE_PATHS:
		var bone := get_mantle_bone(bone_name)
		if bone != null:
			bones.append(bone)
	return bones


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for joint_name in JOINT_PATHS:
		if get_joint(joint_name) == null:
			errors.append("Missing joint: %s" % joint_name)
	if get_mantle_node() == null:
		errors.append("Missing mantle subtree: %s" % MANTLE_PATH)
	for bone_name in MANTLE_BONE_PATHS:
		if get_mantle_bone(bone_name) == null:
			errors.append("Missing mantle bone: %s" % bone_name)
	return errors


func _ready() -> void:
	if Engine.is_editor_hint():
		for error in validate():
			push_warning("CharacterRig: %s" % error)
