class_name ChallengeDefinition
extends Resource

## Data satu challenge Tahap 5.
##
## Resource ini hanya berisi aturan dan target. Challenge tidak mengetahui
## bagaimana UI menampilkannya dan tidak menyimpan progres pemain; itu tugas
## `ChallengeBase` dan `ChallengeManager`.

enum Kind { SPOT, TRICK }

@export var id: StringName = &""
@export var display_name := ""
@export_multiline var description := ""
@export var kind := Kind.SPOT
@export var time_limit := 45.0
@export var target_count := 3
@export var target_score := 500
@export var reward_score := 250


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("id is empty")
	if display_name.strip_edges().is_empty():
		errors.append("display_name is empty")
	if time_limit <= 0.0:
		errors.append("time_limit must be positive")
	if kind == Kind.SPOT and target_count <= 0:
		errors.append("spot challenge needs target_count > 0")
	if kind == Kind.TRICK and target_score <= 0:
		errors.append("trick challenge needs target_score > 0")
	if reward_score < 0:
		errors.append("reward_score cannot be negative")
	return errors


func get_target() -> int:
	if kind == Kind.TRICK:
		return target_score
	return target_count


func get_objective_text() -> String:
	if kind == Kind.TRICK:
		return "Score %d points in %d s" % [
			target_score, int(round(time_limit))]
	return "Reach %d spots in %d s" % [
		target_count, int(round(time_limit))]


func get_kind_name() -> String:
	return "TRICK" if kind == Kind.TRICK else "SPOT"


static func create_spot(spot_id: StringName, title: String,
		spots: int, seconds: float, reward: int) -> ChallengeDefinition:
	var definition := ChallengeDefinition.new()
	definition.id = spot_id
	definition.display_name = title
	definition.kind = Kind.SPOT
	definition.target_count = spots
	definition.time_limit = seconds
	definition.reward_score = reward
	return definition


static func create_trick(trick_id: StringName, title: String,
		points: int, seconds: float, reward: int) -> ChallengeDefinition:
	var definition := ChallengeDefinition.new()
	definition.id = trick_id
	definition.display_name = title
	definition.kind = Kind.TRICK
	definition.target_score = points
	definition.time_limit = seconds
	definition.reward_score = reward
	return definition
