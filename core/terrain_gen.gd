class_name TerrainGen
extends RefCounted

enum Surface { GRASS, ROCK, DIRT, SAND, WATER }

const CACHE_X_MIN := -204
const CACHE_X_MAX := 684
const CACHE_Z_MIN := -444
const CACHE_Z_MAX := 284
const CACHE_W := CACHE_X_MAX - CACHE_X_MIN + 1
const CACHE_H := CACHE_Z_MAX - CACHE_Z_MIN + 1

var _noise: FastNoiseLite
var _cfg: Dictionary
var _owned_plots: Dictionary = {}
var _height_cache: PackedFloat32Array = PackedFloat32Array()
var _quant_cache: PackedFloat32Array = PackedFloat32Array()
var _surf_cache: PackedByteArray = PackedByteArray()
var _cache_ready: bool = false


func set_owned_plots(plots: Dictionary) -> void:
	var prev_plots := _owned_plots
	_owned_plots = plots.duplicate()
	if not _cache_ready:
		return
	# Detect newly added or removed plots; if only a small delta, refresh affected rect only
	var dirty_plots: Array[Vector2i] = []
	for pv in _owned_plots.keys():
		if not prev_plots.has(pv):
			dirty_plots.append(pv)
	for pv in prev_plots.keys():
		if not _owned_plots.has(pv):
			dirty_plots.append(pv)
	if dirty_plots.is_empty():
		return
	if dirty_plots.size() > 6:
		_cache_ready = false
		return
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for p in dirty_plots:
		var px0 := -20.0 + float(p.x) * 20.0
		var pz0 := -20.0 + float(p.y) * 20.0
		min_x = minf(min_x, px0)
		max_x = maxf(max_x, px0 + 20.0)
		min_z = minf(min_z, pz0)
		max_z = maxf(max_z, pz0 + 20.0)
	refresh_cache_rect(min_x - 26.0, max_x + 26.0, min_z - 26.0, max_z + 26.0)


func build_cache() -> void:
	var total := CACHE_W * CACHE_H
	_height_cache.resize(total)
	_quant_cache.resize(total)
	_surf_cache.resize(total)
	refresh_cache_rect(float(CACHE_X_MIN), float(CACHE_X_MAX), float(CACHE_Z_MIN), float(CACHE_Z_MAX))
	_cache_ready = true


func refresh_cache_rect(x_min: float, x_max: float, z_min: float, z_max: float) -> void:
	if _height_cache.size() != CACHE_W * CACHE_H:
		_height_cache.resize(CACHE_W * CACHE_H)
		_quant_cache.resize(CACHE_W * CACHE_H)
		_surf_cache.resize(CACHE_W * CACHE_H)
	var ix0 := clampi(int(floor(x_min)) - CACHE_X_MIN, 0, CACHE_W - 1)
	var ix1 := clampi(int(ceil(x_max)) - CACHE_X_MIN, 0, CACHE_W - 1)
	var iz0 := clampi(int(floor(z_min)) - CACHE_Z_MIN, 0, CACHE_H - 1)
	var iz1 := clampi(int(ceil(z_max)) - CACHE_Z_MIN, 0, CACHE_H - 1)
	for iz in range(iz0, iz1 + 1):
		var wz := float(CACHE_Z_MIN + iz)
		var row_off := iz * CACHE_W
		for ix in range(ix0, ix1 + 1):
			var wx := float(CACHE_X_MIN + ix)
			var h := height_at(wx, wz)
			var idx := row_off + ix
			_height_cache[idx] = h
			_quant_cache[idx] = roundf(h * 2.0) * 0.5
			_surf_cache[idx] = _surface_at_with_h(wx, wz, h)


