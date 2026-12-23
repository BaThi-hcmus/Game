class_name BuildingInventory
extends RefCounted

signal inventory_changed

# "%s:%d" % [type, level] -> {"type": String, "level": int, "count": int, "paid_stack": Array}
var _stacks: Dictionary = {}


static func make_key(btype: String, level: int) -> String:
	return "%s:%d" % [btype, maxi(1, level)]


func clear() -> void:
	_stacks.clear()
	inventory_changed.emit()


func store_building(btype: String, level: int = 1, paid: Dictionary = {}) -> void:
	if btype == "" or btype == "town_hall":
		return
	var lvl := maxi(1, level)
	var k := make_key(btype, lvl)
	if not _stacks.has(k):
		_stacks[k] = {
			"type": btype,
			"level": lvl,
			"count": 0,
			"paid_stack": [],
		}
	var st: Dictionary = _stacks[k]
	st["count"] = int(st["count"]) + 1
	var pcopy := paid.duplicate(true)
	if pcopy.is_empty():
		pcopy = Construction.COSTS.get(btype, {}).get(1, {}).duplicate(true)
	(st["paid_stack"] as Array).append(pcopy)
	inventory_changed.emit()


func count_of(btype: String, level: int = 1) -> int:
	var k := make_key(btype, maxi(1, level))
	if not _stacks.has(k):
		return 0
	return int(_stacks[k].get("count", 0))


func total_items() -> int:
	var tot := 0
	for k in _stacks.keys():
		tot += int(_stacks[k].get("count", 0))
	return tot


func take_building(btype: String, level: int = 1) -> Dictionary:
	var lvl := maxi(1, level)
	var k := make_key(btype, lvl)
	if not _stacks.has(k) or int(_stacks[k].get("count", 0)) <= 0:
		return {"ok": false}
	var st: Dictionary = _stacks[k]
	st["count"] = int(st["count"]) - 1
	var pstack: Array = st["paid_stack"]
	var paid: Dictionary = {}
	if not pstack.is_empty():
		paid = (pstack.pop_back() as Dictionary).duplicate(true)
	else:
		paid = Construction.COSTS.get(btype, {}).get(1, {}).duplicate(true)
	if int(st["count"]) <= 0:
		_stacks.erase(k)
	inventory_changed.emit()
	return {
		"ok": true,
		"type": btype,
		"level": lvl,
		"paid": paid,
	}


func items_list() -> Array[Dictionary]:
	var keys := _stacks.keys()
	keys.sort()
	var out: Array[Dictionary] = []
	for kv in keys:
		var st: Dictionary = _stacks[kv]
		if int(st.get("count", 0)) > 0:
			out.append({
				"key": str(kv),
				"type": str(st["type"]),
				"level": int(st["level"]),
				"count": int(st["count"]),
			})
	return out


func to_save_array() -> Array:
	var out: Array = []
	for kv in _stacks.keys():
		var st: Dictionary = _stacks[kv]
		if int(st.get("count", 0)) > 0:
			out.append({
				"type": str(st["type"]),
				"level": int(st["level"]),
				"count": int(st["count"]),
				"paid_stack": (st["paid_stack"] as Array).duplicate(true),
			})
	return out


func load_save_array(arr: Array) -> void:
	_stacks.clear()
	for entry in arr:
		if not (entry is Dictionary):
			continue
		var bt := str(entry.get("type", ""))
		var lvl := maxi(1, int(entry.get("level", 1)))
		var cnt := int(entry.get("count", 0))
		if bt == "" or bt == "town_hall" or cnt <= 0:
			continue
		var pstack: Array = []
		var raw_ps: Variant = entry.get("paid_stack", [])
		if raw_ps is Array:
			for p in raw_ps:
				if p is Dictionary:
					pstack.append(p.duplicate(true))
		while pstack.size() < cnt:
			pstack.append(Construction.COSTS.get(bt, {}).get(1, {}).duplicate(true))
		_stacks[make_key(bt, lvl)] = {
			"type": bt,
			"level": lvl,
			"count": cnt,
			"paid_stack": pstack,
		}
	inventory_changed.emit()
