class_name SkateboardDebugDisplay
extends Label

## Debug display khusus scene pengujian Tahap 2.
## Menampilkan kecepatan, ground state, kemiringan, steering, dan cooldown push.
## Tidak dipakai di UI final.

@export var player_path: NodePath

var _player: SkateboardController


func _ready() -> void:
	_player = _resolve_player()
	if _player == null:
		push_warning("SkateboardDebugDisplay: SkateboardController tidak ditemukan")
	_refresh()


func _process(_delta: float) -> void:
	if _player == null:
		_player = _resolve_player()
		if _player == null:
			return
	_refresh()


func _resolve_player() -> SkateboardController:
	var node := get_node_or_null(player_path)
	if node is SkateboardController:
		return node as SkateboardController
	return get_tree().get_first_node_in_group(
		SkateboardController.GROUP_NAME) as SkateboardController


func _refresh() -> void:
	var telemetry := _player.get_telemetry()
	var position: Vector3 = telemetry["position"]
	var cooldown: float = telemetry["push_cooldown"]
	var pushing: bool = telemetry["pushing"]
	var push_text := "PUSHING" if pushing else "READY"
	if not pushing and cooldown > 0.0:
		push_text = "WAIT %.2fs" % cooldown

	text = "\n".join([
		"SKATEBOARD PHYSICS TEST",
		"Speed      : %.2f m/s  (%.1f km/h)" % [
			telemetry["speed"], telemetry["speed"] * 3.6],
		"Ground     : %s" % telemetry["state"],
		"Slope      : %.1f deg" % telemetry["slope"],
		"Steer      : %+.2f" % telemetry["steer"],
		"Push       : %s" % push_text,
		"Position   : x %.1f  y %.2f  z %.1f" % [
			position.x, position.y, position.z],
		"FPS        : %d" % telemetry["fps"],
		"",
		"W push   S brake   A/D steer   R reset",
	])
