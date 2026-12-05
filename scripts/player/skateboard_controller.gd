class_name SkateboardController
extends CharacterBody3D

## Controller fisika skateboard Tahap 2.
##
## Model gerak: scalar speed + heading tangent terhadap permukaan.
## - Push/brake/friksi mengubah speed.
## - Steering memutar heading di sekitar normal tanah.
## - Gravitasi lereng mengubah speed sesuai arah heading.
## - Collider berupa capsule memanjang di sumbu Z; tidak ada simulasi roda.
##
## Root player berada di tengah deck. Visual papan/rider menempel di child
## "Visual" dan mengikuti normal tanah serta lean belokan.

signal push_started(speed: float)
signal landed(impact_speed: float)
signal ground_state_changed(grounded: bool)
signal reset_completed

const DEFAULT_CONFIG_PATH := "res://resources/skateboard/skateboard_config_default.tres"
const GROUP_NAME := "skateboard_player"
const INPUT_PUSH := "skate_push"
const INPUT_BRAKE := "skate_brake"
const INPUT_LEFT := "skate_left"
const INPUT_RIGHT := "skate_right"
const INPUT_RESET := "skate_reset"
const INPUT_PREP := "skate_prep"

@export var config: SkateboardConfig
@export var input_enabled := true

var visual: Node3D
var ground_detection: GroundDetection
var speed := 0.0
var heading := Vector3.FORWARD
var current_steer := 0.0
var push_cooldown := 0.0
var is_pushing := false
var brake_active := false
var prep_active := false
var movement_frozen := false

var _push_timer := 0.0
var _push_target := 0.0
var _visual_basis := Basis.IDENTITY
var _visual_normal := Vector3.UP
var _start_transform := Transform3D.IDENTITY
var _last_grounded := false
var _launch_grace := 0
var _test_push := false
var _test_brake := false
var _test_steer := 0.0
var _test_prep := false
var _test_reset := false


func _ready() -> void:
	add_to_group(GROUP_NAME)
	if config == null:
		config = load(DEFAULT_CONFIG_PATH) as SkateboardConfig
	if config == null:
		config = SkateboardConfig.new()
		push_warning("SkateboardController: config default tidak ditemukan")

	visual = get_node_or_null("Visual") as Node3D
	ground_detection = get_node_or_null("GroundDetection") as GroundDetection

	floor_max_angle = config.get_floor_max_angle()
	floor_snap_length = config.floor_snap_length
	floor_stop_on_slope = false
	floor_constant_speed = false
	up_direction = Vector3.UP
	motion_mode = MOTION_MODE_GROUNDED

	_start_transform = global_transform
	var flat := -global_transform.basis.z
	flat.y = 0.0
	heading = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.FORWARD
	_visual_basis = global_transform.basis.orthonormalized()
	_visual_normal = Vector3.UP

	if ground_detection != null:
		ground_detection.landed.connect(_on_ground_landed)
		ground_detection.left_ground.connect(_on_left_ground)


func _physics_process(delta: float) -> void:
	var push_held := false
	var brake_held := false
	var steer_input := 0.0
	var prep_held := false
	var reset_pressed := false

	if input_enabled:
		push_held = Input.is_action_pressed(INPUT_PUSH)
		brake_held = Input.is_action_pressed(INPUT_BRAKE)
		steer_input = Input.get_axis(INPUT_LEFT, INPUT_RIGHT)
		prep_held = Input.is_action_pressed(INPUT_PREP)
		reset_pressed = Input.is_action_just_pressed(INPUT_RESET)
	else:
		push_held = _test_push
		brake_held = _test_brake
		steer_input = _test_steer
		prep_held = _test_prep
		reset_pressed = _test_reset
		_test_reset = false

	brake_active = brake_held
	prep_active = prep_held

	if reset_pressed:
		reset_player()
		return

	if movement_frozen:
		velocity = Vector3.ZERO
		speed = 0.0
		is_pushing = false
		_update_visual(delta)
		return

	push_cooldown = maxf(0.0, push_cooldown - delta)
	var previous_velocity := velocity
	var grounded := ground_detection != null and ground_detection.is_grounded
	if _launch_grace > 0:
		grounded = false
		_launch_grace -= 1

	if grounded:
		_step_grounded(push_held, brake_held, steer_input, delta)
	else:
		_step_airborne(steer_input, delta)

	_update_root_yaw()
	move_and_slide()

	if ground_detection != null:
		ground_detection.update_from_body(previous_velocity, delta)
		if ground_detection.just_landed:
			_on_landing_motion(previous_velocity)
		var now_grounded := ground_detection.is_grounded
		if now_grounded != _last_grounded:
			_last_grounded = now_grounded
			ground_state_changed.emit(now_grounded)

	_update_visual(delta)


