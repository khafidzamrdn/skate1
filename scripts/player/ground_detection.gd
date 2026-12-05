class_name GroundDetection
extends Node

## Membaca state tanah dari CharacterBody3D setelah move_and_slide().
## Modul ini juga mendeteksi landing/left-ground dan friksi permukaan lewat
## metadata "surface_friction" pada collider (opsional).

signal landed(impact_speed: float)
signal left_ground

@export var body_path: NodePath

var is_grounded := false
var floor_normal := Vector3.UP
var floor_angle_degrees := 0.0
var surface_friction := 1.0
var landing_impact := 0.0
var just_landed := false
var just_left_ground := false
var air_time := 0.0

var _body: CharacterBody3D
var _was_grounded := false
var _last_air_velocity_y := 0.0


func _ready() -> void:
	_body = get_node_or_null(body_path) as CharacterBody3D
	if _body == null:
		_body = get_parent() as CharacterBody3D
	if _body == null:
		push_warning("GroundDetection: CharacterBody3D tidak ditemukan")


func update_from_body(previous_velocity: Vector3, delta: float) -> void:
	just_landed = false
	just_left_ground = false
	if _body == null:
		return

	var grounded := _body.is_on_floor()
	if grounded:
		var normal := _body.get_floor_normal()
		if normal.length_squared() > 0.0001:
			floor_normal = normal.normalized()
		else:
			floor_normal = Vector3.UP
		floor_angle_degrees = rad_to_deg(acos(clampf(floor_normal.dot(Vector3.UP), -1.0, 1.0)))
		surface_friction = _read_surface_friction()
		air_time = 0.0

	if grounded and not _was_grounded:
		just_landed = true
		landing_impact = maxf(0.0, -_last_air_velocity_y)
		landed.emit(landing_impact)
	elif not grounded and _was_grounded:
		just_left_ground = true
		left_ground.emit()

	if not grounded:
		air_time += delta
		_last_air_velocity_y = previous_velocity.y

	is_grounded = grounded
	_was_grounded = grounded


func reset_state() -> void:
	is_grounded = false
	floor_normal = Vector3.UP
	floor_angle_degrees = 0.0
	surface_friction = 1.0
	landing_impact = 0.0
	just_landed = false
	just_left_ground = false
	air_time = 0.0
	_was_grounded = false
	_last_air_velocity_y = 0.0


func get_state_name() -> String:
	return "GROUNDED" if is_grounded else "AIR"


func _read_surface_friction() -> float:
	var collision := _body.get_last_slide_collision()
	if collision == null:
		return 1.0
	var collider := collision.get_collider()
	if collider != null and collider.has_meta("surface_friction"):
		return float(collider.get_meta("surface_friction"))
	return 1.0
