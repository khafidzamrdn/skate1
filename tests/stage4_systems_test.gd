extends SceneTree

## Test Tahap 4: katalog trik, gesture, airborne motion, landing, collision,
## fall/ragdoll, recovery, skor, dan scene pengujian.
##
## Jalankan:
##   godot --headless --path . --script res://tests/stage4_systems_test.gd

const PLAYER_SCENE_PATH := "res://scenes/player/skateboard_player.tscn"
const STAGE_SCENE_PATH := "res://scenes/tests/stage4_gameplay_test.tscn"

var _checks := 0
var _failures := 0
var _gesture_events: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("Project Skate — Stage 4 systems test")

	_test_input_actions()
	_test_catalog()
	_test_landing_evaluator()
	_test_gesture_classifier()
	await _test_gesture_pad()
	await _test_trick_integration()
	await _test_imperfect_landing()
	await _test_fall_and_recovery()
	await _test_collision_fall()
	_test_score_system()
	await _test_stage_scene()
	_test_docs()

	var status := "PASSED" if _failures == 0 else "FAILED"
	print("STAGE 4 SYSTEMS TEST %s: %d checks, %d failures" % [
		status, _checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_input_actions() -> void:
	var expected := {
		"trick_ollie": 49,
		"trick_kickflip": 50,
		"trick_heelflip": 51,
		"trick_pop_shove_it": 52,
		"trick_frontside_180": 53,
		"trick_backside_180": 54,
	}
	for action_name in expected:
		var exists := InputMap.has_action(action_name)
		_check(exists, "input action %s exists" % action_name)
		if not exists:
			continue
		var found := false
		for event in InputMap.action_get_events(action_name):
			if event is InputEventKey \
					and int((event as InputEventKey).physical_keycode) == expected[action_name]:
				found = true
				break
		_check(found, "input action %s uses the expected key" % action_name)


func _test_catalog() -> void:
	var tricks := TrickCatalog.create_default()
	_check(tricks.size() == 6, "trick catalog contains six core tricks")
	var ids := {}
	var signatures := {}
	var valid := true
	for trick in tricks:
		ids[trick.id] = true
		# Pop shove-it dan backside 180 sama-sama memutar papan 180 derajat;
		# yang membedakan adalah rider ikut berputar atau tidak.
		signatures[Vector4(trick.board_pitch_degrees,
			trick.board_yaw_degrees, trick.board_roll_degrees,
			trick.rider_yaw_degrees)] = true
		if not trick.validate().is_empty():
			valid = false
			print("    invalid trick: %s %s" % [
				trick.id, trick.validate()])
		_check(trick.duration > 0.0 and trick.jump_speed > 0.0,
			"trick %s has an aerial duration and pop" % trick.id)
		_check(trick.base_score > 0,
			"trick %s has a base score" % trick.id)
	_check(valid, "every default trick definition is valid")
	_check(ids.size() == 6, "default trick ids are unique")
	_check(signatures.size() == 6,
		"every trick has a distinct board motion signature")

	var kickflip := TrickCatalog.create_lookup()[TrickCatalog.KICKFLIP] as TrickDefinition
	var heelflip := TrickCatalog.create_lookup()[TrickCatalog.HEELFLIP] as TrickDefinition
	var shove := TrickCatalog.create_lookup()[TrickCatalog.POP_SHOVE_IT] as TrickDefinition
	var fs := TrickCatalog.create_lookup()[TrickCatalog.FRONTSIDE_180] as TrickDefinition
	var bs := TrickCatalog.create_lookup()[TrickCatalog.BACKSIDE_180] as TrickDefinition
	_check(kickflip.board_roll_degrees * heelflip.board_roll_degrees < 0.0,
		"kickflip and heelflip roll in opposite directions")
	_check(absf(shove.board_yaw_degrees) > 45.0
		and shove.rider_yaw_degrees == 0.0,
		"pop shove-it rotates the board without turning the rider")
	_check(fs.board_yaw_degrees * bs.board_yaw_degrees < 0.0,
		"frontside and backside 180 turn opposite ways")
	_check(fs.rider_yaw_degrees != 0.0 and bs.rider_yaw_degrees != 0.0,
		"180 tricks coordinate the rider with the board")


func _test_landing_evaluator() -> void:
	var definition := TrickCatalog.create_lookup()[TrickCatalog.KICKFLIP] as TrickDefinition
	var clean := LandingEvaluator.evaluate(definition, {
		"board_yaw_residual": 0.0,
		"board_roll_residual": 0.0,
		"board_pitch_residual": 0.0,
		"impact_speed": 3.0,
		"horizontal_speed": 6.0,
		"feet_alignment": 0.95,
		"completed": true,
	})
	_check(clean["quality_name"] == "CLEAN", "perfect landing is clean")
	_check(clean["score_multiplier"] >= 1.0,
		"clean landing earns full score")

	var imperfect := LandingEvaluator.evaluate(definition, {
		"board_yaw_residual": 8.0,
		"board_roll_residual": 36.0,
		"board_pitch_residual": 6.0,
		"impact_speed": 4.0,
		"horizontal_speed": 8.0,
		"feet_alignment": 0.8,
		"completed": true,
	})
	_check(imperfect["quality_name"] == "IMPERFECT",
		"a slightly off-axis landing is imperfect")
	_check(float(imperfect["speed_retention"]) < float(clean["speed_retention"]),
		"imperfect landing scrubs speed")

	var failed_angle := LandingEvaluator.evaluate(definition, {
		"board_yaw_residual": 90.0,
		"board_roll_residual": 90.0,
		"board_pitch_residual": 0.0,
		"impact_speed": 3.0,
		"horizontal_speed": 5.0,
		"feet_alignment": 0.9,
		"completed": true,
	})
	_check(failed_angle["quality_name"] == "FAILED",
		"very wrong board orientation fails the landing")

	var failed_impact := LandingEvaluator.evaluate(definition, {
		"board_yaw_residual": 0.0,
		"board_roll_residual": 0.0,
		"board_pitch_residual": 0.0,
		"impact_speed": 14.0,
		"horizontal_speed": 5.0,
		"feet_alignment": 0.95,
		"completed": true,
	})
	_check(failed_impact["quality_name"] == "FAILED",
		"excessive impact fails the landing")

	var failed_feet := LandingEvaluator.evaluate(definition, {
		"board_yaw_residual": 0.0,
		"board_roll_residual": 0.0,
		"board_pitch_residual": 0.0,
		"impact_speed": 3.0,
		"horizontal_speed": 5.0,
		"feet_alignment": 0.1,
		"completed": true,
	})
	_check(failed_feet["quality_name"] == "FAILED",
		"feet far from the deck fail the landing")
	_check(failed_feet.has("reasons") and failed_feet["reasons"].size() > 0,
		"failed landing carries human-readable reasons")


func _test_gesture_classifier() -> void:
	_check(TrickGesturePad.classify_direction(Vector2(0, -100)) == &"up",
		"upward flick is classified")
	_check(TrickGesturePad.classify_direction(Vector2(0, 100)) == &"down",
		"downward flick is classified")
	_check(TrickGesturePad.classify_direction(Vector2(-100, 0)) == &"left",
		"left flick is classified")
	_check(TrickGesturePad.classify_direction(Vector2(100, 0)) == &"right",
		"right flick is classified")
	_check(TrickGesturePad.classify_direction(Vector2(-80, -80)) == &"up_left",
		"up-left flick is classified")
	_check(TrickGesturePad.classify_direction(Vector2(80, -80)) == &"up_right",
		"up-right flick is classified")
	_check(TrickGesturePad.direction_to_trick(&"up") == &"ollie",
		"up maps to ollie")
	_check(TrickGesturePad.direction_to_trick(&"left") == &"kickflip",
		"left maps to kickflip")
	_check(TrickGesturePad.direction_to_trick(&"right") == &"heelflip",
		"right maps to heelflip")
	_check(TrickGesturePad.direction_to_trick(&"up_left") == &"frontside_180",
		"up-left maps to frontside 180")
	_check(TrickGesturePad.direction_to_trick(&"up_right") == &"backside_180",
		"up-right maps to backside 180")


func _test_gesture_pad() -> void:
	var pad := TrickGesturePad.new()
	get_root().add_child(pad)
	await process_frame
	pad.trick_requested.connect(_on_gesture_event)
	_check(pad.is_in_group("trick_gesture_pad"),
		"gesture pad joins the input group")

	var triggered := pad.simulate_gesture(Vector2(0, -120), 0.12)
	_check(triggered == &"ollie", "a valid flick emits a trick")
	_check(_gesture_events.size() == 1 and _gesture_events[0] == &"ollie",
		"gesture signal carries the trick id")
	var blocked := pad.simulate_gesture(Vector2(0, -120), 0.12)
	_check(blocked.is_empty(), "gesture cooldown prevents double input")
	pad.clear_cooldown()
	_check(pad.simulate_gesture(Vector2(0, 12), 0.1).is_empty(),
		"a tiny swipe is rejected")
	pad.clear_cooldown()
	_check(pad.simulate_gesture(Vector2(0, -120), 0.9).is_empty(),
		"a slow swipe is rejected")
	pad.clear_cooldown()
	_check(pad.simulate_gesture(Vector2(120, 0), 0.12) == &"heelflip",
		"a horizontal flick triggers the matching trick")
	pad.queue_free()
	await process_frame


func _on_gesture_event(trick_id: StringName) -> void:
	_gesture_events.append(trick_id)


func _test_trick_integration() -> void:
	var world := _make_world()
	_add_static_box(world, Vector3(0, -0.5, 0), Vector3(90, 1, 90))
	var player := _spawn_player(world, Vector3(0, 0.082, 0))
	await _wait_physics(35)

	var trick := player.get_node_or_null("TrickController") as TrickController
	var ragdoll := player.get_node_or_null("FallRagdoll") as FallRagdoll
	var score := player.get_node_or_null("TrickScoreSystem") as TrickScoreSystem
	var animator := player.get_node("Visual/RiderAnimator") as RiderAnimator
	var board := player.get_node("Visual/Skateboard") as Node3D
	var rider := player.get_node("Visual/Rider") as Node3D
	_check(trick != null, "player scene contains TrickController")
	_check(ragdoll != null, "player scene contains FallRagdoll")
	_check(score != null, "player scene contains TrickScoreSystem")
	_check(trick != null and trick.get_definitions().size() == 6,
		"trick controller registers all default tricks")
	if trick == null or score == null or board == null or rider == null:
		world.queue_free()
		return

	var results: Dictionary = {}
	for trick_id in TrickCatalog.ALL_IDS:
		var result := await _run_trick(player, trick, board, rider, animator,
			trick_id)
		results[trick_id] = result
		_check(bool(result["accepted"]), "trick %s can be triggered" % trick_id)
		_check(bool(result["airborne"]), "trick %s leaves the ground" % trick_id)
		_check(bool(result["completed"]), "trick %s completes in the air" % trick_id)
		_check(not String(result["landing"]).is_empty() \
			and String(result["landing"]) != "FAILED",
			"trick %s lands without failing (%s)" % [
				trick_id, result["landing"]])

	var ollie_pitch: float = results[TrickCatalog.OLLIE]["pitch"]
	var kick_roll: float = results[TrickCatalog.KICKFLIP]["roll"]
	var heel_roll: float = results[TrickCatalog.HEELFLIP]["roll"]
	var shove_yaw: float = results[TrickCatalog.POP_SHOVE_IT]["yaw"]
	var shove_rider: float = results[TrickCatalog.POP_SHOVE_IT]["rider_yaw"]
	var fs_yaw: float = results[TrickCatalog.FRONTSIDE_180]["yaw"]
	var bs_yaw: float = results[TrickCatalog.BACKSIDE_180]["yaw"]
	_check(absf(ollie_pitch) > 12.0, "ollie pitches the board up")
	_check(kick_roll > 90.0, "kickflip rolls the board one way")
	_check(heel_roll < -90.0, "heelflip rolls the board the other way")
	_check(absf(shove_yaw) > 80.0, "pop shove-it yaws the board")
	_check(absf(shove_rider) < 15.0,
		"pop shove-it keeps the rider facing forward")
	_check(fs_yaw * bs_yaw < 0.0,
		"frontside and backside 180 move in opposite directions")
	_check(absf(fs_yaw) > 80.0 and absf(bs_yaw) > 80.0,
		"both 180 tricks rotate the board")
	_check(score.total_score > 0, "successful tricks add to the score")

	# Input ganda tidak boleh memulai dua trik.
	player.reset_player()
	trick.reset_state(true)
	await _wait_physics(20)
	_check(trick.request_trick(&"kickflip"),
		"a grounded trick request is accepted")
	_check(not trick.request_trick(&"kickflip"),
		"a second request during a trick is rejected")
	_check(trick.last_reject_reason == "trick_in_progress",
		"double input reports the right reason")
	await _wait_physics(180)
	_check(trick.state == "READY", "controller returns to READY after landing")

	world.queue_free()
	await _wait_physics(2)


func _run_trick(player: SkateboardController, trick: TrickController,
		board: Node3D, rider: Node3D, animator: RiderAnimator,
		trick_id: StringName) -> Dictionary:
	player.reset_player()
	trick.reset_state(true)
	await _wait_physics(20)
	var definition := trick.get_definition(trick_id)
	if definition == null:
		return {"accepted": false}
	var board_rest := board.rotation
	var rider_rest := rider.rotation
	var accepted := trick.request_trick(trick_id)
	var max_pitch := 0.0
	var max_roll := 0.0
	var max_yaw := 0.0
	var max_rider_yaw := 0.0
	var saw_air := false
	var saw_completed := false
	for _frame in 150:
		await physics_frame
		var offset := board.rotation - board_rest
		if absf(offset.x) > absf(max_pitch):
			max_pitch = offset.x
		if absf(offset.z) > absf(max_roll):
			max_roll = offset.z
		if absf(offset.y) > absf(max_yaw):
			max_yaw = offset.y
		var rider_offset := rider.rotation.y - rider_rest.y
		if absf(rider_offset) > absf(max_rider_yaw):
			max_rider_yaw = rider_offset
		if player.is_airborne():
			saw_air = true
		if trick.trick_completed:
			saw_completed = true
		if saw_completed and player.is_grounded() \
				and trick.state == "READY":
			break
	await _wait_physics(20)
	return {
		"accepted": accepted,
		"airborne": saw_air,
		"completed": saw_completed,
		"pitch": rad_to_deg(max_pitch),
		"roll": rad_to_deg(max_roll),
		"yaw": rad_to_deg(max_yaw),
		"rider_yaw": rad_to_deg(max_rider_yaw),
		"landing": String(trick.last_landing.get("quality_name", "")),
	}


func _test_imperfect_landing() -> void:
	var world := _make_world()
	_add_static_box(world, Vector3(0, -0.5, 0), Vector3(90, 1, 90))
	var player := _spawn_player(world, Vector3(0, 0.082, 0))
	await _wait_physics(30)
	var trick := player.get_node("TrickController") as TrickController
	var score := player.get_node("TrickScoreSystem") as TrickScoreSystem
	var definition := trick.get_definition(&"kickflip")

	# Paksa pendaratan terlalu dini: papan belum menyelesaikan rotasi.
	_check(trick.request_trick(&"kickflip"), "kickflip starts for a rough landing")
	await _wait_physics(8)
	var before_total := score.total_score
	trick._evaluate_landing(3.0)
	await _wait_physics(6)
	_check(not trick.last_landing.is_empty(),
		"early landing still produces a landing result")
	var quality := String(trick.last_landing.get("quality_name", ""))
	_check(quality == "IMPERFECT" or quality == "FAILED",
		"early landing is not clean (%s)" % quality)
	if quality == "IMPERFECT":
		_check(score.total_score > before_total,
			"imperfect landing still awards partial score")
		_check(trick.balance < 1.0,
			"imperfect landing reduces balance")
	else:
		_check(trick.state == "FALL" or trick.state == "RECOVERY",
			"failed landing starts the fall state")
	await _wait_physics(220)
	_check(trick.state == "READY", "rough landing recovers to READY")
	_check(definition != null, "kickflip definition is available")
	world.queue_free()
	await _wait_physics(2)


func _test_fall_and_recovery() -> void:
	var world := _make_world()
	_add_static_box(world, Vector3(0, -0.5, 0), Vector3(90, 1, 90))
	var player := _spawn_player(world, Vector3(0, 0.082, 0))
	await _wait_physics(30)
	var trick := player.get_node("TrickController") as TrickController
	var ragdoll := player.get_node("FallRagdoll") as FallRagdoll
	var board := player.get_node("Visual/Skateboard") as Node3D
	var visual := player.get_node("Visual") as Node3D
	_check(ragdoll != null and not ragdoll.is_active(),
		"ragdoll is idle during normal play")

	player.speed = 6.0
	player.heading = Vector3.FORWARD
	trick.trigger_fall("test_fall")
	await _wait_physics(6)
	_check(trick.state == "FALL", "fall state activates on failure")
	_check(ragdoll.is_active(), "ragdoll activates only when falling")
	_check(player.movement_frozen, "movement freezes during the fall")
	await _wait_physics(12)
	_check(board.get_parent() != visual,
		"board separates from the rider during a fall")
	_check(ragdoll.get_board_separation() > 0.15,
		"separated board moves away from the player")
	_check(ragdoll.get_joint_rotation(&"Chest") != Vector3.ZERO,
		"ragdoll articulates the rider joints")

	var saw_recovery := false
	var frames := 0
	while frames < 320 and trick.state != "READY":
		await physics_frame
		frames += 1
		if trick.state == "RECOVERY":
			saw_recovery = true
	_check(saw_recovery, "fall transitions through recovery")
	_check(trick.state == "READY", "recovery returns control to the player")
	_check(trick.recovery_count >= 1, "recovery counter increments")
	_check(not ragdoll.is_active(), "ragdoll deactivates after recovery")
	_check(not player.movement_frozen, "movement unfreezes after recovery")
	_check(board.get_parent() == visual, "board returns under the rider")
	await _wait_physics(40)
	_check(player.is_grounded(), "player is grounded again after recovery")
	_check(player.global_position.y > -0.5,
		"recovery does not place the player inside the floor")
	world.queue_free()
	await _wait_physics(2)


func _test_collision_fall() -> void:
	var world := _make_world()
	_add_static_box(world, Vector3(0, -0.5, 0), Vector3(90, 1, 90))
	var player := _spawn_player(world, Vector3(0, 0.082, 0))
	await _wait_physics(30)
	var trick := player.get_node("TrickController") as TrickController

	_check(not trick.report_environment_impact(1.0, Vector3(0, 0, 1)),
		"a gentle bump does not trigger a fall")
	player.reset_player()
	trick.reset_state(true)
	await _wait_physics(15)
	_check(trick.report_environment_impact(9.0, Vector3(0, 0, 1)),
		"a strong obstacle impact triggers a fall")
	_check(trick.collision_count >= 1, "collision counter increments")
	_check(trick.state == "FALL", "collision fall starts immediately")
	var frames := 0
	while frames < 300 and trick.state != "READY":
		await physics_frame
		frames += 1
	_check(trick.state == "READY", "collision fall recovers cleanly")

	# Uji integrasi: menabrak dinding pada kecepatan tinggi juga memicu fall.
	_add_static_box(world, Vector3(0, 1.2, -4.0), Vector3(12, 2.4, 0.5))
	player.reset_player()
	trick.reset_state(true)
	player.global_position = Vector3(0, 0.082, 5.0)
	player.heading = Vector3.FORWARD
	player.speed = 14.0
	player.velocity = Vector3.FORWARD * 14.0
	var saw_collision := false
	for _frame in 120:
		await physics_frame
		if trick.state == "FALL" or trick.state == "RECOVERY":
			saw_collision = true
			break
	_check(saw_collision, "high-speed wall collision triggers a fall")
	if saw_collision:
		var wait := 0
		while wait < 300 and trick.state != "READY":
			await physics_frame
			wait += 1
	world.queue_free()
	await _wait_physics(2)


func _test_score_system() -> void:
	var score := TrickScoreSystem.new()
	get_root().add_child(score)
	await process_frame
	var definition := TrickCatalog.create_lookup()[TrickCatalog.KICKFLIP] as TrickDefinition
	var clean := LandingEvaluator.evaluate(definition, {
		"board_yaw_residual": 0.0,
		"board_roll_residual": 0.0,
		"board_pitch_residual": 0.0,
		"impact_speed": 3.0,
		"horizontal_speed": 6.0,
		"feet_alignment": 0.95,
		"completed": true,
	})
	var first := score.award(definition, clean)
	_check(int(first["points"]) == definition.base_score,
		"clean trick awards its base score")
	_check(score.total_score == definition.base_score,
		"score total updates")
	var second := score.award(definition, clean)
	_check(int(second["points"]) > definition.base_score,
		"repeated clean tricks build a combo bonus")
	_check(score.combo == 2, "combo counter increments")

	var rough := LandingEvaluator.evaluate(definition, {
		"board_yaw_residual": 0.0,
		"board_roll_residual": 36.0,
		"board_pitch_residual": 0.0,
		"impact_speed": 3.0,
		"horizontal_speed": 6.0,
		"feet_alignment": 0.9,
		"completed": true,
	})
	var partial := score.award(definition, rough)
	_check(int(partial["points"]) > 0
		and int(partial["points"]) < definition.base_score,
		"imperfect trick awards partial score")
	_check(score.combo == 0, "imperfect landing resets the combo")

	score.register_rule(func(_def: TrickDefinition, _landing: Dictionary,
			event: Dictionary) -> Dictionary:
		event["points"] = int(event["points"]) + 25
		return event)
	var total_before := score.total_score
	score.award(definition, clean)
	_check(score.total_score > total_before,
		"custom score rules can extend the system")
	var failure := score.report_failure(definition, "test")
	_check(int(failure["points"]) == 0, "failed trick gives no points")
	score.reset()
	_check(score.total_score == 0 and score.combo == 0,
		"score system can be reset for a new session")
	score.queue_free()
	await process_frame


func _test_stage_scene() -> void:
	var packed := load(STAGE_SCENE_PATH) as PackedScene
	_check(packed != null, "Stage 4 gameplay scene loads")
	if packed == null:
		return
	var scene := packed.instantiate()
	get_root().add_child(scene)
	await _wait_physics(30)

	_check(scene.get_node_or_null("Track/FlatStart") != null,
		"Stage 4 scene has flat ground")
	_check(scene.get_node_or_null("Track/SmallRamp") != null,
		"Stage 4 scene has a small ramp")
	_check(scene.get_node_or_null("Track/JumpRamp") != null,
		"Stage 4 scene has a jump ramp")
	_check(scene.get_node_or_null("Track/Obstacle") != null,
		"Stage 4 scene has an obstacle")
	_check(scene.get_node_or_null("Track/LandingArea") != null,
		"Stage 4 scene has a landing area")
	_check(scene.get_node_or_null("Track/CollisionWall") != null,
		"Stage 4 scene has a collision wall")

	var player := scene.get_node_or_null("Player") as SkateboardController
	var trick := scene.get_node_or_null("Player/TrickController") as TrickController
	var pad := scene.get_node_or_null("TrickUI/TrickGesturePad") as TrickGesturePad
	var feedback := scene.get_node_or_null("TrickFeedback") as TrickFeedbackUI
	var camera := scene.get_node_or_null("CinematicCamera") as CinematicCamera
	_check(player != null, "Stage 4 scene contains the player")
	_check(trick != null, "Stage 4 scene contains the trick controller")
	_check(pad != null and pad.is_in_group("trick_gesture_pad"),
		"Stage 4 scene contains the gesture pad")
	_check(feedback != null, "Stage 4 scene contains trick feedback")
	_check(camera != null and camera.current,
		"Stage 4 scene uses the cinematic camera")

	var label := scene.get_node_or_null("DebugUI/DebugLabel") as Label
	_check(label != null and "STAGE 4" in label.text,
		"Stage 4 debug display shows trick telemetry")
	if label != null:
		_check("Trick" in label.text and "Landing" in label.text
			and "Recovery" in label.text,
			"debug display covers trick, landing, and recovery")
	if player != null:
		_check(camera.is_position_in_frustum(
			player.global_position + Vector3.UP * 0.9),
			"cinematic camera frames the player in the Stage 4 scene")
	scene.queue_free()
	await _wait_physics(2)


func _test_docs() -> void:
	_check(FileAccess.file_exists("res://docs/STAGE4_GUIDE.md"),
		"Stage 4 guide exists")


func _make_world() -> Node3D:
	var world := Node3D.new()
	get_root().add_child(world)
	return world


func _add_static_box(world: Node3D, position: Vector3, size: Vector3,
		rotation := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = position
	body.rotation = rotation
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	world.add_child(body)
	return body


func _spawn_player(world: Node3D, position: Vector3,
		yaw := 0.0) -> SkateboardController:
	var packed := load(PLAYER_SCENE_PATH) as PackedScene
	var player := packed.instantiate() as SkateboardController
	player.position = position
	player.rotation.y = yaw
	world.add_child(player)
	return player


func _wait_physics(frames: int) -> void:
	for _index in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % label)
	else:
		_failures += 1
		print("  FAIL  %s" % label)