func _step_grounded(push_held: bool, brake_held: bool, steer_input: float,
		delta: float) -> void:
	var normal := Vector3.UP
	if ground_detection != null and ground_detection.floor_normal.length_squared() > 0.0001:
		normal = ground_detection.floor_normal.normalized()

	heading = SkateboardPhysics.project_heading(heading, normal)
	if heading.length_squared() < 0.0001:
		heading = SkateboardPhysics.project_heading(Vector3.FORWARD, normal)
	if heading.length_squared() < 0.0001:
		heading = Vector3.FORWARD

	current_steer = move_toward(current_steer, steer_input,
		config.steer_response * delta)
	if absf(current_steer) > 0.001 and speed > 0.1:
		var rate := SkateboardPhysics.steering_rate(speed, config)
		heading = SkateboardPhysics.rotate_heading(heading, normal,
			-current_steer * rate * delta)
		speed = maxf(0.0, speed - absf(current_steer) * config.carve_drag * delta)

	if brake_held:
		is_pushing = false
		speed = SkateboardPhysics.apply_brake(speed, config, delta)
	else:
		_update_push(push_held, delta)
		if not is_pushing:
			var friction := 1.0
			if ground_detection != null:
				friction = ground_detection.surface_friction
			speed = SkateboardPhysics.apply_coast(speed, config, delta * friction)

	var slope := SkateboardPhysics.slope_acceleration(heading, normal, config)
	speed += slope * delta
	speed = SkateboardPhysics.clamp_speed(speed, config)

	if speed < config.stop_threshold and not push_held and not brake_held \
			and absf(slope) < 0.2:
		speed = 0.0

	velocity = heading * speed


func _step_airborne(steer_input: float, delta: float) -> void:
	is_pushing = false
	_push_timer = 0.0
	current_steer = move_toward(current_steer, steer_input,
		config.steer_response * delta)
	velocity += Vector3.DOWN * config.gravity * delta

	if absf(steer_input) > 0.001 and config.air_steer_factor > 0.0:
		var rate := SkateboardPhysics.steering_rate(maxf(speed, 1.0), config)
		velocity = velocity.rotated(Vector3.UP,
			-steer_input * rate * config.air_steer_factor * delta)

	var flat_velocity := Vector3(velocity.x, 0.0, velocity.z)
	if flat_velocity.length_squared() > 0.0001:
		heading = flat_velocity.normalized()
	speed = velocity.length()


func _update_push(push_held: bool, delta: float) -> void:
	if is_pushing:
		speed = SkateboardPhysics.approach(speed, _push_target,
			config.push_acceleration, delta)
		_push_timer -= delta
		if _push_timer <= 0.0 or speed >= _push_target - 0.001:
			is_pushing = false

	if not push_held or push_cooldown > 0.0 or is_pushing:
		return
	if speed >= config.max_push_speed:
		return

	is_pushing = true
	_push_timer = config.push_duration
	_push_target = SkateboardPhysics.push_target(speed, config)
	push_cooldown = config.push_cooldown
	push_started.emit(speed)


func _on_landing_motion(previous_velocity: Vector3) -> void:
	var normal := Vector3.UP
	if ground_detection != null and ground_detection.floor_normal.length_squared() > 0.0001:
		normal = ground_detection.floor_normal.normalized()

	var planar := previous_velocity.slide(normal)
	var planar_speed := planar.length()
	if planar_speed > config.stop_threshold:
		speed = minf(planar_speed * config.landing_speed_retention,
			config.max_roll_speed)
		heading = planar.normalized()
		velocity = heading * speed
	else:
		speed = 0.0
		velocity = Vector3.ZERO


func _update_root_yaw() -> void:
	var flat := Vector3(heading.x, 0.0, heading.z)
	if flat.length_squared() > 0.0001:
		rotation.y = atan2(-flat.x, -flat.z)


