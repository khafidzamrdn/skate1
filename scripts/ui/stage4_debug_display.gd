class_name Stage4DebugDisplay
extends Label

## Debug display scene uji Stage 4.
## Menampilkan state trik, airborne, landing, collision, fall, recovery, dan skor.

@export var player_path: NodePath
@export var trick_path: NodePath
@export var animator_path: NodePath
@export var score_path: NodePath
@export var ragdoll_path: NodePath
@export var gesture_path: NodePath

var _player: SkateboardController
var _trick: TrickController
var _animator: RiderAnimator
var _score: TrickScoreSystem
var _ragdoll: FallRagdoll
var _gesture: TrickGesturePad


func _ready() -> void:
	_resolve_nodes()
	_refresh()


func _process(_delta: float) -> void:
	if _player == null or _trick == null:
		_resolve_nodes()
	if _player == null or _trick == null:
		return
	_refresh()


func _resolve_nodes() -> void:
	if _player == null:
		_player = get_node_or_null(player_path) as SkateboardController
		if _player == null:
			_player = get_tree().get_first_node_in_group(
				SkateboardController.GROUP_NAME) as SkateboardController
	if _trick == null:
		_trick = get_node_or_null(trick_path) as TrickController
		if _trick == null:
			_trick = get_tree().get_first_node_in_group(
				"trick_controller") as TrickController
	if _animator == null and _player != null:
		_animator = get_node_or_null(animator_path) as RiderAnimator
		if _animator == null:
			_animator = _player.get_node_or_null(
				"Visual/RiderAnimator") as RiderAnimator
	if _score == null:
		_score = get_node_or_null(score_path) as TrickScoreSystem
		if _score == null:
			_score = get_tree().get_first_node_in_group(
				"trick_score_system") as TrickScoreSystem
	if _ragdoll == null:
		_ragdoll = get_node_or_null(ragdoll_path) as FallRagdoll
		if _ragdoll == null and _player != null:
			_ragdoll = _player.get_node_or_null("FallRagdoll") as FallRagdoll
	if _gesture == null:
		_gesture = get_node_or_null(gesture_path) as TrickGesturePad
		if _gesture == null:
			_gesture = get_tree().get_first_node_in_group(
				"trick_gesture_pad") as TrickGesturePad


func _refresh() -> void:
	var telemetry := _player.get_telemetry()
	var trick := _trick.get_telemetry()
	var position: Vector3 = telemetry["position"]
	var anim_state := "n/a"
	if _animator != null:
		anim_state = _animator.get_state_name()
	var score_text := "0"
	var combo := 0
	if _score != null:
		score_text = str(_score.total_score)
		combo = _score.combo
	var gesture_text := "-"
	if _gesture != null:
		var state := _gesture.get_debug_state()
		gesture_text = String(state["direction"])
		if gesture_text.is_empty():
			gesture_text = "-"
		if not String(state["rejection"]).is_empty():
			gesture_text += " (%s)" % String(state["rejection"])
	var trick_line := "Trick       : %s  %s" % [
		String(trick["state"]),
		trick["trick_name"] if not String(trick["trick_name"]).is_empty()
			else "-"]
	if trick["state"] == "TRICK":
		trick_line += "  %d%%%s" % [
			int(float(trick["progress"]) * 100.0),
			"  DONE" if trick["completed"] else ""]
	var landing := String(trick["landing"])
	if landing.is_empty():
		landing = "-"
	var last_result: Dictionary = trick["last_result"]
	if not last_result.is_empty():
		var reasons: PackedStringArray = last_result.get("reasons",
			PackedStringArray())
		if not reasons.is_empty():
			landing += " (%s)" % reasons[0]
	var ragdoll_state := "n/a"
	if _ragdoll != null:
		ragdoll_state = _ragdoll.get_state_name()

	text = "\n".join([
		"PROJECT SKATE — STAGE 4",
		"Speed       : %.2f m/s  (%.1f km/h)" % [
			telemetry["speed"], telemetry["speed"] * 3.6],
		"Ground      : %s   Balance %d%%" % [
			"AIR" if telemetry["airborne"] else "GROUND",
			int(float(trick["balance"]) * 100.0)],
		trick_line,
		"Landing     : %s" % landing,
		"Collision   : %d   Fall %d   Recovery %d" % [
			int(trick["collision_count"]), int(trick["fall_count"]),
			int(trick["recovery_count"])],
		"Ragdoll     : %s   Reason %s" % [
			ragdoll_state,
			String(trick["fall_reason"]) if not String(
				trick["fall_reason"]).is_empty() else "-"],
		"Gesture     : %s" % gesture_text,
		"Animation   : %s" % anim_state,
		"Score       : %s   Combo x%d" % [score_text, combo],
		"Position    : x %.1f  y %.2f  z %.1f" % [
			position.x, position.y, position.z],
		"FPS         : %d" % telemetry["fps"],
		"",
		"Keys 1 Ollie  2 Kickflip  3 Heelflip  4 Shove-it",
		"     5 FS 180  6 BS 180   R reset",
		"Touch: flick pad for tricks, drag pad for direction.",
	])
