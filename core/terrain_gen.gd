class_name TerrainGen
extends RefCounted

enum Surface { GRASS, ROCK, DIRT, SAND, WATER }

var _noise: FastNoiseLite
var _cfg: Dictionary
var _owned_plots: Dictionary = {}


func set_owned_plots(plots: Dictionary) -> void:
	_owned_plots = plots.duplicate()


func _distance_to_city(x: float, z: float) -> float:
	if _owned_plots.is_empty():
		return CityZone.distance_to_edge(Vector3(x, 0.0, z))
	var best := INF
	for pv in _owned_plots.keys():
		var plot: Vector2i = pv
		var min_x := -20.0 + float(plot.x) * 20.0
		var max_x := min_x + 20.0
		var min_z := -20.0 + float(plot.y) * 20.0
		var max_z := min_z + 20.0
		var dx := 0.0
		if x < min_x: dx = min_x - x
		elif x > max_x: dx = x - max_x
		var dz := 0.0
		if z < min_z: dz = min_z - z
		elif z > max_z: dz = z - max_z
		if dx == 0.0 and dz == 0.0:
			return 0.0
		var d := sqrt(dx * dx + dz * dz)
		if d < best:
			best = d
	return best


func raw_is_water_at(x: float, z: float) -> bool:
	var rz := -30.0 + 12.0 * sin(x * 0.03)
	if absf(z - rz) < 5.2 and CityZone.distance_to_edge(Vector3(x, 0.0, z)) > 4.0:
		return true
	for lake in _cfg.get("lakes", []):
		var lc: Array = lake["center"]
		var r: float = lake["radius"]
		if Vector2(x - float(lc[0]), z - float(lc[1])).length() < r + 1.0:
			return true
	return false


func _init(cfg: Dictionary = {}, seed_val: int = 20261223) -> void:
	_cfg = cfg
	_noise = FastNoiseLite.new()
	_noise.seed = seed_val
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.fractal_octaves = 4
	_noise.frequency = 0.015


func height_at(x: float, z: float) -> float:
	var dist_city := _distance_to_city(x, z)
	if dist_city <= 0.001:
		return 0.0
	var city_blend := smoothstep(0.0, 24.0, dist_city)
	var h := _noise.get_noise_2d(x, z) * 6.0 * city_blend

	# Boss lair plateau
	var boss_c: Array = _cfg.get("camps", {}).get("boss_lair", {}).get("center", [0, -120])
	var db := Vector2(x - float(boss_c[0]), z - float(boss_c[1])).length()
	if db <= 16.0:
		return 3.0
	elif db < 30.0:
		var t := smoothstep(30.0, 16.0, db)
		h = lerpf(h, 3.0, t)

	# Normal camps flatten (always above water)
	for cname in ["camp_1", "camp_2", "camp_3"]:
		var cc: Array = _cfg.get("camps", {}).get(cname, {}).get("center", [0, -48])
		var dc := Vector2(x - float(cc[0]), z - float(cc[1])).length()
		if dc <= 12.0:
			var ch := _noise.get_noise_2d(float(cc[0]), float(cc[1])) * 6.0 * smoothstep(0.0, 24.0, CityZone.distance_to_edge(Vector3(float(cc[0]), 0, float(cc[1]))))
			return maxf(0.5, ch)

	# Keep dry land >= 0.0 so noise valleys never flood under the water plane
	h = maxf(0.0, h)

	# Winding river (keep river channel intact outside core 40x40 city)
	var rz := -30.0 + 12.0 * sin(x * 0.03)
	var dr := absf(z - rz)
	if CityZone.distance_to_edge(Vector3(x, 0.0, z)) > 4.0 and dr < 5.0:
		var t := smoothstep(5.0, 1.5, dr)
		h = lerpf(h, -1.6, t)

	# Lakes
	for lake in _cfg.get("lakes", []):
		var lc: Array = lake["center"]
		var r: float = lake["radius"]
		var d := Vector2(x - float(lc[0]), z - float(lc[1])).length()
		if d < r:
			var depth: float = lake.get("depth", 2.5)
			return minf(h, -0.5 - depth * (1.0 - d / r))

	# Border mountains
	var m: Dictionary = _cfg.get("map", {"x_min": -140, "x_max": 140, "z_min": -160, "z_max": 60, "border": 10})
	var b: float = m.get("border", 10.0)
	var edge_d := minf(
		minf(x - float(m.get("x_min", -140)), float(m.get("x_max", 140)) - x),
		minf(z - float(m.get("z_min", -160)), float(m.get("z_max", 60)) - z)
	)
	if edge_d < b:
		h = maxf(h, 10.0 * (1.0 - maxf(0.0, edge_d) / b))

	return h


func slope_deg_at(x: float, z: float) -> float:
	var eps := 0.5
	var hx := (height_at(x + eps, z) - height_at(x - eps, z)) / (2.0 * eps)
	var hz := (height_at(x, z + eps) - height_at(x, z - eps)) / (2.0 * eps)
	return rad_to_deg(atan(sqrt(hx * hx + hz * hz)))


func surface_at(x: float, z: float) -> int:
	var h := height_at(x, z)
	if h < -0.8:
		return Surface.WATER
	if slope_deg_at(x, z) > 35.0:
		return Surface.ROCK
	for lake in _cfg.get("lakes", []):
		var lc: Array = lake["center"]
		var r: float = lake["radius"]
		var d := Vector2(x - float(lc[0]), z - float(lc[1])).length()
		if d <= r + 2.0 and d >= r - 0.5:
			return Surface.SAND
	if _is_on_path(x, z):
		return Surface.DIRT
	return Surface.GRASS


func _is_on_path(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for path_arr in _cfg.get("paths", []):
		for i in range(path_arr.size() - 1):
			var a := Vector2(float(path_arr[i][0]), float(path_arr[i][1]))
			var b := Vector2(float(path_arr[i + 1][0]), float(path_arr[i + 1][1]))
			var closest := Geometry2D.get_closest_point_to_segment(p, a, b)
			if p.distance_to(closest) <= 1.8:
				return true
	return false


func speed_factor_at(x: float, z: float) -> float:
	return 0.6 if surface_at(x, z) == Surface.WATER else 1.0


func is_buildable(x: float, z: float) -> bool:
	var s := surface_at(x, z)
	return s != Surface.WATER and s != Surface.ROCK and slope_deg_at(x, z) <= 15.0
