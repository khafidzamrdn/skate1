extends SceneTree

## Test Tahap 5: definisi challenge, collectible, checkpoint, spot challenge,
## trick challenge, manager sesi, peta skatepark, scene uji, dan dokumentasi.
##
## Jalankan:
##   godot --headless --path . --script res://tests/stage5_systems_test.gd

const MAP_SCENE_PATH := "res://scenes/maps/skatepark_01.tscn"
const STAGE_SCENE_PATH := "res://scenes/tests/stage5_gameplay_test.tscn"
const PLAYER_SCENE_PATH := "res://scenes/player/skateboard_player.tscn"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("Project Skate — Stage 5 systems test")

	_test_definitions()
	await _test_collectible()
	await _test_checkpoint()
	await _test_spot_challenge()
	await _test_spot_timeout()
	await _test_trick_challenge()
	await _test_manager()
	await _test_map_scene()
	await _test_world_interactions()
	await _test_gameplay_scene()
	_test_docs()

	var status := "PASSED" if _failures == 0 else "FAILED"
	print("STAGE 5 SYSTEMS TEST %s: %d checks, %d failures" % [
		status, _checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_definitions() -> void:
	var spot := ChallengeDefinition.create_spot(
		&"plaza_run", "Plaza Shard Run", 3, 45.0, 300)
	_check(spot.validate().is_empty(), "default spot definition is valid")
	_check(spot.get_target() == 3, "spot definition reports its target count")
	_check("3 spots" in spot.get_objective_text(),
		"spot objective text mentions the spots")
	_check(spot.get_kind_name() == "SPOT", "spot kind name is SPOT")

	var trick := ChallengeDefinition.create_trick(
		&"funbox_line", "Funbox Line", 600, 50.0, 400)
	_check(trick.validate().is_empty(), "default trick definition is valid")
	_check(trick.get_target() == 600,
		"trick definition reports its score target")
	_check("600" in trick.get_objective_text(),
		"trick objective text mentions the score target")
	_check(trick.get_kind_name() == "TRICK", "trick kind name is TRICK")

	var empty := ChallengeDefinition.new()
	_check(not empty.validate().is_empty(),
		"empty definition is rejected by validation")

	var broken := ChallengeDefinition.create_spot(&"broken", "Broken", 0, 0.0, 10)
	_check(broken.validate().size() >= 2,
		"invalid time and target are both reported")


func _test_collectible() -> void:
	var world := _make_world()
	var collectible := Collectible.new()
	collectible.position = Vector3(0, 1.0, 0)
	world.add_child(collectible)
	await process_frame
	await _wait_physics(2)

	_check(collectible.is_in_group("collectible"),
		"collectible joins the collectible group")
	_check(collectible.get_node_or_null("Visual/Shard") != null,
		"collectible builds its low-poly visual")
	_check(not collectible.is_collected, "collectible starts uncollected")

	var events := [0]
	collectible.collected.connect(func(_item): events[0] += 1)
	_check(collectible.collect(), "collectible can be collected")
	_check(events[0] == 1, "collecting emits one signal")
	_check(collectible.is_collected, "collected state is stored")
	_check(not collectible.visible, "collected shard is hidden")
	_check(not collectible.collect(), "a shard cannot be collected twice")
	_check(events[0] == 1, "second collect does not emit again")

	collectible.reset_collectible()
	_check(not collectible.is_collected and collectible.visible,
		"collectible can be reset for a new attempt")
	world.queue_free()
	await _wait_physics(2)


func _test_checkpoint() -> void:
	var world := _make_world()
	_add_static_box(world, Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	var player := _spawn_player(world, Vector3(0, 0.082, 6))
	var checkpoint := Checkpoint.new()
	checkpoint.position = Vector3(2, 0.05, 3)
	checkpoint.display_name = "Test Gate"
	world.add_child(checkpoint)
	await _wait_physics(5)

	_check(checkpoint.is_in_group("checkpoint"),
		"checkpoint joins the checkpoint group")
	var events := [0]
	checkpoint.activated.connect(func(_item): events[0] += 1)
	var initial_spawn := player.get_spawn_transform()
	_check(checkpoint.activate(player), "checkpoint can be activated")
	_check(events[0] == 1, "checkpoint activation emits a signal")
	_check(checkpoint.is_active, "checkpoint remembers its active state")
	var spawn := player.get_spawn_transform()
	_check(spawn.origin.is_equal_approx(checkpoint.spawn_transform.origin),
		"checkpoint updates the player spawn transform")
	_check(not spawn.origin.is_equal_approx(initial_spawn.origin),
		"checkpoint spawn differs from the original spawn")
	_check(not checkpoint.activate(player),
		"one-shot checkpoint ignores a second activation")

	player.reset_player()
	await _wait_physics(2)
	_check(player.global_position.distance_to(spawn.origin) < 0.2,
		"reset returns the player to the checkpoint")
	world.queue_free()
	await _wait_physics(2)


func _test_spot_challenge() -> void:
	var world := _make_world()
	var body := Node3D.new()
	body.add_to_group(SkateboardController.GROUP_NAME)
	world.add_child(body)

	var challenge := SpotChallenge.new()
	challenge.name = "SpotChallenge"
	challenge.definition = ChallengeDefinition.create_spot(
		&"test_spot", "Test Spot", 2, 10.0, 100)
	var target_a := _make_target("TargetA", Vector3(2, 1, 0))
	var target_b := _make_target("TargetB", Vector3(-2, 1, 0))
	challenge.add_child(target_a)
	challenge.add_child(target_b)
	challenge.target_paths = [NodePath("TargetA"), NodePath("TargetB")]
	world.add_child(challenge)
	await process_frame

	_check(challenge.get_target_count() == 2,
		"spot challenge resolves both target areas")
	_check(challenge.start(), "spot challenge can start")
	_check(challenge.state == "ACTIVE", "spot challenge is active after start")
	_check(challenge.get_time_left() > 0.0, "spot challenge exposes a timer")

	target_a.body_entered.emit(body)
	await process_frame
	_check(challenge.progress == 1, "touching a target advances progress")
	target_a.body_entered.emit(body)
	await process_frame
	_check(challenge.progress == 1, "the same target does not count twice")
	_check(challenge.state == "ACTIVE", "challenge waits for every target")

	var completed := [0]
	challenge.completed.connect(func(_item): completed[0] += 1)
	target_b.body_entered.emit(body)
	await process_frame
	_check(challenge.progress == 2, "the final target completes progress")
	_check(challenge.state == "COMPLETED", "spot challenge completes")
	_check(completed[0] == 1, "completion emits one signal")
	_check(challenge.get_progress_ratio() >= 1.0,
		"progress ratio reaches one at completion")
	world.queue_free()
	await _wait_physics(2)


func _test_spot_timeout() -> void:
	var world := _make_world()
	var challenge := SpotChallenge.new()
	challenge.name = "TimeoutChallenge"
	challenge.definition = ChallengeDefinition.create_spot(
		&"timeout_spot", "Timeout Spot", 4, 0.05, 50)
	challenge.retry_cooldown = 0.6
	world.add_child(challenge)
	await process_frame

	_check(challenge.start(), "timeout challenge can start")
	await create_timer(0.20).timeout
	_check(challenge.state == "FAILED", "spot challenge fails when time is up")
	_check(challenge.last_fail_reason == "time_up",
		"timeout is reported as the failure reason")
	_check(not challenge.can_start(), "failed challenge respects retry cooldown")
	await create_timer(0.70).timeout
	_check(challenge.can_start(), "challenge can be retried after cooldown")
	world.queue_free()
	await _wait_physics(2)


func _test_trick_challenge() -> void:
	var world := _make_world()
	var score := TrickScoreSystem.new()
	score.name = "TrickScore"
	world.add_child(score)
	await process_frame

	var challenge := TrickChallenge.new()
	challenge.name = "TrickChallenge"
	challenge.definition = ChallengeDefinition.create_trick(
		&"test_tricks", "Test Tricks", 300, 10.0, 150)
	world.add_child(challenge)
	await process_frame

	score.trick_scored.emit({"points": 250})
	await process_frame
	_check(challenge.progress == 0,
		"trick points before the challenge starts are ignored")

	_check(challenge.start(), "trick challenge can start")
	score.trick_scored.emit({"points": 200})
	await process_frame
	_check(challenge.progress == 200,
		"trick challenge accumulates score points")
	_check(challenge.state == "ACTIVE", "challenge waits for the score target")
	score.trick_scored.emit({"points": 150})
	await process_frame
	_check(challenge.state == "COMPLETED",
		"trick challenge completes at its score target")
	world.queue_free()
	await _wait_physics(2)


func _test_manager() -> void:
	var world := _make_world()
	var manager := ChallengeManager.new()
	world.add_child(manager)

	var first := SpotChallenge.new()
	first.name = "FirstChallenge"
	first.definition = ChallengeDefinition.create_spot(
		&"first", "First", 1, 10.0, 120)
	world.add_child(first)
	var second := SpotChallenge.new()
	second.name = "SecondChallenge"
	second.definition = ChallengeDefinition.create_spot(
		&"second", "Second", 1, 10.0, 80)
	world.add_child(second)
	var collectible := Collectible.new()
	world.add_child(collectible)
	var checkpoint := Checkpoint.new()
	checkpoint.display_name = "Manager Gate"
	world.add_child(checkpoint)
	await process_frame
	await process_frame

	_check(manager.challenges.size() == 2,
		"manager discovers both challenges")
	_check(manager.collectibles.size() == 1,
		"manager discovers the collectible")
	_check(manager.checkpoints.size() == 1,
		"manager discovers the checkpoint")

	var started := [0]
	var cancelled := [0]
	manager.challenge_started.connect(func(_item): started[0] += 1)
	manager.challenge_cancelled.connect(func(_item): cancelled[0] += 1)

	_check(manager.start_challenge(first), "manager starts the first challenge")
	_check(manager.active == first, "manager tracks the active challenge")
	_check(manager.start_challenge(second),
		"manager can switch to another challenge")
	_check(first.state == "IDLE", "previous challenge is cancelled")
	_check(cancelled[0] == 1, "cancelling emits the manager signal")
	_check(manager.active == second, "manager tracks the new challenge")

	second.complete()
	await process_frame
	_check(manager.completed_count == 1,
		"manager counts completed challenges")
	_check(manager.career_score == 80,
		"manager adds the challenge reward to career score")
	_check(manager.active == null, "manager clears the active challenge")

	collectible.collect()
	await process_frame
	_check(manager.collectible_count == 1,
		"manager counts collected shards")
	_check(manager.collectibles.size() == 1,
		"manager knows the shard total")
	checkpoint.activate()
	await process_frame
	_check(manager.checkpoint_count == 1,
		"manager counts activated checkpoints")
	_check(manager.last_checkpoint_name == "Manager Gate",
		"manager remembers the checkpoint name")
	_check(started[0] == 2, "manager reports every challenge start")

	manager.reset_session()
	_check(manager.completed_count == 0 and manager.career_score == 0,
		"manager session can be reset")
	world.queue_free()
	await _wait_physics(2)


func _test_map_scene() -> void:
	var packed := load(MAP_SCENE_PATH) as PackedScene
	_check(packed != null, "skatepark map loads")
	if packed == null:
		return
	var scene := packed.instantiate()
	get_root().add_child(scene)
	await _wait_physics(5)
	await process_frame

	for path in [
		"Geometry/Ground", "Geometry/EntryPlaza", "Geometry/Runway",
		"Geometry/KickerRamp", "Geometry/FunboxDeck", "Geometry/FunboxDown",
		"Geometry/Rail", "Geometry/LeftBank", "Geometry/RightBank",
		"Landmarks/Arch", "Landmarks/Tower",
		"ChallengeTargets/ArchTarget", "ChallengeTargets/RailTarget",
		"ChallengeTargets/FunboxTarget",
		"Challenges/SpotChallenge", "Challenges/TrickChallenge",
		"Collectibles", "Checkpoints",
	]:
		_check(scene.get_node_or_null(path) != null,
			"map contains %s" % path)

	var spot := scene.get_node_or_null(
		"Challenges/SpotChallenge") as SpotChallenge
	var trick := scene.get_node_or_null(
		"Challenges/TrickChallenge") as TrickChallenge
	var manager := scene.get_node_or_null("ChallengeManager") as ChallengeManager
	_check(spot != null and spot.definition != null,
		"spot challenge has a definition")
	_check(trick != null and trick.definition != null,
		"trick challenge has a definition")
	if spot != null:
		_check(spot.definition.validate().is_empty(),
			"spot challenge definition is valid")
		_check(spot.get_target_count() == 3,
			"spot challenge has three reachable targets")
	if trick != null:
		_check(trick.definition.validate().is_empty(),
			"trick challenge definition is valid")
		_check(trick.definition.target_score == 600,
			"trick challenge has its intended score target")
	_check(manager != null, "map contains the challenge manager")
	if manager != null:
		_check(manager.challenges.size() == 2,
			"map manager discovers two challenges")
		_check(manager.collectibles.size() == 6,
			"map manager discovers six shards")
		_check(manager.checkpoints.size() == 2,
			"map manager discovers two checkpoints")

	var collectibles := scene.get_node("Collectibles")
	var checkpoint_root := scene.get_node("Checkpoints")
	_check(collectibles.get_child_count() == 6,
		"map places six collectible nodes")
	_check(checkpoint_root.get_child_count() == 2,
		"map places two checkpoint nodes")
	var spawn := scene.get_node_or_null("SpawnPoint") as Marker3D
	_check(spawn != null and spawn.global_position.z > 30.0,
		"map has a spawn point at the park entrance")
	scene.queue_free()
	await _wait_physics(2)


func _test_world_interactions() -> void:
	var packed := load(MAP_SCENE_PATH) as PackedScene
	if packed == null:
		_check(false, "map loads for interaction test")
		return
	var map := packed.instantiate()
	get_root().add_child(map)
	await _wait_physics(5)
	var player := _spawn_player(map, Vector3(0, 0.082, 34.5))
	await _wait_physics(20)

	var manager := map.get_node("ChallengeManager") as ChallengeManager
	var spot := map.get_node("Challenges/SpotChallenge") as SpotChallenge
	var checkpoint := map.get_node(
		"Checkpoints/EntryCheckpoint") as Checkpoint
	var shard := map.get_node("Collectibles/ShardArch") as Collectible

	player.global_position = Vector3(0, 0.15, 31.5)
	await _wait_physics(8)
	_check(manager.active == spot and spot.state == "ACTIVE",
		"riding into the start ring starts the spot challenge")

	player.global_position = Vector3(0, 0.4, 26.5)
	await _wait_physics(8)
	_check(spot.progress >= 1,
		"riding through the arch target advances the challenge")

	player.global_position = Vector3(0, 0.12, 30)
	await _wait_physics(8)
	_check(checkpoint.is_active,
		"riding through a checkpoint activates it")
	_check(player.get_spawn_transform().origin.distance_to(
		checkpoint.spawn_transform.origin) < 0.01,
		"checkpoint updates the real player spawn transform")

	player.global_position = Vector3(5.5, 0.12, 29)
	await _wait_physics(8)
	_check(shard.is_collected,
		"riding into a shard collects it")
	_check(manager.collectible_count >= 1,
		"manager receives the real collectible event")

	map.queue_free()
	await _wait_physics(2)


func _test_gameplay_scene() -> void:
	var packed := load(STAGE_SCENE_PATH) as PackedScene
	_check(packed != null, "Stage 5 gameplay scene loads")
	if packed == null:
		return
	var scene := packed.instantiate()
	get_root().add_child(scene)
	await _wait_physics(30)
	await process_frame

	var player := scene.get_node_or_null("Player") as SkateboardController
	var camera := scene.get_node_or_null("CinematicCamera") as CinematicCamera
	var hud := scene.get_node_or_null("ChallengeHUD") as ChallengeHUD
	var manager := scene.get_node_or_null(
		"Skatepark/ChallengeManager") as ChallengeManager
	var label := scene.get_node_or_null("DebugUI/DebugLabel") as Label
	_check(player != null, "Stage 5 scene contains the player")
	_check(camera != null and camera.current,
		"Stage 5 scene uses the cinematic camera")
	_check(hud != null, "Stage 5 scene contains the challenge HUD")
	_check(manager != null, "Stage 5 scene contains the challenge manager")
	_check(player != null and player.is_grounded(),
		"player starts on the park surface")
	if player != null and camera != null:
		_check(camera.is_position_in_frustum(
			player.global_position + Vector3.UP * 0.9),
			"cinematic camera frames the player in the park")
	if hud != null:
		var state := hud.get_ui_state()
		_check(bool(state.get("manager", false)),
			"HUD binds to the challenge manager")
		_check("CHALLENGE" in String(state.get("challenge", "")),
			"HUD renders the challenge panel")
		_check("SKY SHARDS" in String(state.get("stats", "")),
			"HUD renders the shard and checkpoint stats")
	_check(label != null and "STAGE 5" in label.text,
		"Stage 5 debug display is present")
	if label != null:
		_check("Challenge" in label.text and "Shards" in label.text,
			"debug display covers challenges and shards")
	scene.queue_free()
	await _wait_physics(2)


func _test_docs() -> void:
	_check(FileAccess.file_exists("res://docs/STAGE5_GUIDE.md"),
		"Stage 5 guide exists")
	_check(FileAccess.file_exists("res://resources/challenges/spot_plaza_run.tres"),
		"spot challenge resource exists")
	_check(FileAccess.file_exists(
		"res://resources/challenges/trick_funbox_line.tres"),
		"trick challenge resource exists")
	_check(int(ProjectSettings.get_setting("application/config/version")
		.split(".")[1]) == 6,
		"project version is 0.6.0")


func _make_world() -> Node3D:
	var world := Node3D.new()
	get_root().add_child(world)
	return world


func _make_target(node_name: String, position: Vector3) -> Area3D:
	var target := Area3D.new()
	target.name = node_name
	target.position = position
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.5
	shape.shape = sphere
	target.add_child(shape)
	return target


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
