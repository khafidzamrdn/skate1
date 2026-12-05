extends SceneTree

## Test Tahap 2: perhitungan fisika murni, input actions, struktur scene,
## dan integrasi controller di tanah datar serta lereng.
##
## Jalankan:
##   godot --headless --path . --script res://tests/stage2_physics_test.gd

const CONFIG_PATH := "res://resources/skateboard/skateboard_config_default.tres"
const PLAYER_SCENE_PATH := "res://scenes/player/skateboard_player.tscn"
const TEST_SCENE_PATH := "res://scenes/tests/skateboard_physics_test.tscn"

var _checks := 0
var _failures := 0
var _landed_events := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("Project Skate — Stage 2 physics test")

	var config := load(CONFIG_PATH) as SkateboardConfig
	_check(config != null, "default physics config loads")
	if config != null:
		_test_config(config)
		_test_physics(config)

	_test_input_actions()
	_test_player_scene()
	await _test_flat_physics(config)
	await _test_slope_physics(config)
	await _test_demo_scene()
	_test_docs()

	var status := "PASSED" if _failures == 0 else "FAILED"
	print("STAGE 2 PHYSICS TEST %s: %d checks, %d failures" % [
		status, _checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_config(config: SkateboardConfig) -> void:
	_check(config.max_push_speed > 0.0, "max_push_speed is positive")
	_check(config.max_roll_speed > config.max_push_speed,
		"max_roll_speed allows downhill overspeed")
	_check(config.push_cooldown > 0.0, "push has a cooldown")
	_check(config.brake_deceleration > config.coast_friction,
		"brake is stronger than coast friction")
	_check(config.steer_rate_low_speed > config.steer_rate_high_speed,
		"steering is slower at high speed")
	_check(config.floor_snap_length > 0.0, "floor snap length is positive")
	_check(_approx(config.get_max_lean_angle(), deg_to_rad(18.0), 0.001),
		"lean angle helper returns radians")


func _test_physics(config: SkateboardConfig) -> void:
	_check(_approx(SkateboardPhysics.approach(0.0, 10.0, 4.0, 0.5), 2.0, 0.001),
		"acceleration is gradual")
	_check(_approx(SkateboardPhysics.approach(9.0, 10.0, 4.0, 1.0), 10.0, 0.001),
		"acceleration clamps at target")

	var coast := SkateboardPhysics.apply_coast(10.0, config, 1.0)
	_check(_approx(coast, 9.45, 0.01), "coast friction reduces speed gradually")
	_check(coast > 0.0, "coast keeps momentum")

	var braked := SkateboardPhysics.apply_brake(10.0, config, 0.5)
	_check(_approx(braked, 6.5, 0.01), "brake reduces speed but does not stop instantly")
	_check(_approx(SkateboardPhysics.apply_brake(0.2, config, 1.0), 0.0, 0.001),
		"brake clamps at zero")

	_check(_approx(SkateboardPhysics.steering_rate(0.0, config), 2.2, 0.001),
		"steering rate at low speed")
	_check(_approx(SkateboardPhysics.steering_rate(5.0, config), 1.55, 0.001),
		"steering rate at mid speed")
	_check(_approx(SkateboardPhysics.steering_rate(10.0, config), 0.9, 0.001),
		"steering rate at max push speed")

	var projected := SkateboardPhysics.project_heading(Vector3(1, 0, -1), Vector3.UP)
	_check(_approx(projected.length(), 1.0, 0.001) and absf(projected.y) < 0.001,
		"heading projects onto the ground plane")

	var rotated := SkateboardPhysics.rotate_heading(Vector3.FORWARD, Vector3.UP, PI / 2.0)
	_check(rotated.distance_to(Vector3.LEFT) < 0.001,
		"heading rotates around the ground normal")

	var flat := SkateboardPhysics.slope_acceleration(
		Vector3.FORWARD, Vector3.UP, config)
	_check(_approx(flat, 0.0, 0.001), "flat ground adds no slope acceleration")

	var angle := deg_to_rad(10.0)
	var slope_normal := Vector3(0.0, cos(angle), -sin(angle)).normalized()
	var downhill := Vector3(0.0, -sin(angle), -cos(angle)).normalized()
	var downhill_accel := SkateboardPhysics.slope_acceleration(
		downhill, slope_normal, config)
	_check(_approx(downhill_accel, config.gravity * sin(angle), 0.01),
		"downhill accelerates along the slope")
	var uphill_accel := SkateboardPhysics.slope_acceleration(
		-downhill, slope_normal, config)
	_check(_approx(uphill_accel, -config.gravity * sin(angle), 0.01),
		"uphill decelerates along the slope")

	_check(_approx(SkateboardPhysics.push_target(2.0, config), 4.0, 0.001),
		"push adds speed toward the target")
	_check(_approx(SkateboardPhysics.push_target(9.5, config),
		config.max_push_speed, 0.001), "push clamps at max push speed")
	_check(_approx(SkateboardPhysics.clamp_speed(25.0, config),
		config.max_roll_speed, 0.001), "downhill speed clamps at max roll speed")
	_check(_approx(SkateboardPhysics.clamp_speed(-3.0, config), 0.0, 0.001),
		"speed never goes negative")


func _test_input_actions() -> void:
	var expected := {
		"skate_push": 87,
		"skate_brake": 83,
		"skate_left": 65,
		"skate_right": 68,
		"skate_reset": 82,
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
	_check(player.get_node_or_null("CollisionShape3D") != null,
		"player has a collision shape")
	_check(player.get_node_or_null("GroundDetection") is GroundDetection,
		"player has ground detection")
	_check(player.get_node_or_null("Visual/Skateboard") != null,
		"player has the skateboard visual")
	_check(player.get_node_or_null("Visual/Rider") != null,
		"player has the rider visual")
	player.free()


func _test_flat_physics(config: SkateboardConfig) -> void:
	var world := _make_world()
	_add_static_box(world, Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	var player := _spawn_player(world, Vector3(0, 0.082, 0))
	player.landed.connect(_on_landed)

	await _wait_physics(20)
	_check(player.is_on_floor() and player.ground_detection.is_grounded,
		"player settles on flat ground")
	_check(player.speed < 0.01, "player rests without input")
	_check(absf(player.global_position.y - 0.082) < 0.02,
		"player rests at deck height")

	player.set_test_controls(true, false, 0.0)
	await _wait_physics(6)
	var early_speed := player.speed
	_check(early_speed > 0.1 and early_speed < 1.9,
		"push accelerates gradually (%.2f m/s after 0.1 s)" % early_speed)
	_check(player.push_cooldown > 0.0, "push starts its cooldown")

	await _wait_physics(14)
	var pushed_speed := player.speed
	_check(pushed_speed > 1.6 and pushed_speed <= config.max_push_speed + 0.01,
		"push reaches its target without overshoot (%.2f m/s)" % pushed_speed)
	_check(player.is_on_floor(), "push keeps the board grounded")

	player.set_test_controls(false, false, 0.0)
	var coast_start := player.speed
	await _wait_physics(60)
	var coast_end := player.speed
	_check(coast_end < coast_start, "coast friction reduces speed")
	_check(coast_end > 0.3, "coast preserves momentum (%.2f m/s)" % coast_end)

	var heading_before := player.heading
	var steer_speed_before := player.speed
	player.set_test_controls(false, false, 1.0)
	await _wait_physics(60)
	var turn_angle := heading_before.angle_to(player.heading)
	_check(turn_angle > 0.6, "steering changes heading (%.2f rad)" % turn_angle)
	_check(player.speed < steer_speed_before, "carving scrubs some speed")
	_check(absf(player.heading.length() - 1.0) < 0.01,
		"heading stays normalized while steering")
	_check(absf(player.heading.y) < 0.01,
		"heading stays tangent on flat ground")

	var brake_start := player.speed
	player.set_test_controls(false, true, 0.0)
	await _wait_physics(2)
	var brake_mid := player.speed
	_check(brake_mid < brake_start and brake_mid > 0.01,
		"brake reduces speed gradually (%.2f -> %.2f)" % [brake_start, brake_mid])
	await _wait_physics(40)
	_check(player.speed < 0.01, "brake can stop the board")
	_check(player.is_on_floor(), "brake keeps the board grounded")

	player.set_test_controls(false, false, 0.0)
	_landed_events = 0
	player.global_position += Vector3.UP * 1.0
	player.velocity = Vector3.ZERO
	player.speed = 0.0
	await _wait_physics(90)
	_check(_landed_events > 0, "landing event fires")
	_check(player.is_on_floor(), "player lands back on the ground")
	_check(absf(player.global_position.y - 0.082) < 0.03,
		"landing settles at deck height")

	world.queue_free()
	await _wait_physics(2)


func _test_slope_physics(config: SkateboardConfig) -> void:
	var angle := deg_to_rad(8.0)
	var slope_center := Vector3(0.0, -cos(angle) * 0.5, -sin(angle) * 0.5)

	var world := _make_world()
	_add_static_box(world, slope_center, Vector3(20, 1, 40),
		Vector3(angle, 0, 0))
	var player := _spawn_player(world, Vector3(0, 0.082, 0))
	await _wait_physics(20)

	_check(player.is_on_floor(), "player settles on the slope")
	_check(absf(player.ground_detection.floor_angle_degrees - 8.0) < 1.0,
		"slope angle is detected (%.2f deg)" % player.ground_detection.floor_angle_degrees)

	player.speed = 5.0
	player.heading = Vector3.FORWARD
	var climb_start_speed := player.speed
	var climb_start_y := player.global_position.y
	await _wait_physics(60)
	_check(player.speed < climb_start_speed - 0.5,
		"uphill reduces speed (%.2f -> %.2f)" % [climb_start_speed, player.speed])
	_check(player.speed > 0.5, "uphill keeps momentum with enough speed")
	_check(player.global_position.y > climb_start_y + 0.15, "player climbs the slope")
	_check(player.is_on_floor(), "player stays grounded while climbing")
	world.queue_free()
	await _wait_physics(2)

	var world2 := _make_world()
	_add_static_box(world2, slope_center, Vector3(20, 1, 40),
		Vector3(angle, 0, 0))
	var player2 := _spawn_player(world2, Vector3(0, 0.082, 0), PI)
	await _wait_physics(20)

	player2.speed = 2.0
	player2.heading = Vector3.BACK
	var descend_start_speed := player2.speed
	var descend_start_y := player2.global_position.y
	var descend_start_z := player2.global_position.z
	await _wait_physics(60)
	_check(player2.speed > descend_start_speed + 0.2,
		"downhill accelerates the board (%.2f -> %.2f)" % [
			descend_start_speed, player2.speed])
	_check(player2.speed <= config.max_roll_speed + 0.01,
		"downhill speed stays within the roll limit")
	_check(player2.global_position.y < descend_start_y - 0.1, "player descends")
	_check(player2.global_position.z > descend_start_z + 0.5,
		"player moves in the downhill direction")
	_check(player2.is_on_floor(), "player stays grounded while descending")

	var surface_y := -tan(angle) * player2.global_position.z
	_check(absf(player2.global_position.y - (surface_y + 0.082)) < 0.05,
		"wheels follow the slope without penetration")
	world2.queue_free()
	await _wait_physics(2)


func _test_demo_scene() -> void:
	var packed := load(TEST_SCENE_PATH) as PackedScene
	_check(packed != null, "physics test scene loads")
	if packed == null:
		return

	var scene := packed.instantiate()
	get_root().add_child(scene)
	await _wait_physics(6)

	_check(scene.get_node_or_null("Track/FlatStart") != null,
		"test scene has flat ground")
	_check(scene.get_node_or_null("Track/Uphill") != null,
		"test scene has an uphill")
	_check(scene.get_node_or_null("Track/Downhill") != null,
		"test scene has a downhill")
	_check(scene.get_node_or_null("Track/SideConnector") != null
		and scene.get_node_or_null("Track/SideSlope") != null,
		"test scene has a side slope")
	_check(scene.get_node_or_null("Track/Obstacle") != null,
		"test scene has an obstacle")
	_check(scene.get_node_or_null("Player") is SkateboardController,
		"test scene contains the player")

	var camera := scene.get_node_or_null("DebugCamera") as Camera3D
	_check(camera != null and camera.current, "test scene has an active debug camera")

	var label := scene.get_node_or_null("DebugUI/DebugLabel") as Label
	_check(label != null and not label.text.is_empty(),
		"debug display writes telemetry")

	scene.queue_free()
	await _wait_physics(2)


func _test_docs() -> void:
	_check(FileAccess.file_exists("res://docs/STAGE2_PHYSICS_GUIDE.md"),
		"Stage 2 physics guide exists")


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


func _on_landed(_impact_speed: float) -> void:
	_landed_events += 1


func _approx(value: float, expected: float, tolerance: float) -> bool:
	return absf(value - expected) <= tolerance


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % label)
	else:
		_failures += 1
		print("  FAIL  %s" % label)
