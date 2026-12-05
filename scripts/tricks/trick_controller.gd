class_name TrickController
extends Node

## State machine trik Stage 4.
##
## Alur: READY -> TRICK -> (landing) -> READY / FALL -> RECOVERY -> READY.
## Controller ini tidak menggantikan fisika Stage 2. Ia hanya:
## - meminta lompatan lewat `SkateboardController.launch()`,
## - memutar papan dan rider secara visual selama trik,
## - mengevaluasi pendaratan memakai `LandingEvaluator`,
## - memicu `FallRagdoll` dan recovery bila diperlukan,
## - meneruskan hasil ke `TrickScoreSystem`.

signal trick_started(trick_id: StringName, display_name: String)
signal trick_finished(trick_id: StringName, display_name: String)
signal landing_evaluated(result: Dictionary)
signal fall_started(reason: String)
signal recovery_started
signal recovery_finished
signal state_changed(state_name: String)

const STATE_READY := "READY"
const STATE_AIRBORNE := "AIRBORNE"
const STATE_TRICK := "TRICK"
const STATE_FALL := "FALL"
const STATE_RECOVERY := "RECOVERY"

const TRICK_ACTIONS := {
	&"trick_ollie": &"ollie",
	&"trick_kickflip": &"kickflip",
	&"trick_heelflip": &"heelflip",
	&"trick_pop_shove_it": &"pop_shove_it",
	&"trick_frontside_180": &"frontside_180",
	&"trick_backside_180": &"backside_180",
}

@export var player_path: NodePath = NodePath("..")
@export var ragdoll_path: NodePath = NodePath("../FallRagdoll")
@export var animator_path: NodePath = NodePath("../Visual/RiderAnimator")
@export var board_path: NodePath = NodePath("../Visual/Skateboard")
@export var rider_path: NodePath = NodePath("../Visual/Rider")
@export var score_path: NodePath = NodePath("../TrickScoreSystem")
@export var trick_cooldown := 0.35
@export var collision_fall_speed := 6.5
@export var collision_cooldown := 0.8
@export var hard_landing_limit := 9.5
@export var balance_recovery_rate := 0.16
@export var input_enabled := true
@export var definitions: Array[TrickDefinition] = []

var state := STATE_READY
var active_trick: TrickDefinition
var trick_progress := 0.0
var trick_completed := false
var balance := 1.0
var last_landing: Dictionary = {}
var last_reject_reason := ""
var last_requested_id: StringName = &""
var fall_count := 0
var recovery_count := 0
var collision_count := 0
var fall_reason := ""

var _player: SkateboardController
var _ragdoll: FallRagdoll
var _animator: RiderAnimator
var _board: Node3D
var _rider: Node3D
var _score: TrickScoreSystem
var _gesture_pad: Node
var _initialized := false
var _defs: Dictionary = {}
var _trick_time := 0.0
var _cooldown := 0.0
var _collision_timer := 0.0
var _air_time := 0.0
var _was_airborne_during_trick := false
var _pending_landing := false
var _pending_impact := 0.0
var _last_safe_transform := Transform3D.IDENTITY
var _safe_timer := 0.0
var _previous_velocity := Vector3.ZERO
var _board_rest_rotation := Vector3.ZERO
var _rider_rest_rotation := Vector3.ZERO
var _board_persistent := Vector3.ZERO
var _rider_persistent := Vector3.ZERO
var _current_board_offset := Vector3.ZERO
var _current_rider_offset := Vector3.ZERO
var _fall_reported := false
var _gesture_retry := 0.0


func _ready() -> void:
	add_to_group("trick_controller")
	_ensure_initialized()


