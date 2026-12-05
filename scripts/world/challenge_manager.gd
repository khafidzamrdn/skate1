class_name ChallengeManager
extends Node

## Pengelola sesi challenge Tahap 5.
##
## Tugasnya:
## - menemukan challenge, collectible, dan checkpoint di scene,
## - memastikan hanya satu challenge aktif pada satu waktu,
## - menjumlahkan reward, progres koleksi, dan checkpoint terakhir,
## - meneruskan event ke HUD lewat sinyal.
##
## Manager tidak menyimpan data ke disk. Save/progression permanen adalah
## Tahap 8; sesi ini hanya hidup selama scene berjalan.

signal challenge_started(challenge)
signal challenge_progressed(challenge, progress, target)
signal challenge_completed(challenge, reward)
signal challenge_failed(challenge, reason)
signal challenge_cancelled(challenge)
signal collectible_collected(count, total, collectible)
signal checkpoint_activated(checkpoint)
signal career_score_changed(total)

var challenges: Array = []
var collectibles: Array = []
var checkpoints: Array = []
var active = null
var completed_count := 0
var career_score := 0
var collectible_count := 0
var checkpoint_count := 0
var last_checkpoint_name := ""
var last_completed_id: StringName = &""
var last_checkpoint_spawn := Transform3D.IDENTITY

var _discovered := false
var _activated_checkpoints: Dictionary = {}


func _ready() -> void:
	add_to_group("challenge_manager")
	call_deferred("_discover")


func _discover() -> void:
	if _discovered:
		return
	_discovered = true
	for node in get_tree().get_nodes_in_group("challenge"):
		register_challenge(node)
	for node in get_tree().get_nodes_in_group("collectible"):
		register_collectible(node)
	for node in get_tree().get_nodes_in_group("checkpoint"):
		register_checkpoint(node)


func register_challenge(challenge: Node) -> void:
	if challenge == null or challenges.has(challenge):
		return
	challenges.append(challenge)
	if "manager" in challenge:
		challenge.set("manager", self)
	_connect_signal(challenge, "started", _on_challenge_started)
	_connect_signal(challenge, "progressed", _on_challenge_progressed)
	_connect_signal(challenge, "completed", _on_challenge_completed)
	_connect_signal(challenge, "failed", _on_challenge_failed)
	_connect_signal(challenge, "cancelled", _on_challenge_cancelled)


func register_collectible(collectible: Node) -> void:
	if collectible == null or collectibles.has(collectible):
		return
	collectibles.append(collectible)
	_connect_signal(collectible, "collected", _on_collectible_collected)


func register_checkpoint(checkpoint: Node) -> void:
	if checkpoint == null or checkpoints.has(checkpoint):
		return
	checkpoints.append(checkpoint)
	_connect_signal(checkpoint, "activated", _on_checkpoint_activated)


func start_challenge(target) -> bool:
	var challenge = target
	if target is StringName or target is String:
		challenge = get_challenge(StringName(target))
	if challenge == null:
		return false
	if active != null and active != challenge:
		if is_instance_valid(active) and active.state == "ACTIVE":
			active.cancel()
		active = null
	if not challenge.can_start():
		return false
	active = challenge
	return challenge.start()


func get_challenge(challenge_id: StringName):
	for challenge in challenges:
		if not is_instance_valid(challenge) or challenge.definition == null:
			continue
		if challenge.definition.id == challenge_id:
			return challenge
	return null


func get_telemetry() -> Dictionary:
	var active_data: Dictionary = {}
	if active != null and is_instance_valid(active):
		active_data = active.get_telemetry()
	return {
		"active": active_data,
		"challenges": challenges.size(),
		"completed": completed_count,
		"career_score": career_score,
		"collectibles": collectible_count,
		"collectibles_total": collectibles.size(),
		"checkpoints": checkpoints.size(),
		"checkpoints_active": checkpoint_count,
		"last_checkpoint_name": last_checkpoint_name,
		"last_checkpoint": last_checkpoint_spawn.origin,
		"last_completed": last_completed_id,
	}


func reset_session() -> void:
	if active != null and is_instance_valid(active):
		active.cancel()
	active = null
	completed_count = 0
	career_score = 0
	collectible_count = 0
	checkpoint_count = 0
	last_checkpoint_name = ""
	last_completed_id = &""
	last_checkpoint_spawn = Transform3D.IDENTITY
	_activated_checkpoints.clear()
	career_score_changed.emit(career_score)


func _on_challenge_started(challenge) -> void:
	active = challenge
	challenge_started.emit(challenge)


func _on_challenge_progressed(challenge, progress: int, target: int) -> void:
	challenge_progressed.emit(challenge, progress, target)


func _on_challenge_completed(challenge) -> void:
	if active == challenge:
		active = null
	if is_instance_valid(challenge) and challenge.definition != null:
		last_completed_id = challenge.definition.id
		career_score += challenge.definition.reward_score
	completed_count += 1
	var reward := 0
	if is_instance_valid(challenge) and challenge.definition != null:
		reward = challenge.definition.reward_score
	challenge_completed.emit(challenge, reward)
	career_score_changed.emit(career_score)


func _on_challenge_failed(challenge, reason: String) -> void:
	if active == challenge:
		active = null
	challenge_failed.emit(challenge, reason)


func _on_challenge_cancelled(challenge) -> void:
	if active == challenge:
		active = null
	challenge_cancelled.emit(challenge)


func _on_collectible_collected(collectible) -> void:
	var total := 0
	for item in collectibles:
		if is_instance_valid(item) and item.is_collected:
			total += 1
	collectible_count = total
	collectible_collected.emit(collectible_count, collectibles.size(), collectible)


func _on_checkpoint_activated(checkpoint) -> void:
	if is_instance_valid(checkpoint):
		last_checkpoint_spawn = checkpoint.spawn_transform
		_activated_checkpoints[checkpoint] = true
		checkpoint_count = _activated_checkpoints.size()
		last_checkpoint_name = String(checkpoint.display_name)
	checkpoint_activated.emit(checkpoint)


func _connect_signal(source: Node, signal_name: String, callable: Callable) -> void:
	if source == null or not source.has_signal(signal_name):
		return
	if not source.is_connected(signal_name, callable):
		source.connect(signal_name, callable)
