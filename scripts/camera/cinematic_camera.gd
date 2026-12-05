class_name CinematicCamera
extends Camera3D

## Wide Cinematic Dynamic Camera untuk Tahap 3.
##
## Kamera mengikuti pemain dari belakang dengan jarak lebar, memperlebar jarak
## saat kecepatan naik, mengikuti belokan secara bertahap, memberi look-ahead,
## dan memakai satu raycast untuk menghindari tembok. Efek kamera dibuat ringan.

@export var target_path: NodePath

@export_group("Framing")
@export var base_distance := 7.2
@export var max_distance := 9.8
@export var base_height := 2.75
@export var look_height := 1.02
@export var side_offset := 0.32
@export var look_ahead := 1.1
@export var airborne_distance := 0.65
@export var airborne_height := 0.22

@export_group("Motion")
@export var follow_speed := 7.0
@export var turn_follow_speed := 2.4
@export var distance_response := 1.7
@export var look_response := 16.0

@export_group("FOV")
@export var base_fov := 68.0
@export var high_speed_fov := 76.0
@export var fov_response := 2.2
@export var prep_fov_reduction := 1.5

@export_group("Collision")
@export var collision_mask := 1
@export var collision_margin := 0.32
@export var min_collision_ratio := 0.16

@export_group("Landing Shake")
@export var landing_shake_strength := 0.055
@export var landing_shake_duration := 0.28

@export_group("Trick Prep")
@export var trick_prep_distance := 0.85

var _target: SkateboardController
var _initialized := false
var _yaw := 0.0
var _pivot := Vector3.ZERO
var _focus := Vector3.ZERO
var _distance := base_distance
var _collision_ratio := 1.0
var _obstructed := false
var _speed_ratio := 0.0
var _shake_timer := 0.0
var _shake_strength := 0.0
var _external_prep := false


func _ready() -> void:
	_resolve_target()
	if _target != null:
		_target.landed.connect(_on_landed)
		_initialized = false


func _physics_process(delta: float) -> void:
	if _target == null:
		_resolve_target()
		if _target == null:
			return
	var step := minf(delta, 0.05)
	var speed := _target.velocity.length()
	_speed_ratio = clampf(speed / maxf(
		_target.config.max_push_speed, 0.001), 0.0, 1.0)

	var heading := Vector3(_target.heading.x, 0.0, _target.heading.z)
	if heading.length_squared() < 0.0001:
		heading = -_target.global_transform.basis.z
		heading.y = 0.0
	if heading.length_squared() < 0.0001:
		heading = Vector3.FORWARD
	heading = heading.normalized()

	var desired_yaw := atan2(-heading.x, -heading.z)
	var raw_pivot := _target.global_position + Vector3.UP * look_height
	if _target.is_airborne():
		raw_pivot.y += airborne_height
	if not _initialized:
		_yaw = desired_yaw
		_pivot = raw_pivot
		_focus = raw_pivot
		_distance = _target_distance()
		_collision_ratio = 1.0
		_initialized = true
	else:
		var follow_weight := 1.0 - exp(-follow_speed * step)
		_pivot = _pivot.lerp(raw_pivot, follow_weight)
		_yaw = lerp_angle(_yaw, desired_yaw,
			1.0 - exp(-turn_follow_speed * step))

	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw)).normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var target_distance := _target_distance()
	_distance = lerpf(_distance, target_distance,
		1.0 - exp(-distance_response * step))

	var height_above := maxf(base_height - look_height, 0.8)
	if _target.is_airborne():
		height_above += airborne_height * 0.5
	var prep_active := _external_prep or _target.prep_active
	if prep_active:
		height_above -= 0.08

	var offset := -forward * _distance + right * side_offset \
		+ Vector3.UP * height_above
	var desired_position := _pivot + offset
	var allowed_ratio := _collision_ratio_for(desired_position, step)
	var camera_position := _pivot + offset * allowed_ratio

	global_position = camera_position
	var speed_look := look_ahead * _speed_ratio
	var look_base := _target.global_position + Vector3.UP * look_height
	if _target.is_airborne():
		look_base.y += airborne_height
	var focus_target := look_base + forward * speed_look
	_focus = _focus.lerp(focus_target, 1.0 - exp(-look_response * step))
	look_at(_focus, Vector3.UP)

	var target_fov := lerpf(base_fov, high_speed_fov, _speed_ratio)
	if prep_active:
		target_fov -= prep_fov_reduction
	fov = lerpf(fov, target_fov, 1.0 - exp(-fov_response * step))

	_update_shake(step)


