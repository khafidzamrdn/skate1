class_name RiderAnimator
extends Node3D

## Animasi rider prosedural untuk Tahap 3.
##
## Sistem ini hanya memutar joint `CharacterRig` dan tidak menyentuh fisika.
## State dibaca dari `SkateboardController`; transisi pose memakai interpolasi
## eksponensial agar ringan dan halus di Android.
##
## State: idle, cruise, push, carve_left/carve_right, jump_prep, airborne,
## landing, braking.

signal state_changed(state_name: String)

@export var player_path: NodePath
@export var character_path: NodePath
@export var pose_response := 9.0
@export var push_pose_duration := 0.42
@export var landing_pose_duration := 0.28

var _player: SkateboardController
var _character: Node3D
var _rig: CharacterRig
var _joints: Dictionary = {}
var _rest_rotations: Dictionary = {}
var _current_rotations: Dictionary = {}
var _rest_hips_position := Vector3.ZERO
var _current_hips_position := Vector3.ZERO
var _pose: Dictionary = {}
var _state := "idle"
var _state_time := 0.0
var _time := 0.0
var _speed := 0.0
var _speed_ratio := 0.0
var _push_timer := 0.0
var _landing_timer := 0.0
var _landing_impact := 0.0
var _ready_for_animation := false
var _trick_active := false
var _trick_pose := ""
var _trick_progress := 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_resolve_nodes()
	if _player == null or _rig == null:
		push_warning("RiderAnimator: player atau CharacterRig tidak ditemukan")
		return

	for joint_name in CharacterRig.JOINT_PATHS:
		var joint := _rig.get_joint(StringName(joint_name))
		if joint == null:
			continue
		_joints[joint_name] = joint
		_rest_rotations[joint_name] = joint.rotation
		_current_rotations[joint_name] = joint.rotation
	_rest_hips_position = _joints["Hips"].position
	_current_hips_position = _rest_hips_position

	_player.push_started.connect(_on_push_started)
	_player.landed.connect(_on_landed)
	_ready_for_animation = true


func _physics_process(delta: float) -> void:
	if not _ready_for_animation:
		return
	if _player == null:
		_resolve_nodes()
		if _player == null:
			return
	var step := minf(delta, 0.05)
	_time += step
	_state_time += step
	_push_timer = maxf(0.0, _push_timer - step)
	_landing_timer = maxf(0.0, _landing_timer - step)

	_speed = _player.speed
	if _player.is_airborne():
		_speed = _player.velocity.length()
	_speed_ratio = clampf(_speed / maxf(
		_player.config.max_push_speed, 0.001), 0.0, 1.0)
	if _player.is_pushing:
		_push_timer = maxf(_push_timer, 0.12)

	_update_state()
	_build_pose()
	_apply_pose(step)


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


func _update_state() -> void:
	var next_state := "idle"
	var steer := _player.current_steer
	if _trick_active:
		next_state = "trick_%s" % _trick_pose
	elif _player.is_airborne():
		next_state = "airborne"
	elif _landing_timer > 0.0:
		next_state = "landing"
	elif _player.prep_active:
		next_state = "jump_prep"
	elif _player.brake_active and _speed > 0.03:
		next_state = "braking"
	elif _player.is_pushing or _push_timer > 0.0:
		next_state = "push"
	elif absf(steer) > 0.22 and _speed > 0.8:
		next_state = "carve_right" if steer > 0.0 else "carve_left"
	elif _speed > 0.35:
		next_state = "cruise"

	if next_state != _state:
		_state = next_state
		_state_time = 0.0
		state_changed.emit(_state)


