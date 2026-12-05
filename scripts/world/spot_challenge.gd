class_name SpotChallenge
extends ChallengeBase

## Spot Challenge: capai sejumlah area spot sebelum waktu habis.
##
## Setiap target adalah `Area3D` yang di-set lewat `target_paths`. Satu target
## hanya dihitung sekali per percobaan. Target tetap memantau pemain, tetapi
## hanya dihitung saat challenge berstatus ACTIVE.

@export var target_paths: Array[NodePath] = []

var _targets: Array[Area3D] = []
var _reached: Dictionary = {}


func _ready() -> void:
	super._ready()
	_resolve_targets()


func _resolve_targets() -> void:
	_targets.clear()
	for path in target_paths:
		var target := get_node_or_null(path) as Area3D
		if target == null:
			push_warning("SpotChallenge: target tidak ditemukan: %s" % path)
			continue
		_targets.append(target)
		if not target.body_entered.is_connected(_on_target_body_entered):
			target.body_entered.connect(_on_target_body_entered.bind(target))


func get_target_count() -> int:
	return _targets.size()


func _on_start() -> void:
	_reached.clear()
	progress = 0


func _on_reset() -> void:
	_reached.clear()


func _on_target_body_entered(body: Node3D, target: Area3D) -> void:
	if state != STATE_ACTIVE:
		return
	if not body.is_in_group(SkateboardController.GROUP_NAME):
		return
	if _reached.has(target):
		return
	_reached[target] = true
	progress += 1
	progressed.emit(self, progress, get_target())
	if progress >= get_target():
		complete()
