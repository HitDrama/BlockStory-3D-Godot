extends RefCounted
## RC11: deterministic background motion. Coordinates use -Z forward.

static func orbit_point(center: Vector3, radii: Vector2, angle: float, yaw: float = 0.0) -> Vector3:
	return center + Basis(Vector3.UP, yaw) * Vector3(cos(angle) * radii.x, 0.0, sin(angle) * radii.y)


static func orbit_direction(radii: Vector2, angle: float, rate: float, yaw: float = 0.0) -> Vector3:
	return (Basis(Vector3.UP, yaw) * Vector3(-sin(angle) * radii.x * rate, 0.0, cos(angle) * radii.y * rate)).normalized()


static func lane_count(requested: int, length: float) -> int:
	# Allow at least 9m centre-to-centre spacing, including loop boundary.
	return clampi(requested, 0, maxi(0, floori(length / 9.0)))


static func lane_offset(index: int, count: int, length: float, shift: float) -> float:
	return fposmod(shift + length * float(index) / float(maxi(1, count)), maxf(length, 0.001))


static func ripple_phase(t: float, offset: float) -> float:
	return fposmod(t * 0.45 + offset, 1.0)
