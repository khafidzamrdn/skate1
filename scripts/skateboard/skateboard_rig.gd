@tool
class_name SkateboardRig
extends Node3D

## Referensi komponen papan dan konvensi transform untuk Tahap 1/2.
##
## Root papan berada di tengah deck.
## - Nose menghadap -Z (Vector3.FORWARD).
## - Sumbu panjang papan adalah Z, lebar adalah X.
## - Kontak roda berada di y negatif terhadap root.
##
## Offset dihitung dari AABB mesh, jadi tetap benar jika ukuran primitif
## disesuaikan atau diganti dengan model lain.

const NOSE_AXIS := Vector3.FORWARD

const PART_PATHS := {
	"Deck": "Deck",
	"GripTape": "GripTape",
	"Nose": "Nose/NoseMesh",
	"Tail": "Tail/TailMesh",
}

const TRUCK_PATHS := {
	"TruckFront": "TruckFront",
	"TruckBack": "TruckBack",
}

const WHEEL_PATHS := {
	"WheelFL": "TruckFront/WheelFL",
	"WheelFR": "TruckFront/WheelFR",
	"WheelBL": "TruckBack/WheelBL",
	"WheelBR": "TruckBack/WheelBR",
}


func get_part(part_name: StringName) -> MeshInstance3D:
	var path: String = PART_PATHS.get(String(part_name), "")
	if path.is_empty():
		return null
	return get_node_or_null(NodePath(path)) as MeshInstance3D


func get_truck(truck_name: StringName) -> Node3D:
	var path: String = TRUCK_PATHS.get(String(truck_name), "")
	if path.is_empty():
		return null
	return get_node_or_null(NodePath(path)) as Node3D


func get_wheel(wheel_name: StringName) -> MeshInstance3D:
	var path: String = WHEEL_PATHS.get(String(wheel_name), "")
	if path.is_empty():
		return null
	return get_node_or_null(NodePath(path)) as MeshInstance3D


func get_wheels() -> Array[MeshInstance3D]:
	var wheels: Array[MeshInstance3D] = []
	for wheel_name in WHEEL_PATHS:
		var wheel := get_wheel(wheel_name)
		if wheel != null:
			wheels.append(wheel)
	return wheels


func get_deck_top_y() -> float:
	var deck := get_part("Deck")
	if deck == null:
		return 0.0
	return _relative_aabb(deck).end.y


func get_ride_surface_y() -> float:
	## Permukaan tempat kaki berpijak: bagian tertinggi deck + grip tape.
	var top := -INF
	for part_name in ["Deck", "GripTape"]:
		var part := get_part(part_name)
		if part != null:
			top = maxf(top, _relative_aabb(part).end.y)
	return 0.0 if top == -INF else top


func get_wheel_contact_y() -> float:
	var wheels := get_wheels()
	if wheels.is_empty():
		return 0.0
	var contact_y := INF
	for wheel in wheels:
		contact_y = minf(contact_y, _relative_aabb(wheel).position.y)
	return 0.0 if contact_y == INF else contact_y


func get_ground_offset() -> float:
	return -get_wheel_contact_y()


func get_character_mount_offset() -> float:
	return get_ride_surface_y() - get_wheel_contact_y()


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for part_name in PART_PATHS:
		if get_part(part_name) == null:
			errors.append("Missing board part: %s" % part_name)
	for truck_name in TRUCK_PATHS:
		if get_truck(truck_name) == null:
			errors.append("Missing truck: %s" % truck_name)
	for wheel_name in WHEEL_PATHS:
		if get_wheel(wheel_name) == null:
			errors.append("Missing wheel: %s" % wheel_name)
	return errors


func _relative_aabb(mesh: MeshInstance3D) -> AABB:
	var relative := global_transform.affine_inverse() * mesh.global_transform
	var source := mesh.get_aabb()
	var result := AABB()
	var has_point := false
	for x in [source.position.x, source.end.x]:
		for y in [source.position.y, source.end.y]:
			for z in [source.position.z, source.end.z]:
				var point: Vector3 = relative * Vector3(x, y, z)
				if has_point:
					result = result.expand(point)
				else:
					result = AABB(point, Vector3.ZERO)
					has_point = true
	return result


func _ready() -> void:
	if Engine.is_editor_hint():
		for error in validate():
			push_warning("SkateboardRig: %s" % error)