func cached_height_at(x: float, z: float) -> float:
	if x < float(CACHE_X_MIN) or x > float(CACHE_X_MAX) or z < float(CACHE_Z_MIN) or z > float(CACHE_Z_MAX):
		return height_at(x, z)
	if not _cache_ready:
		build_cache()
	var ix := clampi(int(round(x)) - CACHE_X_MIN, 0, CACHE_W - 1)
	var iz := clampi(int(round(z)) - CACHE_Z_MIN, 0, CACHE_H - 1)
	return _height_cache[iz * CACHE_W + ix]


func quantized_height_at(x: float, z: float) -> float:
	if x < float(CACHE_X_MIN) or x > float(CACHE_X_MAX) or z < float(CACHE_Z_MIN) or z > float(CACHE_Z_MAX):
		return roundf(height_at(x, z) * 2.0) * 0.5
	if not _cache_ready:
		build_cache()
	var ix := clampi(int(round(x)) - CACHE_X_MIN, 0, CACHE_W - 1)
	var iz := clampi(int(round(z)) - CACHE_Z_MIN, 0, CACHE_H - 1)
	return _quant_cache[iz * CACHE_W + ix]


func walkable_height_at(x: float, z: float) -> float:
	var h: float
	var raw_h: float
	if _cache_ready and x >= float(CACHE_X_MIN) and x <= float(CACHE_X_MAX) and z >= float(CACHE_Z_MIN) and z <= float(CACHE_Z_MAX):
		var ix := clampi(int(round(x)) - CACHE_X_MIN, 0, CACHE_W - 1)
		var iz := clampi(int(round(z)) - CACHE_Z_MIN, 0, CACHE_H - 1)
		var idx := iz * CACHE_W + ix
		h = _quant_cache[idx]
		raw_h = _height_cache[idx]
	else:
		h = quantized_height_at(x, z)
		raw_h = cached_height_at(x, z)
	# Main stone bridge at (0, -30)
	if absf(x) <= 2.4 and z >= -36.5 and z <= -23.5:
		return maxf(h, 0.05)
	# Swamp dock bridge at (170, -41.1)
	if absf(x - 170.0) <= 3.2 and z >= -48.5 and z <= -34.0:
		return maxf(h, 0.05)
	# Tributary stream footbridge at (189, -20)
	if x >= 182.0 and x <= 196.0 and absf(z - (-20.0)) <= 2.5:
		return maxf(h, 0.05)
	# Units wading in water or mossy shallows (below -0.52m) must stay clearly submerged below WATER_Y (-0.62)
	if raw_h < -0.52:
		return minf(h, -1.25)
	return h


func cached_surface_at(x: float, z: float) -> int:
	if x < float(CACHE_X_MIN) or x > float(CACHE_X_MAX) or z < float(CACHE_Z_MIN) or z > float(CACHE_Z_MAX):
		return surface_at(x, z)
	if not _cache_ready:
		build_cache()
	var ix := clampi(int(round(x)) - CACHE_X_MIN, 0, CACHE_W - 1)
	var iz := clampi(int(round(z)) - CACHE_Z_MIN, 0, CACHE_H - 1)
	return int(_surf_cache[iz * CACHE_W + ix])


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


func _swamp_stream_x(z: float) -> float:
	return 180.0 + 10.0 * sin((z + 39.0) * 0.06)


