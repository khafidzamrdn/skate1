class_name TrickScoreSystem
extends Node

## Penilaian modular Stage 4.
##
## Skor hanya bergantung pada `TrickDefinition` dan hasil `LandingEvaluator`.
## Stage 5+ bisa mengganti/menambah aturan lewat `register_rule()` tanpa
## mengubah controller atau UI.

signal score_changed(total: int, event: Dictionary)
signal trick_scored(event: Dictionary)
signal trick_failed(event: Dictionary)

@export var imperfect_multiplier := 0.5
@export var combo_step := 0.1
@export var max_combo_bonus := 0.5
@export var combo_window_seconds := 6.0

var total_score := 0
var best_single := 0
var combo := 0
var last_event: Dictionary = {}
var events: Array[Dictionary] = []

var _rules: Array[Callable] = []
var _combo_timer := 0.0


func _ready() -> void:
	add_to_group("trick_score_system")
	_rules.append(_default_rule)


func _process(delta: float) -> void:
	if combo <= 0:
		return
	_combo_timer = maxf(0.0, _combo_timer - delta)
	if _combo_timer <= 0.0:
		combo = 0


func award(definition: TrickDefinition, landing: Dictionary) -> Dictionary:
	if definition == null:
		return {}
	if bool(landing.get("failed", false)):
		return report_failure(definition,
			", ".join(landing.get("reasons", PackedStringArray())))

	var multiplier := float(landing.get("score_multiplier", 1.0))
	var event := {
		"trick_id": definition.id,
		"display_name": definition.display_name,
		"quality": String(landing.get("quality_name", "CLEAN")),
		"base_score": definition.base_score,
		"multiplier": multiplier,
		"combo": 0,
		"points": 0,
		"total": total_score,
	}
	for rule in _rules:
		event = rule.call(definition, landing, event)

	total_score += int(event["points"])
	event["total"] = total_score
	best_single = maxi(best_single, int(event["points"]))
	last_event = event
	events.append(event)
	if events.size() > 32:
		events.pop_front()

	if bool(landing.get("clean", false)):
		combo += 1
		_combo_timer = combo_window_seconds
	else:
		combo = 0
	event["combo"] = combo

	trick_scored.emit(event)
	score_changed.emit(total_score, event)
	return event


func report_failure(definition: TrickDefinition, reason := "") -> Dictionary:
	var event := {
		"trick_id": definition.id,
		"display_name": definition.display_name,
		"quality": "FAILED",
		"base_score": definition.base_score,
		"multiplier": 0.0,
		"combo": 0,
		"points": 0,
		"total": total_score,
		"reason": reason,
	}
	combo = 0
	last_event = event
	events.append(event)
	if events.size() > 32:
		events.pop_front()
	trick_failed.emit(event)
	score_changed.emit(total_score, event)
	return event


func register_rule(rule: Callable) -> void:
	if rule.is_valid():
		_rules.append(rule)


func reset() -> void:
	total_score = 0
	best_single = 0
	combo = 0
	_combo_timer = 0.0
	last_event = {}
	events.clear()


func get_telemetry() -> Dictionary:
	return {
		"total": total_score,
		"best_single": best_single,
		"combo": combo,
		"last_event": last_event,
		"event_count": events.size(),
	}


func _default_rule(definition: TrickDefinition, landing: Dictionary,
		event: Dictionary) -> Dictionary:
	var points := int(round(definition.base_score
		* float(landing.get("score_multiplier", 1.0))))
	# Combo dihitung dari event sebelumnya agar UI dapat menampilkan angka
	# sebelum combo baru ditambahkan.
	var bonus := clampf(maxf(combo, 0) * combo_step, 0.0, max_combo_bonus)
	event["points"] = int(round(points * (1.0 + bonus)))
	return event