func _build_pose() -> void:
	_pose.clear()
	var steer := clampf(_player.current_steer, -1.0, 1.0)
	var breath := sin(_time * 1.55)
	var hips_bob := breath * 0.0035

	_add_rotation("Spine", -0.008 + breath * 0.006, 0.0,
		sin(_time * 0.65) * 0.012)
	_add_rotation("Chest", breath * -0.006, sin(_time * 0.45) * 0.014, 0.0)
	_add_rotation("Neck", 0.0, -steer * 0.035, 0.0)
	_add_rotation("Head", 0.01 + breath * 0.004, -steer * 0.09,
		sin(_time * 0.5) * 0.012)
	_add_rotation("UpperArm.L", 0.02, 0.0, -0.018)
	_add_rotation("UpperArm.R", 0.02, 0.0, 0.018)
	_add_rotation("Thigh.L", -0.012, 0.0, 0.0)
	_add_rotation("Thigh.R", -0.012, 0.0, 0.0)
	_add_rotation("Shin.L", 0.024, 0.0, 0.0)
	_add_rotation("Shin.R", 0.024, 0.0, 0.0)

	match _state:
		"cruise":
			_build_cruise_pose()
		"push":
			_build_push_pose()
		"carve_left", "carve_right":
			_build_carve_pose(steer)
		"braking":
			_build_brake_pose()
		"jump_prep":
			_build_prep_pose()
		"airborne":
			_build_air_pose()
		"landing":
			_build_landing_pose()
		"trick_ollie":
			_build_trick_ollie_pose()
		"trick_flip":
			_build_trick_flip_pose()
		"trick_shove":
			_build_trick_shove_pose()
		"trick_spin_180":
			_build_trick_spin_pose()
		_:
			_build_idle_pose(breath)

	_apply_balance(steer)

	var hips_target := _rest_hips_position + Vector3(0.0, hips_bob, 0.0)
	hips_target.y += _pose.get("_hips_y", 0.0)
	hips_target.z += _pose.get("_hips_z", 0.0)
	_pose["_hips_target"] = hips_target
	_pose.erase("_hips_y")
	_pose.erase("_hips_z")


func _build_idle_pose(breath: float) -> void:
	_add_component("_hips_y", breath * 0.003)
	_add_rotation("Chest", breath * 0.004, 0.0, 0.0)
	_add_rotation("Head", 0.0, sin(_time * 0.38) * 0.05, 0.0)
	_add_rotation("LowerArm.L", 0.03, 0.0, 0.02)
	_add_rotation("LowerArm.R", 0.03, 0.0, -0.02)


func _build_cruise_pose() -> void:
	var crouch := 0.3 + 0.7 * _speed_ratio
	var bob := sin(_time * (5.0 + _speed_ratio * 5.0)) * 0.004 * crouch
	_add_component("_hips_y", -0.012 * crouch + bob)
	_add_rotation("Hips", -0.025 - 0.025 * crouch, 0.0, 0.0)
	_add_rotation("Spine", -0.035 * crouch, 0.0, 0.0)
	_add_rotation("Chest", -0.025 * crouch, 0.0, 0.0)
	_add_rotation("Head", 0.03 + 0.02 * crouch, 0.0, 0.0)
	_add_rotation("Thigh.L", -0.10 * crouch, 0.0, 0.0)
	_add_rotation("Thigh.R", -0.10 * crouch, 0.0, 0.0)
	_add_rotation("Shin.L", 0.18 * crouch, 0.0, 0.0)
	_add_rotation("Shin.R", 0.18 * crouch, 0.0, 0.0)
	_add_rotation("Foot.L", -0.08 * crouch, 0.0, 0.0)
	_add_rotation("Foot.R", -0.08 * crouch, 0.0, 0.0)
	_add_rotation("UpperArm.L", 0.04 * crouch, 0.0, -0.05 * crouch)
	_add_rotation("UpperArm.R", 0.04 * crouch, 0.0, 0.05 * crouch)
	_add_rotation("LowerArm.L", 0.08 * crouch, 0.0, 0.02)
	_add_rotation("LowerArm.R", 0.08 * crouch, 0.0, -0.02)


func _build_push_pose() -> void:
	var duration := maxf(push_pose_duration, 0.001)
	var progress := clampf(1.0 - _push_timer / duration, 0.0, 1.0)
	var pump := sin(progress * PI)
	_add_component("_hips_y", -0.022 * pump)
	_add_component("_hips_z", 0.012 * pump)
	_add_rotation("Hips", -0.07 * pump, 0.045 * pump, 0.0)
	_add_rotation("Spine", -0.05 * pump, -0.02 * pump, 0.0)
	_add_rotation("Chest", -0.035 * pump, -0.06 * pump, 0.0)
	_add_rotation("Head", 0.025 * pump, 0.02 * pump, 0.0)

	# Kaki belakang mendorong keluar, kaki depan menopang.
	_add_rotation("Thigh.R", 0.34 * pump, -0.04 * pump, 0.03 * pump)
	_add_rotation("Shin.R", -0.42 * pump, 0.0, 0.0)
	_add_rotation("Foot.R", 0.12 * pump, 0.0, 0.0)
	_add_rotation("Thigh.L", -0.075 * pump, 0.02 * pump, 0.0)
	_add_rotation("Shin.L", 0.14 * pump, 0.0, 0.0)
	_add_rotation("Foot.L", -0.055 * pump, 0.0, 0.0)

	_add_rotation("UpperArm.L", -0.16 * pump, 0.0, -0.05 * pump)
	_add_rotation("UpperArm.R", 0.15 * pump, 0.0, 0.05 * pump)
	_add_rotation("LowerArm.L", 0.12 * pump, 0.0, 0.0)
	_add_rotation("LowerArm.R", -0.08 * pump, 0.0, 0.0)