func _update_visual(delta: float) -> void:
	var target_normal := Vector3.UP
	if ground_detection != null and ground_detection.is_grounded:
		target_normal = ground_detection.floor_normal

	var align_weight := 1.0 - exp(-config.align_speed * delta)
	_visual_normal = _visual_normal.lerp(target_normal, align_weight)
	if _visual_normal.length_squared() < 0.0001:
		_visual_normal = Vector3.UP
	_visual_normal = _visual_normal.normalized()

	var forward := SkateboardPhysics.project_heading(heading, _visual_normal)
	if forward.length_squared() < 0.0001:
		forward = SkateboardPhysics.project_heading(Vector3.FORWARD, _visual_normal)
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD

	var right := forward.cross(_visual_normal)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	right = right.normalized()
	var up := right.cross(forward).normalized()
	var target_basis := Basis(right, up, -forward)

	var speed_ratio := clampf(speed / maxf(config.max_push_speed, 0.001), 0.0, 1.0)
	var lean := current_steer * config.get_max_lean_angle() * speed_ratio
	target_basis = target_basis.rotated(forward, lean)

	var basis_weight := 1.0 - exp(-config.lean_response * delta)
	var target_quaternion := Quaternion(target_basis)
	var current_quaternion := Quaternion(_visual_basis)
	_visual_basis = Basis(current_quaternion.slerp(target_quaternion,
		basis_weight)).orthonormalized()

	if visual != null:
		var visual_transform := visual.global_transform
		visual_transform.basis = _visual_basis
		visual_transform.origin = global_position
		visual.global_transform = visual_transform


func launch(vertical_speed: float, forward_boost := 0.0) -> void:
	## Dipakai TrickController untuk pop/ollie. Fisika horizontal tetap milik
	## controller ini; hanya kecepatan vertikal dan dorongan kecil yang diubah.
	if movement_frozen:
		return
	speed = clampf(speed + forward_boost, 0.0, config.max_roll_speed * 1.05)
	velocity = heading * speed
	velocity.y = maxf(velocity.y, vertical_speed)
	_launch_grace = 2


func freeze_movement(frozen: bool) -> void:
	## Menahan pemain selama fall/recovery tanpa mematikan seluruh proses fisika.
	movement_frozen = frozen
	if frozen:
		velocity = Vector3.ZERO
		speed = 0.0
		current_steer = 0.0
		is_pushing = false
		brake_active = false
		prep_active = false
		_launch_grace = 0
	else:
		_launch_grace = 0
		if ground_detection != null:
			ground_detection.reset_state()


func restore_visual_basis() -> void:
	_update_root_yaw()
	_visual_basis = global_transform.basis.orthonormalized()
	_visual_normal = Vector3.UP
	_update_visual(1.0)


func reset_player() -> void:
	global_transform = _start_transform
	velocity = Vector3.ZERO
	speed = 0.0
	current_steer = 0.0
	push_cooldown = 0.0
	is_pushing = false
	brake_active = false
	prep_active = false
	movement_frozen = false
	_launch_grace = 0
	_push_timer = 0.0
	_push_target = 0.0
	_last_grounded = false

	var flat := -_start_transform.basis.z
	flat.y = 0.0
	heading = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.FORWARD
	_visual_basis = _start_transform.basis.orthonormalized()
	_visual_normal = Vector3.UP

	if ground_detection != null:
		ground_detection.reset_state()
	if visual != null:
		var visual_transform := visual.global_transform
		visual_transform.basis = _visual_basis
		visual_transform.origin = global_position
		visual.global_transform = visual_transform
	reset_completed.emit()


func set_spawn_transform(spawn: Transform3D) -> void:
	## Dipakai checkpoint Tahap 5. Transform ini menjadi tujuan `reset_player()`.
	_start_transform = spawn


func get_spawn_transform() -> Transform3D:
	return _start_transform


func set_test_controls(push: bool, brake: bool, steer: float,
		prep := false) -> void:
	input_enabled = false
	_test_push = push
	_test_brake = brake
	_test_steer = clampf(steer, -1.0, 1.0)
	_test_prep = prep


func request_test_reset() -> void:
	_test_reset = true


func use_player_input() -> void:
	input_enabled = true


func is_grounded() -> bool:
	return ground_detection != null and ground_detection.is_grounded


func is_airborne() -> bool:
	return not is_grounded()


func get_telemetry() -> Dictionary:
	var grounded := ground_detection != null and ground_detection.is_grounded
	var state := "AIR"
	var slope := 0.0
	if ground_detection != null:
		state = ground_detection.get_state_name()
		slope = ground_detection.floor_angle_degrees if grounded else 0.0

	return {
		"speed": speed if grounded else velocity.length(),
		"state": state,
		"slope": slope,
		"steer": current_steer,
		"push_cooldown": push_cooldown,
		"position": global_position,
		"heading": heading,
		"fps": Engine.get_frames_per_second(),
		"pushing": is_pushing,
		"braking": brake_active,
		"prep": prep_active,
		"airborne": not grounded,
		"frozen": movement_frozen,
	}


func _on_ground_landed(impact_speed: float) -> void:
	landed.emit(impact_speed)


func _on_left_ground() -> void:
	pass