func _physics_process(delta: float) -> void:
	_ensure_initialized()
	if not _initialized:
		return

	_cooldown = maxf(0.0, _cooldown - delta)
	_collision_timer = maxf(0.0, _collision_timer - delta)
	_gesture_retry = maxf(0.0, _gesture_retry - delta)

	if input_enabled and state != STATE_FALL and state != STATE_RECOVERY:
		_read_keyboard_input()

	if _gesture_pad == null and _gesture_retry <= 0.0:
		_resolve_gesture_pad()
		if _gesture_pad == null:
			_gesture_retry = 0.5

	_update_presence(delta)
	if state == STATE_TRICK:
		_update_trick(delta)

	if _pending_landing:
		_pending_landing = false
		if state == STATE_TRICK:
			_evaluate_landing(_pending_impact)
		elif state == STATE_AIRBORNE and _pending_impact > hard_landing_limit:
			trigger_fall("hard_landing")

	_check_environment_collisions()
	_recover_balance(delta)
	_previous_velocity = _player.velocity


func _ensure_initialized() -> void:
	if _initialized:
		return
	_player = get_node_or_null(player_path) as SkateboardController
	if _player == null:
		_player = get_tree().get_first_node_in_group(
			SkateboardController.GROUP_NAME) as SkateboardController
	if _player == null:
		return
	_ragdoll = get_node_or_null(ragdoll_path) as FallRagdoll
	_animator = get_node_or_null(animator_path) as RiderAnimator
	_board = get_node_or_null(board_path) as Node3D
	_rider = get_node_or_null(rider_path) as Node3D
	_score = get_node_or_null(score_path) as TrickScoreSystem
	if _score == null:
		_score = _player.get_node_or_null("TrickScoreSystem") as TrickScoreSystem

	if _definitions_empty():
		for trick in TrickCatalog.create_default():
			_defs[trick.id] = trick
	else:
		for trick in definitions:
			if trick != null:
				_defs[trick.id] = trick

	if _ragdoll != null and not _ragdoll.finished.is_connected(_on_ragdoll_finished):
		_ragdoll.finished.connect(_on_ragdoll_finished)
		_ragdoll.state_changed.connect(_on_ragdoll_state_changed)
	if _player.has_signal("reset_completed"):
		_player.reset_completed.connect(_on_player_reset)
	_player.landed.connect(_on_player_landed)

	if _board != null:
		_board_rest_rotation = _board.rotation
		_current_board_offset = _board.rotation - _board_rest_rotation
	if _rider != null:
		_rider_rest_rotation = _rider.rotation
		_current_rider_offset = _rider.rotation - _rider_rest_rotation

	_last_safe_transform = _player.global_transform
	_previous_velocity = _player.velocity
	_initialized = true
	_resolve_gesture_pad()


func _definitions_empty() -> bool:
	return definitions.is_empty()


func _resolve_gesture_pad() -> void:
	_gesture_pad = get_tree().get_first_node_in_group("trick_gesture_pad")
	if _gesture_pad == null:
		return
	if not _gesture_pad.has_signal("trick_requested"):
		return
	if not _gesture_pad.is_connected("trick_requested", request_trick):
		_gesture_pad.connect("trick_requested", request_trick)


func _read_keyboard_input() -> void:
	for action in TRICK_ACTIONS:
		if not InputMap.has_action(action):
			continue
		if Input.is_action_just_pressed(action):
			request_trick(TRICK_ACTIONS[action])


func request_trick(trick_id: StringName) -> bool:
	_ensure_initialized()
	last_requested_id = trick_id
	if not _initialized:
		last_reject_reason = "not_ready"
		return false
	if state == STATE_FALL or state == STATE_RECOVERY:
		last_reject_reason = "recovering"
		return false
	if active_trick != null or state == STATE_TRICK:
		last_reject_reason = "trick_in_progress"
		return false
	if _cooldown > 0.0:
		last_reject_reason = "cooldown"
		return false
	if not _player.is_grounded():
		last_reject_reason = "not_grounded"
		return false
	var definition := _defs.get(trick_id, null) as TrickDefinition
	if definition == null:
		last_reject_reason = "unknown_trick"
		return false

	_start_trick(definition)
	return true


