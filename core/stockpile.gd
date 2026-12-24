class_name Stockpile
extends RefCounted

signal changed
signal overflow_lost(id: String, amount: int)
signal consumed(id: String, amount: int)

const IDS := ["wood", "stone", "iron_ore", "plank", "stone_block", "iron_ingot"]
const BASE_CAPACITY := 200
const WAREHOUSE_BONUS := 300

var _stored: Dictionary = {}
var _pending: Dictionary = {}
var warehouse_count: int = 0
var pending_capacity: int = 600


func _init() -> void:
	for id in IDS:
		_stored[id] = 0
		_pending[id] = 0


func capacity() -> int:
	return BASE_CAPACITY + WAREHOUSE_BONUS * warehouse_count


func stored(id: String) -> int:
	return _stored.get(id, 0)


func pending(id: String) -> int:
	return _pending.get(id, 0)


func total_pending() -> int:
	var t := 0
	for id in IDS:
		t += _pending[id]
	return t


func add_pending(id: String, n: int) -> int:
	if n <= 0 or not _pending.has(id):
		return 0
	var space := maxi(0, pending_capacity - total_pending())
	var added := mini(n, space)
	if added > 0:
		_pending[id] += added
		changed.emit()
	return added


func add_stored(id: String, n: int, ignore_cap: bool = false) -> int:
	if n <= 0 or not _stored.has(id):
		return 0
	if ignore_cap:
		_stored[id] += n
		changed.emit()
		return n
	var cap := capacity()
	var space := maxi(0, cap - _stored[id])
	var added := mini(n, space)
	var lost := n - added
	if added > 0:
		_stored[id] += added
	if lost > 0:
		overflow_lost.emit(id, lost)
	changed.emit()
	return added


func can_afford(cost: Dictionary) -> bool:
	for id in cost.keys():
		if stored(id) < int(cost[id]):
			return false
	return true


func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for id in cost.keys():
		var amt := int(cost[id])
		if amt > 0:
			_stored[id] -= amt
			consumed.emit(str(id), amt)
	changed.emit()
	return true


func bank_pending() -> Dictionary:
	var lost_map: Dictionary = {}
	for id in IDS:
		var p: int = _pending[id]
		if p > 0:
			var added := add_stored(id, p)
			if p > added:
				lost_map[id] = p - added
			_pending[id] = 0
	changed.emit()
	return lost_map


func lose_pending() -> void:
	for id in IDS:
		_pending[id] = 0
	changed.emit()
