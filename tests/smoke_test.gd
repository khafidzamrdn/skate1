extends SceneTree

## Smoke test Tahap 0.
## Memastikan konfigurasi inti, scene boot, dan struktur dokumentasi dasar ada.
## Jalankan: godot --headless --path . --script res://tests/smoke_test.gd

const MAIN_SCENE_PATH := "res://scenes/core/main.tscn"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	print("Project Skate — Stage 0 smoke test")

	_check(ProjectSettings.get_setting("application/config/name") == "Project Skate",
		"application name is Project Skate")
	_check(ProjectSettings.get_setting("application/run/main_scene") == MAIN_SCENE_PATH,
		"main scene points to scenes/core/main.tscn")
	_check(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "mobile",
		"mobile renderer is enabled")
	_check(int(ProjectSettings.get_setting("display/window/handheld/orientation")) == 0,
		"landscape orientation is set")
	_check(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")) == 60,
		"physics runs at 60 Hz")

	var packed := load(MAIN_SCENE_PATH)
	_check(packed is PackedScene, "main scene loads as PackedScene")

	var instance: Node = null
	if packed is PackedScene:
		instance = packed.instantiate()
		_check(instance is Node3D, "main scene root is Node3D")
		if instance is Node3D:
			var camera := instance.get_node_or_null("Camera3D") as Camera3D
			_check(camera != null and camera.current, "active Camera3D exists")
			_check(instance.get_node_or_null("WorldEnvironment") != null,
				"WorldEnvironment exists")

	_check(FileAccess.file_exists("res://PROJECT_PLAN.md"), "PROJECT_PLAN.md exists")
	_check(FileAccess.file_exists("res://README.md"), "README.md exists")
	_check(FileAccess.file_exists("res://.gitignore"), ".gitignore exists")
	_check(FileAccess.file_exists("res://docs/PROJECT_STRUCTURE.md"),
		"docs/PROJECT_STRUCTURE.md exists")

	var audio_dir := DirAccess.open("res://audio")
	_check(audio_dir != null, "audio directory exists")
	if audio_dir != null:
		_check(audio_dir.dir_exists("music") and audio_dir.dir_exists("sfx")
			and audio_dir.dir_exists("ambience"), "audio subdirectories exist")

	if instance != null:
		instance.free()

	var status := "PASSED" if _failures == 0 else "FAILED"
	print("SMOKE TEST %s: %d checks, %d failures" % [status, _checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % label)
	else:
		_failures += 1
		print("  FAIL  %s" % label)
