class_name TrickDefinition
extends Resource

## Definisi satu trik skateboard.
##
## Resource ini sengaja hanya berisi data. Logika eksekusi ada di
## `TrickController`, evaluasi pendaratan di `LandingEvaluator`, dan penilaian
## di `TrickScoreSystem`. Menambah trik baru cukup dengan menambah resource
## atau mendaftarkannya lewat `TrickController.register_trick()`.

enum RiderPose {
	OLLIE,
	FLIP,
	SHOVE,
	SPIN_180,
}

@export_group("Identity")
@export var id: StringName = &"ollie"
@export var display_name := "Ollie"
@export var base_score := 100

@export_group("Airborne")
## Lama gerakan trik di udara, dalam detik.
@export var duration := 0.6
## Kecepatan vertikal saat pop. Nilai ini yang membuat papan lepas dari tanah.
@export var jump_speed := 4.4
## Dorongan horizontal kecil saat pop, membuat trik terasa membawa momentum.
@export var forward_boost := 0.15
## Semakin tinggi, semakin cepat rotasi selesai di awal lalu melambat.
@export var spin_ease := 2.0

@export_group("Board Motion")
## Rotasi yaw papan relatif terhadap arah visual. 180 = pop shove-it.
@export var board_yaw_degrees := 0.0
## Rotasi roll papan. 360 = kickflip, -360 = heelflip.
@export var board_roll_degrees := 0.0
## Rotasi pitch papan. Untuk ollie dipakai sebagai gerakan naik-turun singkat.
@export var board_pitch_degrees := 0.0
## Jika true, pitch kembali ke 0 di akhir trik (ollie).
@export var pitch_is_transient := true
## Rotasi yaw rider. 180 untuk frontside/backside 180.
@export var rider_yaw_degrees := 0.0
@export var rider_pose := RiderPose.OLLIE

@export_group("Landing Tolerances")
@export var clean_yaw_tolerance := 26.0
@export var clean_roll_tolerance := 20.0
@export var clean_pitch_tolerance := 20.0
@export var imperfect_yaw_tolerance := 55.0
@export var imperfect_roll_tolerance := 48.0
@export var imperfect_pitch_tolerance := 45.0
@export var clean_impact_limit := 5.8
@export var fail_impact_limit := 9.5
@export var clean_speed_limit := 16.0
@export var fail_speed_limit := 22.0
@export var clean_feet_threshold := 0.72
@export var fail_feet_threshold := 0.42


func get_pose_name() -> String:
	match rider_pose:
		RiderPose.FLIP:
			return "flip"
		RiderPose.SHOVE:
			return "shove"
		RiderPose.SPIN_180:
			return "spin_180"
		_:
			return "ollie"


func is_spin_trick() -> bool:
	return absf(board_yaw_degrees) > 45.0 or absf(rider_yaw_degrees) > 45.0


func is_flip_trick() -> bool:
	return absf(board_roll_degrees) > 45.0


func get_target_board_yaw(base_yaw: float) -> float:
	return base_yaw + board_yaw_degrees


func get_target_rider_yaw(base_yaw: float) -> float:
	return base_yaw + rider_yaw_degrees


func get_target_board_roll(base_roll: float) -> float:
	return base_roll + board_roll_degrees


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id.is_empty():
		errors.append("trick id is empty")
	if display_name.is_empty():
		errors.append("%s: display name is empty" % id)
	if duration <= 0.0:
		errors.append("%s: duration must be positive" % id)
	if jump_speed <= 0.0:
		errors.append("%s: jump speed must be positive" % id)
	if base_score < 0:
		errors.append("%s: base score cannot be negative" % id)
	if clean_yaw_tolerance <= 0.0 or clean_roll_tolerance <= 0.0 \
			or clean_pitch_tolerance <= 0.0:
		errors.append("%s: clean tolerances must be positive" % id)
	if imperfect_yaw_tolerance < clean_yaw_tolerance:
		errors.append("%s: imperfect yaw tolerance must be wider" % id)
	if imperfect_roll_tolerance < clean_roll_tolerance:
		errors.append("%s: imperfect roll tolerance must be wider" % id)
	if imperfect_pitch_tolerance < clean_pitch_tolerance:
		errors.append("%s: imperfect pitch tolerance must be wider" % id)
	if fail_impact_limit <= clean_impact_limit:
		errors.append("%s: fail impact limit must exceed the clean limit" % id)
	return errors


