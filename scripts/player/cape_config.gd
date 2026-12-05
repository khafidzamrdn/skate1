class_name CapeConfig
extends Resource

## Parameter simulasi mantel Tahap 3.
##
## Semua nilai dapat diubah dari resource .tres. Simulasi memakai spring
## sederhana pada tiga bone mantel, bukan cloth physics.

@export_group("Spring")
@export var stiffness := 24.0
@export var damping := 5.2
@export var movement_response := 0.032
@export var acceleration_response := 0.0045
@export var max_movement_angle_degrees := 32.0

@export_group("Wind")
@export var wind_influence := 0.2
@export var wind_direction := Vector3(0.65, 0.0, 0.35)
@export var wind_gust_amount := 0.35

@export_group("Air")
@export var air_response := 0.16
@export var landing_impulse := 0.08

@export_group("Bone Response")
@export_range(0.0, 1.0, 0.01) var root_response := 0.2
@export_range(0.0, 1.0, 0.01) var mid_response := 0.35
@export_range(0.0, 1.0, 0.01) var end_response := 0.45

@export_group("LOD")
@export var lod_start_distance := 22.0
@export var lod_end_distance := 38.0


func get_max_movement_angle() -> float:
	return deg_to_rad(max_movement_angle_degrees)
