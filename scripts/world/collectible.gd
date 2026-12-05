class_name Collectible
extends Area3D

## Collectible Tahap 5: pecahan cahaya low-poly yang berputar dan memantul.
##
## Visual dan collider dibuat dari kode agar scene peta cukup menempatkan
## `Area3D` dengan script ini. Tidak ada aset eksternal dan tidak ada biaya
## physics tambahan selain satu Area3D per collectible.

signal collected(collectible)

@export var display_name := "Sky Shard"
@export var collect_radius := 1.0
@export var bob_height := 0.22
@export var spin_speed := 1.7

var is_collected := false

var _visual: Node3D
var _time := 0.0
var _base_visual_y := 0.0


func _ready() -> void:
	add_to_group("collectible")
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	_build_visual()
	_build_collider()
	body_entered.connect(_on_body_entered)
	_base_visual_y = _visual.position.y
	set_process(true)


func _process(delta: float) -> void:
	if is_collected or _visual == null:
		return
	_time += delta
	_visual.rotation.y += spin_speed * delta
	_visual.position.y = _base_visual_y \
		+ sin(_time * 2.4) * bob_height


func collect() -> bool:
	if is_collected:
		return false
	is_collected = true
	visible = false
	set_process(false)
	collected.emit(self)
	return true


func reset_collectible() -> void:
	is_collected = false
	set_deferred("monitoring", true)
	visible = true
	set_process(true)


func get_telemetry() -> Dictionary:
	return {
		"id": name,
		"display_name": display_name,
		"collected": is_collected,
		"position": global_position,
	}


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(SkateboardController.GROUP_NAME):
		if collect():
			set_deferred("monitoring", false)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	var shard := MeshInstance3D.new()
	shard.name = "Shard"
	var prism := PrismMesh.new()
	prism.size = Vector3(0.42, 0.72, 0.42)
	shard.mesh = prism
	shard.material_override = _make_glow_material()
	_visual.add_child(shard)

	var ring := MeshInstance3D.new()
	ring.name = "GlowRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.32
	torus.outer_radius = 0.42
	torus.rings = 16
	torus.ring_segments = 8
	ring.mesh = torus
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.material_override = _make_ring_material()
	_visual.add_child(ring)


func _build_collider() -> void:
	var collider := CollisionShape3D.new()
	collider.name = "CollectShape"
	var sphere := SphereShape3D.new()
	sphere.radius = collect_radius
	collider.shape = sphere
	add_child(collider)


func _make_glow_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.58, 0.96, 0.82, 1.0)
	material.roughness = 0.35
	material.emission_enabled = true
	material.emission = Color(0.30, 0.92, 0.72, 1.0)
	material.emission_energy_multiplier = 1.6
	return material


func _make_ring_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.92, 0.98, 0.80, 1.0)
	material.emission_enabled = true
	material.emission = Color(0.75, 0.95, 0.45, 1.0)
	material.emission_energy_multiplier = 1.2
	return material
