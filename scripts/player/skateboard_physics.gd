class_name SkateboardPhysics
extends RefCounted

## Perhitungan fisika murni tanpa akses node. Controller memakai fungsi-fungsi
## ini agar mudah diuji dan di-tune.


static func approach(current: float, target: float, rate: float, delta: float) -> float:
	return move_toward(current, target, maxf(rate, 0.0) * delta)


static func apply_coast(speed: float, config: SkateboardConfig, delta: float) -> float:
	var next := move_toward(speed, 0.0, config.coast_friction * delta)
	next = maxf(0.0, next - config.air_drag * speed * speed * delta)
	return next


static func apply_brake(speed: float, config: SkateboardConfig, delta: float) -> float:
	return move_toward(speed, 0.0, config.brake_deceleration * delta)


static func steering_rate(speed: float, config: SkateboardConfig) -> float:
	var ratio := clampf(speed / maxf(config.max_push_speed, 0.001), 0.0, 1.0)
	return lerpf(config.steer_rate_low_speed, config.steer_rate_high_speed, ratio)


static func project_heading(heading: Vector3, normal: Vector3) -> Vector3:
	if normal.length_squared() < 0.0001:
		return heading
	var projected := heading - normal.normalized() * heading.dot(normal.normalized())
	if projected.length_squared() < 0.0001:
		return Vector3.ZERO
	return projected.normalized()


static func rotate_heading(heading: Vector3, normal: Vector3, angle: float) -> Vector3:
	if heading.length_squared() < 0.0001 or normal.length_squared() < 0.0001:
		return heading
	return heading.rotated(normal.normalized(), angle).normalized()


static func slope_acceleration(heading: Vector3, normal: Vector3,
		config: SkateboardConfig) -> float:
	var gravity_vector := Vector3.DOWN * config.gravity
	var n := normal.normalized()
	var tangent_gravity := gravity_vector - n * gravity_vector.dot(n)
	return tangent_gravity.dot(heading) * config.slope_gravity_scale


static func push_target(speed: float, config: SkateboardConfig) -> float:
	return minf(speed + config.push_speed, config.max_push_speed)


static func clamp_speed(speed: float, config: SkateboardConfig) -> float:
	return clampf(speed, 0.0, config.max_roll_speed)
