class_name TerritorySystem
extends RefCounted

signal plot_purchased(plot: Vector2i)

const PLOT_CELLS := 10
const PLOT_WORLD_SIZE := 20.0
const BASE_COST := {"gold": 150, "wood": 60, "stone": 40}
const COST_GROWTH_PER_PLOT := 0.25

# Plot range selectable around initial core (0..1, 0..1) -> covers [-100..100] x [-60..70]
const MIN_PLOT_X := -4
const MAX_PLOT_X := 5
const MIN_PLOT_Y := -2
const MAX_PLOT_Y := 3

# Vector2i(px, py) -> true
var owned_plots: Dictionary = {}


func _init() -> void:
	reset_to_default()


func reset_to_default() -> void:
	owned_plots.clear()
	for px in [0, 1]:
		for py in [0, 1]:
			owned_plots[Vector2i(px, py)] = true


static func cell_to_plot(cell: Vector2i) -> Vector2i:
	return Vector2i(
		int(floor(float(cell.x) / float(PLOT_CELLS))),
		int(floor(float(cell.y) / float(PLOT_CELLS)))
	)


static func world_to_plot(pos: Vector3) -> Vector2i:
	return Vector2i(
		int(floor((pos.x + 20.0) / PLOT_WORLD_SIZE)),
		int(floor((pos.z + 20.0) / PLOT_WORLD_SIZE))
	)


static func plot_world_rect(plot: Vector2i) -> Rect2:
	return Rect2(
		-20.0 + float(plot.x) * PLOT_WORLD_SIZE,
		-20.0 + float(plot.y) * PLOT_WORLD_SIZE,
		PLOT_WORLD_SIZE,
		PLOT_WORLD_SIZE
	)


static func plot_center_world(plot: Vector2i) -> Vector3:
	var r := plot_world_rect(plot)
	return Vector3(r.position.x + r.size.x * 0.5, 0.0, r.position.y + r.size.y * 0.5)


func is_plot_owned(plot: Vector2i) -> bool:
	return owned_plots.has(plot)


func is_cell_owned(cell: Vector2i) -> bool:
	return owned_plots.has(cell_to_plot(cell))


func is_world_owned(pos: Vector3, margin: float = 0.0) -> bool:
	return distance_to_owned_territory(pos) <= margin + 0.001


func extra_plots_bought() -> int:
	return maxi(0, owned_plots.size() - 4)


func next_plot_cost() -> Dictionary:
	var mul := 1.0 + float(extra_plots_bought()) * COST_GROWTH_PER_PLOT
	return {
		"gold": int(round(float(BASE_COST["gold"]) * mul)),
		"wood": int(round(float(BASE_COST["wood"]) * mul)),
		"stone": int(round(float(BASE_COST["stone"]) * mul)),
	}


func distance_to_owned_territory(pos: Vector3) -> float:
	if owned_plots.is_empty():
		return CityZone.distance_to_edge(pos)
	var best := INF
	for pv in owned_plots.keys():
		var plot: Vector2i = pv
		var r := plot_world_rect(plot)
		var min_x := r.position.x
		var max_x := r.position.x + r.size.x
		var min_z := r.position.y
		var max_z := r.position.y + r.size.y
		var dx := 0.0
		if pos.x < min_x:
			dx = min_x - pos.x
		elif pos.x > max_x:
			dx = pos.x - max_x
		var dz := 0.0
		if pos.z < min_z:
			dz = min_z - pos.z
		elif pos.z > max_z:
			dz = pos.z - max_z
		if dx == 0.0 and dz == 0.0:
			return 0.0
		var d := sqrt(dx * dx + dz * dz)
		if d < best:
			best = d
	return best


