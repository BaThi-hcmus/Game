class_name DayNight
extends RefCounted

const CYCLE_SECONDS := 600.0

var t: float = 0.35


func advance(delta: float) -> void:
	t = fposmod(t + delta / CYCLE_SECONDS, 1.0)


static func sun_elevation_deg(time_t: float) -> float:
	return 90.0 * sin(TAU * (time_t - 0.25))


static func light_energy(time_t: float) -> float:
	var elev_rad := deg_to_rad(sun_elevation_deg(time_t))
	return 0.15 + 1.05 * maxf(0.0, sin(elev_rad))


static func night_factor(time_t: float) -> float:
	var elev := sun_elevation_deg(time_t)
	if elev <= -6.0:
		return 1.0
	if elev >= 6.0:
		return 0.0
	return (6.0 - elev) / 12.0
