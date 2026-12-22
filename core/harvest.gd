class_name Harvest
extends RefCounted

const GATHER_INTERVAL := 2.0
const MAX_WORKERS := 8

var _accum: float = 0.0


func update(delta: float, node: Dictionary, worker_count: int, stockpile: Stockpile) -> int:
	var w := mini(maxi(0, worker_count), MAX_WORKERS)
	if w <= 0 or node.get("remaining", 0) <= 0:
		return 0
	_accum += delta * float(w)
	var ticks := int(floor(_accum / GATHER_INTERVAL))
	if ticks <= 0:
		return 0
	_accum -= float(ticks) * GATHER_INTERVAL
	var avail: int = mini(ticks, int(node["remaining"]))
	var added := stockpile.add_pending(node.get("type", "wood"), avail)
	node["remaining"] -= added
	return added
