class_name Workshop
extends RefCounted

const MAX_QUEUE := 20

const RECIPES := {
	"plank": {"in": {"wood": 2}, "out": "plank", "times": {1: 4.0, 2: 3.0, 3: 2.0}},
	"stone_block": {"in": {"stone": 2}, "out": "stone_block", "times": {1: 5.0, 2: 4.0, 3: 3.0}},
	"iron_ingot": {"in": {"iron_ore": 2, "wood": 1}, "out": "iron_ingot", "times": {1: 6.0, 2: 5.0, 3: 4.0}},
}

var level: int = 1
var recipe_id: String = "plank"
var queue: int = 0
var progress: float = 0.0


func _init(p_recipe: String = "plank", p_level: int = 1) -> void:
	recipe_id = p_recipe
	level = p_level


func enqueue(p_recipe: String, n: int, stockpile: Stockpile) -> bool:
	if n <= 0 or queue + n > MAX_QUEUE or not RECIPES.has(p_recipe):
		return false
	recipe_id = p_recipe
	var r: Dictionary = RECIPES[recipe_id]
	var total_cost: Dictionary = {}
	for k in r["in"].keys():
		total_cost[k] = int(r["in"][k]) * n
	if not stockpile.spend(total_cost):
		return false
	queue += n
	return true


func cancel_all(stockpile: Stockpile) -> void:
	if queue <= 0:
		return
	var r: Dictionary = RECIPES[recipe_id]
	for k in r["in"].keys():
		stockpile.add_stored(k, int(r["in"][k]) * queue, true)
	queue = 0
	progress = 0.0


func update(delta: float, stockpile: Stockpile, paused_or_ruined: bool = false) -> void:
	if paused_or_ruined or queue <= 0:
		return
	var r: Dictionary = RECIPES[recipe_id]
	var out_id: String = r["out"]
	if stockpile.stored(out_id) >= stockpile.capacity():
		return
	var t_req: float = r["times"].get(level, 4.0)
	progress += delta
	while progress >= t_req and queue > 0:
		if stockpile.stored(out_id) >= stockpile.capacity():
			progress = minf(progress, t_req)
			break
		progress -= t_req
		queue -= 1
		stockpile.add_stored(out_id, 1)
	if queue <= 0:
		progress = 0.0
