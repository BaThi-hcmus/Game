class_name Construction
extends RefCounted

signal completed(id: int)

const BUILD_TIMES := {
	"warehouse": 20.0,
	"sawmill": 30.0,
	"stoneworks": 30.0,
	"smelter": 30.0,
	"forge": 30.0,
	"armory": 30.0,
	"watchtower": 20.0,
	"builder_hut": 0.0,
	"shelter": 0.0,
	"guard_post": 0.0,
	"wall_wood": 0.0,
	"wall_stone": 0.0,
	"gate_wood": 0.0,
	"gate_stone": 0.0,
}

const COSTS := {
	"warehouse": {1: {"wood": 60}},
	"sawmill": {1: {"wood": 60, "stone": 20}, 2: {"plank": 40, "stone_block": 20}, 3: {"plank": 60, "stone_block": 40, "iron_ingot": 20}},
	"stoneworks": {1: {"wood": 60, "stone": 40}, 2: {"plank": 40, "stone_block": 20}, 3: {"plank": 60, "stone_block": 40, "iron_ingot": 20}},
	"smelter": {1: {"plank": 40, "stone_block": 40}, 2: {"plank": 60, "stone_block": 60}, 3: {"plank": 80, "stone_block": 80, "iron_ingot": 40}},
	"forge": {1: {"plank": 40, "stone_block": 20, "iron_ingot": 20}, 2: {"plank": 60, "stone_block": 40, "iron_ingot": 40}, 3: {"plank": 80, "stone_block": 60, "iron_ingot": 80}},
	"armory": {1: {"plank": 30, "stone_block": 30, "iron_ingot": 20}, 2: {"plank": 50, "stone_block": 50, "iron_ingot": 40}, 3: {"plank": 70, "stone_block": 70, "iron_ingot": 80}},
	"watchtower": {1: {"wood": 40, "stone": 30}, 2: {"plank": 30, "stone_block": 30}, 3: {"stone_block": 40, "iron_ingot": 30}},
	"builder_hut": {
		1: {"wood": 50, "stone": 30},
		2: {"plank": 40, "stone_block": 30, "gold": 100},
		3: {"plank": 60, "stone_block": 50, "iron_ingot": 25, "gold": 250}
	},
	"shelter": {
		1: {"wood": 80, "stone": 60},
		2: {"plank": 60, "stone_block": 60, "gold": 150},
		3: {"plank": 90, "stone_block": 100, "iron_ingot": 40, "gold": 350}
	},
	"guard_post": {
		1: {"wood": 30, "stone": 20},
		2: {"plank": 35, "stone_block": 25, "gold": 80},
		3: {"plank": 55, "stone_block": 45, "iron_ingot": 20, "gold": 180}
	},
	"wall_wood": {1: {"wood": 5}},
	"wall_stone": {1: {"stone_block": 4}, 3: {"stone_block": 10, "iron_ingot": 4}},
	"gate_wood": {1: {"wood": 40}},
	"gate_stone": {1: {"stone_block": 30, "iron_ingot": 10}, 3: {"stone_block": 45, "iron_ingot": 25}},
	"town_hall": {2: {"plank": 40, "stone_block": 20, "gold": 200}, 3: {"plank": 100, "stone_block": 80, "iron_ingot": 40, "gold": 500}},
}

const MAX_HP := {
	"town_hall": {1: 1500, 2: 2500, 3: 4000},
	"warehouse": {1: 600},
	"sawmill": {1: 600, 2: 800, 3: 1000},
	"stoneworks": {1: 600, 2: 800, 3: 1000},
	"smelter": {1: 600, 2: 800, 3: 1000},
	"forge": {1: 600, 2: 800, 3: 1000},
	"armory": {1: 600, 2: 800, 3: 1000},
	"watchtower": {1: 500, 2: 800, 3: 1200},
	"builder_hut": {1: 800, 2: 1100, 3: 1500},
	"shelter": {1: 2000, 2: 2800, 3: 3800},
	"guard_post": {1: 700, 2: 1200, 3: 1900},
	"wall_wood": {1: 300},
	"wall_stone": {1: 900, 3: 2000},
	"gate_wood": {1: 800},
	"gate_stone": {1: 2000, 3: 3200},
}

var grid: BaseGrid = BaseGrid.new()
var buildings: Dictionary = {}
var _next_id: int = 2


func _init() -> void:
	buildings[1] = {
		"id": 1, "type": "town_hall", "cell": Vector2i(9, 9), "rot": 0,
		"level": 1, "hp": 1500, "max_hp": 1500, "ruined": false,
		"build_left": 0.0, "paid": {}
	}


func town_hall_level() -> int:
	return buildings[1]["level"]


func _can_pay(cost: Dictionary, stockpile: Stockpile, economy: Economy) -> bool:
	var res_cost := cost.duplicate()
	var gold_cost: int = res_cost.get("gold", 0)
	res_cost.erase("gold")
	return economy.banked >= gold_cost and stockpile.can_afford(res_cost)


