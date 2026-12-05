class_name CapeController
extends Node3D

## Simulasi mantel ringan untuk Tahap 3.
##
## Tiga bone mantel (`MantleRoot`, `MantleMid`, `MantleEnd`) digerakkan oleh
## spring sudut sederhana. Bagian atas hanya bergerak sedikit, sedangkan bagian
## bawah memiliki respons dan lag lebih besar. Tidak ada cloth physics.

const DEFAULT_CONFIG_PATH := "res://resources/player/cape_config_default.tres"

@export var player_path: NodePath
@export var character_path: NodePath
@export var config: CapeConfig

var _player: SkateboardController
var _character: Node3D
var _rig: CharacterRig
var _bones: Array[Node3D] = []
var _rest_rotations: Array[Vector3] = []
var _angles: Array[Vector3] = []
var _angular_velocities: Array[Vector3] = []
var _response_factors: Array[float] = []
var _stiffness_scales: Array[float] = []
var _damping_scales: Array[float] = []
var _last_local_velocity := Vector3.ZERO
var _last_heading_yaw := 0.0
var _time := 0.0
var _landing_kick := 0.0
var _lod_factor := 1.0
var _initialized := false
var _simulating := false


func _ready() -> void:
	if config == null:
		config = load(DEFAULT_CONFIG_PATH) as CapeConfig
	if config == null:
		config = CapeConfig.new()
		push_warning("CapeController: config default tidak ditemukan")
	_resolve_nodes()
	if _rig == null:
		push_warning("CapeController: CharacterRig tidak ditemukan")
		return
	_collect_bones()
	if _player != null:
		_player.landed.connect(_on_landed)


func _physics_process(delta: float) -> void:
	if _bones.is_empty():
		_resolve_nodes()
		if _rig == null:
			return
		_collect_bones()
	if _bones.is_empty():
		return
	if _player == null:
		_resolve_nodes()
		if _player == null:
			return

	var step := minf(delta, 0.05)
	_time += step
	_update_lod()
	if not _initialized:
		_last_local_velocity = _local_velocity()
		_last_heading_yaw = _heading_yaw()
		_initialized = true

	if _lod_factor <= 0.001:
		_simulating = false
		_settle_to_rest(step)
		return
	_simulating = true

	var local_velocity := _local_velocity()
	var local_acceleration := (local_velocity - _last_local_velocity) / step
	local_acceleration = _clamp_vector(local_acceleration,
		Vector3.ONE * 35.0)
	_last_local_velocity = local_velocity

	var heading_yaw := _heading_yaw()
	var yaw_rate := clampf(
		wrapf(heading_yaw - _last_heading_yaw, -PI, PI) / step, -5.0, 5.0)
	_last_heading_yaw = heading_yaw

	var target := _build_target(local_velocity, local_acceleration, yaw_rate)
	target *= _lod_factor
	var max_angle := config.get_max_movement_angle()
	target = _clamp_vector(target, Vector3.ONE * max_angle)

	for index in _bones.size():
		var factor := _response_factors[index]
		var bone_target := _clamp_vector(target * factor,
			Vector3.ONE * max_angle * factor)
		_simulate_bone(index, bone_target, step)
		_apply_bone(index)

	_landing_kick = move_toward(_landing_kick, 0.0, step * 1.8)


func _resolve_nodes() -> void:
	if _player == null:
		_player = get_node_or_null(player_path) as SkateboardController
		if _player == null:
			_player = get_tree().get_first_node_in_group(
				SkateboardController.GROUP_NAME) as SkateboardController
	if _character == null:
		_character = get_node_or_null(character_path) as Node3D
		if _character == null and _player != null:
			_character = _player.get_node_or_null("Visual/Rider") as Node3D
	if _character != null and _rig == null:
		_rig = _character.get_node_or_null("Rig") as CharacterRig


func _collect_bones() -> void:
	_bones.clear()
	_rest_rotations.clear()
	_angles.clear()
	_angular_velocities.clear()
	_response_factors = [config.root_response, config.mid_response,
		config.end_response]
	_stiffness_scales = [1.45, 1.0, 0.72]
	_damping_scales = [1.3, 1.0, 0.82]

	for bone_name in [&"MantleRoot", &"MantleMid", &"MantleEnd"]:
		var bone := _rig.get_mantle_bone(bone_name)
		if bone == null:
			continue
		_bones.append(bone)
		_rest_rotations.append(bone.rotation)
		_angles.append(Vector3.ZERO)
		_angular_velocities.append(Vector3.ZERO)
	if _bones.size() != 3:
		push_warning("CapeController: rantai mantel tidak lengkap")
		_bones.clear()


func _update_lod() -> void:
	_lod_factor = 1.0
	var camera := get_viewport().get_camera_3d()
	if camera == null or _character == null:
		return
	var distance := camera.global_position.distance_to(_character.global_position)
	if distance <= config.lod_start_distance:
		return
	var span := maxf(config.lod_end_distance - config.lod_start_distance, 0.001)
	_lod_factor = 1.0 - clampf(
		(distance - config.lod_start_distance) / span, 0.0, 1.0)


