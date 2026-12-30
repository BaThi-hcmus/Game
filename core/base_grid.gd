class_name BaseGrid
extends RefCounted

const GRID_SIZE := 20

const SIZES := {
	"town_hall": Vector2i(3, 3),
	"warehouse": Vector2i(3, 3),
	"sawmill": Vector2i(3, 3),
	"stoneworks": Vector2i(3, 3),
	"smelter": Vector2i(3, 3),
	"forge": Vector2i(3, 3),
	"armory": Vector2i(3, 3),
	"shelter": Vector2i(4, 4),
	"builder_hut": Vector2i(2, 2),
	"watchtower": Vector2i(2, 2),
	"guard_post": Vector2i(2, 2),
	"wall_wood": Vector2i(1, 1),
	"wall_stone": Vector2i(1, 1),
	"gate_wood": Vector2i(2, 1),
	"gate_stone": Vector2i(2, 1),
}

# _cells[Vector2i] = { "id": int, "type": String, "passable": bool }
var _cells: Dictionary = {}
var _buildings: Dictionary = {}
var owned_plots: Dictionary = {
	Vector2i(0, 0): true,
	Vector2i(1, 0): true,
	Vector2i(0, 1): true,
	Vector2i(1, 1): true,
}


func set_owned_plots(plots: Dictionary) -> void:
	owned_plots = plots.duplicate()


func _init() -> void:
	place(1, "town_hall", Vector2i(9, 9), 0)


static func cell_to_world(cell: Vector2i) -> Vector3:
	return Vector3(-19.0 + 2.0 * float(cell.x), 0.0, -19.0 + 2.0 * float(cell.y))


static func world_to_cell(pos: Vector3) -> Vector2i:
	return Vector2i(int(round((pos.x + 19.0) * 0.5)), int(round((pos.z + 19.0) * 0.5)))


static func get_footprint(type: String, cell: Vector2i, rot: int) -> Array[Vector2i]:
	var sz: Vector2i = SIZES.get(type, Vector2i(1, 1))
	if rot % 180 != 0:
		sz = Vector2i(sz.y, sz.x)
	var out: Array[Vector2i] = []
	for dx in range(sz.x):
		for dy in range(sz.y):
			out.append(Vector2i(cell.x + dx, cell.y + dy))
	return out


func is_in_bounds(cell: Vector2i) -> bool:
	var px := int(floor(float(cell.x) / 10.0))
	var py := int(floor(float(cell.y) / 10.0))
	return owned_plots.has(Vector2i(px, py))


func can_place(type: String, cell: Vector2i, rot: int = 0) -> Error:
	var fp := get_footprint(type, cell, rot)
	for c in fp:
		if not is_in_bounds(c):
			return ERR_INVALID_PARAMETER
		if _cells.has(c):
			return ERR_ALREADY_EXISTS

	var is_gate := type.begins_with("gate_")
	if not is_gate:
		# Temporarily place to check has_exit()
		for c in fp:
			_cells[c] = {"id": -999, "type": type, "passable": false}
		var ok := has_exit()
		for c in fp:
			_cells.erase(c)
		if not ok:
			return ERR_CANT_CREATE
	return OK


func place(id: int, type: String, cell: Vector2i, rot: int = 0) -> void:
	var fp := get_footprint(type, cell, rot)
	var passable := type.begins_with("gate_")
	for c in fp:
		_cells[c] = {"id": id, "type": type, "passable": passable}
	_buildings[id] = {"id": id, "type": type, "cell": cell, "rot": rot, "cells": fp}


func remove(id: int) -> void:
	if not _buildings.has(id):
		return
	for c in _buildings[id]["cells"]:
		_cells.erase(c)
	_buildings.erase(id)


func is_passable(c: Vector2i) -> bool:
	if not is_in_bounds(c):
		return true
	if not _cells.has(c):
		return true
	return _cells[c]["passable"]


func is_wall_blocked_at(world_pos: Vector3) -> bool:
	var c := world_to_cell(world_pos)
	if not _cells.has(c):
		return false
	var info: Dictionary = _cells[c]
	if bool(info.get("passable", true)):
		return false
	return str(info.get("type", "")).begins_with("wall_")


