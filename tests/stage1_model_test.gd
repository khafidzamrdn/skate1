extends SceneTree

## Test struktural dan geometri Tahap 1.
## Jalankan:
##   godot --headless --path . --script res://tests/stage1_model_test.gd
##
## Test ini tidak menilai kualitas visual. Pemeriksaan tampilan tetap dilakukan
## dengan membuka scene uji di Godot Editor.

const CHARACTER_PATH := "res://scenes/characters/player_character.tscn"
const BOARD_PATH := "res://scenes/skateboard/skateboard.tscn"
const TEST_SCENE_PATH := "res://scenes/tests/character_board_test.tscn"

const BODY_MATERIAL_PATH := "res://assets/characters/materials/M_BodyBlack.tres"
const MANTLE_MATERIAL_PATH := "res://assets/characters/materials/M_MantleBeige.tres"
const DECK_MATERIAL_PATH := "res://assets/skateboard/materials/M_DeckWood.tres"
const GRIP_MATERIAL_PATH := "res://assets/skateboard/materials/M_GripTape.tres"
const TRUCK_MATERIAL_PATH := "res://assets/skateboard/materials/M_TruckMetal.tres"
const WHEEL_MATERIAL_PATH := "res://assets/skateboard/materials/M_Wheel.tres"

const EXPECTED_JOINTS := [
	"Hips", "Spine", "Chest", "Neck", "Head",
	"Shoulder.L", "UpperArm.L", "LowerArm.L", "Hand.L",
	"Shoulder.R", "UpperArm.R", "LowerArm.R", "Hand.R",
	"Thigh.L", "Shin.L", "Foot.L",
	"Thigh.R", "Shin.R", "Foot.R",
]

const EXPECTED_MANTLE_BONES := ["MantleRoot", "MantleMid", "MantleEnd"]
const EXPECTED_BOARD_PARTS := ["Deck", "GripTape", "Nose", "Tail"]
const EXPECTED_TRUCKS := ["TruckFront", "TruckBack"]
const EXPECTED_WHEELS := ["WheelFL", "WheelFR", "WheelBL", "WheelBR"]

const CHARACTER_TRIANGLE_BUDGET := 4000
const BOARD_TRIANGLE_BUDGET := 3000
const SCENE_TRIANGLE_BUDGET := 8000

var _checks := 0
var _failures := 0


func _initialize() -> void:
	# Tunggu satu frame agar node yang di-instance benar-benar masuk SceneTree.
	process_frame.connect(_run_tests, CONNECT_ONE_SHOT)


