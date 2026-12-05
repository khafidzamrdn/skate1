class_name Checkpoint
extends Area3D

## Checkpoint Tahap 5.
##
## Saat pemain menyentuh checkpoint, transform spawn pada
## `SkateboardController` diperbarui. Tombol reset (`R`) kemudian mengembalikan
## pemain ke checkpoint terakhir. Recovery otomatis setelah ragdoll tetap
## memakai alur Tahap 4; alur respawn penuh disempurnakan pada Tahap 8.

signal activated(checkpoint)

@export var display_name := "Checkpoint"
@export var spawn_offset := Vector3(0, 0.09, 0)
@export var one_shot := true

var is_active := false
var spawn_transform := Transform3D.IDENTITY

var _visual: Node3D
var _flag_material: StandardMaterial3D
var _base_material: StandardMaterial3D


func _ready() -> void:
	add_to_group("checkpoint")
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	_build_visual()
	_build_collider()
	spawn_transform = global_transform
	spawn_transform.origin += spawn_offset
	body_entered.connect(_on_body_entered)


func activate(player: Node3D = null) -> bool:
	if one_shot and is_active:
		return false
	is_active = true
	spawn_transform = global_transform
	spawn_transform.origin += spawn_offset
	if player != null and player.has_method("set_spawn_transform"):
		player.set_spawn_transform(spawn_transform)
	if _flag_material != null:
		_flag_material.albedo_color = Color(0.52, 0.95, 0.62, 1.0)
	if _base_material != null:
		_base_material.emission = Color(0.35, 0.95, 0.55, 1.0)
		_base_material.emission_energy_multiplier = 1.4
	activated.emit(self)
	return true


func get_telemetry() -> Dictionary:
	return {
		"id": name,
		"display_name": display_name,
		"active": is_active,
		"spawn": spawn_transform.origin,
	}


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(SkateboardController.GROUP_NAME):
		activate(body)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	var base := MeshInstance3D.new()
	base.name = "BaseRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.78
	torus.rings = 20
	torus.ring_segments = 8
	base.mesh = torus
	base.material_override = _make_base_material()
	_visual.add_child(base)

	var pole := MeshInstance3D.new()
	pole.name = "Pole"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.05
	cylinder.bottom_radius = 0.07
	cylinder.height = 1.7
	cylinder.radial_segments = 8
	pole.mesh = cylinder
	pole.position = Vector3(0, 0.85, 0)
	pole.material_override = _make_metal_material()
	_visual.add_child(pole)

	var flag := MeshInstance3D.new()
	flag.name = "Flag"
	var box := BoxMesh.new()
	box.size = Vector3(0.72, 0.42, 0.05)
	flag.mesh = box
	flag.position = Vector3(0.38, 1.48, 0)
	flag.material_override = _make_flag_material()
	_visual.add_child(flag)


func _build_collider() -> void:
	var collider := CollisionShape3D.new()
	collider.name = "ActivationShape"
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.0, 1.8)
	collider.shape = box
	collider.position = Vector3(0, 1.0, 0)
	add_child(collider)


func _make_base_material() -> StandardMaterial3D:
	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = Color(0.78, 0.82, 0.86, 1.0)
	_base_material.emission_enabled = true
	_base_material.emission = Color(0.55, 0.65, 0.80, 1.0)
	_base_material.emission_energy_multiplier = 0.7
	return _base_material


func _make_metal_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.42, 0.46, 0.50, 1.0)
	material.metallic = 0.4
	material.roughness = 0.6
	return material


func _make_flag_material() -> StandardMaterial3D:
	_flag_material = StandardMaterial3D.new()
	_flag_material.albedo_color = Color(0.94, 0.72, 0.32, 1.0)
	_flag_material.roughness = 0.8
	return _flag_material