static func make_ollie() -> TrickDefinition:
	var trick := TrickDefinition.new()
	trick.id = &"ollie"
	trick.display_name = "Ollie"
	trick.base_score = 100
	trick.duration = 0.55
	trick.jump_speed = 4.35
	trick.forward_boost = 0.12
	trick.spin_ease = 1.8
	trick.board_pitch_degrees = 24.0
	trick.pitch_is_transient = true
	trick.rider_pose = RiderPose.OLLIE
	return trick


static func make_kickflip() -> TrickDefinition:
	var trick := TrickDefinition.new()
	trick.id = &"kickflip"
	trick.display_name = "Kickflip"
	trick.base_score = 250
	trick.duration = 0.70
	trick.jump_speed = 4.6
	trick.forward_boost = 0.18
	trick.spin_ease = 2.4
	trick.board_roll_degrees = 360.0
	trick.rider_pose = RiderPose.FLIP
	trick.clean_roll_tolerance = 24.0
	trick.imperfect_roll_tolerance = 58.0
	return trick


static func make_heelflip() -> TrickDefinition:
	var trick := TrickDefinition.new()
	trick.id = &"heelflip"
	trick.display_name = "Heelflip"
	trick.base_score = 250
	trick.duration = 0.70
	trick.jump_speed = 4.6
	trick.forward_boost = 0.18
	trick.spin_ease = 2.4
	trick.board_roll_degrees = -360.0
	trick.rider_pose = RiderPose.FLIP
	trick.clean_roll_tolerance = 24.0
	trick.imperfect_roll_tolerance = 58.0
	return trick


static func make_pop_shove_it() -> TrickDefinition:
	var trick := TrickDefinition.new()
	trick.id = &"pop_shove_it"
	trick.display_name = "Pop Shove-it"
	trick.base_score = 200
	trick.duration = 0.62
	trick.jump_speed = 4.45
	trick.forward_boost = 0.15
	trick.spin_ease = 1.9
	trick.board_yaw_degrees = 180.0
	trick.rider_pose = RiderPose.SHOVE
	trick.clean_yaw_tolerance = 30.0
	trick.imperfect_yaw_tolerance = 62.0
	return trick


static func make_frontside_180() -> TrickDefinition:
	var trick := TrickDefinition.new()
	trick.id = &"frontside_180"
	trick.display_name = "Frontside 180"
	trick.base_score = 300
	trick.duration = 0.72
	trick.jump_speed = 4.5
	trick.forward_boost = 0.14
	trick.spin_ease = 1.7
	trick.board_yaw_degrees = -180.0
	trick.rider_yaw_degrees = -180.0
	trick.rider_pose = RiderPose.SPIN_180
	trick.clean_yaw_tolerance = 28.0
	trick.imperfect_yaw_tolerance = 58.0
	return trick


static func make_backside_180() -> TrickDefinition:
	var trick := TrickDefinition.new()
	trick.id = &"backside_180"
	trick.display_name = "Backside 180"
	trick.base_score = 300
	trick.duration = 0.72
	trick.jump_speed = 4.5
	trick.forward_boost = 0.14
	trick.spin_ease = 1.7
	trick.board_yaw_degrees = 180.0
	trick.rider_yaw_degrees = 180.0
	trick.rider_pose = RiderPose.SPIN_180
	trick.clean_yaw_tolerance = 28.0
	trick.imperfect_yaw_tolerance = 58.0
	return trick
