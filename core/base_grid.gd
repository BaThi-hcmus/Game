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
