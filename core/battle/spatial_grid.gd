class_name SpatialGrid
extends RefCounted

## Luoi khong gian phang o 4x4m dung danh sach lien ket so nguyen (Zero Allocation).
## Cho phep tim hang xom va ke dich trong ban kinh R voi chi phi O(1).

const CELL_SIZE := 4.0
const INV_CELL := 0.25
const X_MIN := -208.0
const Z_MIN := -448.0
const GRID_W := 224 # [-208 .. 688]
const GRID_H := 184 # [-448 .. 288]
const TOTAL_CELLS := GRID_W * GRID_H

var cell_head := PackedInt32Array()
var unit_next := PackedInt32Array()


func _init(p_unit_capacity: int = UnitStore.MAX_CAPACITY) -> void:
	cell_head.resize(TOTAL_CELLS)
	cell_head.fill(-1)
	unit_next.resize(p_unit_capacity)
	unit_next.fill(-1)


func rebuild(store: UnitStore) -> void:
	cell_head.fill(-1)
	var n := store.high_water
	if unit_next.size() < store.capacity:
		unit_next.resize(store.capacity)
	var px := store.pos_x
	var pz := store.pos_z
	var al := store.alive
	for i in range(n):
		if al[i] == 0:
			continue
		var cx := clampi(int((px[i] - X_MIN) * INV_CELL), 0, GRID_W - 1)
		var cz := clampi(int((pz[i] - Z_MIN) * INV_CELL), 0, GRID_H - 1)
		var cid := cz * GRID_W + cx
		unit_next[i] = cell_head[cid]
		cell_head[cid] = i


func query_into(wx: float, wz: float, radius: float, out_buf: PackedInt32Array, max_results: int = 32) -> int:
	var min_cx := clampi(int(floor((wx - radius - X_MIN) * INV_CELL)), 0, GRID_W - 1)
	var max_cx := clampi(int(floor((wx + radius - X_MIN) * INV_CELL)), 0, GRID_W - 1)
	var min_cz := clampi(int(floor((wz - radius - Z_MIN) * INV_CELL)), 0, GRID_H - 1)
	var max_cz := clampi(int(floor((wz + radius - Z_MIN) * INV_CELL)), 0, GRID_H - 1)
	var count := 0
	for cz in range(min_cz, max_cz + 1):
		var row_off := cz * GRID_W
		for cx in range(min_cx, max_cx + 1):
			var u := cell_head[row_off + cx]
			while u >= 0:
				out_buf[count] = u
				count += 1
				if count >= max_results:
					return count
				u = unit_next[u]
	return count


func query_enemy_into(wx: float, wz: float, radius: float, my_fac: int, fac_arr: PackedByteArray, al_arr: PackedByteArray, out_buf: PackedInt32Array, max_results: int = 16) -> int:
	var min_cx := clampi(int(floor((wx - radius - X_MIN) * INV_CELL)), 0, GRID_W - 1)
	var max_cx := clampi(int(floor((wx + radius - X_MIN) * INV_CELL)), 0, GRID_W - 1)
	var min_cz := clampi(int(floor((wz - radius - Z_MIN) * INV_CELL)), 0, GRID_H - 1)
	var max_cz := clampi(int(floor((wz + radius - Z_MIN) * INV_CELL)), 0, GRID_H - 1)
	var count := 0
	for cz in range(min_cz, max_cz + 1):
		var row_off := cz * GRID_W
		for cx in range(min_cx, max_cx + 1):
			var u := cell_head[row_off + cx]
			while u >= 0:
				if al_arr[u] != 0 and fac_arr[u] != my_fac:
					out_buf[count] = u
					count += 1
					if count >= max_results:
						return count
				u = unit_next[u]
	return count


func query_radius(wx: float, wz: float, radius: float, store: UnitStore) -> PackedInt32Array:
	var res := PackedInt32Array()
	var min_cx := clampi(int(floor((wx - radius - X_MIN) * INV_CELL)), 0, GRID_W - 1)
	var max_cx := clampi(int(floor((wx + radius - X_MIN) * INV_CELL)), 0, GRID_W - 1)
	var min_cz := clampi(int(floor((wz - radius - Z_MIN) * INV_CELL)), 0, GRID_H - 1)
	var max_cz := clampi(int(floor((wz + radius - Z_MIN) * INV_CELL)), 0, GRID_H - 1)
	var r2 := radius * radius
	for cz in range(min_cz, max_cz + 1):
		var row_off := cz * GRID_W
		for cx in range(min_cx, max_cx + 1):
			var u := cell_head[row_off + cx]
			while u >= 0:
				var dx := store.pos_x[u] - wx
				var dz := store.pos_z[u] - wz
				if dx * dx + dz * dz <= r2:
					res.append(u)
				u = unit_next[u]
	return res
