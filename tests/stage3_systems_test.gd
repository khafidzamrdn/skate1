extends SceneTree

## Test Tahap 3: animasi prosedural, mantel spring, kamera sinematik,
## kontrol touch, dan integrasi semuanya di scene pengujian.
##
## Jalankan:
##   godot --headless --path . --script res://tests/stage3_systems_test.gd

const PLAYER_SCENE_PATH := "res://scenes/player/skateboard_player.tscn"
const CAMERA_SCENE_PATH := "res://scenes/camera/cinematic_camera.tscn"
const TOUCH_SCENE_PATH := "res://scenes/ui/touch_controls.tscn"
const TEST_SCENE_PATH := "res://scenes/tests/stage3_gameplay_test.tscn"
const CAPE_CONFIG_PATH := "res://resources/player/cape_config_default.tres"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("Project Skate — Stage 3 systems test")

	_test_input_actions()
	_test_player_scene()
	_test_cape_config()
	await _test_animation_and_cape()
	await _test_cinematic_camera()
	await _test_touch_controls()
	await _test_stage_scene()
	_test_docs()

	var status := "PASSED" if _failures == 0 else "FAILED"
	print("STAGE 3 SYSTEMS TEST %s: %d checks, %d failures" % [
		status, _checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_input_actions() -> void:
	var expected := {
		"skate_push": 87,
		"skate_brake": 83,
		"skate_left": 65,
		"skate_right": 68,
		"skate_reset": 82,
		"skate_prep": 32,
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


func _test_player_scene() -> void:
	var packed := load(PLAYER_SCENE_PATH) as PackedScene
	_check(packed != null, "player scene loads")
	if packed == null:
		return
	var player := packed.instantiate() as SkateboardController
	_check(player != null, "player scene uses SkateboardController")
	if player == null:
		return
	_check(player.get_node_or_null("Visual/RiderAnimator") is RiderAnimator,
		"player has RiderAnimator")
	_check(player.get_node_or_null("Visual/CapeController") is CapeController,
		"player has CapeController")
	var cape := player.get_node_or_null("Visual/CapeController") as CapeController
	_check(cape != null and cape.config is CapeConfig,
		"cape uses CapeConfig resource")
	var rider := player.get_node_or_null("Visual/Rider") as Node3D
	_check(rider != null, "player has rider visual")
	if rider != null:
		_check(_approx(rider.position.y, 0.008, 0.001),
			"rider root sits on the deck surface")
	var rig := player.get_node_or_null("Visual/Rider/Rig") as CharacterRig
	_check(rig != null and rig.validate().is_empty(),
		"rider rig validates inside the player")
	player.free()


func _test_cape_config() -> void:
	var config := load(CAPE_CONFIG_PATH) as CapeConfig
	_check(config != null, "default cape config loads")
	if config == null:
		return
	_check(config.stiffness > 0.0, "cape stiffness is positive")
	_check(config.damping > 0.0, "cape damping is positive")
	_check(config.movement_response > 0.0, "cape movement response is positive")
	_check(config.wind_influence >= 0.0, "cape wind influence is tunable")
	_check(config.max_movement_angle_degrees > 0.0
		and config.max_movement_angle_degrees < 90.0,
		"cape maximum angle is bounded")
	_check(config.root_response + config.mid_response
		+ config.end_response <= 1.001,
		"cape bone response stays within the maximum angle budget")


func _test_animation_and_cape() -> void:
	var world := _make_world()
	_add_static_box(world, Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	var player := _spawn_player(world, Vector3(0, 0.082, 0))
	var animator := player.get_node("Visual/RiderAnimator") as RiderAnimator
	var cape := player.get_node("Visual/CapeController") as CapeController
	_check(animator != null, "animation system is available")
	_check(cape != null, "cape system is available")
	await _wait_physics(40)

	_check(animator.get_state_name() == "idle",
		"animation starts idle when the board is still")
	_check(player.brake_active == false and player.prep_active == false,
		"brake and prep are idle by default")

	var board := player.get_node("Visual/Skateboard") as SkateboardRig
	var shoe := player.get_node(
		"Visual/Rider/Rig/Hips/Thigh.L/Shin.L/Foot.L/ShoeMesh.L") as MeshInstance3D
	if board != null and shoe != null:
		var shoe_bottom := _world_aabb(shoe).position.y
		var deck_top := board.global_position.y + board.get_ride_surface_y()
		_check(absf(shoe_bottom - deck_top) < 0.025,
			"rider foot stays on the deck (%.3f m)" % (shoe_bottom - deck_top))

	player.set_test_controls(true, false, 0.0, false)
	await _wait_physics(8)
	_check(animator.get_state_name() == "push",
		"push input drives the push animation")
	var thigh_rotation := animator.get_current_rotation(&"Thigh.R")
	var thigh_rest := animator.get_rest_rotation(&"Thigh.R")
	_check((thigh_rotation - thigh_rest).length() > 0.04,
		"push moves the back leg")

	player.set_test_controls(false, false, 0.0, false)
	await _wait_physics(40)
	_check(animator.get_state_name() == "cruise",
		"coasting at speed uses the cruise animation")
	_check(player.speed > 0.3, "cruise retains forward momentum")

	player.set_test_controls(false, true, 0.0, false)
	await _wait_physics(5)
	_check(player.brake_active, "brake input is exposed to animation")
	_check(animator.get_state_name() == "braking",
		"brake input drives the braking animation")
	player.set_test_controls(false, false, 0.0, false)

	player.speed = 5.0
	player.heading = Vector3.FORWARD
	player.set_test_controls(false, false, 1.0, false)
	await _wait_physics(20)
	_check(animator.get_state_name() == "carve_right",
		"right steering uses the right carve animation")
	player.set_test_controls(false, false, -1.0, false)
	await _wait_physics(30)
	_check(animator.get_state_name() == "carve_left",
		"left steering uses the left carve animation")

	player.set_test_controls(false, false, 0.0, true)
	await _wait_physics(4)
	_check(player.prep_active, "prep input is exposed to animation")
	_check(animator.get_state_name() == "jump_prep",
		"prep input drives the crouch animation")

	player.set_test_controls(false, false, 0.0, false)
	player.global_position += Vector3.UP * 1.1
	player.velocity = Vector3.UP * 0.2
	player.speed = 0.0
	await _wait_physics(4)
	_check(animator.get_state_name() == "airborne",
		"leaving the ground drives the airborne animation")

	var saw_landing := false
	for _frame in 140:
		await physics_frame
		if animator.get_state_name() == "landing":
			saw_landing = true
			break
	_check(saw_landing, "landing animation plays after a drop")
	await _wait_physics(30)
	_check(player.is_grounded(), "player returns to the ground")

	player.speed = 8.0
	player.heading = Vector3.FORWARD
	await _wait_physics(20)
	var angles: Dictionary = cape.get_bone_angles()
	var total_angle := 0.0
	for bone_name in angles:
		var angle: Vector3 = angles[bone_name]
		total_angle += angle.length()
		var max_angle := cape.config.get_max_movement_angle()
		_check(angle.x <= max_angle + 0.001 and angle.x >= -max_angle - 0.001
			and angle.z <= max_angle + 0.001
			and angle.z >= -max_angle - 0.001,
			"cape bone %s stays within its angle limit" % bone_name)
	_check(total_angle > 0.02, "moving fast makes the cape react")
	_check(cape.is_simulating(), "cape simulation is active near the camera")

	var far_camera := Camera3D.new()
	far_camera.current = true
	world.add_child(far_camera)
	far_camera.global_position = player.global_position + Vector3(0, 1, 45)
	await _wait_physics(40)
	_check(cape.get_lod_factor() <= 0.001,
		"cape LOD fades out when the camera is far away")
	await _wait_physics(50)
	_check(not cape.is_simulating(),
		"cape simulation stops after fading out at distance")

	world.queue_free()
	await _wait_physics(2)


func _test_cinematic_camera() -> void:
	var world := _make_world()
	_add_static_box(world, Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	var player := _spawn_player(world, Vector3(0, 0.082, 0))
	var packed := load(CAMERA_SCENE_PATH) as PackedScene
	_check(packed != null, "cinematic camera scene loads")
	if packed == null:
		world.queue_free()
		return
	var camera := packed.instantiate() as CinematicCamera
	camera.target_path = NodePath("../Player")
	world.add_child(camera)
	await _wait_physics(30)

	_check(camera.current, "cinematic camera is active")
	_check(camera.is_position_in_frustum(
		player.global_position + Vector3.UP * 0.9),
		"camera frames the rider")
	var initial := camera.get_telemetry()
	_check(initial["actual_distance"] > 5.5,
		"camera begins at a wide distance")
	_check(_approx(initial["fov"], camera.base_fov, 0.5),
		"camera starts at the base FOV")

	player.speed = 12.0
	player.heading = Vector3.FORWARD
	await _wait_physics(45)
	var fast := camera.get_telemetry()
	_check(fast["speed_ratio"] > 0.8,
		"camera reads high board speed")
	_check(fast["distance"] > camera.base_distance + 0.8,
		"camera distance grows with speed")
	_check(fast["fov"] > camera.base_fov + 2.0,
		"camera FOV widens smoothly with speed")
	var focus: Vector3 = fast["focus"]
	_check((focus - player.global_position).dot(Vector3.FORWARD) > 0.15,
		"camera look-ahead leads the direction of travel")

	player.speed = 0.0
	player.velocity = Vector3.ZERO
	await _wait_physics(90)
	player.set_test_controls(false, false, 0.0, true)
	await _wait_physics(45)
	var prep := camera.get_telemetry()
	_check(prep["prep"], "camera reads the trick-prep state")
	_check(prep["distance"] < camera.base_distance - 0.4,
		"trick prep pulls the camera slightly closer")
	player.set_test_controls(false, false, 0.0, false)
	await _wait_physics(30)
	camera.set_trick_prep_active(false)

	var wall_position := player.global_position + Vector3(0, 1.5, 4.0)
	_add_static_box(world, wall_position, Vector3(8, 3, 0.5))
	await _wait_physics(35)
	var blocked := camera.get_telemetry()
	_check(blocked["obstructed"], "camera detects an obstacle behind the player")
	_check(blocked["collision_ratio"] < 0.85,
		"camera moves closer instead of clipping the wall")
	_check(blocked["actual_distance"] < 6.0,
		"camera collision shortens the effective distance")

	camera.trigger_landing_shake(5.0)
	_check(camera.get_telemetry()["shake"], "landing shake can be triggered")
	await _wait_physics(30)
	_check(not camera.get_telemetry()["shake"],
		"landing shake settles quickly")

	world.queue_free()
	await _wait_physics(2)


func _test_touch_controls() -> void:
	var packed := load(TOUCH_SCENE_PATH) as PackedScene
	_check(packed != null, "touch controls scene loads")
	if packed == null:
		return
	var touch := packed.instantiate() as TouchControls
	get_root().add_child(touch)
	await process_frame

	_check(touch.is_advanced_mode(), "advanced touch mode is available")
	var buttons := touch.get_buttons()
	_check(buttons.size() == 5, "touch controls provide five action buttons")
	for action in [&"skate_left", &"skate_right", &"skate_push",
			&"skate_brake", &"skate_prep"]:
		_check(touch.get_action_button(action) != null,
			"touch control %s exists" % action)
	_check(touch.get_action_button(&"skate_prep").visible,
		"advanced mode shows the prep area")
	var viewport_size := get_root().get_visible_rect().size
	for action in buttons:
		var button := touch.get_action_button(action)
		var rect := button.get_global_rect()
		_check(rect.position.x >= -0.5 and rect.position.y >= -0.5
			and rect.end.x <= viewport_size.x + 0.5
			and rect.end.y <= viewport_size.y + 0.5,
			"touch control %s stays inside the screen" % action)
		_check(rect.size.x >= touch.minimum_button_size - 0.5,
			"touch control %s is large enough" % action)
		_check(rect.get_center().distance_to(viewport_size * 0.5) > 180.0,
			"touch control %s avoids the character area" % action)

	var left := touch.get_action_button(&"skate_left")
	var push := touch.get_action_button(&"skate_push")
	left.begin_touch(11)
	push.begin_touch(12)
	_check(Input.is_action_pressed("skate_left")
		and Input.is_action_pressed("skate_push"),
		"touch supports simultaneous steering and push")
	left.end_touch(11)
	push.end_touch(12)
	_check(not Input.is_action_pressed("skate_left")
		and not Input.is_action_pressed("skate_push"),
		"touch releases actions cleanly")

	touch.set_advanced_mode(false)
	_check(not touch.is_advanced_mode(), "simple touch mode can be selected")
	_check(not touch.get_action_button(&"skate_prep").visible,
		"simple mode hides the prep area")
	touch.set_advanced_mode(true)
	_check(touch.get_action_button(&"skate_prep").visible,
		"advanced mode restores the prep area")
	touch.release_all()

	touch.queue_free()
	await process_frame


func _test_stage_scene() -> void:
	var packed := load(TEST_SCENE_PATH) as PackedScene
	_check(packed != null, "Stage 3 gameplay scene loads")
	if packed == null:
		return
	var scene := packed.instantiate()
	get_root().add_child(scene)
	await _wait_physics(30)

	_check(scene.get_node_or_null("Track/FlatStart") != null,
		"Stage 3 scene has flat ground")
	_check(scene.get_node_or_null("Track/Ramp") != null,
		"Stage 3 scene has a ramp")
	_check(scene.get_node_or_null("Track/Plateau") != null,
		"Stage 3 scene has a raised plateau")
	_check(scene.get_node_or_null("Track/DropLanding") != null,
		"Stage 3 scene has a drop landing")
	_check(scene.get_node_or_null("Track/Obstacle") != null,
		"Stage 3 scene has an obstacle")
	var player := scene.get_node_or_null("Player") as SkateboardController
	var camera := scene.get_node_or_null("CinematicCamera") as CinematicCamera
	var touch := scene.get_node_or_null("TouchControls") as TouchControls
	_check(player != null, "Stage 3 scene contains the player")
	_check(camera != null and camera.current,
		"Stage 3 scene uses the cinematic camera")
	_check(touch != null, "Stage 3 scene contains touch controls")
	var label := scene.get_node_or_null("DebugUI/DebugLabel") as Label
	_check(label != null and "STAGE 3" in label.text,
		"Stage 3 debug display shows integration telemetry")
	if player == null or camera == null:
		scene.queue_free()
		return
	_check(camera.is_position_in_frustum(
		player.global_position + Vector3.UP * 0.9),
		"cinematic camera frames the player in the test scene")

	var animator := player.get_node("Visual/RiderAnimator") as RiderAnimator
	player.speed = 10.0
	player.heading = Vector3.FORWARD
	var saw_air := false
	var saw_landing := false
	for _frame in 380:
		await physics_frame
		if animator.get_state_name() == "airborne":
			saw_air = true
		if animator.get_state_name() == "landing":
			saw_landing = true
	_check(saw_air, "test track produces an airborne state")
	_check(saw_landing, "test track produces a landing state")
	_check(player.global_position.z < -18.0,
		"player can ride through the ramp and drop")

	scene.queue_free()
	await _wait_physics(2)


func _test_docs() -> void:
	_check(FileAccess.file_exists("res://docs/STAGE3_GUIDE.md"),
		"Stage 3 guide exists")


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


func _world_aabb(mesh: MeshInstance3D) -> AABB:
	var source := mesh.get_aabb()
	var transform := mesh.global_transform
	var result := AABB()
	var has_point := false
	for x in [source.position.x, source.end.x]:
		for y in [source.position.y, source.end.y]:
			for z in [source.position.z, source.end.z]:
				var point: Vector3 = transform * Vector3(x, y, z)
				if has_point:
					result = result.expand(point)
				else:
					result = AABB(point, Vector3.ZERO)
					has_point = true
	return result


func _approx(value: float, expected: float, tolerance: float) -> bool:
	return absf(value - expected) <= tolerance


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % label)
	else:
		_failures += 1
		print("  FAIL  %s" % label)