func is_plot_valid_for_purchase(plot: Vector2i, base_tgen: TerrainGen = null, world_cfg: Dictionary = {}) -> bool:
	if owned_plots.has(plot):
		return false
	if plot.x < MIN_PLOT_X or plot.x > MAX_PLOT_X or plot.y < MIN_PLOT_Y or plot.y > MAX_PLOT_Y:
		return false
	var r := plot_world_rect(plot)
	# Keep away from Stone Bridge (0, -30) and Enemy Camps / Lakes
	var bridge_pt := Vector2(0.0, -30.0)
	if r.grow(2.0).has_point(bridge_pt):
		return false
	var camps_dict: Dictionary = world_cfg.get("camps", {})
	for cname in camps_dict.keys():
		var cc: Array = camps_dict[cname].get("center", [0, -170])
		if r.grow(14.0).has_point(Vector2(float(cc[0]), float(cc[1]))):
			return false
	for lake in world_cfg.get("lakes", []):
		var lc: Array = lake.get("center", [-115, -35])
		var lr := float(lake.get("radius", 18.0))
		if r.grow(lr + 2.0).has_point(Vector2(float(lc[0]), float(lc[1]))):
			return false
	if base_tgen != null:
		for sx in [0.15, 0.5, 0.85]:
			for sz in [0.15, 0.5, 0.85]:
				var wx := r.position.x + r.size.x * float(sx)
				var wz := r.position.y + r.size.y * float(sz)
				if base_tgen.raw_is_water_at(wx, wz):
					return false
	return true


func list_purchasable_plots(base_tgen: TerrainGen = null, world_cfg: Dictionary = {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for px in range(MIN_PLOT_X, MAX_PLOT_X + 1):
		for py in range(MIN_PLOT_Y, MAX_PLOT_Y + 1):
			var p := Vector2i(px, py)
			if is_plot_valid_for_purchase(p, base_tgen, world_cfg):
				out.append(p)
	return out


func is_adjacent_to_owned(plot: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if owned_plots.has(plot + d):
			return true
	return false


func purchase_plot(
	plot: Vector2i,
	economy: Economy,
	stockpile: Stockpile,
	base_tgen: TerrainGen = null,
	world_cfg: Dictionary = {}
) -> Dictionary:
	if owned_plots.has(plot):
		return {"ok": false, "reason": "Vùng lãnh thổ này đã thuộc sở hữu của bạn!"}
	if not is_plot_valid_for_purchase(plot, base_tgen, world_cfg):
		return {"ok": false, "reason": "Không thể mở rộng lên sông, cầu hoặc sát doanh trại quái!"}
	var cost := next_plot_cost()
	var gold_need := int(cost["gold"])
	var res_need := {"wood": int(cost["wood"]), "stone": int(cost["stone"])}
	if economy != null and economy.banked < gold_need:
		return {"ok": false, "reason": "Cần %d Vàng, %d Gỗ, %d Đá để mua vùng đất này!" % [gold_need, res_need["wood"], res_need["stone"]]}
	if stockpile != null and not stockpile.can_afford(res_need):
		return {"ok": false, "reason": "Cần %d Vàng, %d Gỗ, %d Đá để mua vùng đất này!" % [gold_need, res_need["wood"], res_need["stone"]]}
	if economy != null:
		economy.spend(gold_need)
	if stockpile != null:
		stockpile.spend(res_need)
	owned_plots[plot] = true
	plot_purchased.emit(plot)
	return {
		"ok": true,
		"cost": cost,
		"reason": "🗺️ Đã mở rộng & san phẳng vùng lãnh thổ mới (20×20m = +100 ô xây dựng)!"
	}


func max_extent_in_direction(dir_idx: int) -> float:
	var ext := 20.0
	for pv in owned_plots.keys():
		var r := plot_world_rect(pv)
		match dir_idx % 4:
			0: ext = maxf(ext, -r.position.y) # North (-Z)
			1: ext = maxf(ext, r.position.x + r.size.x) # East (+X)
			2: ext = maxf(ext, r.position.y + r.size.y) # South (+Z)
			3: ext = maxf(ext, -r.position.x) # West (-X)
	return ext


func to_save_array() -> Array:
	var out: Array = []
	for pv in owned_plots.keys():
		var p: Vector2i = pv
		out.append([p.x, p.y])
	return out


func load_save_array(arr: Array) -> void:
	reset_to_default()
	for item in arr:
		if item is Array and item.size() >= 2:
			owned_plots[Vector2i(int(item[0]), int(item[1]))] = true