func _build_carve_pose(steer: float) -> void:
	var lean := clampf(steer, -1.0, 1.0)
	var speed_weight := 0.35 + 0.65 * _speed_ratio
	_add_component("_hips_y", -0.015 * speed_weight)
	_add_rotation("Hips", -0.02 * speed_weight, 0.06 * lean, -0.035 * lean)
	_add_rotation("Spine", -0.03 * speed_weight, -0.05 * lean, -0.08 * lean)
	_add_rotation("Chest", -0.02 * speed_weight, -0.08 * lean, -0.10 * lean)
	_add_rotation("Neck", 0.0, 0.07 * lean, 0.0)
	_add_rotation("Head", 0.02, 0.16 * lean, 0.05 * lean)

	_add_rotation("Thigh.L", -0.10 * speed_weight - 0.04 * lean, 0.0,
		0.04 * lean)
	_add_rotation("Thigh.R", -0.10 * speed_weight + 0.04 * lean, 0.0,
		-0.04 * lean)
	_add_rotation("Shin.L", 0.18 * speed_weight + 0.05 * lean, 0.0, 0.0)
	_add_rotation("Shin.R", 0.18 * speed_weight - 0.05 * lean, 0.0, 0.0)
	_add_rotation("Foot.L", -0.08 * speed_weight, 0.0, 0.0)
	_add_rotation("Foot.R", -0.08 * speed_weight, 0.0, 0.0)

	_add_rotation("UpperArm.L", 0.02, -0.06 * lean, -0.18 * absf(lean))
	_add_rotation("UpperArm.R", 0.02, -0.06 * lean, 0.18 * absf(lean))
	_add_rotation("LowerArm.L", 0.12 * speed_weight, 0.0, 0.04)
	_add_rotation("LowerArm.R", 0.12 * speed_weight, 0.0, -0.04)


func _build_brake_pose() -> void:
	var strength := clampf(_speed / 5.0, 0.25, 1.0)
	_add_component("_hips_y", -0.028 * strength)
	_add_rotation("Hips", 0.075 * strength, 0.0, 0.0)
	_add_rotation("Spine", 0.05 * strength, 0.0, 0.0)
	_add_rotation("Chest", 0.035 * strength, 0.0, 0.0)
	_add_rotation("Head", -0.05 * strength, 0.0, 0.0)
	_add_rotation("Thigh.L", -0.15 * strength, 0.0, 0.03)
	_add_rotation("Thigh.R", -0.15 * strength, 0.0, -0.03)
	_add_rotation("Shin.L", 0.26 * strength, 0.0, 0.0)
	_add_rotation("Shin.R", 0.26 * strength, 0.0, 0.0)
	_add_rotation("Foot.L", -0.10 * strength, 0.0, 0.0)
	_add_rotation("Foot.R", -0.10 * strength, 0.0, 0.0)
	_add_rotation("UpperArm.L", -0.22 * strength, 0.0, -0.20 * strength)
	_add_rotation("UpperArm.R", -0.22 * strength, 0.0, 0.20 * strength)
	_add_rotation("LowerArm.L", -0.12 * strength, 0.0, 0.0)
	_add_rotation("LowerArm.R", -0.12 * strength, 0.0, 0.0)