func _start_trick(definition: TrickDefinition) -> void:
	active_trick = definition
	state = STATE_TRICK
	trick_progress = 0.0
	trick_completed = false
	_trick_time = 0.0
	_was_airborne_during_trick = false
	_cooldown = trick_cooldown
	last_reject_reason = ""
	_fall_reported = false

	_current_board_offset = Vector3.ZERO
	_current_rider_offset = Vector3.ZERO
	_apply_visual_offsets(Vector3.ZERO, Vector3.ZERO)

	var prep_scale := 1.12 if _player.prep_active else 1.0
	_player.launch(definition.jump_speed * prep_scale,
		definition.forward_boost * prep_scale)
	if _animator != null:
		_animator.set_trick_state(true, definition.get_pose_name(), 0.0)
	trick_started.emit(definition.id, definition.display_name)
	state_changed.emit(state)


func _update_trick(delta: float) -> void:
	var definition := active_trick
	if definition == null:
		return
	_trick_time += delta
	trick_progress = clampf(_trick_time / maxf(definition.duration, 0.001),
		0.0, 1.0)
	var eased := _ease_progress(trick_progress, definition.spin_ease)

	var pitch := _board_persistent.x
	if definition.pitch_is_transient:
		pitch += definition.board_pitch_degrees * sin(trick_progress * PI)
	else:
		pitch += definition.board_pitch_degrees * eased
	var yaw := _board_persistent.y + definition.board_yaw_degrees * eased
	var roll := _board_persistent.z + definition.board_roll_degrees * eased
	var rider_yaw := _rider_persistent.y + definition.rider_yaw_degrees * eased

	_current_board_offset = Vector3(pitch, yaw, roll)
	_current_rider_offset = Vector3(0.0, rider_yaw, 0.0)
	_apply_visual_offsets(_current_board_offset, _current_rider_offset)
	if _animator != null:
		_animator.set_trick_state(true, definition.get_pose_name(), trick_progress)

	if not _player.is_grounded():
		_was_airborne_during_trick = true
	if trick_progress >= 1.0 and not trick_completed:
		trick_completed = true
		trick_finished.emit(definition.id, definition.display_name)

	# Jaring pengaman: jika pemain sudah menyentuh tanah tanpa sinyal landed
	# (mis. teleport), evaluasi tetap terjadi dan tidak ada state macet.
	if _was_airborne_during_trick and _player.is_grounded() \
			and _trick_time > 0.12:
		_pending_landing = true
		_pending_impact = maxf(1.0, absf(_previous_velocity.y))


func _ease_progress(progress: float, ease_power: float) -> float:
	if progress >= 1.0:
		return 1.0
	return 1.0 - pow(1.0 - progress, maxf(ease_power, 1.0))


func _apply_visual_offsets(board_offset: Vector3, rider_offset: Vector3) -> void:
	if _board != null:
		_board.rotation = _board_rest_rotation + Vector3(
			deg_to_rad(board_offset.x),
			deg_to_rad(board_offset.y),
			deg_to_rad(board_offset.z))
	if _rider != null:
		_rider.rotation = _rider_rest_rotation + Vector3(0.0,
			deg_to_rad(rider_offset.y), 0.0)


func _update_presence(delta: float) -> void:
	var grounded := _player.is_grounded()
	if grounded:
		_air_time = 0.0
		if state == STATE_AIRBORNE:
			state = STATE_READY
			state_changed.emit(state)
		if state == STATE_READY:
			_safe_timer += delta
			if _safe_timer >= 0.4:
				_safe_timer = 0.0
				_last_safe_transform = _player.global_transform
	elif state == STATE_READY:
		state = STATE_AIRBORNE
		_air_time = 0.0
		state_changed.emit(state)

	if not grounded:
		_air_time += delta


func _recover_balance(delta: float) -> void:
	if state != STATE_READY or balance >= 1.0:
		return
	balance = minf(1.0, balance + balance_recovery_rate * delta)


func _on_player_landed(impact_speed: float) -> void:
	_pending_landing = true
	_pending_impact = maxf(0.0, impact_speed)