func _target_distance() -> float:
	var distance := lerpf(base_distance, max_distance, _speed_ratio)
	if _target != null and _target.is_airborne():
		distance += airborne_distance
	if _external_prep or (_target != null and _target.prep_active):
		distance -= trick_prep_distance
	return maxf(distance, base_distance - trick_prep_distance - 0.4)


func _collision_ratio_for(desired_position: Vector3, delta: float) -> float:
	_obstructed = false
	var offset := desired_position - _pivot
	var length := offset.length()
	if length < 0.001:
		_collision_ratio = 1.0
		return 1.0

	var query := PhysicsRayQueryParameters3D.create(
		_pivot, desired_position, collision_mask)
	if _target is CollisionObject3D:
		query.exclude = [(_target as CollisionObject3D).get_rid()]
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var allowed_ratio := 1.0
	if not hit.is_empty():
		_obstructed = true
		var hit_position: Vector3 = hit["position"]
		var hit_distance := _pivot.distance_to(hit_position)
		var safe_distance := maxf(hit_distance - collision_margin, 0.4)
		allowed_ratio = clampf(safe_distance / length,
			min_collision_ratio, 1.0)
		_collision_ratio = minf(_collision_ratio, allowed_ratio)
	else:
		_collision_ratio = lerpf(_collision_ratio, 1.0,
			1.0 - exp(-6.0 * delta))
	return clampf(_collision_ratio, min_collision_ratio, 1.0)


func _update_shake(delta: float) -> void:
	if _shake_timer <= 0.0:
		h_offset = 0.0
		v_offset = 0.0
		return
	_shake_timer = maxf(0.0, _shake_timer - delta)
	var decay := _shake_timer / maxf(landing_shake_duration, 0.001)
	var phase := (1.0 - decay) * 46.0
	h_offset = sin(phase) * _shake_strength * decay
	v_offset = sin(phase * 0.73 + 1.3) * _shake_strength * 0.55 * decay


func _on_landed(impact_speed: float) -> void:
	trigger_landing_shake(impact_speed)


func trigger_landing_shake(impact_speed: float) -> void:
	if impact_speed < 0.6:
		return
	_shake_strength = clampf(impact_speed / 7.0, 0.2, 1.0) \
		* landing_shake_strength
	_shake_timer = landing_shake_duration


func _resolve_target() -> void:
	_target = get_node_or_null(target_path) as SkateboardController
	if _target == null:
		_target = get_tree().get_first_node_in_group(
			SkateboardController.GROUP_NAME) as SkateboardController


func set_trick_prep_active(active: bool) -> void:
	_external_prep = active


func get_telemetry() -> Dictionary:
	var actual_distance := 0.0
	if _target != null:
		actual_distance = global_position.distance_to(_target.global_position)
	return {
		"distance": _distance,
		"actual_distance": actual_distance,
		"fov": fov,
		"obstructed": _obstructed,
		"collision_ratio": _collision_ratio,
		"speed_ratio": _speed_ratio,
		"prep": _external_prep or (_target != null and _target.prep_active),
		"shake": _shake_timer > 0.0,
		"yaw": _yaw,
		"focus": _focus,
	}


func get_collision_ratio() -> float:
	return _collision_ratio


func is_obstructed() -> bool:
	return _obstructed
