class_name TrickFeedbackUI
extends CanvasLayer

## Feedback trik sederhana: nama trik, hasil pendaratan, dan skor.
##
## UI ini hanya membaca sinyal. Tidak ada aturan skor di sini, sehingga Stage 5+
## bisa mengganti sistem skor tanpa mengubah tampilan.

@export var message_duration := 1.5
@export var font_size := 30

var last_message := ""
var last_quality := ""
var last_points := 0

var _label: Label
var _timer := 0.0
var _trick: TrickController
var _score: TrickScoreSystem


func _ready() -> void:
	layer = maxi(layer, 20)
	add_to_group("trick_feedback_ui")
	_label = Label.new()
	_label.name = "TrickMessage"
	_label.anchor_left = 0.5
	_label.anchor_right = 0.5
	_label.offset_left = -360.0
	_label.offset_right = 360.0
	_label.offset_top = 88.0
	_label.offset_bottom = 196.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 7)
	add_child(_label)
	_resolve_nodes()


func _process(delta: float) -> void:
	if _trick == null or _score == null:
		_resolve_nodes()
	if _timer > 0.0:
		_timer = maxf(0.0, _timer - delta)
		var alpha := clampf(_timer / 0.35, 0.0, 1.0)
		if _label != null:
			_label.modulate.a = alpha


func _resolve_nodes() -> void:
	if _trick == null:
		_trick = get_tree().get_first_node_in_group("trick_controller") \
			as TrickController
		if _trick != null:
			_trick.trick_started.connect(_on_trick_started)
			_trick.landing_evaluated.connect(_on_landing)
			_trick.fall_started.connect(_on_fall)
			_trick.recovery_finished.connect(_on_recovery)
	if _score == null:
		_score = get_tree().get_first_node_in_group("trick_score_system") \
			as TrickScoreSystem
		if _score != null:
			_score.trick_scored.connect(_on_scored)


func _on_trick_started(_trick_id: StringName, display_name: String) -> void:
	show_message(display_name, Color(1.0, 0.93, 0.72, 1.0), 0.85)


func _on_landing(result: Dictionary) -> void:
	var name := String(result.get("display_name", "TRICK"))
	var quality := String(result.get("quality_name", ""))
	var color := Color(0.55, 1.0, 0.62, 1.0)
	if quality == "IMPERFECT":
		color = Color(1.0, 0.76, 0.34, 1.0)
	elif quality == "FAILED":
		color = Color(1.0, 0.42, 0.36, 1.0)
	var points := 0
	if _score != null:
		points = int(_score.last_event.get("points", 0))
	var suffix := ""
	if points > 0:
		suffix = "  +%d" % points
	var text := "%s\n%s%s" % [name.to_upper(), quality, suffix]
	show_message(text, color, message_duration)
	last_quality = quality
	last_points = points


func _on_scored(event: Dictionary) -> void:
	last_points = int(event.get("points", 0))


func _on_fall(reason: String) -> void:
	show_message("BAILED\n%s" % reason.replace("_", " ").to_upper(),
		Color(1.0, 0.42, 0.36, 1.0), message_duration)


func _on_recovery() -> void:
	show_message("RECOVERED", Color(0.72, 0.88, 1.0, 1.0), 0.8)


func show_message(text: String, color := Color.WHITE, duration := -1.0) -> void:
	last_message = text
	_timer = message_duration if duration < 0.0 else duration
	if _label != null:
		_label.text = text
		_label.modulate = Color(color.r, color.g, color.b, 1.0)


func get_last_message() -> String:
	return last_message


func _exit_tree() -> void:
	# Lepaskan koneksi agar scene uji bisa dimuat ulang tanpa duplikasi.
	if _trick != null and is_instance_valid(_trick):
		if _trick.trick_started.is_connected(_on_trick_started):
			_trick.trick_started.disconnect(_on_trick_started)
		if _trick.landing_evaluated.is_connected(_on_landing):
			_trick.landing_evaluated.disconnect(_on_landing)
		if _trick.fall_started.is_connected(_on_fall):
			_trick.fall_started.disconnect(_on_fall)
		if _trick.recovery_finished.is_connected(_on_recovery):
			_trick.recovery_finished.disconnect(_on_recovery)
	if _score != null and is_instance_valid(_score):
		if _score.trick_scored.is_connected(_on_scored):
			_score.trick_scored.disconnect(_on_scored)
