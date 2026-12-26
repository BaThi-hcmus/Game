class_name AlertSystem
extends RefCounted

signal alert_created(alert: Dictionary)
signal alert_updated(alert: Dictionary)
signal alert_resolved(alert_id: int)

enum Level { INFO, DANGER, CRITICAL }

var alerts: Dictionary = {} # id -> Dictionary
var now_sec: float = 0.0
var _next_id: int = 1
var cfg: Dictionary = {}


func _init(custom_cfg: Dictionary = {}) -> void:
	if not custom_cfg.is_empty():
		cfg = custom_cfg.duplicate(true)
	elif FileAccess.file_exists("res://config/command.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.open("res://config/command.json", FileAccess.READ).get_as_text())
		if parsed is Dictionary:
			cfg = parsed.get("alert", {})


static func direction_from_pos(pos: Vector3) -> int:
	if absf(pos.x) > absf(pos.z):
		return 1 if pos.x >= 0.0 else 3 # 1=Đông, 3=Tây
	return 2 if pos.z >= 0.0 else 0     # 2=Nam, 0=Bắc


static func compute_level(enemy_power: float, nearby_ally_power: float, hitting_town_hall: bool = false) -> int:
	if hitting_town_hall:
		return Level.CRITICAL
	if nearby_ally_power <= 0.01:
		return Level.CRITICAL if enemy_power >= 15.0 else Level.DANGER
	var ratio := enemy_power / nearby_ally_power
	if ratio > 1.0:
		return Level.CRITICAL
	elif ratio >= 0.40:
		return Level.DANGER
	return Level.INFO


static func level_label(lvl: int) -> String:
	match lvl:
		Level.CRITICAL: return "NGUY CẤP"
		Level.DANGER: return "Nguy hiểm"
		_: return "Cảnh giới"


func report_threat(
	pos: Vector3,
	enemy_count: int,
	enemy_power: float,
	nearby_ally_power: float,
	hitting_town_hall: bool = false
) -> int:
	var merge_d := float(cfg.get("merge_dist", 30.0))
	var lvl := compute_level(enemy_power, nearby_ally_power, hitting_town_hall)

	for aid in alerts.keys():
		var a: Dictionary = alerts[aid]
		var apos: Vector3 = a["pos"]
		if Vector2(apos.x - pos.x, apos.z - pos.z).length() <= merge_d:
			a["pos"] = apos.lerp(pos, 0.35)
			a["direction"] = direction_from_pos(a["pos"])
			a["enemy_count"] = maxi(int(a["enemy_count"]), enemy_count)
			a["enemy_power"] = maxf(float(a["enemy_power"]), enemy_power)
			a["level"] = maxi(int(a["level"]), lvl)
			a["hitting_hall"] = bool(a.get("hitting_hall", false)) or hitting_town_hall
			a["last_seen_at"] = now_sec
			alert_updated.emit(a)
			return int(aid)

	var max_act := int(cfg.get("max_active", 5))
	if alerts.size() >= max_act:
		var evict_id := -1
		var worst_lvl := 99
		var oldest := INF
		for aid in alerts.keys():
			var a: Dictionary = alerts[aid]
			var al := int(a["level"])
			var ct := float(a["created_at"])
			if al < worst_lvl or (al == worst_lvl and ct < oldest):
				worst_lvl = al
				oldest = ct
				evict_id = int(aid)
		if evict_id > 0:
			alerts.erase(evict_id)
			alert_resolved.emit(evict_id)

	var id := _next_id
	_next_id += 1
	var new_a := {
		"id": id,
		"pos": pos,
		"direction": direction_from_pos(pos),
		"enemy_count": maxi(1, enemy_count),
		"enemy_power": maxf(1.0, enemy_power),
		"level": lvl,
		"hitting_hall": hitting_town_hall,
		"created_at": now_sec,
		"last_seen_at": now_sec,
		"responders": [],
		"resolved": false,
	}
	alerts[id] = new_a
	alert_created.emit(new_a)
	return id


func step(delta: float, active_enemies: Array, ally_power_near_fn: Callable = Callable()) -> void:
	now_sec += delta
	var clear_r := float(cfg.get("clear_radius", 25.0))
	var expire_s := float(cfg.get("expire_sec", 8.0))
	var to_resolve: Array[int] = []

	for aid in alerts.keys():
		var a: Dictionary = alerts[aid]
		var apos: Vector3 = a["pos"]
		var cnt := 0
		var epow := 0.0
		var centroid := Vector3.ZERO
		for e in active_enemies:
			if int(e.get("hp", 0)) <= 0:
				continue
			var ep: Vector3 = e.get("position", Vector3.ZERO)
			if Vector2(ep.x - apos.x, ep.z - apos.z).length() <= clear_r:
				cnt += 1
				epow += float(e.get("power", 6.0))
				centroid += ep
		if cnt == 0:
			# Track fast-moving raiders on the same front (including diagonal outposts like (-50, -50) where |x|≈|z|)
			var adir := int(a.get("direction", 0))
			for e in active_enemies:
				if int(e.get("hp", 0)) <= 0:
					continue
				var ep: Vector3 = e.get("position", Vector3.ZERO)
				var dist_a := Vector2(ep.x - apos.x, ep.z - apos.z).length()
				if dist_a <= 65.0 or (direction_from_pos(ep) == adir and dist_a <= 85.0):
					cnt += 1
					epow += float(e.get("power", 6.0))
					centroid += ep
		if cnt > 0:
			a["pos"] = centroid / float(cnt)
			a["direction"] = direction_from_pos(a["pos"])
			a["enemy_count"] = cnt
			a["enemy_power"] = epow
			a["last_seen_at"] = now_sec
			var apow := float(ally_power_near_fn.call(a["pos"])) if ally_power_near_fn.is_valid() else 50.0
			a["level"] = compute_level(epow, apow, bool(a.get("hitting_hall", false)))
			a["hitting_hall"] = false
			alert_updated.emit(a)
		elif (now_sec - float(a["last_seen_at"])) >= expire_s:
			to_resolve.append(int(aid))

	for rid in to_resolve:
		alerts[rid]["resolved"] = true
		alerts.erase(rid)
		alert_resolved.emit(rid)


func primary_alert() -> Dictionary:
	var best: Dictionary = {}
	var best_lvl := -1
	var best_time := -1.0
	for aid in alerts.keys():
		var a: Dictionary = alerts[aid]
		var al := int(a["level"])
		var ct := float(a["created_at"])
		if al > best_lvl or (al == best_lvl and ct > best_time):
			best_lvl = al
			best_time = ct
			best = a
	return best


func active_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for aid in alerts.keys():
		out.append(alerts[aid])
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["level"]) != int(b["level"]):
			return int(a["level"]) > int(b["level"])
		return float(a["created_at"]) > float(b["created_at"])
	)
	return out
