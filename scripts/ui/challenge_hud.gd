class_name ChallengeHUD
extends CanvasLayer

## HUD challenge Tahap 5.
##
## HUD hanya membaca sinyal dan telemetri `ChallengeManager`. Tidak ada aturan
## challenge di sini, sehingga sistem challenge bisa diganti tanpa menyentuh
## tampilan. Teks diperbarui 10 kali per detik agar murah di Android.

@export var challenge_font_size := 19
@export var stats_font_size := 19
@export var message_font_size := 30
@export var message_duration := 2.0

var _challenge_label: Label
var _stats_label: Label
var _message_label: Label
var _manager = null
var _retry := 0.0
var _refresh_timer := 0.0
var _message_timer := 0.0


func _ready() -> void:
	layer = maxi(layer, 18)
	add_to_group("challenge_hud")
	_build_ui()
	call_deferred("_resolve_manager")


func _process(delta: float) -> void:
	if _manager == null:
		_retry = maxf(0.0, _retry - delta)
		if _retry <= 0.0:
			_retry = 0.5
			_resolve_manager()
	_refresh_timer = maxf(0.0, _refresh_timer - delta)
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.1
		_refresh()
	if _message_timer > 0.0:
		_message_timer = maxf(0.0, _message_timer - delta)
		if _message_label != null:
			_message_label.modulate.a = clampf(_message_timer / 0.4, 0.0, 1.0)


func show_message(text: String, color := Color.WHITE, duration := -1.0) -> void:
	if _message_label == null:
		return
	_message_label.text = text
	_message_label.modulate = Color(color.r, color.g, color.b, 1.0)
	_message_timer = message_duration if duration < 0.0 else duration


func get_ui_state() -> Dictionary:
	return {
		"challenge": _challenge_label.text if _challenge_label != null else "",
		"stats": _stats_label.text if _stats_label != null else "",
		"message": _message_label.text if _message_label != null else "",
		"manager": _manager != null,
	}


func _resolve_manager() -> void:
	if _manager != null and is_instance_valid(_manager):
		return
	_manager = get_tree().get_first_node_in_group("challenge_manager")
	if _manager == null:
		return
	_connect_signal("challenge_started", _on_challenge_started)
	_connect_signal("challenge_progressed", _on_challenge_progressed)
	_connect_signal("challenge_completed", _on_challenge_completed)
	_connect_signal("challenge_failed", _on_challenge_failed)
	_connect_signal("collectible_collected", _on_collectible_collected)
	_connect_signal("checkpoint_activated", _on_checkpoint_activated)
	_refresh()


func _connect_signal(signal_name: String, callable: Callable) -> void:
	if _manager == null or not _manager.has_signal(signal_name):
		return
	if not _manager.is_connected(signal_name, callable):
		_manager.connect(signal_name, callable)


func _refresh() -> void:
	if _challenge_label == null or _stats_label == null:
		return
	if _manager == null:
		_challenge_label.text = "CHALLENGE\nLooking for the park..."
		_stats_label.text = ""
		return
	var data: Dictionary = _manager.get_telemetry()
	var active: Dictionary = data.get("active", {})
	if active.is_empty():
		_challenge_label.text = "CHALLENGE\nRide into a glowing ring to start.\nCollect shards and set a checkpoint."
	else:
		var kind := String(active.get("kind", "SPOT"))
		var state := String(active.get("state", "IDLE"))
		var progress := int(active.get("progress", 0))
		var target := int(active.get("target", 1))
		var time_left := float(active.get("time_left", 0.0))
		var suffix := ""
		if state == "FAILED":
			suffix = "  RETRYING"
		_challenge_label.text = "CHALLENGE — %s%s\n%s\n%s  •  %.1f s" % [
			kind,
			suffix,
			String(active.get("name", "Challenge")),
			"%d / %d" % [progress, target] if kind == "SPOT"
				else "%d / %d pts" % [progress, target],
			time_left,
		]
	var total := int(data.get("collectibles_total", 0))
	_stats_label.text = "\n".join([
		"SKY SHARDS   %d / %d" % [int(data.get("collectibles", 0)), total],
		"CHALLENGES   %d" % int(data.get("completed", 0)),
		"CAREER       %d" % int(data.get("career_score", 0)),
		"CHECKPOINTS  %d / %d" % [
			int(data.get("checkpoints_active", 0)),
			int(data.get("checkpoints", 0))],
	])


func _on_challenge_started(challenge) -> void:
	if challenge == null or challenge.definition == null:
		return
	var definition = challenge.definition
	var color := Color(0.92, 0.98, 0.80, 1.0)
	var text := "%s\n%s" % [
		definition.display_name.to_upper(),
		definition.get_objective_text(),
	]
	show_message(text, color, 1.8)
	_refresh()


func _on_challenge_progressed(challenge, progress: int, target: int) -> void:
	if challenge == null or challenge.definition == null:
		return
	if challenge.definition.kind == ChallengeDefinition.Kind.SPOT:
		show_message("SPOT  %d / %d" % [progress, target],
			Color(0.72, 0.94, 1.0, 1.0), 0.9)
	_refresh()


func _on_challenge_completed(challenge, reward: int) -> void:
	var title := "CHALLENGE"
	if challenge != null and challenge.definition != null:
		title = String(challenge.definition.display_name).to_upper()
	show_message("%s CLEARED\n+%d" % [title, reward],
		Color(0.58, 1.0, 0.66, 1.0), 2.2)
	_refresh()


func _on_challenge_failed(_challenge, reason: String) -> void:
	var text := "TIME UP\nChallenge failed"
	if reason != "time_up":
		text = "CHALLENGE FAILED\n%s" % reason.replace("_", " ").to_upper()
	show_message(text, Color(1.0, 0.55, 0.42, 1.0), 2.2)
	_refresh()


func _on_collectible_collected(count: int, total: int, _collectible) -> void:
	show_message("SKY SHARD  %d / %d" % [count, total],
		Color(0.62, 0.98, 0.84, 1.0), 1.2)
	_refresh()


func _on_checkpoint_activated(checkpoint) -> void:
	var title := "Checkpoint"
	if checkpoint != null:
		title = String(checkpoint.display_name)
	show_message("CHECKPOINT\n%s" % title.to_upper(),
		Color(0.72, 0.88, 1.0, 1.0), 1.6)
	_refresh()


func _build_ui() -> void:
	_challenge_label = _make_label("ChallengeLabel", challenge_font_size)
	_challenge_label.anchor_left = 0.0
	_challenge_label.anchor_right = 0.0
	_challenge_label.offset_left = 18.0
	_challenge_label.offset_top = 14.0
	_challenge_label.offset_right = 560.0
	_challenge_label.offset_bottom = 176.0
	_challenge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_challenge_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_challenge_label.text = "CHALLENGE"

	_stats_label = _make_label("StatsLabel", stats_font_size)
	_stats_label.anchor_left = 1.0
	_stats_label.anchor_right = 1.0
	_stats_label.offset_left = -330.0
	_stats_label.offset_top = 14.0
	_stats_label.offset_right = -18.0
	_stats_label.offset_bottom = 150.0
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	_message_label = _make_label("MessageLabel", message_font_size)
	_message_label.anchor_left = 0.5
	_message_label.anchor_right = 0.5
	_message_label.offset_left = -420.0
	_message_label.offset_top = 118.0
	_message_label.offset_right = 420.0
	_message_label.offset_bottom = 236.0
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_message_label.modulate.a = 0.0


func _make_label(node_name: String, size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	return label