func _build_prep_pose() -> void:
	_add_component("_hips_y", -0.055)
	_add_rotation("Hips", -0.07, 0.02, 0.0)
	_add_rotation("Spine", -0.06, 0.0, 0.0)
	_add_rotation("Chest", -0.045, 0.0, 0.0)
	_add_rotation("Head", 0.09, 0.0, 0.0)
	_add_rotation("Thigh.L", -0.22, 0.0, 0.03)
	_add_rotation("Thigh.R", -0.22, 0.0, -0.03)
	_add_rotation("Shin.L", 0.40, 0.0, 0.0)
	_add_rotation("Shin.R", 0.40, 0.0, 0.0)
	_add_rotation("Foot.L", -0.18, 0.0, 0.0)
	_add_rotation("Foot.R", -0.18, 0.0, 0.0)
	_add_rotation("UpperArm.L", 0.28, 0.0, -0.12)
	_add_rotation("UpperArm.R", 0.28, 0.0, 0.12)
	_add_rotation("LowerArm.L", -0.18, 0.0, 0.0)
	_add_rotation("LowerArm.R", -0.18, 0.0, 0.0)


func _build_air_pose() -> void:
	var air_time := 0.0
	if _player.ground_detection != null:
		air_time = _player.ground_detection.air_time
	var drift := sin(air_time * 4.5) * 0.02
	_add_rotation("Hips", -0.08, 0.0, drift)
	_add_rotation("Spine", -0.04, 0.0, -drift)
	_add_rotation("Chest", -0.02, 0.0, -drift * 1.5)
	_add_rotation("Head", 0.04, 0.03 * sin(air_time * 3.0), 0.0)
	_add_rotation("Thigh.L", -0.32, 0.0, 0.05)
	_add_rotation("Thigh.R", -0.27, 0.0, -0.05)
	_add_rotation("Shin.L", 0.52, 0.0, 0.0)
	_add_rotation("Shin.R", 0.47, 0.0, 0.0)
	_add_rotation("Foot.L", -0.22, 0.0, 0.0)
	_add_rotation("Foot.R", -0.22, 0.0, 0.0)
	_add_rotation("UpperArm.L", -0.12, 0.0, -0.42)
	_add_rotation("UpperArm.R", -0.12, 0.0, 0.42)
	_add_rotation("LowerArm.L", 0.16, 0.0, 0.12)
	_add_rotation("LowerArm.R", 0.16, 0.0, -0.12)


func _build_trick_ollie_pose() -> void:
	var tuck := sin(_trick_progress * PI)
	_add_component("_hips_y", -0.075 * tuck)
	_add_rotation("Hips", -0.10 * tuck, 0.0, 0.0)
	_add_rotation("Spine", -0.08 * tuck, 0.0, 0.0)
	_add_rotation("Chest", -0.05 * tuck, 0.0, 0.0)
	_add_rotation("Head", 0.10 * tuck, 0.0, 0.0)
	_add_rotation("Thigh.L", -0.42 * tuck, 0.0, 0.06)
	_add_rotation("Thigh.R", -0.36 * tuck, 0.0, -0.06)
	_add_rotation("Shin.L", 0.62 * tuck, 0.0, 0.0)
	_add_rotation("Shin.R", 0.54 * tuck, 0.0, 0.0)
	_add_rotation("Foot.L", -0.22 * tuck, 0.0, 0.0)
	_add_rotation("Foot.R", -0.20 * tuck, 0.0, 0.0)
	_add_rotation("UpperArm.L", -0.10 * tuck, 0.0, -0.45 * tuck)
	_add_rotation("UpperArm.R", -0.10 * tuck, 0.0, 0.45 * tuck)
	_add_rotation("LowerArm.L", 0.22 * tuck, 0.0, 0.10 * tuck)
	_add_rotation("LowerArm.R", 0.22 * tuck, 0.0, -0.10 * tuck)


func _build_trick_flip_pose() -> void:
	var flick := sin(_trick_progress * PI)
	var peak := sin(clampf(_trick_progress * 1.2, 0.0, 1.0) * PI)
	_add_component("_hips_y", -0.055 * flick)
	_add_rotation("Hips", -0.10 * flick, 0.08 * flick, 0.05 * flick)
	_add_rotation("Spine", -0.06 * flick, -0.04 * flick, -0.08 * flick)
	_add_rotation("Chest", -0.04 * flick, -0.10 * flick, -0.10 * flick)
	_add_rotation("Head", 0.08 * flick, 0.12 * flick, 0.0)
	# Kaki belakang menyapu untuk memutar papan.
	_add_rotation("Thigh.R", -0.18 * peak, -0.18 * peak, -0.10 * peak)
	_add_rotation("Shin.R", 0.38 * peak, 0.0, 0.0)
	_add_rotation("Foot.R", -0.28 * peak, -0.16 * peak, 0.0)
	_add_rotation("Thigh.L", -0.30 * flick, 0.0, 0.05)
	_add_rotation("Shin.L", 0.50 * flick, 0.0, 0.0)
	_add_rotation("Foot.L", -0.18 * flick, 0.0, 0.0)
	_add_rotation("UpperArm.L", -0.06 * flick, 0.0, -0.55 * flick)
	_add_rotation("UpperArm.R", -0.06 * flick, 0.0, 0.55 * flick)
	_add_rotation("LowerArm.L", 0.20 * flick, 0.0, 0.08)
	_add_rotation("LowerArm.R", 0.20 * flick, 0.0, -0.08)


