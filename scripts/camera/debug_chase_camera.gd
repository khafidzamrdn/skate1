class_name DebugChaseCamera
extends Camera3D

## Kamera uji sederhana: mengikuti pemain dari belakang.
## Hanya untuk scene pengujian Tahap 2, bukan kamera final.

@export var target_path: NodePath
@export var distance := 6.5
@export var height := 3.2
@export var follow_speed := 5.0
@export var look_height := 0.9

var _target: Node3D


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		_target = get_tree().get_first_node_in_group(
			SkateboardController.GROUP_NAME) as Node3D
	if _target != null:
		global_position = _desired_position()
		_look_at_target()


func _physics_process(delta: float) -> void:
	if _target == null:
		return
	var weight := 1.0 - exp(-follow_speed * delta)
	global_position = global_position.lerp(_desired_position(), weight)
	_look_at_target()


func _desired_position() -> Vector3:
	var behind := _target.global_transform.basis.z
	behind.y = 0.0
	if behind.length_squared() < 0.0001:
		behind = Vector3.BACK
	return _target.global_position + behind.normalized() * distance \
		+ Vector3.UP * height


func _look_at_target() -> void:
	look_at(_target.global_position + Vector3.UP * look_height, Vector3.UP)
