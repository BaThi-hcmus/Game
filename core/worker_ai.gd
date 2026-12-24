class_name WorkerAI
extends RefCounted

const MAX_WORKERS_PER_NODE := 2
const GRID_STEP := 4.0
const MAX_CLIMB := 1.5
const MAX_ASTAR_ITERS := 650


static func pick_resource_index(
	worker_kind: String,
	worker_pos: Vector3,
	drop_pos: Vector3,
	nodes: Array,
	assigned_counts: Dictionary,
	stockpile: Stockpile,
	assigned_types: Dictionary = {},
	rng: RandomNumberGenerator = null
) -> int:
	var wanted_types: Array[String] = []
	if worker_kind == "woodcutter":
		wanted_types = ["wood"]
	else:
		var eff_stone := stockpile.stored("stone") + int(assigned_types.get("stone", 0)) * 5
		var eff_iron := stockpile.stored("iron_ore") + int(assigned_types.get("iron_ore", 0)) * 5
		if eff_iron < eff_stone:
			wanted_types = ["iron_ore", "stone"]
		elif eff_stone < eff_iron:
			wanted_types = ["stone", "iron_ore"]
		else:
			# Tie-break: if iron_ore stored is 0 or even, prioritize iron_ore when equal and stone > 0
			if stockpile.stored("iron_ore") == 0 and int(assigned_types.get("stone", 0)) > 0:
				wanted_types = ["iron_ore", "stone"]
			else:
				wanted_types = ["stone", "iron_ore"]

	for pass_cap in [MAX_WORKERS_PER_NODE, 99]:
		for target_type in wanted_types:
			if stockpile != null and stockpile.stored(target_type) >= stockpile.capacity():
				continue
			var best_idx := -1
			var best_score := INF
			for i in range(nodes.size()):
				var rn: Dictionary = nodes[i]
				if rn.get("type", "") != target_type or int(rn.get("remaining", 0)) <= 0:
					continue
				var cur_assigned := int(assigned_counts.get(i, 0))
				if cur_assigned >= pass_cap:
					continue
				var rpos: Vector3 = rn.get("pos", Vector3.ZERO)
				var d_drop := Vector2(rpos.x - drop_pos.x, rpos.z - drop_pos.z).length()
				var d_work := Vector2(rpos.x - worker_pos.x, rpos.z - worker_pos.z).length()
				var jitter := rng.randf_range(0.0, 14.0) if rng != null else fposmod(float(i) * 7.3, 14.0)
				var score := d_drop * 0.55 + d_work * 0.45 + float(cur_assigned) * 28.0 + jitter
				if score < best_score:
					best_score = score
					best_idx = i
			if best_idx >= 0:
				return best_idx
	return -1


static func _to_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(round(p.x / GRID_STEP)), int(round(p.z / GRID_STEP)))


static func _cell_world(c: Vector2i, tgen: TerrainGen) -> Vector3:
	var wx := float(c.x) * GRID_STEP
	var wz := float(c.y) * GRID_STEP
	var wy := roundf(tgen.height_at(wx, wz) * 2.0) * 0.5 if tgen != null else 0.0
	return Vector3(wx, wy, wz)


static func _is_bridge(wx: float, wz: float) -> bool:
	return absf(wx) <= 4.0 and absf(wz - (-30.0)) <= 6.0


static func find_terrain_path(from_pos: Vector3, to_pos: Vector3, tgen: TerrainGen) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if tgen == null:
		out.append(to_pos)
		return out

	var start_c := _to_cell(from_pos)
	var goal_c := _to_cell(to_pos)
	if start_c == goal_c:
		out.append(to_pos)
		return out

	var open_list: Array[Vector2i] = [start_c]
	var in_open: Dictionary = {start_c: true}
	var closed: Dictionary = {}
	var came_from: Dictionary = {}
	var g_score: Dictionary = {start_c: 0.0}
	var f_score: Dictionary = {start_c: Vector2(start_c - goal_c).length()}

	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
	]

	var iters := 0
	var best_reached := start_c
	var best_h := Vector2(start_c - goal_c).length()

	while not open_list.is_empty() and iters < MAX_ASTAR_ITERS:
		iters += 1
		var best_i := 0
		var best_f: float = f_score.get(open_list[0], INF)
		for i in range(1, open_list.size()):
			var cf: float = f_score.get(open_list[i], INF)
			if cf < best_f:
				best_f = cf
				best_i = i

		var cur := open_list[best_i]
		open_list.remove_at(best_i)
		in_open.erase(cur)
		closed[cur] = true

		var cur_dist_goal := Vector2(cur - goal_c).length()
		if cur_dist_goal < best_h:
			best_h = cur_dist_goal
			best_reached = cur

		if cur == goal_c:
			best_reached = goal_c
			break

		var cur_w := _cell_world(cur, tgen)
		for d in dirs:
			var nxt := cur + d
			if closed.has(nxt):
				continue
			var nxt_w := _cell_world(nxt, tgen)
			# Check midpoint too so 4m steps don't jump through thin 2m walls/cliffs
			var mid_x := (cur_w.x + nxt_w.x) * 0.5
			var mid_z := (cur_w.z + nxt_w.z) * 0.5
			var mid_y := roundf(tgen.height_at(mid_x, mid_z) * 2.0) * 0.5
			if (nxt_w.y - cur_w.y) > MAX_CLIMB or (mid_y - cur_w.y) > MAX_CLIMB:
				continue
			if (cur_w.y - nxt_w.y) > 2.5:
				continue

			var step_cost := Vector2(d).length()
			if tgen.surface_at(nxt_w.x, nxt_w.z) == TerrainGen.Surface.WATER and not _is_bridge(nxt_w.x, nxt_w.z):
				step_cost += 14.0

			var cand_g: float = g_score.get(cur, INF) + step_cost
			if cand_g < g_score.get(nxt, INF):
				came_from[nxt] = cur
				g_score[nxt] = cand_g
				f_score[nxt] = cand_g + Vector2(nxt - goal_c).length() * 1.15
				if not in_open.has(nxt):
					open_list.append(nxt)
					in_open[nxt] = true

	var rev: Array[Vector3] = []
	var trace := best_reached
	while came_from.has(trace) and trace != start_c:
		rev.append(_cell_world(trace, tgen))
		trace = came_from[trace]
	rev.reverse()
	if rev.is_empty() or rev[rev.size() - 1].distance_to(to_pos) > 1.5:
		rev.append(to_pos)
	else:
		rev[rev.size() - 1] = to_pos
	return rev