func _pay(cost: Dictionary, stockpile: Stockpile, economy: Economy) -> bool:
	if not _can_pay(cost, stockpile, economy):
		return false
	var res_cost := cost.duplicate()
	var gold_cost: int = res_cost.get("gold", 0)
	res_cost.erase("gold")
	if gold_cost > 0:
		economy.spend(gold_cost)
	if not res_cost.is_empty():
		stockpile.spend(res_cost)
	return true


func start(type: String, cell: Vector2i, rot: int, stockpile: Stockpile, economy: Economy) -> int:
	if grid.can_place(type, cell, rot) != OK:
		return -1
	var cost: Dictionary = COSTS.get(type, {}).get(1, {})
	if not _pay(cost, stockpile, economy):
		return -1
	var id := _next_id
	_next_id += 1
	grid.place(id, type, cell, rot)
	var btime: float = BUILD_TIMES.get(type, 0.0)
	var mhp: int = MAX_HP.get(type, {}).get(1, 500)
	buildings[id] = {
		"id": id, "type": type, "cell": cell, "rot": rot,
		"level": 1, "hp": mhp, "max_hp": mhp, "ruined": false,
		"build_left": btime, "paid": cost.duplicate()
	}
	if type == "warehouse" and btime <= 0.0:
		stockpile.warehouse_count += 1
	if btime <= 0.0:
		completed.emit(id)
	return id


func upgrade(id: int, stockpile: Stockpile, economy: Economy) -> bool:
	if not buildings.has(id):
		return false
	var b: Dictionary = buildings[id]
	if b["type"] == "wall_wood":
		if town_hall_level() < 2:
			return false
		var wcost: Dictionary = COSTS["wall_stone"][1]
		if not _pay(wcost, stockpile, economy):
			return false
		b["type"] = "wall_stone"
		b["max_hp"] = MAX_HP["wall_stone"][1]
		b["hp"] = b["max_hp"]
		grid.remove(id)
		grid.place(id, "wall_stone", b["cell"], b["rot"])
		for k in wcost.keys():
			b["paid"][k] = b["paid"].get(k, 0) + wcost[k]
		return true
	if b["type"] == "gate_wood":
		if town_hall_level() < 2:
			return false
		var gcost: Dictionary = COSTS["gate_stone"][1]
		if not _pay(gcost, stockpile, economy):
			return false
		b["type"] = "gate_stone"
		b["max_hp"] = MAX_HP["gate_stone"][1]
		b["hp"] = b["max_hp"]
		grid.remove(id)
		grid.place(id, "gate_stone", b["cell"], b["rot"])
		for k in gcost.keys():
			b["paid"][k] = b["paid"].get(k, 0) + gcost[k]
		return true

	var nxt: int = b["level"] + 1
	if b["type"] in ["wall_stone", "gate_stone"] and int(b["level"]) == 1:
		nxt = 3
	if b["type"] != "town_hall" and nxt > town_hall_level():
		return false
	var cost: Dictionary = COSTS.get(b["type"], {}).get(nxt, {})
	if cost.is_empty() or not _pay(cost, stockpile, economy):
		return false
	b["level"] = nxt
	b["max_hp"] = MAX_HP.get(b["type"], {}).get(nxt, b["max_hp"])
	b["hp"] = b["max_hp"]
	for k in cost.keys():
		b["paid"][k] = b["paid"].get(k, 0) + cost[k]
	return true


func move_building(id: int, new_cell: Vector2i, new_rot: int) -> bool:
	if id == 1 or not buildings.has(id):
		return false
	if not grid.move_building(id, new_cell, new_rot):
		return false
	buildings[id]["cell"] = new_cell
	buildings[id]["rot"] = new_rot
	return true


func rotate_building(id: int) -> bool:
	if id == 1 or not buildings.has(id):
		return false
	var b: Dictionary = buildings[id]
	var cur_rot := int(b["rot"])
	var new_rot := (cur_rot + 90) % 360
	return move_building(id, b["cell"], new_rot)


func demolish(id: int, stockpile: Stockpile, economy: Economy) -> bool:
	if id == 1 or not buildings.has(id):
		return false
	var b: Dictionary = buildings[id]
	var mult := 0.25 if bool(b.get("ruined", false)) else 0.5
	for k in b["paid"].keys():
		var refund := int(floor(float(b["paid"][k]) * mult))
		if k == "gold":
			economy.banked += refund
		else:
			stockpile.add_stored(k, refund, true)
	grid.remove(id)
	buildings.erase(id)
	return true


func remove_for_inventory(id: int) -> Dictionary:
	if id <= 1 or not buildings.has(id):
		return {}
	var b: Dictionary = buildings[id]
	if bool(b.get("ruined", false)) or float(b.get("build_left", 0.0)) > 0.0:
		return {}
	var snapshot := {
		"type": str(b["type"]),
		"level": maxi(1, int(b.get("level", 1))),
		"paid": (b.get("paid", {}) as Dictionary).duplicate(true),
	}
	grid.remove(id)
	buildings.erase(id)
	return snapshot


