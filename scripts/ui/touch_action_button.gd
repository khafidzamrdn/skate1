class_name TouchActionButton
extends Control

## Tombol sentuh minimalis yang mendukung multi-touch.
##
## Tombol memberi input ke InputMap yang sama dengan keyboard. Tidak ada sistem
## input gameplay kedua. Untuk tombol toggle (mis. pemilih mode), isi
## `action_name` kosong dan sambungkan sinyal `tapped`.

signal pressed_changed(is_pressed: bool)
signal tapped

@export var action_name: StringName
@export var label_text := ""
@export var base_color := Color(0.07, 0.11, 0.1, 0.58)
@export var pressed_color := Color(0.86, 0.64, 0.32, 0.8)
@export var outline_color := Color(1.0, 1.0, 1.0, 0.45)
@export var text_color := Color(1.0, 1.0, 1.0, 0.96)
@export var is_toggle := false

var _touch_index := -1
var _down := false
var _toggled := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not is_processing_input():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _touch_index < 0 and _contains_point(touch.position):
				begin_touch(touch.index)
				get_viewport().set_input_as_handled()
		elif touch.index == _touch_index:
			end_touch(touch.index)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			if mouse.pressed:
				if _touch_index < 0 and _contains_point(mouse.position):
					begin_touch(-2)
					get_viewport().set_input_as_handled()
			elif _touch_index == -2:
				end_touch(-2)
				get_viewport().set_input_as_handled()


func begin_touch(index: int) -> void:
	if _touch_index >= 0:
		return
	_touch_index = index
	if is_toggle:
		_toggled = not _toggled
		pressed_changed.emit(_toggled)
		tapped.emit()
		queue_redraw()
		return
	_set_down(true)


func end_touch(index: int) -> void:
	if index != _touch_index:
		return
	_touch_index = -1
	if not is_toggle:
		_set_down(false)


func cancel_touch() -> void:
	if _touch_index >= 0:
		_touch_index = -1
		if not is_toggle:
			_set_down(false)


func simulate(touch_index := 0) -> void:
	begin_touch(touch_index)
	end_touch(touch_index)


func set_text(value: String) -> void:
	label_text = value
	queue_redraw()


func set_toggled(value: bool) -> void:
	_toggled = value
	queue_redraw()


func is_toggled() -> bool:
	return _toggled


func is_action_down() -> bool:
	return _down


func get_center_global() -> Vector2:
	return get_global_rect().get_center()


func _set_down(value: bool) -> void:
	if _down == value:
		return
	_down = value
	if not action_name.is_empty():
		if InputMap.has_action(action_name):
			if _down:
				Input.action_press(action_name)
			else:
				Input.action_release(action_name)
		else:
			push_warning("TouchActionButton: action %s tidak ditemukan"
				% action_name)
	pressed_changed.emit(_down)
	queue_redraw()


func _contains_point(global_point: Vector2) -> bool:
	var center := get_center_global()
	var radius := minf(size.x, size.y) * 0.5 - 2.0
	return global_point.distance_to(center) <= radius + 8.0


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 3.0
	if radius <= 1.0:
		return
	var active := _down or _toggled
	var fill := pressed_color if active else base_color
	var outline := outline_color
	if active:
		outline = Color(1.0, 0.9, 0.68, 0.9)
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 48, outline, 2.5, true)
	if active:
		draw_arc(center, radius * 0.82, 0.0, TAU, 40,
			Color(1.0, 1.0, 1.0, 0.16), 3.0, true)

	if label_text.is_empty():
		return
	var font := get_theme_default_font()
	if font == null:
		return
	var font_size := int(clampf(
		size.y * (0.21 if label_text.length() <= 2 else 0.15), 10.0, 24.0))
	var text_size := font.get_string_size(label_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var ascent := font.get_ascent(font_size)
	var descent := font.get_descent(font_size)
	var text_position := Vector2(
		center.x - text_size.x * 0.5,
		center.y + (ascent - descent) * 0.5)
	draw_string(font, text_position, label_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		cancel_touch()
	elif what == NOTIFICATION_EXIT_TREE:
		cancel_touch()
