class_name TouchControls
extends CanvasLayer

## Kontrol touchscreen Project Skate.
##
## Simple mode: belok kiri/kanan, push, brake.
## Advanced mode: menambah area persiapan trik. Belum ada trik kompleks.
## Semua tombol mengirim ke InputMap yang sama dengan keyboard.

signal mode_changed(advanced: bool)

const ACTION_LEFT := &"skate_left"
const ACTION_RIGHT := &"skate_right"
const ACTION_PUSH := &"skate_push"
const ACTION_BRAKE := &"skate_brake"
const ACTION_PREP := &"skate_prep"

@export var advanced_mode := true
@export var show_mode_toggle := true
@export var minimum_button_size := 70.0
@export var maximum_button_size := 118.0
@export var safe_margin_fraction := 0.035

var _root: Control
var _buttons: Dictionary = {}
var _mode_button: TouchActionButton
var _last_layout := Vector2.ZERO


func _ready() -> void:
	layer = maxi(layer, 10)
	_root = Control.new()
	_root.name = "TouchRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_create_button(ACTION_LEFT, "SteerLeft", "LEFT", "<")
	_create_button(ACTION_RIGHT, "SteerRight", "RIGHT", ">")
	_create_button(ACTION_PUSH, "PushButton", "PUSH", "PUSH")
	_create_button(ACTION_BRAKE, "BrakeButton", "BRAKE", "BRAKE")
	_create_button(ACTION_PREP, "PrepButton", "PREP", "PREP")

	_mode_button = TouchActionButton.new()
	_mode_button.name = "ModeButton"
	_mode_button.is_toggle = true
	_mode_button.label_text = "ADV"
	_mode_button.tooltip_text = "Simple / Advanced controls"
	_mode_button.tapped.connect(_toggle_mode)
	_root.add_child(_mode_button)

	get_viewport().size_changed.connect(_layout)
	visibility_changed.connect(_on_visibility_changed)
	_layout()
	_apply_mode()


func _create_button(action: StringName, node_name: String,
		label: String, text: String) -> void:
	var button := TouchActionButton.new()
	button.name = node_name
	button.action_name = action
	button.label_text = text
	button.tooltip_text = label
	_root.add_child(button)
	_buttons[action] = button


func _layout() -> void:
	if _root == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	_last_layout = viewport_size
	_root.position = Vector2.ZERO
	_root.size = viewport_size

	var safe := _safe_rect(viewport_size)
	var margin := clampf(minf(viewport_size.x, viewport_size.y)
		* safe_margin_fraction, 12.0, 44.0)
	safe = safe.grow(-margin)
	if safe.size.x < 200.0 or safe.size.y < 160.0:
		safe = Rect2(Vector2(margin, margin),
			viewport_size - Vector2(margin, margin) * 2.0)

	var size := clampf(minf(viewport_size.x, viewport_size.y) * 0.15,
		minimum_button_size, maximum_button_size)
	size = minf(size, minf(safe.size.x * 0.19, safe.size.y * 0.28))
	var gap := size * 0.16
	var bottom := safe.end.y - size

	var left := _button(ACTION_LEFT)
	var right := _button(ACTION_RIGHT)
	var push := _button(ACTION_PUSH)
	var brake := _button(ACTION_BRAKE)
	var prep := _button(ACTION_PREP)
	left.position = Vector2(safe.position.x, bottom)
	right.position = Vector2(safe.position.x + size + gap, bottom)
	push.position = Vector2(safe.end.x - size, bottom)
	brake.position = Vector2(push.position.x - size - gap, bottom)
	prep.position = Vector2(push.position.x, bottom - size - gap * 1.3)

	for button in [left, right, push, brake, prep]:
		button.size = Vector2(size, size)

	if _mode_button != null:
		var mode_size := size * 0.56
		_mode_button.position = Vector2(
			safe.end.x - mode_size, safe.position.y)
		_mode_button.size = Vector2(mode_size, mode_size)
		_mode_button.visible = show_mode_toggle

	_apply_mode()


func _safe_rect(viewport_size: Vector2) -> Rect2:
	var safe := Rect2(Vector2.ZERO, viewport_size)
	var screen := Vector2(DisplayServer.get_display_safe_area().size)
	if screen.x <= 0.0 or screen.y <= 0.0:
		return safe
	var window_size := Vector2(get_window().size)
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return safe
	var display_safe := DisplayServer.get_display_safe_area()
	var scale := viewport_size / window_size
	var mapped := Rect2(Vector2(display_safe.position) * scale,
		screen * scale)
	if mapped.size.x < viewport_size.x * 0.5 \
			or mapped.size.y < viewport_size.y * 0.5:
		return safe
	return mapped.intersection(safe)


func _apply_mode() -> void:
	var prep := _button(ACTION_PREP)
	if prep != null:
		prep.visible = advanced_mode
		if not advanced_mode:
			prep.cancel_touch()
	if _mode_button != null:
		_mode_button.label_text = "ADV" if advanced_mode else "SIM"
		_mode_button.set_toggled(advanced_mode)


func _toggle_mode() -> void:
	set_advanced_mode(not advanced_mode)


func set_advanced_mode(advanced: bool) -> void:
	if advanced_mode == advanced:
		return
	advanced_mode = advanced
	_apply_mode()
	mode_changed.emit(advanced_mode)


func is_advanced_mode() -> bool:
	return advanced_mode


func get_mode_name() -> String:
	return "ADVANCED" if advanced_mode else "SIMPLE"


func get_action_button(action: StringName) -> TouchActionButton:
	return _button(action)


func get_buttons() -> Dictionary:
	return _buttons.duplicate()


func release_all() -> void:
	for button in _buttons.values():
		(button as TouchActionButton).cancel_touch()
	if _mode_button != null:
		_mode_button.cancel_touch()


func _button(action: StringName) -> TouchActionButton:
	return _buttons.get(action, null) as TouchActionButton


func _on_visibility_changed() -> void:
	if not visible:
		release_all()


func _exit_tree() -> void:
	release_all()
