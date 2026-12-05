class_name ChallengeBase
extends Node3D

## Dasar challenge Tahap 5.
##
## Challenge dimulai saat pemain memasuki `StartZone`, lalu berjalan sampai
## target tercapai atau waktu habis. Subclass hanya perlu mengisi `_on_start()`,
## `_tick()`, dan `_on_reset()`; timer, state, dan sinyal ditangani di sini.
##
## Manager tidak wajib. Tanpa `ChallengeManager`, challenge tetap bisa
## dijalankan langsung lewat `start()` untuk pengujian.

signal started(challenge)
signal progressed(challenge, progress, target)
signal completed(challenge)
signal failed(challenge, reason)
signal cancelled(challenge)
signal reset_completed(challenge)

const STATE_IDLE := "IDLE"
const STATE_ACTIVE := "ACTIVE"
const STATE_COMPLETED := "COMPLETED"
const STATE_FAILED := "FAILED"

@export var definition: ChallengeDefinition
@export var start_zone_path: NodePath = NodePath("StartZone")
@export var auto_start := true
@export var retry_cooldown := 4.0

var state := STATE_IDLE
var elapsed := 0.0
var progress := 0
var last_fail_reason := ""
var manager = null

var _zone: Area3D
var _cooldown := 0.0


func _ready() -> void:
	add_to_group("challenge")
	_resolve_zone()
	if _zone != null and not _zone.body_entered.is_connected(
			_on_zone_body_entered):
		_zone.body_entered.connect(_on_zone_body_entered)
	set_process(false)


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
	if state != STATE_ACTIVE:
		if state == STATE_FAILED and _cooldown <= 0.0:
			set_process(false)
		return
	elapsed += delta
	_tick(delta)
	if state == STATE_ACTIVE and definition != null \
			and elapsed >= definition.time_limit:
		fail("time_up")


func _resolve_zone() -> void:
	_zone = get_node_or_null(start_zone_path) as Area3D
	if _zone == null:
		_zone = get_node_or_null("StartZone") as Area3D


func can_start() -> bool:
	if definition == null or state == STATE_ACTIVE:
		return false
	if state == STATE_COMPLETED:
		return false
	if _cooldown > 0.0:
		return false
	return definition.validate().is_empty()


func start() -> bool:
	if not can_start():
		return false
	state = STATE_ACTIVE
	elapsed = 0.0
	progress = 0
	last_fail_reason = ""
	_cooldown = 0.0
	_on_start()
	set_process(true)
	started.emit(self)
	return true


func cancel() -> void:
	if state != STATE_ACTIVE:
		return
	state = STATE_IDLE
	elapsed = 0.0
	progress = 0
	set_process(false)
	_on_reset()
	cancelled.emit(self)


func reset_challenge() -> void:
	state = STATE_IDLE
	elapsed = 0.0
	progress = 0
	last_fail_reason = ""
	_cooldown = 0.0
	set_process(false)
	_on_reset()
	reset_completed.emit(self)


func complete() -> void:
	if state != STATE_ACTIVE:
		return
	state = STATE_COMPLETED
	set_process(false)
	completed.emit(self)


func fail(reason: String) -> void:
	if state != STATE_ACTIVE:
		return
	state = STATE_FAILED
	last_fail_reason = reason
	_cooldown = retry_cooldown
	set_process(_cooldown > 0.0)
	_on_reset()
	failed.emit(self, reason)


func get_target() -> int:
	return definition.get_target() if definition != null else 0


func get_time_left() -> float:
	if definition == null:
		return 0.0
	return maxf(0.0, definition.time_limit - elapsed)


func get_progress_ratio() -> float:
	var target := get_target()
	if target <= 0:
		return 0.0
	return clampf(float(progress) / float(target), 0.0, 1.0)


func get_telemetry() -> Dictionary:
	return {
		"id": definition.id if definition != null else &"",
		"name": definition.display_name if definition != null else "",
		"kind": definition.get_kind_name() if definition != null else "",
		"state": state,
		"progress": progress,
		"target": get_target(),
		"time_left": get_time_left(),
		"time_limit": definition.time_limit if definition != null else 0.0,
		"reward": definition.reward_score if definition != null else 0,
		"fail_reason": last_fail_reason,
	}


func _on_start() -> void:
	pass


func _tick(_delta: float) -> void:
	pass


func _on_reset() -> void:
	pass


func _on_zone_body_entered(body: Node3D) -> void:
	if not auto_start or not body.is_in_group(SkateboardController.GROUP_NAME):
		return
	if state != STATE_IDLE or _cooldown > 0.0:
		return
	_try_auto_start()


func _try_auto_start() -> void:
	manager = get_tree().get_first_node_in_group("challenge_manager")
	if manager != null and manager.has_method("start_challenge"):
		manager.start_challenge(self)
	else:
		start()
