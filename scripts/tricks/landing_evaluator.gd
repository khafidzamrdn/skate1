class_name LandingEvaluator
extends RefCounted

## Evaluasi pendaratan sederhana tetapi deterministik.
##
## Semua input sudut dalam derajat. Evaluator tidak mengakses node, sehingga
## mudah diuji dan dapat dipakai ulang oleh mode challenge Stage 5.

enum Quality {
	CLEAN,
	IMPERFECT,
	FAILED,
}


static func evaluate(definition: TrickDefinition, params: Dictionary) -> Dictionary:
	var yaw := absf(_wrap_degrees(float(params.get("board_yaw_residual", 0.0))))
	var roll := absf(_wrap_degrees(float(params.get("board_roll_residual", 0.0))))
	var pitch := absf(_wrap_degrees(float(params.get("board_pitch_residual", 0.0))))
	var impact := maxf(0.0, float(params.get("impact_speed", 0.0)))
	var horizontal := maxf(0.0, float(params.get("horizontal_speed", 0.0)))
	var feet := clampf(float(params.get("feet_alignment", 1.0)), 0.0, 1.0)
	var completed := bool(params.get("completed", false))

	var reasons := PackedStringArray()
	if yaw > definition.imperfect_yaw_tolerance:
		reasons.append("board yaw off by %.0f deg" % yaw)
	if roll > definition.imperfect_roll_tolerance:
		reasons.append("board roll off by %.0f deg" % roll)
	if pitch > definition.imperfect_pitch_tolerance:
		reasons.append("board pitch off by %.0f deg" % pitch)
	if impact > definition.fail_impact_limit:
		reasons.append("impact %.1f m/s too high" % impact)
	if horizontal > definition.fail_speed_limit:
		reasons.append("landing speed %.1f m/s too high" % horizontal)
	if feet < definition.fail_feet_threshold:
		reasons.append("feet not over the deck")

	var failed := reasons.size() > 0
	if failed:
		return _result(Quality.FAILED, definition, yaw, roll, pitch, impact,
			horizontal, feet, reasons)

	var clean := completed \
		and yaw <= definition.clean_yaw_tolerance \
		and roll <= definition.clean_roll_tolerance \
		and pitch <= definition.clean_pitch_tolerance \
		and impact <= definition.clean_impact_limit \
		and horizontal <= definition.clean_speed_limit \
		and feet >= definition.clean_feet_threshold

	if clean:
		return _result(Quality.CLEAN, definition, yaw, roll, pitch, impact,
			horizontal, feet, PackedStringArray())

	reasons.append("rough landing")
	if not completed:
		reasons.append("trick not fully completed")
	if yaw > definition.clean_yaw_tolerance:
		reasons.append("board yaw slightly off")
	if roll > definition.clean_roll_tolerance:
		reasons.append("board roll slightly off")
	if impact > definition.clean_impact_limit:
		reasons.append("hard impact")
	if feet < definition.clean_feet_threshold:
		reasons.append("feet near the deck edge")
	return _result(Quality.IMPERFECT, definition, yaw, roll, pitch, impact,
		horizontal, feet, reasons)


static func quality_name(quality: int) -> String:
	match quality:
		Quality.CLEAN:
			return "CLEAN"
		Quality.IMPERFECT:
			return "IMPERFECT"
		_:
			return "FAILED"


static func _result(quality: int, _definition: TrickDefinition, yaw: float,
		roll: float, pitch: float, impact: float, horizontal: float,
		feet: float, reasons: PackedStringArray) -> Dictionary:
	var score_multiplier := 1.0
	var speed_retention := 0.96
	var balance_loss := 0.0
	match quality:
		Quality.IMPERFECT:
			score_multiplier = 0.55
			speed_retention = 0.62
			balance_loss = 0.30
		Quality.FAILED:
			score_multiplier = 0.0
			speed_retention = 0.0
			balance_loss = 1.0

	return {
		"quality": quality,
		"quality_name": quality_name(quality),
		"clean": quality == Quality.CLEAN,
		"imperfect": quality == Quality.IMPERFECT,
		"failed": quality == Quality.FAILED,
		"score_multiplier": score_multiplier,
		"speed_retention": speed_retention,
		"balance_loss": balance_loss,
		"yaw_residual": yaw,
		"roll_residual": roll,
		"pitch_residual": pitch,
		"impact_speed": impact,
		"horizontal_speed": horizontal,
		"feet_alignment": feet,
		"reasons": reasons,
	}


static func _wrap_degrees(value: float) -> float:
	return wrapf(value, -180.0, 180.0)