func _evaluate_landing(impact_speed: float) -> void:
	var definition := active_trick
	if definition == null:
		return
	var yaw_target := _board_persistent.y + definition.board_yaw_degrees
	var roll_target := _board_persistent.z + definition.board_roll_degrees
	var pitch_target := _board_persistent.x
	if not definition.pitch_is_transient:
		pitch_target += definition.board_pitch_degrees

	var params := {
		"board_yaw_residual": _normalize_degrees(
			_current_board_offset.y - yaw_target),
		"board_roll_residual": _normalize_degrees(
			_current_board_offset.z - roll_target),
		"board_pitch_residual": _normalize_degrees(
			_current_board_offset.x - pitch_target),
		"impact_speed": impact_speed,
		"horizontal_speed": _player.velocity.length(),
		"feet_alignment": measure_foot_alignment(),
		"completed": trick_completed,
	}
	var result := LandingEvaluator.evaluate(definition, params)
	result["trick_id"] = definition.id
	result["display_name"] = definition.display_name
	result["completed"] = trick_completed
	result["board_yaw_offset"] = _current_board_offset.y
	result["board_roll_offset"] = _current_board_offset.z
	result["air_time"] = _air_time
	last_landing = result

	if _animator != null:
		_animator.set_trick_state(false, "", 0.0)

	if bool(result.get("failed", false)):
		fall_reason = "failed_landing"
		if _score != null:
			_score.report_failure(definition,
				", ".join(result.get("reasons", PackedStringArray())))
		_fall_reported = true
		landing_evaluated.emit(result)
		trigger_fall("failed_landing")
		return

	# Pertahankan stance akhir (mis. 180) tetapi normalisasi roll 360 ke 0.
	_board_persistent = Vector3(
		0.0,
		_normalize_degrees(_board_persistent.y + definition.board_yaw_degrees),
		_normalize_degrees(_board_persistent.z + definition.board_roll_degrees))
	_rider_persistent = Vector3(
		0.0,
		_normalize_degrees(_rider_persistent.y + definition.rider_yaw_degrees),
		0.0)
	_apply_visual_offsets(_board_persistent, _rider_persistent)
	_current_board_offset = _board_persistent
	_current_rider_offset = _rider_persistent

	if _score != null:
		_score.award(definition, result)
	landing_evaluated.emit(result)

	if bool(result.get("clean", false)):
		balance = minf(1.0, balance + 0.15)
	else:
		balance = maxf(0.0, balance - 0.30)

	active_trick = null
	trick_progress = 0.0
	if balance <= 0.0:
		trigger_fall("balance_lost")
		return
	state = STATE_READY
	state_changed.emit(state)


func measure_foot_alignment() -> float:
	if _rider == null or _board == null:
		return 1.0
	var shoes: Array[Node3D] = []
	for path in [
		"Rig/Hips/Thigh.L/Shin.L/Foot.L/ShoeMesh.L",
		"Rig/Hips/Thigh.R/Shin.R/Foot.R/ShoeMesh.R",
	]:
		var shoe := _rider.get_node_or_null(path) as Node3D
		if shoe != null:
			shoes.append(shoe)
	if shoes.is_empty():
		return 1.0
	var inverse := _board.global_transform.affine_inverse()
	var total := 0.0
	for shoe in shoes:
		var local := inverse * shoe.global_position
		var lateral := 1.0 - clampf(
			(maxf(absf(local.x) - 0.115, 0.0)) / 0.13, 0.0, 1.0)
		var lengthwise := 1.0 - clampf(
			(maxf(absf(local.z) - 0.30, 0.0)) / 0.16, 0.0, 1.0)
		var height := 1.0 - clampf(
			absf(local.y - 0.01) / 0.20, 0.0, 1.0)
		total += lateral * lengthwise * height
	return clampf(total / float(shoes.size()), 0.0, 1.0)


