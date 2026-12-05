class_name FallRagdoll
extends Node3D

## Ragdoll prosedural ringan untuk Stage 4.
##
## Bukan simulasi rigid body penuh. Saat fall dipicu, modul ini:
## - mematikan animator rider dan menggerakkan joint dengan spring teredam,
## - memiringkan root rider mengikuti momentum,
## - melepaskan papan dari rangka rider dan mengintegrasikannya secara
##   balistik sederhana,
## - lalu mengembalikan semuanya dengan halus saat recovery.
##
## Hanya node ini yang bekerja saat fall, sehingga biaya CPU kembali nol ketika
## pemain sedang bermain normal. Tidak ada rigid body tambahan, cocok untuk
## Android kelas menengah.

signal finished
signal state_changed(state_name: String)

@export var player_path: NodePath = NodePath("..")
@export var visual_path: NodePath = NodePath("../Visual")
@export var rider_path: NodePath = NodePath("../Visual/Rider")
@export var board_path: NodePath = NodePath("../Visual/Skateboard")
@export var animator_path: NodePath = NodePath("../Visual/RiderAnimator")
@export var fall_duration := 1.25
@export var recovery_duration := 0.45
@export var gravity := 18.0
@export var board_bounce := 0.34
@export var joint_spring := 90.0
@export var joint_damping := 8.5

var _player: SkateboardController
var _visual: Node3D
var _rider: Node3D
var _board: Node3D
var _animator: RiderAnimator

var _base_captured := false
var _rider_base_position := Vector3.ZERO
var _rider_base_rotation := Vector3.ZERO
var _board_base_position := Vector3.ZERO
var _board_base_rotation := Vector3.ZERO

var _active := false
var _fallen := false
var _recovering := false
var _finished_emitted := false
var _time := 0.0
var _recovery_time := 0.0
var _last_reason := ""

var _fall_forward := 0.0
var _fall_side := 0.0
var _fall_strength := 1.0
var _board_reparented := false
var _board_velocity := Vector3.ZERO
var _board_angular := Vector3.ZERO
var _ground_y := 0.0

var _joints: Dictionary = {}
var _joint_base: Dictionary = {}
var _joint_current: Dictionary = {}
var _joint_velocity: Dictionary = {}
var _joint_target: Dictionary = {}


func _ready() -> void:
	_resolve_nodes()
	_capture_bases()
	set_physics_process(true)


func _resolve_nodes() -> void:
	if _player == null:
		_player = get_node_or_null(player_path) as SkateboardController
	if _visual == null:
		_visual = get_node_or_null(visual_path) as Node3D
	if _rider == null:
		_rider = get_node_or_null(rider_path) as Node3D
	if _board == null:
		_board = get_node_or_null(board_path) as Node3D
	if _animator == null:
		_animator = get_node_or_null(animator_path) as RiderAnimator


func _capture_bases() -> void:
	if _base_captured:
		return
	_resolve_nodes()
	if _rider == null or _board == null:
		return
	_rider_base_position = _rider.position
	_rider_base_rotation = _rider.rotation
	_board_base_position = _board.position
	_board_base_rotation = _board.rotation
	_base_captured = true


func start(fall_velocity: Vector3, reason := "") -> void:
	_resolve_nodes()
	_capture_bases()
	if _rider == null or _board == null:
		return
	_active = true
	_fallen = false
	_recovering = false
	_finished_emitted = false
	_time = 0.0
	_recovery_time = 0.0
	_last_reason = reason

	var speed := fall_velocity.length()
	_fall_strength = clampf(speed / 8.0, 0.4, 1.45)
	var world_direction := Vector3(fall_velocity.x, 0.0, fall_velocity.z)
	if world_direction.length_squared() < 0.0001:
		world_direction = -_visual.global_transform.basis.z \
			if _visual != null else Vector3.FORWARD
	world_direction.y = 0.0
	world_direction = world_direction.normalized()

	var local_direction := world_direction
	if _visual != null:
		local_direction = _visual.global_transform.basis.inverse() * world_direction
		local_direction.y = 0.0
		if local_direction.length_squared() < 0.0001:
			local_direction = Vector3.FORWARD
		local_direction = local_direction.normalized()
	_fall_forward = -local_direction.z
	_fall_side = local_direction.x

	_ground_y = _sample_ground_y()
	_prepare_joints()
	if _animator != null:
		_animator.set_physics_process(false)

	# Papan lepas dari Visual dan bergerak sendiri di world space.
	if _board.get_parent() == _visual:
		var scene_parent := _player.get_parent() if _player != null else get_parent()
		if scene_parent != null:
			_board.reparent(scene_parent, true)
			_board_reparented = true
	_board_velocity = fall_velocity * 0.45 + world_direction * (1.2 + speed * 0.08) \
		+ Vector3.UP * (1.4 + speed * 0.12)
	_board_angular = Vector3(
		(3.2 + 2.0 * _fall_forward) * _fall_strength,
		(4.5 * _fall_side + 2.0) * _fall_strength,
		(-4.0 * _fall_forward + 1.5) * _fall_strength)

	state_changed.emit("falling")


