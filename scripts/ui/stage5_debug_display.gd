class_name Stage5DebugDisplay
extends Label

## Debug display scene uji Stage 5.
## Menampilkan challenge aktif, timer, progres, shard, checkpoint, dan skor.

@export var player_path: NodePath
@export var manager_path: NodePath
@export var score_path: NodePath
@export var animator_path: NodePath

var _player: SkateboardController
var _manager = null
var _score: TrickScoreSystem
var _animator: RiderAnimator


func _ready() -> void:
	_resolve_nodes()
	_refresh()


func _process(_delta: float) -> void:
	if _player == null or _manager == null:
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
	if _manager == null:
		_manager = get_node_or_null(manager_path)
		if _manager == null:
			_manager = get_tree().get_first_node_in_group("challenge_manager")
	if _score == null:
		_score = get_node_or_null(score_path) as TrickScoreSystem
		if _score == null:
			_score = get_tree().get_first_node_in_group(
				"trick_score_system") as TrickScoreSystem
	if _animator == null and _player != null:
		_animator = get_node_or_null(animator_path) as RiderAnimator
		if _animator == null:
			_animator = _player.get_node_or_null(
				"Visual/RiderAnimator") as RiderAnimator


func _refresh() -> void:
	if _player == null:
		text = "PROJECT SKATE — STAGE 5\nWaiting for player..."
		return
	var telemetry := _player.get_telemetry()
	var position: Vector3 = telemetry["position"]
	var score_text := "0"
	var combo := 0
	if _score != null:
		score_text = str(_score.total_score)
		combo = _score.combo
	var anim_state := "n/a"
	if _animator != null:
		anim_state = _animator.get_state_name()

	var challenge_line := "Challenge   : -"
	var progress_line := "Progress    : -"
	var stats_line := "Completed   : 0   Career 0"
	var shard_line := "Shards      : 0 / 0"
	var checkpoint_line := "Checkpoint  : -"
	if _manager != null:
		var data: Dictionary = _manager.get_telemetry()
		var active: Dictionary = data.get("active", {})
		if active.is_empty():
			challenge_line = "Challenge   : idle"
			progress_line = "Progress    : ride into a ring"
		else:
			challenge_line = "Challenge   : %s  [%s]" % [
				String(active.get("name", "-")),
				String(active.get("state", "-"))]
			progress_line = "Progress    : %d / %d   %.1f s" % [
				int(active.get("progress", 0)),
				int(active.get("target", 0)),
				float(active.get("time_left", 0.0))]
		stats_line = "Completed   : %d   Career %d" % [
			int(data.get("completed", 0)), int(data.get("career_score", 0))]
		shard_line = "Shards      : %d / %d" % [
			int(data.get("collectibles", 0)),
			int(data.get("collectibles_total", 0))]
		checkpoint_line = "Checkpoint  : %d / %d  %s" % [
			int(data.get("checkpoints_active", 0)),
			int(data.get("checkpoints", 0)),
			String(data.get("last_checkpoint_name", "-"))]

	text = "\n".join([
		"PROJECT SKATE — STAGE 5",
		"Speed       : %.2f m/s  (%.1f km/h)" % [
			telemetry["speed"], telemetry["speed"] * 3.6],
		"Ground      : %s" % ("AIR" if telemetry["airborne"] else "GROUND"),
		challenge_line,
		progress_line,
		stats_line,
		shard_line,
		checkpoint_line,
		"Trick score : %s   Combo x%d" % [score_text, combo],
		"Animation   : %s" % anim_state,
		"Position    : x %.1f  y %.2f  z %.1f" % [
			position.x, position.y, position.z],
		"FPS         : %d" % telemetry["fps"],
		"",
		"Keys 1 Ollie  2 Kickflip  3 Heelflip  4 Shove-it",
		"     5 FS 180  6 BS 180   R reset to checkpoint",
		"Touch: flick pad for tricks, ride through rings.",
	])