func _gate_world_pos(b: Dictionary) -> Vector3:
	var c: Vector2i = b["cell"]
	var rot: int = int(b.get("rot", 0))
	var p := cell_to_world(c)
	p += Vector3(1.0, 0.0, 0.0) if (rot % 180) == 0 else Vector3(0.0, 0.0, 1.0)
	return p


func nearest_gate_world_pos(from_pos: Vector3, to_pos: Vector3) -> Variant:
	var best_pos: Variant = null
	var best_score := INF
	for id in _buildings.keys():
		var b: Dictionary = _buildings[id]
		if not str(b.get("type", "")).begins_with("gate_"):
			continue
		var gp := _gate_world_pos(b)
		var score := Vector2(from_pos.x - gp.x, from_pos.z - gp.z).length() + Vector2(gp.x - to_pos.x, gp.z - to_pos.z).length()
		if score < best_score:
			best_score = score
			best_pos = gp
	return best_pos


func has_wall_on_segment(from_pos: Vector3, to_pos: Vector3) -> bool:
	var diff := Vector2(to_pos.x - from_pos.x, to_pos.z - from_pos.z)
	var dist := diff.length()
	if dist < 0.8:
		return false
	var dir := diff / dist
	var max_check := minf(dist, 120.0)
	var step := 0.8
	var t := 0.6
	while t <= max_check:
		var sample := Vector3(from_pos.x + dir.x * t, 0.0, from_pos.z + dir.y * t)
		if is_wall_blocked_at(sample):
			return true
		t += step
	return is_wall_blocked_at(to_pos)


func _wall_box_bounds() -> Array[int]:
	var min_x := 99999
	var max_x := -99999
	var min_y := 99999
	var max_y := -99999
	var found := false
	for c_var in _cells.keys():
		var info: Dictionary = _cells[c_var]
		if not bool(info.get("passable", true)) and str(info.get("type", "")).begins_with("wall_"):
			var c: Vector2i = c_var
			min_x = mini(min_x, c.x)
			max_x = maxi(max_x, c.x)
			min_y = mini(min_y, c.y)
			max_y = maxi(max_y, c.y)
			found = true
	if not found:
		return []
	return [min_x - 2, max_x + 2, min_y - 2, max_y + 2]


func _is_cell_wall_blocked(c: Vector2i) -> bool:
	if not _cells.has(c):
		return false
	var info: Dictionary = _cells[c]
	return not bool(info.get("passable", true)) and str(info.get("type", "")).begins_with("wall_")


func _nearest_unblocked_cell(c: Vector2i, min_x: int, max_x: int, min_y: int, max_y: int) -> Vector2i:
	var clamped := Vector2i(clampi(c.x, min_x, max_x), clampi(c.y, min_y, max_y))
	if not _is_cell_wall_blocked(clamped):
		return clamped
	for r in range(1, 5):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var cand := Vector2i(clampi(clamped.x + dx, min_x, max_x), clampi(clamped.y + dy, min_y, max_y))
				if not _is_cell_wall_blocked(cand):
					return cand
	return clamped