func _build_target(local_velocity: Vector3, local_acceleration: Vector3,
		yaw_rate: float) -> Vector3:
	var speed_ratio := clampf(_player.velocity.length() / 12.0, 0.0, 1.0)
	var speed_weight := lerpf(0.55, 1.0, speed_ratio)
	var target := Vector3.ZERO

	# Gerak lokal karakter: +X adalah arah laju papan karena rider menyamping.
	target.z -= local_velocity.x * config.movement_response * speed_weight
	target.x -= local_velocity.z * config.movement_response * speed_weight
	target.y -= yaw_rate * config.movement_response * 1.6

	target.z -= local_acceleration.x * config.acceleration_response
	target.x -= local_acceleration.z * config.acceleration_response

	var wind := config.wind_direction
	if wind.length_squared() > 0.0001:
		wind = wind.normalized()
	var gust := 1.0 + config.wind_gust_amount * (
		sin(_time * 0.8) * 0.65 + sin(_time * 1.9 + 1.1) * 0.35)
	var wind_local := _character.global_transform.basis.inverse() \
		* wind * config.wind_influence * gust
	target.z += wind_local.x
	target.x -= wind_local.z

	if _player.is_airborne():
		target.x -= config.air_response * 0.65
		target.x += sin(_time * 6.7) * 0.018
		target.z += sin(_time * 4.9 + 0.8) * 0.024
		target.y += sin(_time * 5.7 + 1.7) * 0.02

	target.x += _landing_kick * config.landing_impulse
	return target


func _simulate_bone(index: int, target: Vector3, delta: float) -> void:
	var stiffness := config.stiffness * _stiffness_scales[index]
	var damping := config.damping * _damping_scales[index]
	var angle := _angles[index]
	var velocity := _angular_velocities[index]
	velocity += ((target - angle) * stiffness - velocity * damping) * delta
	angle += velocity * delta
	var max_angle := config.get_max_movement_angle() \
		* _response_factors[index] * 1.08
	angle = _clamp_vector(angle, Vector3.ONE * max_angle)
	_angles[index] = angle
	_angular_velocities[index] = velocity


func _apply_bone(index: int) -> void:
	if index >= _bones.size():
		return
	_bones[index].rotation = _rest_rotations[index] + _angles[index]


func _settle_to_rest(delta: float) -> void:
	var still := true
	for index in _bones.size():
		var angle := _angles[index]
		var velocity := _angular_velocities[index]
		angle = angle.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
		velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-10.0 * delta))
		_angles[index] = angle
		_angular_velocities[index] = velocity
		_apply_bone(index)
		if angle.length_squared() > 0.000001 or velocity.length_squared() > 0.0001:
			still = false
	if still:
		reset_to_rest()


func _local_velocity() -> Vector3:
	if _character == null or _player == null:
		return Vector3.ZERO
	return _character.global_transform.basis.inverse() * _player.velocity


func _heading_yaw() -> float:
	if _player == null:
		return 0.0
	var flat := Vector3(_player.heading.x, 0.0, _player.heading.z)
	if flat.length_squared() < 0.0001:
		return 0.0
	return atan2(-flat.x, -flat.z)


func _on_landed(impact_speed: float) -> void:
	if impact_speed < 0.6:
		return
	_landing_kick = clampf(impact_speed / 7.0, 0.1, 1.0)
	for index in _angular_velocities.size():
		_angular_velocities[index].x += _landing_kick * 0.9 \
			* _response_factors[index]


func reset_to_rest() -> void:
	for index in _bones.size():
		_angles[index] = Vector3.ZERO
		_angular_velocities[index] = Vector3.ZERO
		_bones[index].rotation = _rest_rotations[index]
	_landing_kick = 0.0


func set_simulation_enabled(enabled: bool) -> void:
	set_physics_process(enabled)
	if not enabled:
		reset_to_rest()


func get_bone_angle(bone_name: StringName) -> Vector3:
	var index := _bone_index(bone_name)
	if index < 0:
		return Vector3.ZERO
	return _angles[index]


func get_bone_angles() -> Dictionary:
	return {
		"MantleRoot": get_bone_angle(&"MantleRoot"),
		"MantleMid": get_bone_angle(&"MantleMid"),
		"MantleEnd": get_bone_angle(&"MantleEnd"),
	}


func get_lod_factor() -> float:
	return _lod_factor


func is_simulating() -> bool:
	return _simulating


func _bone_index(bone_name: StringName) -> int:
	var expected := String(bone_name)
	for index in _bones.size():
		if _bones[index].name == expected:
			return index
	return -1


func _clamp_vector(value: Vector3, limit: Vector3) -> Vector3:
	return Vector3(
		clampf(value.x, -limit.x, limit.x),
		clampf(value.y, -limit.y, limit.y),
		clampf(value.z, -limit.z, limit.z))