func _build_trick_shove_pose() -> void:
	var twist := sin(_trick_progress * PI)
	_add_component("_hips_y", -0.05 * twist)
	_add_rotation("Hips", -0.05 * twist, 0.22 * twist, 0.0)
	_add_rotation("Spine", -0.03 * twist, -0.16 * twist, 0.0)
	_add_rotation("Chest", -0.02 * twist, -0.20 * twist, 0.0)
	_add_rotation("Neck", 0.0, 0.12 * twist, 0.0)
	_add_rotation("Head", 0.04 * twist, 0.24 * twist, 0.0)
	_add_rotation("Thigh.L", -0.22 * twist, 0.04, 0.04)
	_add_rotation("Thigh.R", -0.18 * twist, -0.04, -0.04)
	_add_rotation("Shin.L", 0.38 * twist, 0.0, 0.0)
	_add_rotation("Shin.R", 0.34 * twist, 0.0, 0.0)
	_add_rotation("Foot.L", -0.14 * twist, 0.0, 0.0)
	_add_rotation("Foot.R", -0.14 * twist, 0.0, 0.0)
	_add_rotation("UpperArm.L", 0.0, -0.12 * twist, -0.50 * twist)
	_add_rotation("UpperArm.R", 0.0, -0.12 * twist, 0.50 * twist)
	_add_rotation("LowerArm.L", 0.18 * twist, 0.0, 0.10)
	_add_rotation("LowerArm.R", 0.18 * twist, 0.0, -0.10)


func _build_trick_spin_pose() -> void:
	var spin := sin(_trick_progress * PI)
	_add_component("_hips_y", -0.06 * spin)
	_add_rotation("Hips", -0.08 * spin, 0.16 * spin, -0.10 * spin)
	_add_rotation("Spine", -0.05 * spin, -0.10 * spin, -0.10 * spin)
	_add_rotation("Chest", -0.03 * spin, -0.14 * spin, -0.12 * spin)
	_add_rotation("Head", 0.08 * spin, 0.30 * spin, 0.0)
	_add_rotation("Thigh.L", -0.28 * spin, 0.0, 0.06)
	_add_rotation("Thigh.R", -0.24 * spin, 0.0, -0.06)
	_add_rotation("Shin.L", 0.46 * spin, 0.0, 0.0)
	_add_rotation("Shin.R", 0.42 * spin, 0.0, 0.0)
	_add_rotation("Foot.L", -0.18 * spin, 0.0, 0.0)
	_add_rotation("Foot.R", -0.18 * spin, 0.0, 0.0)
	_add_rotation("UpperArm.L", -0.12 * spin, 0.0, -0.60 * spin)
	_add_rotation("UpperArm.R", -0.12 * spin, 0.0, 0.60 * spin)
	_add_rotation("LowerArm.L", 0.26 * spin, 0.0, 0.14)
	_add_rotation("LowerArm.R", 0.26 * spin, 0.0, -0.14)