func _check_environment_collisions() -> void:
	if state == STATE_FALL or state == STATE_RECOVERY:
		return
	if _collision_timer > 0.0 or _player == null:
		return
	var previous_speed := _previous_velocity.length()
	if previous_speed < collision_fall_speed:
		return
	var count := _player.get_slide_collision_count()
	for index in count:
		var collision := _player.get_slide_collision(index)
		if collision == null:
			continue
		var normal := collision.get_normal()
		if normal.y > 0.55:
			continue
		var into := -_previous_velocity.normalized().dot(normal)
		if into <= 0.0:
			continue
		var impact := previous_speed * into
		if impact >= collision_fall_speed:
			report_environment_impact(impact, normal)
			return


func report_environment_impact(impact_speed: float, normal: Vector3) -> bool:
	_ensure_initialized()
	if not _initialized or state == STATE_FALL or state == STATE_RECOVERY:
		return false
	if impact_speed < collision_fall_speed or absf(normal.y) > 0.6:
		return false
	collision_count += 1
	_collision_timer = collision_cooldown
	if active_trick != null and _score != null and not _fall_reported:
		_score.report_failure(active_trick, "environment collision")
		_fall_reported = true
	trigger_fall("environment_collision")
	return true


func trigger_fall(reason: String) -> void:
	_ensure_initialized()
	if not _initialized or state == STATE_FALL or state == STATE_RECOVERY:
		return
	if active_trick != null and _score != null and not _fall_reported:
		_score.report_failure(active_trick, reason)
		_fall_reported = true
	fall_reason = reason
	fall_count += 1
	state = STATE_FALL
	state_changed.emit(state)
	if _animator != null:
		_animator.set_trick_state(false, "", 0.0)
	var fall_velocity := _fall_velocity()
	if _player != null:
		_player.freeze_movement(true)
	if _ragdoll != null:
		_ragdoll.start(fall_velocity, reason)
	fall_started.emit(reason)


func _fall_velocity() -> Vector3:
	if _player == null:
		return Vector3.FORWARD
	var velocity := _player.velocity
	if velocity.length_squared() < 0.25:
		velocity = _player.heading * maxf(_player.speed, 1.5)
	return velocity


func _on_ragdoll_finished() -> void:
	if state != STATE_FALL:
		return
	_begin_recovery()


func _begin_recovery() -> void:
	if state == STATE_RECOVERY:
		return
	state = STATE_RECOVERY
	recovery_count += 1
	state_changed.emit(state)

	var target := _find_safe_transform()
	if _player != null:
		_player.global_transform = target
		_player.velocity = Vector3.ZERO
		_player.speed = 0.0
		_player.current_steer = 0.0
		_player.freeze_movement(true)
	_board_persistent = Vector3.ZERO
	_rider_persistent = Vector3.ZERO
	_current_board_offset = Vector3.ZERO
	_current_rider_offset = Vector3.ZERO
	if _ragdoll != null:
		_ragdoll.begin_recovery()
	recovery_started.emit()


func _on_ragdoll_state_changed(state_name: String) -> void:
	if state_name == "recovered":
		_finish_recovery()


func _finish_recovery() -> void:
	if _player != null:
		_player.freeze_movement(false)
		_player.velocity = Vector3.ZERO
		_player.speed = 0.0
	_player.restore_visual_basis()
	_board_persistent = Vector3.ZERO
	_rider_persistent = Vector3.ZERO
	_current_board_offset = Vector3.ZERO
	_current_rider_offset = Vector3.ZERO
	active_trick = null
	trick_progress = 0.0
	trick_completed = false
	balance = 1.0
	_cooldown = 0.2
	state = STATE_READY
	_last_safe_transform = _player.global_transform if _player != null \
		else _last_safe_transform
	state_changed.emit(state)
	recovery_finished.emit()