func place_from_inventory(
	type: String,
	level: int,
	cell: Vector2i,
	rot: int,
	paid: Dictionary,
	stockpile: Stockpile = null
) -> int:
	if grid.can_place(type, cell, rot) != OK:
		return -1
	var id := _next_id
	_next_id += 1
	var lvl := maxi(1, level)
	var mhp: int = int(MAX_HP.get(type, {}).get(lvl, MAX_HP.get(type, {}).get(1, 500)))
	grid.place(id, type, cell, rot)
	buildings[id] = {
		"id": id,
		"type": type,
		"cell": cell,
		"rot": rot,
		"level": lvl,
		"hp": mhp,
		"max_hp": mhp,
		"ruined": false,
		"build_left": 0.0,
		"paid": paid.duplicate(true),
	}
	if type == "warehouse" and stockpile != null:
		stockpile.warehouse_count += 1
	completed.emit(id)
	return id


func ids_matching_type_and_level(btype: String, level: int = -1, exclude_town_hall: bool = true) -> Array[int]:
	var out: Array[int] = []
	for bid in buildings.keys():
		var ib := int(bid)
		if exclude_town_hall and ib == 1:
			continue
		var b: Dictionary = buildings[bid]
		if str(b.get("type", "")) == btype and (level < 0 or int(b.get("level", 1)) == level):
			out.append(ib)
	out.sort()
	return out


func set_ruined_passable(id: int, is_ruined: bool) -> void:
	if not grid._buildings.has(id):
		return
	var btype: String = str(grid._buildings[id]["type"])
	var passable := true if is_ruined else btype.begins_with("gate_")
	for c in grid._buildings[id]["cells"]:
		if grid._cells.has(c):
			grid._cells[c]["passable"] = passable


func take_damage(id: int, amount: int) -> bool:
	if not buildings.has(id) or amount <= 0:
		return false
	var b: Dictionary = buildings[id]
	if bool(b.get("ruined", false)):
		return false
	b["hp"] = maxi(0, int(b["hp"]) - amount)
	# Reset active repair progress if hit again while repairing
	if b.has("repair_progress"):
		b.erase("repair_progress")
		b.erase("repair_start_hp")
		b.erase("repair_paid")
	if int(b["hp"]) <= 0:
		b["ruined"] = true
		set_ruined_passable(id, true)
		return true
	return false


func repair(id: int, stockpile: Stockpile, economy: Economy) -> bool:
	if not buildings.has(id):
		return false
	var b: Dictionary = buildings[id]
	var cost: Dictionary = COSTS.get(b["type"], {}).get(b["level"], {})
	var rep_cost: Dictionary = {}
	for k in cost.keys():
		rep_cost[k] = int(ceil(float(cost[k]) * 0.5))
	if not _pay(rep_cost, stockpile, economy):
		return false
	b["ruined"] = false
	b["hp"] = b["max_hp"]
	set_ruined_passable(id, false)
	return true


func update(delta: float, stockpile: Stockpile) -> void:
	for id in buildings.keys():
		var b: Dictionary = buildings[id]
		if b["build_left"] > 0.0:
			b["build_left"] = maxf(0.0, b["build_left"] - delta)
			if b["build_left"] <= 0.0:
				if b["type"] == "warehouse":
					stockpile.warehouse_count += 1
				completed.emit(id)


const GATE_MAX_SCALE := 4.0


func gate_resize_cost(id: int, new_scale: float) -> Dictionary:
	if not buildings.has(id):
		return {}
	var b: Dictionary = buildings[id]
	var bt: String = str(b.get("type", ""))
	if not bt.begins_with("gate_"):
		return {}
	var old_scale: float = float(b.get("gate_scale", 1.0))
	var clamped_new := clampf(new_scale, old_scale, GATE_MAX_SCALE)
	var delta := clamped_new - old_scale
	if delta < 0.05:
		return {}
	var lvl := int(b.get("level", 1))
	var base_cost: Dictionary = COSTS.get(bt, {}).get(lvl, {})
	var out: Dictionary = {}
	for k in base_cost.keys():
		out[k] = maxi(1, int(ceil(float(base_cost[k]) * delta)))
	return out


func resize_gate(id: int, new_scale: float, stockpile: Stockpile, economy: Economy) -> Dictionary:
	if not buildings.has(id):
		return {"ok": false, "reason": "not_found"}
	var b: Dictionary = buildings[id]
	var bt: String = str(b.get("type", ""))
	if not bt.begins_with("gate_"):
		return {"ok": false, "reason": "not_gate"}
	var old_scale: float = float(b.get("gate_scale", 1.0))
	var clamped_new := clampf(new_scale, old_scale, GATE_MAX_SCALE)
	var delta := clamped_new - old_scale
	if delta < 0.05:
		return {"ok": false, "reason": "no_change"}
	var cost := gate_resize_cost(id, clamped_new)
	if not _pay(cost, stockpile, economy):
		return {"ok": false, "reason": "insufficient_resources", "cost": cost}
	b["gate_scale"] = snappedf(clamped_new, 0.05)
	if not b.has("paid"):
		b["paid"] = {}
	for k in cost.keys():
		b["paid"][k] = int(b["paid"].get(k, 0)) + int(cost[k])
	return {"ok": true, "cost": cost, "old_scale": old_scale, "new_scale": b["gate_scale"]}