func _run_tests() -> void:
	print("Project Skate — Stage 1 model test")

	_test_materials()

	var character := _load_and_add(CHARACTER_PATH, "player_character")
	if character != null:
		_test_character(character)

	var board := _load_and_add(BOARD_PATH, "skateboard")
	if board != null:
		_test_board(board)

	var test_scene := _load_and_add(TEST_SCENE_PATH, "character_board_test")
	if test_scene != null:
		_test_composition(test_scene)

	_check(FileAccess.file_exists("res://docs/STAGE1_MODEL_GUIDE.md"),
		"Stage 1 model guide exists")

	if character != null:
		character.free()
	if board != null:
		board.free()
	if test_scene != null:
		test_scene.free()

	var status := "PASSED" if _failures == 0 else "FAILED"
	print("STAGE 1 MODEL TEST %s: %d checks, %d failures" % [status, _checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_materials() -> void:
	var body := load(BODY_MATERIAL_PATH) as StandardMaterial3D
	_check(body != null, "body material loads")
	if body != null:
		var color := body.albedo_color
		_check(maxf(color.r, maxf(color.g, color.b)) < 0.1,
			"body material is black")

	var mantle := load(MANTLE_MATERIAL_PATH) as StandardMaterial3D
	_check(mantle != null, "mantle material loads")
	if mantle != null:
		var color := mantle.albedo_color
		_check(color.r > 0.5 and color.g > 0.4 and color.b < 0.6,
			"mantle material is beige/tan")

	var deck := load(DECK_MATERIAL_PATH) as StandardMaterial3D
	_check(deck != null, "deck material loads")

	var grip := load(GRIP_MATERIAL_PATH) as StandardMaterial3D
	_check(grip != null, "grip material loads")

	var truck := load(TRUCK_MATERIAL_PATH) as StandardMaterial3D
	_check(truck != null, "truck material loads")
	if truck != null:
		_check(truck.metallic > 0.5, "truck material is metallic")

	var wheel := load(WHEEL_MATERIAL_PATH) as StandardMaterial3D
	_check(wheel != null, "wheel material loads")


func _test_character(character: Node) -> void:
	_check(character.name == "PlayerCharacter", "character root is PlayerCharacter")

	var rig := character.get_node_or_null("Rig")
	_check(rig != null and rig.has_method("get_joint"),
		"character has CharacterRig at Rig")
	if rig == null or not rig.has_method("get_joint"):
		return

	var errors: PackedStringArray = rig.validate()
	_check(errors.is_empty(), "character rig validates")
	if not errors.is_empty():
		for error in errors:
			print("    rig: %s" % error)

	for joint_name in EXPECTED_JOINTS:
		_check(rig.get_joint(StringName(joint_name)) != null,
			"joint %s exists" % joint_name)

	for bone_name in EXPECTED_MANTLE_BONES:
		_check(rig.get_mantle_bone(StringName(bone_name)) != null,
			"mantle bone %s exists" % bone_name)

	var mantle := character.get_node_or_null("Rig/Hips/Spine/Chest/Mantle")
	_check(mantle != null, "mantle is a separate subtree")
	_check(rig.get_mantle_node() == mantle, "rig exposes mantle subtree")

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(character, meshes)
	_check(meshes.size() >= 12, "character has enough mesh parts")

	var body_count := 0
	var mantle_count := 0
	var head_mesh := character.get_node_or_null(
		"Rig/Hips/Spine/Chest/Neck/Head/HeadMesh") as MeshInstance3D
	for mesh in meshes:
		var material := _material_of(mesh)
		var in_mantle := _is_descendant_of(mesh, mantle)
		if in_mantle:
			mantle_count += 1
			_check(material != null and material.resource_path == MANTLE_MATERIAL_PATH,
				"mantle mesh uses mantle material")
			if material != null:
				var color := material.albedo_color
				_check(color.r > 0.5 and color.g > 0.4 and color.b < 0.6,
					"mantle mesh color is tan")
		else:
			body_count += 1
			_check(material != null and material.resource_path == BODY_MATERIAL_PATH,
				"body mesh uses body material")
			if material != null:
				var color := material.albedo_color
				_check(maxf(color.r, maxf(color.g, color.b)) < 0.1,
					"body mesh color is black")

	_check(body_count >= 10, "body has at least 10 mesh parts")
	_check(mantle_count >= 3, "mantle has at least 3 separate mesh parts")
	_check(head_mesh != null and head_mesh.mesh is SphereMesh,
		"head is a plain sphere")
	if head_mesh != null:
		_check(head_mesh.get_child_count() == 0,
			"head has no face detail nodes")

	_check(not _has_face_node(character), "character has no face nodes")

	var bounds := _union_aabb(meshes)
	_check(absf(bounds.position.y) < 0.003, "character root is at the feet")
	_check(bounds.size.y > 1.5 and bounds.size.y < 1.9,
		"character height is within humanoid range")

	var triangles := _total_triangles(character)
	_check(triangles > 0 and triangles <= CHARACTER_TRIANGLE_BUDGET,
		"character triangles %d <= %d" % [triangles, CHARACTER_TRIANGLE_BUDGET])

	_check_no_physics(character, "character")


func _test_board(board: Node) -> void:
	_check(board.name == "Skateboard", "board root is Skateboard")
	_check(board.has_method("get_part"), "board has SkateboardRig")
	if not board.has_method("get_part"):
		return

	var errors: PackedStringArray = board.validate()
	_check(errors.is_empty(), "board rig validates")
	if not errors.is_empty():
		for error in errors:
			print("    board: %s" % error)

	for part_name in EXPECTED_BOARD_PARTS:
		var part := board.get_part(StringName(part_name)) as MeshInstance3D
		_check(part != null and part.mesh != null, "board part %s has mesh" % part_name)

	for truck_name in EXPECTED_TRUCKS:
		_check(board.get_truck(StringName(truck_name)) != null,
			"truck %s exists" % truck_name)

	for wheel_name in EXPECTED_WHEELS:
		var wheel := board.get_wheel(StringName(wheel_name)) as MeshInstance3D
		_check(wheel != null and wheel.mesh != null,
			"wheel %s has mesh" % wheel_name)

	_check(board.get_wheels().size() == 4, "board has exactly four wheels")

	var inverse: Transform3D = board.global_transform.affine_inverse()
	var wheel_checks := {
		"WheelFL": Vector2(-1, -1),
		"WheelFR": Vector2(1, -1),
		"WheelBL": Vector2(-1, 1),
		"WheelBR": Vector2(1, 1),
	}
	for wheel_name in wheel_checks:
		var wheel := board.get_wheel(StringName(wheel_name)) as MeshInstance3D
		if wheel == null:
			continue
		var local_position: Vector3 = inverse * wheel.global_transform.origin
		var expected: Vector2 = wheel_checks[wheel_name]
		_check(absf(absf(local_position.x) - 0.105) < 0.004,
			"%s x position is symmetric" % wheel_name)
		_check(absf(absf(local_position.z) - 0.225) < 0.004,
			"%s z position is symmetric" % wheel_name)
		_check(signf(local_position.x) == expected.x,
			"%s is on the expected side (x)" % wheel_name)
		_check(signf(local_position.z) == expected.y,
			"%s is on the expected side (z)" % wheel_name)

	_check(_approx(board.get_wheel_contact_y(), -0.082, 0.004),
		"wheel contact plane is y=-0.082")
	_check(_approx(board.get_ride_surface_y(), 0.008, 0.004),
		"ride surface is y=0.008")
	_check(_approx(board.get_ground_offset(), 0.082, 0.004),
		"board ground offset is 0.082")
	_check(_approx(board.get_character_mount_offset(), 0.09, 0.004),
		"character mount offset is 0.090")

	var nose := board.get_node_or_null("Nose")
	var tail := board.get_node_or_null("Tail")
	_check(nose != null and nose.position.z < 0, "nose is on -Z")
	_check(tail != null and tail.position.z > 0, "tail is on +Z")
	if nose != null:
		_check(absf(nose.rotation.x) > 0.1, "nose is kicked up")
	if tail != null:
		_check(absf(tail.rotation.x) > 0.1, "tail is kicked up")

	var deck: MeshInstance3D = board.get_part(&"Deck")
	var grip: MeshInstance3D = board.get_part(&"GripTape")
	var truck_mesh := board.get_node_or_null("TruckFront/Hanger") as MeshInstance3D
	var wheel_mesh: MeshInstance3D = board.get_wheel(&"WheelFL")
	_check(_material_path(deck) == DECK_MATERIAL_PATH, "deck material is correct")
	_check(_material_path(grip) == GRIP_MATERIAL_PATH, "grip material is correct")
	_check(_material_path(truck_mesh) == TRUCK_MATERIAL_PATH,
		"truck material is correct")
	_check(_material_path(wheel_mesh) == WHEEL_MATERIAL_PATH,
		"wheel material is correct")

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(board, meshes)
	var bounds := _union_aabb(meshes)
	_check(bounds.size.z > bounds.size.x, "board is longer than it is wide")
	_check(bounds.size.z > 0.7 and bounds.size.z < 1.0,
		"board length is within skateboard range")
	_check(bounds.size.x > 0.2 and bounds.size.x < 0.3,
		"board width is within skateboard range")

	var triangles := _total_triangles(board)
	_check(triangles > 0 and triangles <= BOARD_TRIANGLE_BUDGET,
		"board triangles %d <= %d" % [triangles, BOARD_TRIANGLE_BUDGET])

	_check_no_physics(board, "board")


func _test_composition(test_scene: Node) -> void:
	_check(test_scene.name == "CharacterBoardTest",
		"test scene root is CharacterBoardTest")
	_check(test_scene.get_node_or_null("WorldEnvironment") != null,
		"test scene has WorldEnvironment")
	_check(test_scene.get_node_or_null("Sun") != null, "test scene has Sun")
	_check(test_scene.get_node_or_null("Ground") != null, "test scene has Ground")

	var camera := test_scene.get_node_or_null("Camera3D") as Camera3D
	_check(camera != null and camera.current, "test scene has active camera")

	var board := test_scene.get_node_or_null("Skateboard")
	var character := test_scene.get_node_or_null("PlayerCharacter")
	_check(board != null, "test scene contains Skateboard")
	_check(character != null, "test scene contains PlayerCharacter")
	if board == null or character == null:
		return
	_check(board.has_method("get_ride_surface_y"), "test board has rig API")
	_check(character.get_node_or_null("Rig") != null, "test character has rig")
	if not board.has_method("get_ride_surface_y"):
		return

	_check(_approx(board.global_position.y, 0.082, 0.003),
		"board is placed on the ground")
	_check(_approx(character.global_position.y, 0.09, 0.003),
		"character is placed at the ride surface")
	_check(absf(character.rotation.y + PI / 2.0) < 0.01,
		"character uses the sideways riding stance")

	var ride_surface: float = board.get_ride_surface_y() + board.global_position.y
	var deck := board.get_part(&"Deck") as MeshInstance3D
	var deck_bounds := _world_aabb(deck)

	var left_shoe := character.get_node_or_null(
		"Rig/Hips/Thigh.L/Shin.L/Foot.L/ShoeMesh.L") as MeshInstance3D
	var right_shoe := character.get_node_or_null(
		"Rig/Hips/Thigh.R/Shin.R/Foot.R/ShoeMesh.R") as MeshInstance3D
	_check(left_shoe != null, "left shoe exists")
	_check(right_shoe != null, "right shoe exists")
	if left_shoe == null or right_shoe == null:
		return

	var left_bounds := _world_aabb(left_shoe)
	var right_bounds := _world_aabb(right_shoe)

	_check(_approx(left_bounds.position.y, ride_surface, 0.003),
		"left shoe stands on the ride surface")
	_check(_approx(right_bounds.position.y, ride_surface, 0.003),
		"right shoe stands on the ride surface")
	_check(_within_xz(left_bounds, deck_bounds, 0.005),
		"left shoe is over the deck")
	_check(_within_xz(right_bounds, deck_bounds, 0.005),
		"right shoe is over the deck")

	var left_center := left_bounds.get_center()
	var right_center := right_bounds.get_center()
	var stance := Vector2(left_center.x - right_center.x,
		left_center.z - right_center.z).length()
	_check(stance > 0.15 and stance < 0.35,
		"stance width is balanced (%.3f m)" % stance)

	var midpoint := Vector2((left_center.x + right_center.x) * 0.5,
		(left_center.z + right_center.z) * 0.5)
	var board_center := Vector2(board.global_position.x, board.global_position.z)
	_check(midpoint.distance_to(board_center) < 0.05,
		"character balance is centered on the board")

	var character_meshes: Array[MeshInstance3D] = []
	_collect_meshes(character, character_meshes)
	var character_bounds := _union_aabb(character_meshes)
	_check(character_bounds.position.y >= ride_surface - 0.003,
		"character body does not penetrate the deck")
	_check(character_bounds.size.y > 1.5 and character_bounds.size.y < 1.9,
		"character height is within humanoid range in scene")

	var board_meshes: Array[MeshInstance3D] = []
	_collect_meshes(board, board_meshes)
	var board_bounds := _union_aabb(board_meshes)
	_check(camera.is_position_in_frustum(character_bounds.get_center()),
		"camera frames the character")
	_check(camera.is_position_in_frustum(board_bounds.get_center()),
		"camera frames the board")

	var mantle := character.get_node_or_null("Rig/Hips/Spine/Chest/Mantle")
	var mantle_meshes: Array[MeshInstance3D] = []
	if mantle != null:
		_collect_meshes(mantle, mantle_meshes)
	_check(mantle_meshes.size() >= 3, "mantle meshes are present in scene")
	var mantle_bounds := _union_aabb(mantle_meshes)
	_check(mantle_bounds.position.y > ride_surface + 0.2,
		"mantle does not cover the whole board")
	_check(left_bounds.end.y < mantle_bounds.position.y,
		"left shoe remains visible below the mantle")
	_check(right_bounds.end.y < mantle_bounds.position.y,
		"right shoe remains visible below the mantle")

	for truck_name in EXPECTED_TRUCKS:
		var truck: Node3D = board.get_truck(StringName(truck_name))
		_check(truck != null, "%s exists in scene" % truck_name)
		if truck == null:
			continue
		var truck_meshes: Array[MeshInstance3D] = []
		_collect_meshes(truck, truck_meshes)
		for truck_mesh in truck_meshes:
			var truck_bounds := _world_aabb(truck_mesh)
			_check(not _overlap_xz(left_bounds, truck_bounds)
				and not _overlap_xz(right_bounds, truck_bounds),
				"feet do not intersect %s" % truck_name)

	for wheel_name in EXPECTED_WHEELS:
		var wheel := board.get_wheel(StringName(wheel_name)) as MeshInstance3D
		_check(wheel != null, "%s exists in scene" % wheel_name)
		if wheel == null:
			continue
		var wheel_bounds := _world_aabb(wheel)
		_check(_approx(wheel_bounds.position.y, 0.0, 0.003),
			"%s touches the ground" % wheel_name)
		_check(not _overlap_xz(left_bounds, wheel_bounds)
			and not _overlap_xz(right_bounds, wheel_bounds),
			"feet do not intersect %s" % wheel_name)

	var triangles := _total_triangles(test_scene)
	_check(triangles > 0 and triangles <= SCENE_TRIANGLE_BUDGET,
		"test scene triangles %d <= %d" % [triangles, SCENE_TRIANGLE_BUDGET])

	_check_no_physics(test_scene, "test scene")


func _load_and_add(path: String, label: String) -> Node:
	var packed := load(path) as PackedScene
	_check(packed != null, "%s scene loads" % label)
	if packed == null:
		return null
	var instance := packed.instantiate()
	_check(instance != null, "%s instantiates" % label)
	if instance == null:
		return null
	get_root().add_child(instance)
	return instance


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)


func _is_descendant_of(node: Node, ancestor: Node) -> bool:
	if ancestor == null:
		return false
	var current := node.get_parent()
	while current != null:
		if current == ancestor:
			return true
		current = current.get_parent()
	return false


func _has_face_node(node: Node) -> bool:
	var name := node.name.to_lower()
	if "eye" in name or "mouth" in name or "nose" in name or "face" in name:
		return true
	for child in node.get_children():
		if _has_face_node(child):
			return true
	return false


func _material_of(mesh: MeshInstance3D) -> StandardMaterial3D:
	if mesh == null:
		return null
	if mesh.material_override is StandardMaterial3D:
		return mesh.material_override as StandardMaterial3D
	return mesh.get_active_material(0) as StandardMaterial3D


func _material_path(mesh: MeshInstance3D) -> String:
	var material := _material_of(mesh)
	return material.resource_path if material != null else ""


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


func _union_aabb(meshes: Array[MeshInstance3D]) -> AABB:
	var result := AABB()
	var has_aabb := false
	for mesh in meshes:
		var bounds := _world_aabb(mesh)
		if has_aabb:
			result = result.merge(bounds)
		else:
			result = bounds
			has_aabb = true
	return result


func _within_xz(inner: AABB, outer: AABB, tolerance: float) -> bool:
	return inner.position.x >= outer.position.x - tolerance \
		and inner.end.x <= outer.end.x + tolerance \
		and inner.position.z >= outer.position.z - tolerance \
		and inner.end.z <= outer.end.z + tolerance


func _overlap_xz(a: AABB, b: AABB) -> bool:
	return a.position.x < b.end.x and a.end.x > b.position.x \
		and a.position.z < b.end.z and a.end.z > b.position.z


func _total_triangles(node: Node) -> int:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(node, meshes)
	var total := 0
	for mesh_instance in meshes:
		if mesh_instance.mesh == null:
			continue
		var mesh := mesh_instance.mesh
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var indices = arrays[Mesh.ARRAY_INDEX]
			if indices is PackedInt32Array and indices.size() > 0:
				total += int(indices.size() / 3.0)
			else:
				var vertices = arrays[Mesh.ARRAY_VERTEX]
				if vertices is PackedVector3Array:
					total += int(vertices.size() / 3.0)
	return total


func _find_physics_body(node: Node) -> Node:
	if node is PhysicsBody3D:
		return node
	for child in node.get_children():
		var found := _find_physics_body(child)
		if found != null:
			return found
	return null


func _check_no_physics(node: Node, label: String) -> void:
	var body := _find_physics_body(node)
	_check(body == null, "%s has no physics body" % label)
	if body != null:
		print("    physics node: %s" % body.get_path())


func _approx(value: float, expected: float, tolerance: float) -> bool:
	return absf(value - expected) <= tolerance


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % label)
	else:
		_failures += 1
		print("  FAIL  %s" % label)
