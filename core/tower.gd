class_name Tower
extends RefCounted

const STATS := {
	1: {"damage": 12, "range": 14.0, "cooldown": 1.5},
	2: {"damage": 18, "range": 15.0, "cooldown": 1.5},
	3: {"damage": 26, "range": 16.0, "cooldown": 1.5},
}


static func stats(level: int) -> Dictionary:
	return STATS.get(clampi(level, 1, 3), STATS[1])


static func pick_target(pos: Vector3, attack_range: float, enemies: Array) -> int:
	var best_id := -1
	var best_dist := INF
	for e in enemies:
		var eid: int = e.get("id", -1)
		if eid < 0 or e.get("hp", 0) <= 0 or e.get("returning", false):
			continue
		var d := pos.distance_to(e.get("position", Vector3.ZERO))
		if d <= attack_range + 0.0001:
			if d < best_dist - 0.0001 or (absf(d - best_dist) <= 0.0001 and eid < best_id):
				best_dist = d
				best_id = eid
	return best_id