func _physics_process(delta: float) -> void:
	if not _active:
		return
	if _recovering:
		_step_recovery(delta)
		return
	if _fallen:
		return

	_time += delta
	var collapse := clampf(_time / 0.48, 0.0, 1.0)
	_animate_rider(collapse, delta)
	_animate_board(delta)

	if _time >= fall_duration and not _finished_emitted:
		_finished_emitted = true
		_fallen = true
		state_changed.emit("fallen")
		finished.emit()


func _prepare_joints() -> void:
	_joints.clear()
	_joint_base.clear()
	_joint_current.clear()
	_joint_velocity.clear()
	_joint_target.clear()
	var rig := _rider.get_node_or_null("Rig") as CharacterRig
	if rig == null:
		return
	for joint_name in CharacterRig.JOINT_PATHS:
		var joint := rig.get_joint(StringName(joint_name))
		if joint == null:
			continue
		_joints[joint_name] = joint
		_joint_base[joint_name] = joint.rotation
		_joint_current[joint_name] = joint.rotation
		_joint_velocity[joint_name] = Vector3.ZERO
		_joint_target[joint_name] = joint.rotation


func _animate_rider(collapse: float, delta: float) -> void:
	var strength := _fall_strength
	var settle := 0.0
	if collapse >= 1.0:
		settle = sin(_time * 8.0) * 0.035 * maxf(0.0, 1.0 - _time / fall_duration)

	_rider.position = _rider_base_position + Vector3(
		_fall_side * 0.10 * collapse,
		-0.04 * collapse,
		_fall_forward * 0.08 * collapse)
	_rider.rotation = _rider_base_rotation + Vector3(
		-_fall_forward * 1.18 * strength * collapse + settle,
		0.0,
		-_fall_side * 1.30 * strength * collapse - settle * 0.7)

	_build_joint_targets(collapse, strength)
	for joint_name in _joints:
		var target: Vector3 = _joint_target[joint_name]
		var current: Vector3 = _joint_current[joint_name]
		var velocity: Vector3 = _joint_velocity[joint_name]
		velocity += (target - current) * joint_spring * delta
		velocity *= exp(-joint_damping * delta)
		if velocity.length() > 32.0:
			velocity = velocity.normalized() * 32.0
		current += velocity * delta
		_joint_current[joint_name] = current
		_joint_velocity[joint_name] = velocity
		(_joints[joint_name] as Node3D).rotation = current


func _build_joint_targets(collapse: float, strength: float) -> void:
	var c := collapse * strength
	var flail := sin(_time * 11.0) * 0.12 * (1.0 - collapse)
	var forward := _fall_forward
	var side := _fall_side
	_add_target("Hips", -0.30 * c + forward * 0.28 * c, 0.10 * side * c,
		-side * 0.34 * c)
	_add_target("Spine", 0.22 * c + forward * 0.18 * c, -0.08 * side * c,
		-side * 0.22 * c)
	_add_target("Chest", 0.26 * c + forward * 0.16 * c, -0.10 * side * c,
		-side * 0.20 * c)
	_add_target("Neck", -0.18 * c, 0.06 * side * c, side * 0.16 * c)
	_add_target("Head", -0.26 * c + forward * 0.10 * c, 0.10 * side * c,
		side * 0.22 * c)

	_add_target("UpperArm.L", 0.18 * c + flail, -0.20 * side * c,
		-0.95 * c - 0.25 * forward * c)
	_add_target("UpperArm.R", 0.18 * c - flail, -0.20 * side * c,
		0.95 * c - 0.25 * forward * c)
	_add_target("LowerArm.L", -0.55 * c - flail, 0.0, -0.20 * c)
	_add_target("LowerArm.R", -0.55 * c + flail, 0.0, 0.20 * c)
	_add_target("Hand.L", 0.0, 0.0, -0.12 * c)
	_add_target("Hand.R", 0.0, 0.0, 0.12 * c)

	_add_target("Thigh.L", -0.34 * c - 0.22 * forward * c, 0.10 * side * c,
		0.12 * side * c)
	_add_target("Thigh.R", -0.26 * c + 0.20 * forward * c, -0.10 * side * c,
		-0.12 * side * c)
	_add_target("Shin.L", 0.75 * c, 0.0, 0.0)
	_add_target("Shin.R", 0.62 * c, 0.0, 0.0)
	_add_target("Foot.L", 0.20 * c, 0.0, 0.0)
	_add_target("Foot.R", 0.18 * c, 0.0, 0.0)