func _find_safe_transform() -> Transform3D:
	var fallback := _last_safe_transform
	if _player == null or not _player.is_inside_tree():
		return fallback
	var space := _player.get_world_3d().direct_space_state
	if space == null:
		return fallback
	var yaw := _player.rotation.y
	var candidates: Array[Vector3] = []
	candidates.append(_last_safe_transform.origin)
	candidates.append(_player.global_position + Vector3.UP * 0.6)
	var current := _player.global_position
	for radius in [0.9, 1.6]:
		for index in 8:
			var angle := TAU * float(index) / 8.0
			candidates.append(current + Vector3(
				cos(angle) * radius, 0.8, sin(angle) * radius))
	var exclude: Array[RID] = [_player.get_rid()]
	for candidate in candidates:
		var from := candidate + Vector3.UP * 2.5
		var to := candidate + Vector3.DOWN * 4.0
		var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
		ray.exclude = exclude
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			continue
		var hit_position: Vector3 = hit["position"]
		var hit_normal: Vector3 = hit["normal"] if hit.has("normal") else Vector3.UP
		if hit_normal.dot(Vector3.UP) < 0.55:
			continue
		var spawn := hit_position + Vector3.UP * 0.09
		var sphere := SphereShape3D.new()
		sphere.radius = 0.30
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = sphere
		query.transform = Transform3D(Basis.IDENTITY, spawn + Vector3.UP * 0.9)
		query.collision_mask = 1
		query.exclude = exclude
		if space.intersect_shape(query, 1).is_empty():
			return Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), spawn)
	if fallback.origin != Vector3.ZERO:
		return fallback
	return Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)),
		_player.global_position + Vector3.UP * 1.0)


func _on_player_reset() -> void:
	reset_state(false)


func reset_state(clear_counters := false) -> void:
	if _player != null:
		_player.freeze_movement(false)
	if _ragdoll != null:
		_ragdoll.force_reset()
	_board_persistent = Vector3.ZERO
	_rider_persistent = Vector3.ZERO
	_current_board_offset = Vector3.ZERO
	_current_rider_offset = Vector3.ZERO
	if _board != null:
		_board_rest_rotation = _board.rotation
	if _rider != null:
		_rider_rest_rotation = _rider.rotation
	if _animator != null:
		_animator.set_trick_state(false, "", 0.0)
	active_trick = null
	trick_progress = 0.0
	trick_completed = false
	_trick_time = 0.0
	_cooldown = 0.0
	balance = 1.0
	last_landing = {}
	fall_reason = ""
	state = STATE_READY
	if clear_counters:
		fall_count = 0
		recovery_count = 0
		collision_count = 0
	state_changed.emit(state)
	if _player != null:
		_last_safe_transform = _player.global_transform


func register_trick(definition: TrickDefinition) -> void:
	if definition == null:
		return
	_defs[definition.id] = definition
	if definition.id not in definitions:
		definitions.append(definition)


func get_definition(trick_id: StringName) -> TrickDefinition:
	_ensure_initialized()
	return _defs.get(trick_id, null) as TrickDefinition


func get_definitions() -> Array[TrickDefinition]:
	_ensure_initialized()
	var result: Array[TrickDefinition] = []
	for trick in _defs.values():
		result.append(trick)
	return result


func get_telemetry() -> Dictionary:
	var display := ""
	if active_trick != null:
		display = active_trick.display_name
	elif not last_landing.is_empty():
		display = String(last_landing.get("display_name", ""))
	return {
		"state": state,
		"trick_id": active_trick.id if active_trick != null else &"",
		"trick_name": display,
		"progress": trick_progress,
		"completed": trick_completed,
		"airborne": _player.is_airborne() if _player != null else false,
		"air_time": _air_time,
		"landing": String(last_landing.get("quality_name", "-")),
		"last_result": last_landing,
		"balance": balance,
		"fall_count": fall_count,
		"recovery_count": recovery_count,
		"collision_count": collision_count,
		"fall_reason": fall_reason,
		"ragdoll": _ragdoll.get_state_name() if _ragdoll != null else "n/a",
		"reject": last_reject_reason,
		"last_request": last_requested_id,
		"board_offset": _current_board_offset,
		"rider_offset": _current_rider_offset,
	}


func _normalize_degrees(value: float) -> float:
	return value - 360.0 * round(value / 360.0)
