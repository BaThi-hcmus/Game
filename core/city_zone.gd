class_name CityZone
extends RefCounted

const HALF_SIZE := 20.0


static func contains(p: Vector3, half_size: float = HALF_SIZE) -> bool:
	return absf(p.x) <= half_size and absf(p.z) <= half_size


static func distance_to_edge(p: Vector3, half_size: float = HALF_SIZE) -> float:
	if contains(p, half_size):
		return 0.0
	var dx := maxf(0.0, absf(p.x) - half_size)
	var dz := maxf(0.0, absf(p.z) - half_size)
	return sqrt(dx * dx + dz * dz)


static func clamp_pos(p: Vector3, margin: float = 0.0, half_size: float = HALF_SIZE) -> Vector3:
	var lim := half_size + margin
	return Vector3(clampf(p.x, -lim, lim), p.y, clampf(p.z, -lim, lim))
