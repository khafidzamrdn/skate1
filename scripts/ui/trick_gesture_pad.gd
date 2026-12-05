class_name TrickGesturePad
extends Control

## Area gesture khusus trik, ramah layar sentuh.
##
## Pemain menggeser (flick) di dalam pad. Arah menentukan trik:
##   atas = Ollie, bawah = Pop Shove-it,
##   kiri = Kickflip, kanan = Heelflip,
##   kiri-atas = Frontside 180, kanan-atas = Backside 180.
##
## Satu gesture hanya memicu satu trik. Ada jarak minimum, durasi maksimum,
## dan cooldown agar sentuhan tidak sengaja tidak menghasilkan input ganda.

signal trick_requested(trick_id: StringName)
signal gesture_recognized(direction: StringName)

@export var minimum_swipe := 58.0
@export var maximum_duration := 0.55
@export var minimum_speed := 150.0
@export var input_cooldown := 0.28
@export var accent_color := Color(0.86, 0.64, 0.32, 0.20)
@export var outline_color := Color(1.0, 1.0, 1.0, 0.30)
@export var text_color := Color(1.0, 1.0, 1.0, 0.85)

const DIRECTION_TO_TRICK := {
	&"up": &"ollie",
	&"down": &"pop_shove_it",
	&"down_left": &"pop_shove_it",
	&"down_right": &"pop_shove_it",
	&"left": &"kickflip",
	&"right": &"heelflip",
	&"up_left": &"frontside_180",
	&"up_right": &"backside_180",
}

var last_direction: StringName = &""
var last_rejection := ""

var _touch_index := -1
var _active := false
var _start_position := Vector2.ZERO
var _current_position := Vector2.ZERO
var _start_ticks := 0
var _cooldown := 0.0
var _last_trigger: StringName = &""


func _ready() -> void:
	add_to_group("trick_gesture_pad")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	queue_redraw()


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _active and is_visible_in_tree():
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not is_processing_input():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _touch_index < 0 and get_global_rect().has_point(touch.position):
				begin_gesture(touch.position, touch.index)
				get_viewport().set_input_as_handled()
		elif touch.index == _touch_index:
			end_gesture(touch.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			update_gesture(drag.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			if mouse.pressed:
				if _touch_index < 0 and get_global_rect().has_point(mouse.position):
					begin_gesture(mouse.position, -2)
					get_viewport().set_input_as_handled()
			elif _touch_index == -2:
				end_gesture(mouse.position)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _touch_index == -2:
		update_gesture((event as InputEventMouseMotion).position)


func begin_gesture(position: Vector2, index := -5) -> void:
	if _active:
		return
	_active = true
	_touch_index = index
	_start_position = position
	_current_position = position
	_start_ticks = Time.get_ticks_msec()
	last_rejection = ""
	queue_redraw()


func update_gesture(position: Vector2) -> void:
	if not _active:
		return
	_current_position = position
	queue_redraw()


func end_gesture(position: Vector2) -> void:
	if not _active:
		return
	_current_position = position
	var duration := float(Time.get_ticks_msec() - _start_ticks) / 1000.0
	var delta := _current_position - _start_position
	_active = false
	_touch_index = -1
	queue_redraw()
	_finish(delta, duration)


func _finish(delta: Vector2, duration: float) -> StringName:
	if _cooldown > 0.0:
		last_rejection = "cooldown"
		return &""
	var distance := delta.length()
	if distance < minimum_swipe:
		last_rejection = "swipe too short"
		return &""
	if duration > maximum_duration:
		last_rejection = "swipe too slow"
		return &""
	if duration > 0.001 and distance / duration < minimum_speed:
		last_rejection = "flick too slow"
		return &""
	var direction := classify_direction(delta)
	if direction.is_empty():
		last_rejection = "no direction"
		return &""
	var trick_id: StringName = DIRECTION_TO_TRICK.get(direction, &"")
	if trick_id.is_empty():
		last_rejection = "unmapped direction"
		return &""
	last_direction = direction
	_last_trigger = trick_id
	last_rejection = ""
	_cooldown = input_cooldown
	gesture_recognized.emit(direction)
	trick_requested.emit(trick_id)
	return trick_id


func simulate_gesture(delta: Vector2, duration := 0.12) -> StringName:
	## Dipakai test dan AI. Mengembalikan id trik jika gesture valid.
	return _finish(delta, duration)


static func classify_direction(delta: Vector2) -> StringName:
	if delta.length_squared() < 0.0001:
		return &""
	var direction := delta.normalized()
	var ax := absf(direction.x)
	var ay := absf(direction.y)
	if ay > ax * 1.55:
		return &"up" if direction.y < 0.0 else &"down"
	if ax > ay * 1.55:
		return &"left" if direction.x < 0.0 else &"right"
	if direction.y < 0.0:
		return &"up_left" if direction.x < 0.0 else &"up_right"
	return &"down_left" if direction.x < 0.0 else &"down_right"


static func direction_to_trick(direction: StringName) -> StringName:
	return DIRECTION_TO_TRICK.get(direction, &"")


func get_last_direction() -> StringName:
	return last_direction


func get_last_trigger() -> StringName:
	return _last_trigger


func is_gesture_active() -> bool:
	return _active


func clear_cooldown() -> void:
	_cooldown = 0.0


func get_debug_state() -> Dictionary:
	return {
		"active": _active,
		"direction": last_direction,
		"last_trigger": _last_trigger,
		"rejection": last_rejection,
		"cooldown": _cooldown,
	}


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if rect.size.x < 8.0 or rect.size.y < 8.0:
		return
	var center := rect.get_center()
	var radius := minf(rect.size.x, rect.size.y) * 0.46
	draw_circle(center, radius, Color(0.05, 0.08, 0.07, 0.34))
	draw_arc(center, radius, 0.0, TAU, 56, outline_color, 2.0, true)

	# Panah enam arah.
	var arrow := radius * 0.55
	var thickness := 2.4
	var arrow_color := Color(1.0, 1.0, 1.0, 0.34)
	for angle in [0.0, PI * 0.5, PI, PI * 1.5, PI * 0.25, PI * 1.75]:
		var from := center + Vector2(cos(angle), sin(angle)) * (arrow * 0.45)
		var to := center + Vector2(cos(angle), sin(angle)) * arrow
		draw_line(from, to, arrow_color, thickness, true)

	if _active:
		draw_line(_start_position, _current_position,
			Color(1.0, 0.82, 0.48, 0.95), 4.0, true)
		draw_circle(_start_position, 7.0, accent_color)

	var font := get_theme_default_font()
	if font == null:
		return
	var label := "FLICK"
	if not last_direction.is_empty():
		label = String(last_direction).to_upper()
	var font_size := int(clampf(rect.size.y * 0.10, 11.0, 18.0))
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT,
		-1, font_size)
	draw_string(font, center - text_size * 0.5 + Vector2(0, font_size * 0.35),
		label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)