func find_wall_path(from_pos: Vector3, to_pos: Vector3) -> Array[Vector3]:
	if not has_wall_on_segment(from_pos, to_pos):
		return [to_pos]
	var wb := _wall_box_bounds()
	if wb.is_empty():
		return [to_pos]

	var raw_sc := world_to_cell(from_pos)
	var raw_gc := world_to_cell(to_pos)
	var min_x: int = wb[0]
	var max_x: int = wb[1]
	var min_y: int = wb[2]
	var max_y: int = wb[3]
	var start_c := _nearest_unblocked_cell(raw_sc, min_x, max_x, min_y, max_y)
	var goal_c := _nearest_unblocked_cell(raw_gc, min_x, max_x, min_y, max_y)
	if start_c == goal_c:
		return [to_pos]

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

	var best_c := start_c
	var best_h := Vector2(start_c - goal_c).length()
	var iters := 0
	while not open_list.is_empty() and iters < 6000:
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
		if closed.has(cur):
			continue
		closed[cur] = true

		var ch := Vector2(cur - goal_c).length()
		if ch < best_h:
			best_h = ch
			best_c = cur
		if cur == goal_c:
			best_c = goal_c
			break

		for d in dirs:
			var nxt := cur + d
			if nxt.x < min_x or nxt.x > max_x or nxt.y < min_y or nxt.y > max_y:
				continue
			if closed.has(nxt) or _is_cell_wall_blocked(nxt):
				continue
			# Prevent diagonal corner-cutting across wall cells
			if d.x != 0 and d.y != 0:
				if _is_cell_wall_blocked(Vector2i(cur.x + d.x, cur.y)) or _is_cell_wall_blocked(Vector2i(cur.x, cur.y + d.y)):
					continue
			var step_c := Vector2(d).length()
			var cand_g: float = g_score.get(cur, INF) + step_c
			if cand_g < g_score.get(nxt, INF):
				came_from[nxt] = cur
				g_score[nxt] = cand_g
				f_score[nxt] = cand_g + Vector2(nxt - goal_c).length() * 1.1
				if not in_open.has(nxt):
					in_open[nxt] = true
					open_list.append(nxt)

	var rev: Array[Vector3] = []
	var trace := best_c
	while trace != start_c and came_from.has(trace):
		rev.append(cell_to_world(trace))
		trace = came_from[trace]
	rev.reverse()
	if rev.is_empty():
		return [cell_to_world(best_c)]

	# Light string-pull smoothing so soldiers march straight between visible waypoints
	var smoothed: Array[Vector3] = []
	var anchor := from_pos
	for i in range(rev.size()):
		var pt: Vector3 = rev[i]
		if i + 1 < rev.size() and not has_wall_on_segment(anchor, rev[i + 1]):
			continue
		smoothed.append(pt)
		anchor = pt
	if best_c == goal_c:
		smoothed.append(to_pos)
	return smoothed


func route_around_walls(from_pos: Vector3, to_pos: Vector3) -> Vector3:
	if not has_wall_on_segment(from_pos, to_pos):
		return to_pos
	var gate_v: Variant = nearest_gate_world_pos(from_pos, to_pos)
	if gate_v == null:
		return to_pos
	var gp: Vector3 = gate_v
	if Vector2(from_pos.x - gp.x, from_pos.z - gp.z).length() <= 2.2:
		return to_pos
	return gp


func has_exit() -> bool:
	var visited: Dictionary = {}
	var queue: Array[Vector2i] = [Vector2i(8, 9), Vector2i(12, 9), Vector2i(9, 8), Vector2i(9, 12)]
	var valid_starts: Array[Vector2i] = []
	for s in queue:
		if is_passable(s):
			valid_starts.append(s)
			visited[s] = true
	var idx := 0
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while idx < valid_starts.size():
		var cur := valid_starts[idx]
		idx += 1
		for d in dirs:
			var nxt: Vector2i = cur + d
			if not is_in_bounds(nxt):
				return true
			if not visited.has(nxt) and is_passable(nxt):
				visited[nxt] = true
				valid_starts.append(nxt)
	return false


static func line_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dx := absi(b.x - a.x)
	var dy := absi(b.y - a.y)
	if dx >= dy:
		var step_x := 1 if b.x >= a.x else -1
		for x in range(a.x, b.x + step_x, step_x):
			out.append(Vector2i(x, a.y))
	else:
		var step_y := 1 if b.y >= a.y else -1
		for y in range(a.y, b.y + step_y, step_y):
			out.append(Vector2i(a.x, y))
	return out


func can_move(id: int, new_cell: Vector2i, new_rot: int) -> Error:
	if not _buildings.has(id) or id == 1:
		return ERR_INVALID_PARAMETER
	var old: Dictionary = _buildings[id].duplicate(true)
	remove(id)
	var err := can_place(old["type"], new_cell, new_rot)
	place(id, old["type"], old["cell"], old["rot"])
	return err


func move_building(id: int, new_cell: Vector2i, new_rot: int) -> bool:
	if can_move(id, new_cell, new_rot) != OK:
		return false
	var btype: String = _buildings[id]["type"]
	remove(id)
	place(id, btype, new_cell, new_rot)
	return true
