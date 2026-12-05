class_name Stage3DebugDisplay
extends Label

## Debug display untuk scene pengujian Tahap 3.
## Menampilkan integrasi fisika, animasi, kamera, mantel, dan mode touch.

@export var player_path: NodePath
@export var animator_path: NodePath
@export var camera_path: NodePath
@export var touch_controls_path: NodePath

var _player: SkateboardController
var _animator: RiderAnimator
var _camera: CinematicCamera
var _touch: TouchControls


func _ready() -> void:
	_resolve_nodes()
	_refresh()


func _process(_delta: float) -> void:
	if _player == null or _animator == null or _camera == null or _touch == null:
		_resolve_nodes()
	if _player == null:
		return
	_refresh()


func _resolve_nodes() -> void:
	if _player == null:
		_player = get_node_or_null(player_path) as SkateboardController
		if _player == null:
			_player = get_tree().get_first_node_in_group(
				SkateboardController.GROUP_NAME) as SkateboardController
	if _animator == null and _player != null:
		_animator = get_node_or_null(animator_path) as RiderAnimator
		if _animator == null:
			_animator = _player.get_node_or_null(
				"Visual/RiderAnimator") as RiderAnimator
	if _camera == null:
		_camera = get_node_or_null(camera_path) as CinematicCamera
	if _touch == null:
		_touch = get_node_or_null(touch_controls_path) as TouchControls


func _refresh() -> void:
	var telemetry := _player.get_telemetry()
	var position: Vector3 = telemetry["position"]
	var anim_state := "n/a"
	if _animator != null:
		anim_state = _animator.get_state_name()
	var camera_distance := 0.0
	var camera_fov := 0.0
	var camera_blocked := false
	if _camera != null:
		var camera_state := _camera.get_telemetry()
		camera_distance = camera_state["actual_distance"]
		camera_fov = camera_state["fov"]
		camera_blocked = camera_state["obstructed"]
	var mode := "n/a"
	if _touch != null:
		mode = _touch.get_mode_name()
	var flight := "AIR" if telemetry["airborne"] else "GROUND"
	var push_text := "PUSH" if telemetry["pushing"] else "-"
	if telemetry["braking"]:
		push_text = "BRAKE"
	if telemetry["prep"]:
		push_text = "PREP"

	text = "\n".join([
		"PROJECT SKATE — STAGE 3",
		"Speed       : %.2f m/s  (%.1f km/h)" % [
			telemetry["speed"], telemetry["speed"] * 3.6],
		"Ground      : %s   Steer %+.2f" % [flight, telemetry["steer"]],
		"Animation   : %s" % anim_state,
		"Action      : %s" % push_text,
		"Camera      : %.1f m  FOV %.1f  %s" % [
			camera_distance, camera_fov,
			"BLOCKED" if camera_blocked else "CLEAR"],
		"Touch       : %s" % mode,
		"Position    : x %.1f  y %.2f  z %.1f" % [
			position.x, position.y, position.z],
		"FPS         : %d" % telemetry["fps"],
		"",
		"W push  S brake  A/D steer  Space prep  R reset",
		"Touch: left steer, right push/brake. Mode chip top-right.",
	])