func _build_landing_pose() -> void:
	var compression := clampf(
		_landing_timer / maxf(landing_pose_duration, 0.001), 0.0, 1.0)
	var impact := clampf(_landing_impact / 5.0, 0.25, 1.0)
	var strength := compression * impact
	_add_component("_hips_y", -0.065 * strength)
	_add_rotation("Hips", -0.08 * strength, 0.0, 0.0)
	_add_rotation("Spine", -0.06 * strength, 0.0, 0.0)
	_add_rotation("Chest", -0.04 * strength, 0.0, 0.0)
	_add_rotation("Head", 0.08 * strength, 0.0, 0.0)
	_add_rotation("Thigh.L", -0.25 * strength, 0.0, 0.04)
	_add_rotation("Thigh.R", -0.25 * strength, 0.0, -0.04)
	_add_rotation("Shin.L", 0.44 * strength, 0.0, 0.0)
	_add_rotation("Shin.R", 0.44 * strength, 0.0, 0.0)
	_add_rotation("Foot.L", -0.19 * strength, 0.0, 0.0)
	_add_rotation("Foot.R", -0.19 * strength, 0.0, 0.0)
	_add_rotation("UpperArm.L", -0.08 * strength, 0.0, -0.26 * strength)
	_add_rotation("UpperArm.R", -0.08 * strength, 0.0, 0.26 * strength)
	_add_rotation("LowerArm.L", 0.10 * strength, 0.0, 0.0)
	_add_rotation("LowerArm.R", 0.10 * strength, 0.0, 0.0)


func _apply_balance(steer: float) -> void:
	if _state == "carve_left" or _state == "carve_right":
		return
	_add_rotation("Hips", 0.0, 0.0, -0.018 * steer * _speed_ratio)
	_add_rotation("Chest", 0.0, -0.02 * steer, -0.035 * steer * _speed_ratio)
	_add_rotation("Head", 0.0, -0.04 * steer, 0.0)
	_add_rotation("UpperArm.L", 0.0, 0.0, -0.025 * absf(steer))
	_add_rotation("UpperArm.R", 0.0, 0.0, 0.025 * absf(steer))


func _apply_pose(delta: float) -> void:
	var weight := 1.0 - exp(-pose_response * delta)
	for joint_name in _joints:
		var offset: Vector3 = _pose.get(joint_name, Vector3.ZERO)
		var target: Vector3 = _rest_rotations[joint_name] + offset
		var current: Vector3 = _current_rotations[joint_name]
		current = current.lerp(target, weight)
		_current_rotations[joint_name] = current
		(_joints[joint_name] as Node3D).rotation = current

	var hips_target: Vector3 = _pose.get("_hips_target", _rest_hips_position)
	_current_hips_position = _current_hips_position.lerp(hips_target, weight)
	(_joints["Hips"] as Node3D).position = _current_hips_position


func _add_rotation(joint_name: String, x: float, y: float, z: float) -> void:
	var current: Vector3 = _pose.get(joint_name, Vector3.ZERO)
	_pose[joint_name] = current + Vector3(x, y, z)


func _add_component(key: String, value: float) -> void:
	_pose[key] = float(_pose.get(key, 0.0)) + value


func _on_push_started(_speed: float) -> void:
	_push_timer = push_pose_duration


func _on_landed(impact_speed: float) -> void:
	if impact_speed < 0.2:
		return
	_landing_impact = impact_speed
	_landing_timer = landing_pose_duration


func get_state_name() -> String:
	return _state


func get_state_time() -> float:
	return _state_time


func get_landing_timer() -> float:
	return _landing_timer


func get_current_rotation(joint_name: StringName) -> Vector3:
	return _current_rotations.get(String(joint_name), Vector3.ZERO)


func get_rest_rotation(joint_name: StringName) -> Vector3:
	return _rest_rotations.get(String(joint_name), Vector3.ZERO)


func get_debug_state() -> Dictionary:
	return {
		"state": _state,
		"speed": _speed,
		"speed_ratio": _speed_ratio,
		"push_timer": _push_timer,
		"landing_timer": _landing_timer,
		"steer": _player.current_steer if _player != null else 0.0,
		"trick_active": _trick_active,
		"trick_pose": _trick_pose,
		"trick_progress": _trick_progress,
	}


func set_trick_state(active: bool, pose: String, progress: float) -> void:
	_trick_active = active
	_trick_pose = pose
	_trick_progress = clampf(progress, 0.0, 1.0)


func sync_from_rig() -> void:
	## Menyelaraskan cache rotasi animator dengan pose rig saat ini, dipakai
	## setelah FallRagdoll menggerakkan joint secara langsung.
	for joint_name in _joints:
		var joint := _joints[joint_name] as Node3D
		if joint != null:
			_current_rotations[joint_name] = joint.rotation
	if _joints.has("Hips"):
		_current_hips_position = (_joints["Hips"] as Node3D).position


func set_animation_enabled(enabled: bool) -> void:
	set_physics_process(enabled)