func raw_is_water_at(x: float, z: float) -> bool:
	var rz := -30.0 + 12.0 * sin(x * 0.03)
	if absf(z - rz) < 5.2 and CityZone.distance_to_edge(Vector3(x, 0.0, z)) > 4.0:
		return true
	# Tributary stream from swamp center (180, 75) to main river (z ~ -39)
	if z >= -42.0 and z <= 42.0:
		if absf(x - _swamp_stream_x(z)) < 3.4:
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

	# Village clearing north of swamp bridge at (180, -84): gentle uphill slope toward -Z
	var vd := Vector2((x - 180.0) / 26.0, (z + 84.0) / 24.0).length()
	if vd < 1.35:
		var vt := smoothstep(1.35, 0.78, vd)
		var target_vh := lerpf(0.15, 1.35, clampf((-62.0 - z) / 38.0, 0.0, 1.0))
		h = lerpf(h, target_vh, vt)

	# Expanded Organic Swamp Basin at (240, 100) with Center Mound & lush surrounding islands
	var swamp_d := Vector2((x - 240.0) / 1.15, z - 100.0).length()
	var swamp_wobble := _noise.get_noise_2d(x * 1.1, z * 1.1) * 18.0
	var swamp_eff_d := swamp_d + swamp_wobble
	if swamp_eff_d < 118.0:
		var basin_t := smoothstep(118.0, 82.0, swamp_eff_d)
		var channel_n := _noise.get_noise_2d(x * 1.6 + 50.0, z * 1.6)
		var water_floor := lerpf(-0.98, -1.55, smoothstep(-0.22, 0.48, channel_n))
		h = lerpf(h, water_floor, basin_t)

		# Central Blacksmith Island + 7 organic lush islands / shoals inside the swamp
		var isl_wob := _noise.get_noise_2d(x * 2.4 + 17.0, z * 2.4 - 13.0) * 4.2
		var islands := [
			[240.0, 100.0, 13.0, 1.15],
			[192.0, 62.0, 17.5, 1.55],
			[292.0, 52.0, 20.0, 1.70],
			[332.0, 118.0, 22.0, 1.75],
			[288.0, 162.0, 18.5, 1.50],
			[198.0, 152.0, 17.0, 1.40],
			[238.0, 48.0, 10.5, 0.42],
			[244.0, 158.0, 11.5, 0.48],
		]
		for isl in islands:
			var ix: float = isl[0]
			var iz: float = isl[1]
			var ir: float = isl[2]
			var ih: float = isl[3]
			var id := Vector2(x - ix, z - iz).length() + isl_wob
			var isl_t := smoothstep(ir + 3.5, ir * 0.36, id)
			if isl_t > 0.0:
				h = maxf(h, lerpf(water_floor, ih, isl_t))

	# Gentle Rocky Outcrop hills east of swamp (x 352..395, z 40..170)
	var rock_d := Vector2((x - 372.0) / 22.0, (z - 105.0) / 62.0).length()
	if rock_d < 1.25:
		h = maxf(h, 2.4 * smoothstep(1.25, 0.35, rock_d))

	# Tributary stream from swamp (z = 42) north to main river (z = -42)
	if z >= -42.0 and z <= 42.0:
		var sx := _swamp_stream_x(z)
		var ds := absf(x - sx)
		if ds < 4.5:
			var st := smoothstep(4.5, 1.4, ds)
			h = lerpf(h, -1.35, st)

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

	# Enemy Citadel plateau (19m), 24m curved ramp, and inner keep dais (+2.5m)
	h = CitadelTerrain.apply_height(x, z, h)

	return h


func slope_deg_at(x: float, z: float) -> float:
	var eps := 0.5
	var hx := (height_at(x + eps, z) - height_at(x - eps, z)) / (2.0 * eps)
	var hz := (height_at(x, z + eps) - height_at(x, z - eps)) / (2.0 * eps)
	return rad_to_deg(atan(sqrt(hx * hx + hz * hz)))


func surface_at(x: float, z: float) -> int:
	return _surface_at_with_h(x, z, height_at(x, z))


func _surface_at_with_h(x: float, z: float, h: float) -> int:
	if h < -0.8:
		return Surface.WATER
	if slope_deg_at(x, z) > 35.0:
		return Surface.ROCK
	var swamp_d := Vector2((x - 240.0) / 1.15, z - 100.0).length()
	var swamp_eff_d := swamp_d + _noise.get_noise_2d(x * 1.1, z * 1.1) * 18.0
	if swamp_eff_d < 115.0:
		if h < -0.55:
			return Surface.WATER
		if h < 0.15:
			return Surface.DIRT
		return Surface.GRASS
	if x >= 352.0 and x <= 395.0 and z >= 40.0 and z <= 170.0:
		return Surface.DIRT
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
