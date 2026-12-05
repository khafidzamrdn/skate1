class_name TrickChallenge
extends ChallengeBase

## Trick Challenge: kumpulkan poin dari trik yang mendarat bersih sebelum
## waktu habis. Poin diambil dari `TrickScoreSystem` sehingga aturan skor dan
## combo tetap satu sumber kebenaran (Tahap 4).

@export var trick_score_path: NodePath

var _score: TrickScoreSystem


func _ready() -> void:
	super._ready()
	call_deferred("_resolve_score")


func _resolve_score() -> void:
	if _score == null:
		_score = get_node_or_null(trick_score_path) as TrickScoreSystem
	if _score == null:
		_score = get_tree().get_first_node_in_group(
			"trick_score_system") as TrickScoreSystem
	if _score != null and not _score.trick_scored.is_connected(_on_trick_scored):
		_score.trick_scored.connect(_on_trick_scored)


func _on_start() -> void:
	progress = 0
	_resolve_score()


func _tick(_delta: float) -> void:
	if _score == null:
		_resolve_score()


func _on_trick_scored(event: Dictionary) -> void:
	if state != STATE_ACTIVE:
		return
	var points := int(event.get("points", 0))
	if points <= 0:
		return
	progress += points
	progressed.emit(self, progress, get_target())
	if progress >= get_target():
		complete()