func _add_target(joint_name: String, x: float, y: float, z: float) -> void:
	if not _joint_base.has(joint_name):
		return
	var base: Vector3 = _joint_base[joint_name]
	_joint_target[joint_name] = base + Vector3(x, y, z)


func _animate_board(delta: float) -> void:
	if not _board_reparented:
		return
	_board_velocity.y -= gravity * delta
	_board.global_position += _board_velocity * delta
	_board.rotation += _board_angular * delta

	var contact := _ground_y + 0.075
	if _board.global_position.y <= contact:
		_board.global_position.y = contact
		if _board_velocity.y < -0.4:
			_board_velocity.y = -_board_velocity.y * board_bounce
			_board_velocity.x *= 0.82
			_board_velocity.z *= 0.82
			_board_angular *= 0.68
		else:
			_board_velocity.y = 0.0
			_board_velocity.x = move_toward(_board_velocity.x, 0.0, 5.0 * delta)
			_board_velocity.z = move_toward(_board_velocity.z, 0.0, 5.0 * delta)
			_board_angular *= exp(-2.6 * delta)
			if _board_velocity.length_squared() < 0.01:
				_board_velocity = Vector3.ZERO
				_board_angular = Vector3.ZERO


func begin_recovery() -> void:
	if not _active:
		return
	_recovering = true
	_fallen = false
	_recovery_time = 0.0
	if _board_reparented and _visual != null:
		_board.reparent(_visual, false)
		_board.position = _board_base_position + Vector3(0.0, 0.35, 0.18)
		_board.rotation = _board_base_rotation + Vector3(0.55, 0.2, 0.35)
		_board_reparented = false
	state_changed.emit("recovering")


func _step_recovery(delta: float) -> void:
	_recovery_time += delta
	var weight := 1.0 - exp(-11.0 * delta)
	_rider.position = _rider.position.lerp(_rider_base_position, weight)
	_rider.rotation = _rider.rotation.lerp(_rider_base_rotation, weight)
	if _board != null:
		_board.position = _board.position.lerp(_board_base_position, weight)
		_board.rotation = _board.rotation.lerp(_board_base_rotation, weight)
	if _recovery_time >= recovery_duration:
		_finish_recovery()


func _finish_recovery() -> void:
	if _animator != null:
		_animator.sync_from_rig()
		_animator.set_physics_process(true)
	if _rider != null:
		_rider.position = _rider_base_position
		_rider.rotation = _rider_base_rotation
	if _board != null:
		_board.position = _board_base_position
		_board.rotation = _board_base_rotation
	_active = false
	_recovering = false
	_fallen = false
	state_changed.emit("recovered")


func force_reset() -> void:
	_resolve_nodes()
	_capture_bases()
	if _board_reparented and _board != null and _visual != null:
		_board.reparent(_visual, false)
		_board_reparented = false
	if _board != null:
		_board.position = _board_base_position
		_board.rotation = _board_base_rotation
	if _rider != null:
		_rider.position = _rider_base_position
		_rider.rotation = _rider_base_rotation
	if _animator != null:
		_animator.sync_from_rig()
		_animator.set_physics_process(true)
	_active = false
	_fallen = false
	_recovering = false
	_finished_emitted = false
	_time = 0.0
	_recovery_time = 0.0


func _sample_ground_y() -> float:
	if _player == null or not _player.is_inside_tree():
		return 0.0
	var space := _player.get_world_3d().direct_space_state
	if space == null:
		return 0.0
	var from := _player.global_position + Vector3.UP * 2.0
	var to := _player.global_position + Vector3.DOWN * 3.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return 0.0
	return (hit["position"] as Vector3).y


func is_active() -> bool:
	return _active


func is_fallen() -> bool:
	return _fallen


func is_recovering() -> bool:
	return _recovering


func get_board_separation() -> float:
	if _player == null or _board == null:
		return 0.0
	return _player.global_position.distance_to(_board.global_position)


func get_state_name() -> String:
	if _recovering:
		return "RECOVERING"
	if _fallen:
		return "FALLEN"
	if _active:
		return "FALLING"
	return "IDLE"


func get_last_reason() -> String:
	return _last_reason


func get_joint_rotation(joint_name: StringName) -> Vector3:
	return _joint_current.get(String(joint_name), Vector3.ZERO)
