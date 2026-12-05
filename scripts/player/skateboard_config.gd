class_name SkateboardConfig
extends Resource

## Parameter fisika skateboard. Semua nilai dapat diubah dari resource .tres
## tanpa menyentuh kode controller.

@export_group("Speed")
@export var max_push_speed := 10.0
@export var max_roll_speed := 18.0
@export var coast_friction := 0.35
@export var air_drag := 0.002
@export var stop_threshold := 0.05

@export_group("Push")
@export var push_speed := 2.0
@export var push_acceleration := 16.0
@export var push_duration := 0.25
@export var push_cooldown := 0.55

@export_group("Brake")
@export var brake_deceleration := 7.0

@export_group("Steering")
@export var steer_rate_low_speed := 2.2
@export var steer_rate_high_speed := 0.9
@export var steer_response := 10.0
@export var carve_drag := 0.8
@export var max_lean_angle_degrees := 18.0

@export_group("Ground")
@export var gravity := 9.8
@export var slope_gravity_scale := 1.0
@export var floor_snap_length := 0.2
@export var floor_max_angle_degrees := 50.0
@export var surface_friction_default := 1.0

@export_group("Air")
@export var air_steer_factor := 0.15
@export var landing_speed_retention := 0.97

@export_group("Visual")
@export var align_speed := 8.0
@export var lean_response := 6.0


func get_max_lean_angle() -> float:
	return deg_to_rad(max_lean_angle_degrees)


func get_floor_max_angle() -> float:
	return deg_to_rad(floor_max_angle_degrees)
