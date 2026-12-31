class_name CommandCenter
extends RefCounted

signal changed

enum Pool { GARRISON, GUARD_SQUAD, EXPEDITION }
enum AssignState { FOLLOW, GARRISON, MOVING_TO_POST, GUARD, ENGAGE, RESPOND, MESSENGER }

var squads: Dictionary = {}            # squad_id -> Squad
var posts: Dictionary = {}             # post_id -> {"id": int, "pos": Vector3, "rot": int, "building_id": int}
var lieutenants: Array[int] = []       # unit_ids
var expedition_ids: Array[int] = []    # unit_ids following General
var unit_tasks: Dictionary = {}        # unit_id -> {"pool": int, "squad_id": int, "state": int, "home_state": int, "post_id": int, "alert_id": int, "alert_pos": Vector3, "slot_idx": int, "manual_override": bool}
var commander_delegated: bool = false  # M39: Default false (user controls army); toggle to delegate to GarrisonCommander

var _next_squad_id: int = 1
var _next_post_id: int = 1
var cfg: Dictionary = {}


func _init(custom_cfg: Dictionary = {}) -> void:
	if not custom_cfg.is_empty():
		cfg = custom_cfg.duplicate(true)
	elif FileAccess.file_exists("res://config/command.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.open("res://config/command.json", FileAccess.READ).get_as_text())
		if parsed is Dictionary:
			cfg = parsed


func detect_radius() -> float:
	return float(cfg.get("detect_radius", 22.0))


func leash_radius() -> float:
	return float(cfg.get("leash_radius", 30.0))


func regen_per_sec() -> float:
	return float(cfg.get("regen_per_sec", 0.01))


func max_squad_size() -> int:
	return int(cfg.get("max_squad_size", 30))


func max_lieutenants(hall_level: int) -> int:
	var lt_cfg: Dictionary = cfg.get("lieutenant", {})
	var by_h: Dictionary = lt_cfg.get("max_by_hall", {"1": 2, "2": 4, "3": 6})
	return int(by_h.get(str(clampi(hall_level, 1, 3)), 2))


func ensure_unit_task(uid: int) -> Dictionary:
	if not unit_tasks.has(uid):
		var in_exp := uid in expedition_ids
		unit_tasks[uid] = {
			"pool": Pool.EXPEDITION if in_exp else Pool.GARRISON,
			"squad_id": -1,
			"state": AssignState.FOLLOW if in_exp else AssignState.GARRISON,
			"home_state": AssignState.FOLLOW if in_exp else AssignState.GARRISON,
			"post_id": -1,
			"alert_id": -1,
			"alert_pos": Vector3.ZERO,
			"slot_idx": 0,
			"manual_override": false,
		}
	return unit_tasks[uid]


func is_free_follower(uid: int) -> bool:
	var t := ensure_unit_task(uid)
	return int(t["pool"]) == Pool.EXPEDITION


func is_garrison(uid: int) -> bool:
	var t := ensure_unit_task(uid)
	return int(t["pool"]) == Pool.GARRISON and int(t["squad_id"]) < 0


func is_reserve(uid: int) -> bool:
	var t := ensure_unit_task(uid)
	return int(t["squad_id"]) <= 0


func reserve_unit_ids_by_type(unit_type: int, army: Army) -> Array[int]:
	var out: Array[int] = []
	if army == null:
		return out
	var candidates: Array[UnitState] = []
	for u in army.get_units():
		if u != null and u.type == unit_type and is_reserve(u.id):
			candidates.append(u)
	candidates.sort_custom(func(a: UnitState, b: UnitState) -> bool:
		if a.is_down() != b.is_down():
			return not a.is_down()
		if a.level != b.level:
			return a.level > b.level
		return a.hp > b.hp
	)
	for c in candidates:
		out.append(c.id)
	return out


func reserve_counts_by_type(army: Army) -> Dictionary:
	var counts := {
		CombatRules.UnitType.INFANTRY: 0,
		CombatRules.UnitType.ARCHER: 0,
		CombatRules.UnitType.CAVALRY: 0,
	}
	if army == null:
		return counts
	for u in army.get_units():
		if u != null and is_reserve(u.id):
			counts[u.type] = int(counts.get(u.type, 0)) + 1
	return counts


func garrison_count_by_type(unit_type: int, army: Army) -> int:
	if army == null:
		return 0
	var c := 0
	for u in army.get_units():
		if u.type == unit_type and is_garrison(u.id):
			c += 1
	return c


func expedition_count_by_type(unit_type: int, army: Army) -> int:
	if army == null:
		return 0
	var c := 0
	for u in army.get_units():
		if u.type == unit_type and is_free_follower(u.id):
			c += 1
	return c


func set_expedition_count(unit_type: int, target_count: int, army: Army) -> int:
	if army == null:
		return 0
	var cur_exp: Array[int] = []
	var cur_gar: Array[int] = []
	for u in army.get_units():
		if u.type != unit_type or u.is_down():
			continue
		var t := ensure_unit_task(u.id)
		if int(t["pool"]) == Pool.GUARD_SQUAD or int(t["squad_id"]) > 0:
			continue
		if int(t["pool"]) == Pool.EXPEDITION:
			cur_exp.append(u.id)
		else:
			cur_gar.append(u.id)

	var want := clampi(target_count, 0, cur_exp.size() + cur_gar.size())
	while cur_exp.size() < want and not cur_gar.is_empty():
		var uid: int = cur_gar.pop_front()
		if not (uid in expedition_ids):
			expedition_ids.append(uid)
		var t := ensure_unit_task(uid)
		t["pool"] = Pool.EXPEDITION
		t["home_state"] = AssignState.FOLLOW
		t["state"] = AssignState.FOLLOW
		t["manual_override"] = false
		cur_exp.append(uid)

	while cur_exp.size() > want:
		var uid: int = cur_exp.pop_back()
		expedition_ids.erase(uid)
		var t := ensure_unit_task(uid)
		t["pool"] = Pool.GARRISON
		t["home_state"] = AssignState.GARRISON
		if int(t["state"]) != AssignState.RESPOND:
			t["state"] = AssignState.GARRISON
		t["manual_override"] = false

	changed.emit()
	return cur_exp.size()


func garrison_slot_pos(slot_idx: int, unit_type: int, hall_pos: Vector3 = Vector3.ZERO) -> Vector3:
	var angle := float(slot_idx % 12) * (TAU / 12.0)
	var ring := 8.5 if unit_type == CombatRules.UnitType.ARCHER else (11.5 + float(slot_idx / 12) * 2.2)
	return hall_pos + Vector3(cos(angle) * ring, 0.0, sin(angle) * ring)


func register_post(pos: Vector3, rot: int = 0, building_id: int = -1, fixed_id: int = -1, level: int = 1, paid: Dictionary = {}) -> int:
	var max_p := int(cfg.get("max_posts", 6))
	if fixed_id < 0 and posts.size() >= max_p:
		return -1
	var max_r := float(cfg.get("post_range_from_hall", 90.0))
	if Vector2(pos.x, pos.z).length() > max_r + 0.5:
		return -1
	var pid := fixed_id if fixed_id > 0 else _next_post_id
	_next_post_id = maxi(_next_post_id, pid + 1)
	var lvl := clampi(level, 1, 3)
	var mhp := int(post_level_cfg(lvl).get("max_hp", 700))
	var init_paid := paid.duplicate(true)
	if init_paid.is_empty():
		init_paid = Construction.COSTS.get("guard_post", {}).get(1, {}).duplicate(true)
	posts[pid] = {
		"id": pid,
		"pos": pos,
		"rot": rot,
		"building_id": building_id,
		"level": lvl,
		"hp": mhp,
		"max_hp": mhp,
		"paid": init_paid,
		"scout_cooldown": 0.0,
		"pending_retry_timer": 0.0,
		"messenger_uid": -1,
		"pending_intel": {},
	}
	changed.emit()
	return pid


func move_post(pid: int, new_pos: Vector3, new_rot: int = -1) -> bool:
	if not posts.has(pid):
		return false
	posts[pid]["pos"] = new_pos
	if new_rot >= 0:
		posts[pid]["rot"] = new_rot
	for sid in squads.keys():
		var sq: Squad = squads[sid]
		if sq != null and sq.role == Squad.Role.GARRISON and sq.order_type == Squad.OrderType.GUARD_POST and sq.post_id == pid:
			sq.anchor_pos = new_pos
			sq.capture_deployment_snapshot()
	changed.emit()
	return true


func post_level_cfg(lvl: int) -> Dictionary:
	var plvls: Dictionary = cfg.get("post_levels", {})
	var k := str(clampi(lvl, 1, 3))
	if plvls.has(k):
		return plvls[k]
	match clampi(lvl, 1, 3):
		2: return {"max_hp": 1200, "detect_radius": 34.0, "leash_radius": 36.0, "messenger_speed_mul": 1.40, "regen_per_sec": 0.015, "dr_mul": 0.90, "dmg_mul": 1.0}
		3: return {"max_hp": 1900, "detect_radius": 48.0, "leash_radius": 44.0, "messenger_speed_mul": 1.55, "regen_per_sec": 0.02, "dr_mul": 0.82, "dmg_mul": 1.12}
		_: return {"max_hp": 700, "detect_radius": 22.0, "leash_radius": 28.0, "messenger_speed_mul": 1.25, "regen_per_sec": 0.01, "dr_mul": 1.0, "dmg_mul": 1.0}


func post_level(pid: int) -> int:
	if not posts.has(pid):
		return 1
	return clampi(int(posts[pid].get("level", 1)), 1, 3)


func post_detect_radius(pid: int) -> float:
	return float(post_level_cfg(post_level(pid)).get("detect_radius", detect_radius()))


func post_leash_radius(pid: int) -> float:
	return float(post_level_cfg(post_level(pid)).get("leash_radius", leash_radius()))


func post_messenger_speed_mul(pid: int) -> float:
	return float(post_level_cfg(post_level(pid)).get("messenger_speed_mul", 1.25))


func post_regen_per_sec(pid: int) -> float:
	return float(post_level_cfg(post_level(pid)).get("regen_per_sec", regen_per_sec()))


func post_combat_buffs(pid: int) -> Dictionary:
	var lc := post_level_cfg(post_level(pid))
	return {
		"dmg_mul": float(lc.get("dmg_mul", 1.0)),
		"dr_mul": float(lc.get("dr_mul", 1.0)),
	}


func upgrade_outpost_post(pid: int, hall_level: int, stockpile: Stockpile, economy: Economy) -> Dictionary:
	if not posts.has(pid):
		return {"ok": false, "reason": "Không tìm thấy Trạm gác!"}
	var p: Dictionary = posts[pid]
	var cur := clampi(int(p.get("level", 1)), 1, 3)
	if cur >= 3:
		return {"ok": false, "reason": "Trạm gác đã đạt cấp tối đa (Cấp 3)!"}
	var nxt := cur + 1
	if hall_level < nxt:
		return {"ok": false, "reason": "Cần nâng cấp Nhà chính lên Cấp %d trước!" % nxt}
	var cost: Dictionary = Construction.COSTS.get("guard_post", {}).get(nxt, {})
	if cost.is_empty():
		return {"ok": false, "reason": "Thiếu cấu hình nâng cấp Trạm gác!"}
	var gold_c := int(cost.get("gold", 0))
	var res_c := cost.duplicate()
	res_c.erase("gold")
	if (economy != null and economy.banked < gold_c) or (stockpile != null and not stockpile.can_afford(res_c)):
		return {"ok": false, "reason": "Chưa đủ tài nguyên hoặc Vàng để nâng cấp Trạm gác Cấp %d!" % nxt}
	if gold_c > 0 and economy != null:
		economy.spend(gold_c)
	if not res_c.is_empty() and stockpile != null:
		stockpile.spend(res_c)
	var mhp := int(post_level_cfg(nxt).get("max_hp", 1200))
	p["level"] = nxt
	p["max_hp"] = mhp
	p["hp"] = mhp
	var paid: Dictionary = p.get("paid", {})
	for k in cost.keys():
		paid[k] = int(paid.get(k, 0)) + int(cost[k])
	p["paid"] = paid
	changed.emit()
	return {"ok": true, "level": nxt, "max_hp": mhp}


func squad_unit_ids_at_post(pid: int) -> Array[int]:
	var out: Array[int] = []
	for sq in squads.values():
		if sq.post_id == pid:
			for uid in sq.member_ids:
				out.append(uid)
	return out


func pick_messenger_unit_id(pid: int, army: Army) -> int:
	if army == null:
		return -1
	var u_map: Dictionary = {}
	for u in army.get_units():
		u_map[u.id] = u
	var best_uid := -1
	var best_score := -INF
	for uid in squad_unit_ids_at_post(pid):
		var u: UnitState = u_map.get(uid)
		if u == null or u.is_down():
			continue
		var t := ensure_unit_task(uid)
		if int(t["state"]) == AssignState.MESSENGER:
			continue
		var speed_score := 3.0 if u.type == CombatRules.UnitType.CAVALRY else (2.0 if u.type == CombatRules.UnitType.INFANTRY else 1.0)
		var lt_penalty := -10.0 if (uid in lieutenants) else 0.0
		var score := speed_score + lt_penalty
		if score > best_score:
			best_score = score
			best_uid = uid
	return best_uid


func _clear_post_messenger_for_member(post_id: int, uid: int) -> void:
	if post_id > 0 and posts.has(post_id):
		if int(posts[post_id].get("messenger_uid", -1)) == uid:
			posts[post_id]["messenger_uid"] = -1
			posts[post_id]["pending_intel"] = {}


func remove_post(post_id: int) -> void:
	if not posts.has(post_id):
		return
	posts.erase(post_id)
	for sid in squads.keys():
		var sq: Squad = squads[sid]
		if int(sq.saved_deployment.get("post_id", -1)) == post_id:
			sq.saved_deployment.clear()
		if sq.post_id == post_id:
			sq.post_id = -1
			sq.order_type = Squad.OrderType.IN_CAMP
			sq.player_pinned = false
			for uid in sq.member_ids:
				var ut := ensure_unit_task(uid)
				ut["post_id"] = -1
				ut["pool"] = Pool.GARRISON
				ut["home_state"] = AssignState.GARRISON
				if int(ut["state"]) != AssignState.ENGAGE and int(ut["state"]) != AssignState.RESPOND:
					ut["state"] = AssignState.GARRISON
	changed.emit()


func remove_post_by_building(building_id: int) -> void:
	var target_pid := -1
	for pid in posts.keys():
		if int(posts[pid].get("building_id", -1)) == building_id:
			target_pid = int(pid)
			break
	if target_pid > 0:
		remove_post(target_pid)


func post_slot_pos(post_id: int, slot_idx: int, unit_type: int = CombatRules.UnitType.INFANTRY) -> Vector3:
	if not posts.has(post_id):
		return Vector3.ZERO
	var p: Dictionary = posts[post_id]
	var center: Vector3 = p["pos"]
	var outward := Vector3(center.x, 0.0, center.z)
	if outward.length_squared() < 0.01:
		outward = Vector3(0, 0, -1)
	else:
		outward = outward.normalized()
	var right := outward.cross(Vector3.UP).normalized()
	var lateral := float((slot_idx % 4) - 1.5) * 1.6
	if unit_type == CombatRules.UnitType.ARCHER:
		# Archers stand behind the post (>= 3m behind front line)
		return center - outward * 2.2 + right * lateral
	var row_offset := 2.2 if slot_idx < 4 else 0.8
	return center + outward * row_offset + right * lateral


func create_squad(unit_ids: Array, p_name: String = "", p_post_id: int = -1) -> Squad:
	var max_sq := int(cfg.get("max_squads", 12))
	var max_sz := int(cfg.get("max_squad_size", 10))
	if squads.size() >= max_sq or unit_ids.is_empty():
		return null
	var sid := _next_squad_id
	_next_squad_id += 1
	var sq_name := p_name if p_name != "" else ("Đội %d" % sid)
	var sq := Squad.new(sid, sq_name)
	sq.role = Squad.Role.GARRISON
	sq.order_type = Squad.OrderType.IN_CAMP
	for raw_id in unit_ids:
		if sq.size() >= max_sz:
			break
		var uid := int(raw_id)
		var prev_t := ensure_unit_task(uid)
		var prev_sid := int(prev_t["squad_id"])
		if prev_sid > 0 and squads.has(prev_sid):
			var old_sq: Squad = squads[prev_sid]
			old_sq.remove_member(uid)
		expedition_ids.erase(uid)
		prev_t["pool"] = Pool.GARRISON
		prev_t["squad_id"] = sid
		prev_t["home_state"] = AssignState.GARRISON
		prev_t["state"] = AssignState.GARRISON
		sq.add_member(uid)
		if uid in lieutenants and sq.leader_id < 0:
			sq.leader_id = uid
	squads[sid] = sq
	if p_post_id > 0 and posts.has(p_post_id):
		assign_squad_to_post(sid, p_post_id)
	else:
		_refresh_squad_slots(sq)
		changed.emit()
	return sq


func create_squad_by_counts(counts: Dictionary, army: Army, p_name: String = "", p_role: int = Squad.Role.GARRISON) -> Dictionary:
	var max_sq := int(cfg.get("max_squads", 18))
	var max_sz := int(cfg.get("max_squad_size", 30))
	if army == null:
		return {"ok": false, "reason": "Không tìm thấy quân đội!"}
	if squads.size() >= max_sq:
		return {"ok": false, "reason": "Đã đạt tối đa %d Đội!" % max_sq}
	var total_want := 0
	for ut in [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY]:
		total_want += maxi(0, int(counts.get(ut, 0)))
	if total_want <= 0:
		return {"ok": false, "reason": "Hãy chọn ít nhất 1 binh sĩ để lập Đội!"}
	if total_want > max_sz:
		return {"ok": false, "reason": "Mỗi Đội tối đa %d binh sĩ!" % max_sz}

	var picked_ids: Array[int] = []
	for ut in [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY]:
		var want_ut := maxi(0, int(counts.get(ut, 0)))
		if want_ut == 0:
			continue
		var avail := reserve_unit_ids_by_type(ut, army)
		if avail.size() < want_ut:
			return {"ok": false, "reason": "Không đủ Quân Dự Bị cho binh chủng đã chọn!"}
		for i in range(want_ut):
			picked_ids.append(avail[i])

	var sq := create_squad(picked_ids, p_name, -1)
	if sq == null:
		return {"ok": false, "reason": "Không thể tạo Đội mới!"}
	if p_role == Squad.Role.EXPEDITION:
		set_squad_role(sq.id, Squad.Role.EXPEDITION, 0.0)
	return {"ok": true, "squad": sq, "reason": "🛡️ Đã tạo %s (%d binh sĩ)!" % [sq.name, sq.size()]}


func edit_squad_counts(squad_id: int, target_counts: Dictionary, army: Army, new_name: String = "", ground_clamp_fn: Callable = Callable()) -> Dictionary:
	if not squads.has(squad_id) or army == null:
		return {"ok": false, "reason": "Không tìm thấy Đội!"}
	var sq: Squad = squads[squad_id]
	var max_sz := int(cfg.get("max_squad_size", 30))
	var total_want := 0
	for ut in [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY]:
		total_want += maxi(0, int(target_counts.get(ut, 0)))
	if total_want <= 0 or total_want > max_sz:
		return {"ok": false, "reason": "Tổng quân số Đội phải từ 1 đến %d binh sĩ!" % max_sz}

	var u_map := {}
	for u in army.get_units():
		u_map[u.id] = u

	var cur_by_type := {
		CombatRules.UnitType.INFANTRY: [],
		CombatRules.UnitType.ARCHER: [],
		CombatRules.UnitType.CAVALRY: [],
	}
	for uid in sq.member_ids:
		var u: UnitState = u_map.get(uid)
		if u != null:
			(cur_by_type[u.type] as Array).append(uid)

	var new_members: Array[int] = []
	var added_ids: Array[int] = []
	var removed_ids: Array[int] = []

	for ut in [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY]:
		var want_ut := maxi(0, int(target_counts.get(ut, 0)))
		var cur_list: Array = cur_by_type[ut]
		# Keep leader first when trimming
		cur_list.sort_custom(func(a: int, b: int) -> bool:
			if a == sq.leader_id:
				return true
			if b == sq.leader_id:
				return false
			return a < b
		)
		if want_ut <= cur_list.size():
			for i in range(want_ut):
				new_members.append(int(cur_list[i]))
			for i in range(want_ut, cur_list.size()):
				removed_ids.append(int(cur_list[i]))
		else:
			for uid in cur_list:
				new_members.append(int(uid))
			var need := want_ut - cur_list.size()
			var avail := reserve_unit_ids_by_type(ut, army)
			if avail.size() < need:
				return {"ok": false, "reason": "Không đủ Quân Dự Bị để bổ sung vào Đội!"}
			for i in range(need):
				new_members.append(avail[i])
				added_ids.append(avail[i])

	for r_uid in removed_ids:
		sq.remove_member(r_uid)
		expedition_ids.erase(r_uid)
		var rt := ensure_unit_task(r_uid)
		rt["pool"] = Pool.GARRISON
		rt["squad_id"] = -1
		rt["post_id"] = -1
		rt["alert_id"] = -1
		rt["home_state"] = AssignState.GARRISON
		rt["state"] = AssignState.GARRISON
		rt["manual_override"] = false

	for a_uid in added_ids:
		sq.add_member(a_uid)
		var at := ensure_unit_task(a_uid)
		at["squad_id"] = sq.id
		if sq.role == Squad.Role.EXPEDITION:
			if not (a_uid in expedition_ids):
				expedition_ids.append(a_uid)
			at["pool"] = Pool.EXPEDITION
			at["post_id"] = -1
			at["home_state"] = AssignState.FOLLOW
			at["state"] = AssignState.FOLLOW
		else:
			at["pool"] = Pool.GUARD_SQUAD if sq.order_type == Squad.OrderType.GUARD_POST else Pool.GARRISON
			at["post_id"] = sq.post_id
			at["home_state"] = AssignState.GUARD if sq.order_type != Squad.OrderType.IN_CAMP else AssignState.GARRISON
			at["state"] = AssignState.MOVING_TO_POST if sq.order_type != Squad.OrderType.IN_CAMP else AssignState.GARRISON

	if new_name.strip_edges() != "":
		sq.name = new_name.strip_edges()
	_refresh_squad_slots(sq)
	if sq.role == Squad.Role.GARRISON:
		if sq.order_type == Squad.OrderType.LINE_FORMATION:
			sq.slot_map = compute_line_slots(sq.member_ids, sq.line_start, sq.line_end, sq.facing_dir, u_map, sq.leader_id, ground_clamp_fn)
		elif sq.order_type == Squad.OrderType.POINT_GUARD:
			sq.slot_map = compute_point_slots(sq.member_ids, sq.anchor_pos, sq.facing_dir, u_map, sq.leader_id, ground_clamp_fn)
	changed.emit()
	return {"ok": true, "reason": "✅ Đã cập nhật %s (%d binh sĩ)!" % [sq.name, sq.size()]}


func auto_group_reserve_into_squads(army: Army) -> Array[Squad]:
	var created: Array[Squad] = []
	if army == null:
		return created
	var max_sq := int(cfg.get("max_squads", 18))
	var max_sz := int(cfg.get("max_squad_size", 30))
	var inf := reserve_unit_ids_by_type(CombatRules.UnitType.INFANTRY, army)
	var cav := reserve_unit_ids_by_type(CombatRules.UnitType.CAVALRY, army)
	var arc := reserve_unit_ids_by_type(CombatRules.UnitType.ARCHER, army)
	var melee := []
	melee.append_array(inf)
	melee.append_array(cav)

	while squads.size() < max_sq and (not melee.is_empty() or not arc.is_empty()):
		var batch: Array[int] = []
		var want_melee := mini(maxi(6, int(max_sz * 6 / 10)), melee.size())
		for _i in range(want_melee):
			batch.append(int(melee.pop_front()))
		var want_arc := mini(max_sz - batch.size(), arc.size())
		for _i in range(want_arc):
			batch.append(int(arc.pop_front()))
		while batch.size() < max_sz and not melee.is_empty():
			batch.append(int(melee.pop_front()))
		while batch.size() < max_sz and not arc.is_empty():
			batch.append(int(arc.pop_front()))
		if batch.is_empty():
			break
		var sq := create_squad(batch, "", -1)
		if sq != null:
			created.append(sq)
	return created


func create_pure_squad(unit_type: int, army: Army, p_role: int = Squad.Role.GARRISON) -> Dictionary:
	if army == null:
		return {"ok": false, "reason": "Không tìm thấy quân đội!"}
	var avail := reserve_unit_ids_by_type(unit_type, army)
	if avail.is_empty():
		return {"ok": false, "reason": "Không còn Quân Dự Bị thuộc binh chủng này!"}
	var take := mini(max_squad_size(), avail.size())
	var label := "Bộ Binh" if unit_type == CombatRules.UnitType.INFANTRY else ("Cung Thủ" if unit_type == CombatRules.UnitType.ARCHER else "Kỵ Binh")
	var counts := {unit_type: take}
	return create_squad_by_counts(counts, army, "Đội %s #%d" % [label, _next_squad_id], p_role)


func set_all_squads_role(new_role: int, general_dist_to_camp: float = 0.0) -> int:
	var moved := 0
	for sid in squads.keys():
		var res := set_squad_role(int(sid), new_role, general_dist_to_camp)
		if bool(res.get("ok", false)):
			moved += 1
	return moved


func set_squad_role(squad_id: int, new_role: int, general_dist_to_camp: float = 0.0) -> Dictionary:
	if not squads.has(squad_id):
		return {"ok": false, "reason": "Không tìm thấy Đội!"}
	var sq: Squad = squads[squad_id]
	if sq.role == new_role:
		return {"ok": true, "reason": ""}
	if new_role == Squad.Role.EXPEDITION:
		if general_dist_to_camp > 45.0:
			return {"ok": false, "reason": "Tướng đang ở quá xa thành (>45m)! Hãy quay lại gần thành để đón %s đi Viễn chinh." % sq.name}
		var old_pid := sq.post_id
		sq.capture_deployment_snapshot()
		sq.role = Squad.Role.EXPEDITION
		sq.order_type = Squad.OrderType.IN_CAMP
		sq.post_id = -1
		sq.slot_map.clear()
		sq.player_pinned = false
		for uid in sq.member_ids:
			_clear_post_messenger_for_member(old_pid, uid)
			if not (uid in expedition_ids):
				expedition_ids.append(uid)
			var t := ensure_unit_task(uid)
			t["pool"] = Pool.EXPEDITION
			t["post_id"] = -1
			t["alert_id"] = -1
			t["home_state"] = AssignState.FOLLOW
			t["state"] = AssignState.FOLLOW
			t["manual_override"] = false
		changed.emit()
		return {"ok": true, "reason": "🏇 %s đã gia nhập Đội hình Viễn Chinh theo Tướng!" % sq.name}
	else:
		sq.role = Squad.Role.GARRISON
		sq.order_type = Squad.OrderType.IN_CAMP
		sq.post_id = -1
		sq.slot_map.clear()
		sq.player_pinned = true
		for uid in sq.member_ids:
			expedition_ids.erase(uid)
			var t := ensure_unit_task(uid)
			t["pool"] = Pool.GARRISON
			t["post_id"] = -1
			t["alert_id"] = -1
			t["home_state"] = AssignState.GARRISON
			t["state"] = AssignState.GARRISON
			t["manual_override"] = false
		changed.emit()
		return {"ok": true, "reason": "🏰 %s đã chuyển về Trực Thành phòng thủ!" % sq.name}


func assign_squad_to_post(squad_id: int, post_id: int) -> bool:
	if not squads.has(squad_id) or not posts.has(post_id):
		return false
	var sq: Squad = squads[squad_id]
	sq.role = Squad.Role.GARRISON
	sq.order_type = Squad.OrderType.GUARD_POST
	sq.post_id = post_id
	sq.anchor_pos = posts[post_id]["pos"]
	sq.slot_map.clear()
	sq.player_pinned = true
	sq.capture_deployment_snapshot()
	var idx := 0
	for uid in sq.member_ids:
		expedition_ids.erase(uid)
		var t := ensure_unit_task(uid)
		t["pool"] = Pool.GUARD_SQUAD
		t["squad_id"] = squad_id
		t["post_id"] = post_id
		t["slot_idx"] = idx
		t["home_state"] = AssignState.GUARD
		if int(t["state"]) != AssignState.RESPOND:
			t["state"] = AssignState.MOVING_TO_POST
		idx += 1
	changed.emit()
	return true


static func compute_line_slots(
	members: Array,
	p_start: Vector3,
	p_end: Vector3,
	facing_dir: Vector3,
	unit_states: Dictionary,
	leader_id: int = -1,
	ground_clamp_fn: Callable = Callable()
) -> Dictionary:
	var out: Dictionary = {}
	if members.is_empty():
		return out
	var flat_diff := Vector3(p_end.x - p_start.x, 0.0, p_end.z - p_start.z)
	var L_raw := flat_diff.length()
	var fdir := Vector3(facing_dir.x, 0.0, facing_dir.z)
	if fdir.length_squared() < 0.0001:
		fdir = Vector3(0.0, 0.0, -1.0)
	else:
		fdir = fdir.normalized()
	var u_vec := flat_diff.normalized() if L_raw > 0.01 else Vector3(-fdir.z, 0.0, fdir.x).normalized()
	var mid := Vector3((p_start.x + p_end.x) * 0.5, 0.0, (p_start.z + p_end.z) * 0.5)

	var front_units: Array[int] = []
	var back_units: Array[int] = []
	for uid_v in members:
		var uid := int(uid_v)
		var ust: UnitState = unit_states.get(uid)
		if ust != null and ust.type == CombatRules.UnitType.ARCHER:
			back_units.append(uid)
		else:
			front_units.append(uid)

	# Place lieutenant in center of front row if present
	if leader_id > 0 and (leader_id in front_units) and front_units.size() > 2:
		front_units.erase(leader_id)
		front_units.insert(front_units.size() / 2, leader_id)

	var place_row := func(row_uids: Array[int], row_offset: Vector3) -> void:
		var k := row_uids.size()
		if k == 0:
			return
		var spacing := clampf(L_raw / float(maxi(1, k - 1)), 1.4, 4.5) if k > 1 else 0.0
		var width := spacing * float(maxi(0, k - 1))
		for i in range(k):
			var p := mid + u_vec * (-width * 0.5 + float(i) * spacing) + row_offset
			if ground_clamp_fn.is_valid():
				p = ground_clamp_fn.call(p, fdir)
			out[row_uids[i]] = p

	place_row.call(front_units, Vector3.ZERO)
	var archer_offset := (-fdir * 3.0) if not front_units.is_empty() else Vector3.ZERO
	place_row.call(back_units, archer_offset)
	return out


static func compute_point_slots(
	members: Array,
	center: Vector3,
	facing_dir: Vector3,
	unit_states: Dictionary,
	leader_id: int = -1,
	ground_clamp_fn: Callable = Callable()
) -> Dictionary:
	var fdir := Vector3(facing_dir.x, 0.0, facing_dir.z)
	if fdir.length_squared() < 0.0001:
		fdir = Vector3(0.0, 0.0, -1.0)
	else:
		fdir = fdir.normalized()
	var right := Vector3(-fdir.z, 0.0, fdir.x).normalized()
	var span := maxf(4.0, float(mini(5, members.size())) * 1.8)
	return compute_line_slots(members, center - right * (span * 0.5), center + right * (span * 0.5), fdir, unit_states, leader_id, ground_clamp_fn)


func assign_squad_point(squad_id: int, pos: Vector3, facing_dir: Vector3, army: Army, ground_clamp_fn: Callable = Callable(), pin: bool = true) -> bool:
	if not squads.has(squad_id) or army == null:
		return false
	var sq: Squad = squads[squad_id]
	var u_map := {}
	for u in army.get_units():
		u_map[u.id] = u
	var fdir := Vector3(facing_dir.x, 0.0, facing_dir.z)
	if fdir.length_squared() < 0.0001:
		var out_v := Vector3(pos.x, 0.0, pos.z)
		fdir = out_v.normalized() if out_v.length_squared() > 0.01 else Vector3(0, 0, -1)
	else:
		fdir = fdir.normalized()

	var old_pid_pt := sq.post_id
	sq.role = Squad.Role.GARRISON
	sq.order_type = Squad.OrderType.POINT_GUARD
	sq.post_id = -1
	sq.anchor_pos = pos
	sq.line_start = pos
	sq.line_end = pos
	sq.facing_dir = fdir
	sq.player_pinned = pin
	sq.slot_map = compute_point_slots(sq.member_ids, pos, fdir, u_map, sq.leader_id, ground_clamp_fn)
	sq.capture_deployment_snapshot()
	for uid in sq.member_ids:
		_clear_post_messenger_for_member(old_pid_pt, uid)
		expedition_ids.erase(uid)
		var t := ensure_unit_task(uid)
		t["pool"] = Pool.GARRISON
		t["post_id"] = -1
		t["alert_id"] = -1
		t["home_state"] = AssignState.GUARD
		t["state"] = AssignState.MOVING_TO_POST
		t["manual_override"] = false
	changed.emit()
	return true


func assign_squad_line(squad_id: int, p_start: Vector3, p_end: Vector3, facing_dir: Vector3, army: Army, ground_clamp_fn: Callable = Callable(), pin: bool = true) -> bool:
	if not squads.has(squad_id) or army == null:
		return false
	var sq: Squad = squads[squad_id]
	var u_map := {}
	for u in army.get_units():
		u_map[u.id] = u
	var fdir := Vector3(facing_dir.x, 0.0, facing_dir.z)
	fdir = fdir.normalized() if fdir.length_squared() > 0.0001 else Vector3(0, 0, -1)

	var old_pid_ln := sq.post_id
	sq.role = Squad.Role.GARRISON
	sq.order_type = Squad.OrderType.LINE_FORMATION
	sq.post_id = -1
	sq.line_start = p_start
	sq.line_end = p_end
	sq.anchor_pos = (p_start + p_end) * 0.5
	sq.facing_dir = fdir
	sq.player_pinned = pin
	sq.slot_map = compute_line_slots(sq.member_ids, p_start, p_end, fdir, u_map, sq.leader_id, ground_clamp_fn)
	sq.capture_deployment_snapshot()
	for uid in sq.member_ids:
		_clear_post_messenger_for_member(old_pid_ln, uid)
		expedition_ids.erase(uid)
		var t := ensure_unit_task(uid)
		t["pool"] = Pool.GARRISON
		t["post_id"] = -1
		t["alert_id"] = -1
		t["home_state"] = AssignState.GUARD
		t["state"] = AssignState.MOVING_TO_POST
		t["manual_override"] = false
	changed.emit()
	return true


func recall_all_garrison_to_camp() -> int:
	var recalled := 0
	for sid in squads.keys():
		var sq: Squad = squads[sid]
		if sq.role != Squad.Role.GARRISON:
			continue
		var old_pid_rc := sq.post_id
		if sq.order_type != Squad.OrderType.IN_CAMP:
			sq.capture_deployment_snapshot()
			sq.order_type = Squad.OrderType.IN_CAMP
			sq.post_id = -1
			sq.slot_map.clear()
			sq.player_pinned = false
			recalled += 1
		for uid in sq.member_ids:
			_clear_post_messenger_for_member(old_pid_rc, uid)
			var t := ensure_unit_task(uid)
			t["pool"] = Pool.GARRISON
			t["post_id"] = -1
			t["alert_id"] = -1
			t["home_state"] = AssignState.GARRISON
			t["state"] = AssignState.GARRISON
			t["manual_override"] = false
	if recalled > 0:
		changed.emit()
	return recalled


func restore_previous_deployments(army: Army, ground_clamp_fn: Callable = Callable()) -> int:
	var restored := 0
	for sid in squads.keys():
		var sq: Squad = squads[sid]
		if sq.role != Squad.Role.GARRISON or sq.saved_deployment.is_empty():
			continue
		var sd := sq.saved_deployment
		var ot := int(sd.get("order_type", Squad.OrderType.IN_CAMP))
		if ot == Squad.OrderType.GUARD_POST:
			var pid := int(sd.get("post_id", -1))
			if pid > 0 and posts.has(pid):
				if assign_squad_to_post(sq.id, pid):
					restored += 1
		elif ot == Squad.OrderType.POINT_GUARD:
			var ap := Squad._vec3_from_arr(sd.get("anchor_pos", null), Vector3.ZERO)
			var fd := Squad._vec3_from_arr(sd.get("facing_dir", null), Vector3(0, 0, -1))
			if assign_squad_point(sq.id, ap, fd, army, ground_clamp_fn, true):
				restored += 1
		elif ot == Squad.OrderType.LINE_FORMATION:
			var ls := Squad._vec3_from_arr(sd.get("line_start", null), Vector3.ZERO)
			var le := Squad._vec3_from_arr(sd.get("line_end", null), Vector3.ZERO)
			var fd2 := Squad._vec3_from_arr(sd.get("facing_dir", null), Vector3(0, 0, -1))
			if assign_squad_line(sq.id, ls, le, fd2, army, ground_clamp_fn, true):
				restored += 1
	return restored


func _refresh_squad_slots(sq: Squad) -> void:
	var idx := 0
	for uid in sq.member_ids:
		var t := ensure_unit_task(uid)
		t["squad_id"] = sq.id
		t["post_id"] = sq.post_id
		t["slot_idx"] = idx
		idx += 1


func disband_squad(squad_id: int) -> void:
	if not squads.has(squad_id):
		return
	var sq: Squad = squads[squad_id]
	var old_pid := sq.post_id
	for uid in sq.member_ids:
		_clear_post_messenger_for_member(old_pid, uid)
		expedition_ids.erase(uid)
		var t := ensure_unit_task(uid)
		t["pool"] = Pool.GARRISON
		t["squad_id"] = -1
		t["post_id"] = -1
		t["alert_id"] = -1
		t["home_state"] = AssignState.GARRISON
		t["state"] = AssignState.GARRISON
		t["manual_override"] = false
	squads.erase(squad_id)
	changed.emit()


func appoint_lieutenant(unit: UnitState, hall_level: int, economy: Economy, squad_id: int = -1) -> Dictionary:
	if unit == null or unit.is_down():
		return {"ok": false, "reason": "Không thể bổ nhiệm lính đang gục!"}
	if unit.id in lieutenants:
		return {"ok": false, "reason": "Binh sĩ này đã là Phó chỉ huy!"}
	var lt_cfg: Dictionary = cfg.get("lieutenant", {})
	var min_lvl := int(lt_cfg.get("min_level", 2))
	if unit.level < min_lvl:
		return {"ok": false, "reason": "Cần nâng cấp lính lên Cấp ≥ %d trước khi bầu Phó chỉ huy!" % min_lvl}
	var max_lt := max_lieutenants(hall_level)
	if lieutenants.size() >= max_lt:
		return {"ok": false, "reason": "Nhà chính Cấp %d chỉ tối đa %d Phó chỉ huy!" % [hall_level, max_lt]}
	var cost := int(lt_cfg.get("cost", 150))
	if economy == null or not economy.spend(cost):
		return {"ok": false, "reason": "Cần %d Vàng để bổ nhiệm Phó chỉ huy!" % cost}

	lieutenants.append(unit.id)
	unit.set_lieutenant(true)
	var target_sid := squad_id if squad_id > 0 else int(ensure_unit_task(unit.id)["squad_id"])
	if target_sid > 0 and squads.has(target_sid):
		var sq: Squad = squads[target_sid]
		sq.leader_id = unit.id
	changed.emit()
	return {"ok": true, "reason": "Đã bổ nhiệm Phó chỉ huy (+50% Máu, Hào quang +10% Công & Tốc đánh)!"}


func dismiss_lieutenant(unit: UnitState) -> void:
	if unit == null:
		return
	lieutenants.erase(unit.id)
	unit.set_lieutenant(false)
	for sid in squads.keys():
		var sq: Squad = squads[sid]
		if sq.leader_id == unit.id:
			sq.leader_id = -1
	changed.emit()


func aura_multipliers_for(
	unit_id: int,
	unit_pos: Vector3,
	unit_positions: Dictionary,
	unit_states: Dictionary
) -> Dictionary:
	var t: Dictionary = unit_tasks.get(unit_id, {})
	var sid := int(t.get("squad_id", -1))
	if sid <= 0 or not squads.has(sid):
		return {"dmg_mul": 1.0, "speed_mul": 1.0}
	var sq: Squad = squads[sid]
	if sq.leader_id <= 0 or not (sq.leader_id in lieutenants):
		return {"dmg_mul": 1.0, "speed_mul": 1.0}
	var leader_st: UnitState = unit_states.get(sq.leader_id)
	if leader_st == null or leader_st.is_down():
		return {"dmg_mul": 1.0, "speed_mul": 1.0}
	var leader_pos: Vector3 = unit_positions.get(sq.leader_id, Vector3(9999, 0, 9999))
	var lt_cfg: Dictionary = cfg.get("lieutenant", {})
	var aura_r := float(lt_cfg.get("aura_radius", 12.0))
	if unit_pos.distance_to(leader_pos) <= aura_r + 0.001:
		return {
			"dmg_mul": float(lt_cfg.get("dmg_mul", 1.1)),
			"speed_mul": float(lt_cfg.get("speed_mul", 1.1)),
		}
	return {"dmg_mul": 1.0, "speed_mul": 1.0}


func pick_responders(
	want_count: int,
	min_reserve: int,
	alert_pos: Vector3,
	units: Array,
	unit_positions: Dictionary,
	critical_squad_ids: Array = [],
	include_lieutenants: bool = false
) -> Array[int]:
	var out: Array[int] = []
	if want_count <= 0:
		return out

	var eligible: Array[Dictionary] = []
	var total_alive := 0
	for u_var in units:
		var u: UnitState = u_var
		if u == null or u.is_down():
			continue
		total_alive += 1
		var t := ensure_unit_task(u.id)
		var sid := int(t["squad_id"])
		if sid in critical_squad_ids:
			continue
		if (u.id in lieutenants) and not include_lieutenants:
			continue
		var upos: Vector3 = unit_positions.get(u.id, Vector3.ZERO)
		eligible.append({
			"id": u.id,
			"type": u.type,
			"dist": upos.distance_to(alert_pos),
		})

	var max_can_send := maxi(0, total_alive - maxi(0, min_reserve))
	var target_n := mini(want_count, mini(max_can_send, eligible.size()))
	if target_n <= 0:
		return out

	eligible.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) < float(b["dist"])
	)

	var melee_pool: Array[int] = []
	var ranged_pool: Array[int] = []
	for item in eligible:
		if int(item["type"]) == CombatRules.UnitType.ARCHER:
			ranged_pool.append(int(item["id"]))
		else:
			melee_pool.append(int(item["id"]))

	# Balance ~1:1 melee and ranged among nearest units
	var mi := 0
	var ri := 0
	while out.size() < target_n and (mi < melee_pool.size() or ri < ranged_pool.size()):
		if mi < melee_pool.size() and out.size() < target_n:
			out.append(melee_pool[mi])
			mi += 1
		if ri < ranged_pool.size() and out.size() < target_n:
			out.append(ranged_pool[ri])
			ri += 1

	return out


func dispatch_to_alert(alert_id: int, alert_pos: Vector3, unit_ids: Array, is_manual: bool = false) -> int:
	var sent := 0
	for raw_id in unit_ids:
		var uid := int(raw_id)
		var t := ensure_unit_task(uid)
		if int(t["state"]) != AssignState.RESPOND:
			var cur_st := int(t["state"])
			if cur_st == AssignState.MOVING_TO_POST or cur_st == AssignState.GUARD or cur_st == AssignState.ENGAGE:
				t["home_state"] = AssignState.GUARD if int(t["post_id"]) > 0 else AssignState.GARRISON
			elif int(t["pool"]) == Pool.EXPEDITION:
				t["home_state"] = AssignState.FOLLOW
			else:
				t["home_state"] = AssignState.GARRISON
		t["state"] = AssignState.RESPOND
		t["alert_id"] = alert_id
		t["alert_pos"] = alert_pos
		if is_manual:
			t["manual_override"] = true
		sent += 1
	if sent > 0:
		changed.emit()
	return sent


func on_alert_resolved(alert_id: int) -> void:
	var any_changed := false
	for uid in unit_tasks.keys():
		var t: Dictionary = unit_tasks[uid]
		if int(t["state"]) == AssignState.RESPOND and int(t["alert_id"]) == alert_id:
			t["alert_id"] = -1
			t["manual_override"] = false
			if int(t["home_state"]) == AssignState.GUARD:
				var sid := int(t.get("squad_id", -1))
				var sq_ok := sid > 0 and squads.has(sid) and (squads[sid] as Squad).order_type in [Squad.OrderType.POINT_GUARD, Squad.OrderType.LINE_FORMATION]
				if (int(t["post_id"]) > 0 and posts.has(int(t["post_id"]))) or sq_ok:
					t["state"] = AssignState.MOVING_TO_POST
				else:
					t["state"] = AssignState.GARRISON
			elif int(t["pool"]) == Pool.EXPEDITION:
				t["state"] = AssignState.FOLLOW
			else:
				t["state"] = AssignState.GARRISON
			any_changed = true
	if any_changed:
		changed.emit()


func check_lieutenant_auto_intercept(
	alert: Dictionary,
	unit_positions: Dictionary,
	unit_states: Dictionary
) -> int:
	var apos: Vector3 = alert.get("pos", Vector3.ZERO)
	var epow := float(alert.get("enemy_power", 0.0))
	var aid := int(alert.get("id", -1))
	if aid < 0:
		return 0
	var total_sent := 0
	for sid in squads.keys():
		var sq: Squad = squads[sid]
		if sq.leader_id <= 0 or sq.post_id <= 0 or not posts.has(sq.post_id):
			continue
		var leader_st: UnitState = unit_states.get(sq.leader_id)
		if leader_st == null or leader_st.is_down():
			continue
		var ppos: Vector3 = posts[sq.post_id]["pos"]
		if ppos.distance_to(apos) > 40.0:
			continue
		var sq_pow := 0.0
		var active_members: Array[int] = []
		for uid in sq.member_ids:
			var ust: UnitState = unit_states.get(uid)
			var ut := ensure_unit_task(uid)
			if ust != null and not ust.is_down() and int(ut["state"]) != AssignState.RESPOND:
				sq_pow += Power.unit_power(ust.type, ust.level, ust.weapon_level, ust.armor_level, uid == sq.leader_id)
				active_members.append(uid)
		if not active_members.is_empty() and epow <= sq_pow * 1.20:
			total_sent += dispatch_to_alert(aid, apos, active_members)
	return total_sent


func to_save_dict() -> Dictionary:
	var sq_list: Array = []
	for sid in squads.keys():
		var sq: Squad = squads[sid]
		sq_list.append(sq.to_dict())
	var post_list: Array = []
	for pid in posts.keys():
		var p: Dictionary = posts[pid]
		var pos: Vector3 = p["pos"]
		post_list.append({
			"id": int(p["id"]),
			"pos": [pos.x, pos.y, pos.z],
			"rot": int(p["rot"]),
			"building_id": int(p.get("building_id", -1)),
			"level": clampi(int(p.get("level", 1)), 1, 3),
			"hp": int(p.get("hp", 700)),
			"max_hp": int(p.get("max_hp", 700)),
			"paid": p.get("paid", {}),
		})
	return {
		"lieutenants": lieutenants.duplicate(),
		"expedition_ids": expedition_ids.duplicate(),
		"squads": sq_list,
		"posts": post_list,
		"commander_delegated": commander_delegated,
	}


func load_save_dict(d: Dictionary, army: Army, ground_clamp_fn: Callable = Callable()) -> void:
	squads.clear()
	posts.clear()
	lieutenants.clear()
	expedition_ids.clear()
	unit_tasks.clear()
	_next_squad_id = 1
	_next_post_id = 1
	commander_delegated = bool(d.get("commander_delegated", false))

	for pv in d.get("posts", []):
		var pd: Dictionary = pv
		var parr: Array = pd.get("pos", [0, 0, 0])
		var ppos := Vector3(float(parr[0]), float(parr[1]), float(parr[2]))
		var pid := int(pd.get("id", 1))
		var plvl := clampi(int(pd.get("level", 1)), 1, 3)
		var rpid := register_post(ppos, int(pd.get("rot", 0)), int(pd.get("building_id", -1)), pid, plvl, pd.get("paid", {}))
		if rpid > 0 and posts.has(rpid):
			var mhp := int(pd.get("max_hp", post_level_cfg(plvl).get("max_hp", 700)))
			posts[rpid]["max_hp"] = mhp
			posts[rpid]["hp"] = clampi(int(pd.get("hp", mhp)), 1, mhp)

	var u_by_id: Dictionary = {}
	if army != null:
		for u in army.get_units():
			u_by_id[u.id] = u
			u.set_lieutenant(false)

	for ev in d.get("expedition_ids", []):
		var eid := int(ev)
		if u_by_id.has(eid) and not (eid in expedition_ids):
			expedition_ids.append(eid)
			ensure_unit_task(eid)

	for ltv in d.get("lieutenants", []):
		var lid := int(ltv)
		if u_by_id.has(lid):
			lieutenants.append(lid)
			var lu: UnitState = u_by_id[lid]
			lu.set_lieutenant(true)

	var squad_member_set: Dictionary = {}
	for sqv in d.get("squads", []):
		var sq := Squad.from_dict(sqv)
		var valid_members: Array[int] = []
		for uid in sq.member_ids:
			if u_by_id.has(uid):
				valid_members.append(uid)
				squad_member_set[uid] = true
		sq.member_ids = valid_members
		if not (sq.leader_id in valid_members):
			sq.leader_id = -1
		if not sq.member_ids.is_empty():
			squads[sq.id] = sq
			_next_squad_id = maxi(_next_squad_id, sq.id + 1)
			if sq.role == Squad.Role.EXPEDITION:
				for uid in sq.member_ids:
					if not (uid in expedition_ids):
						expedition_ids.append(uid)
					var et := ensure_unit_task(uid)
					et["pool"] = Pool.EXPEDITION
					et["squad_id"] = sq.id
					et["post_id"] = -1
					et["home_state"] = AssignState.FOLLOW
					et["state"] = AssignState.FOLLOW
				_refresh_squad_slots(sq)
			elif sq.order_type == Squad.OrderType.GUARD_POST and sq.post_id > 0 and posts.has(sq.post_id):
				assign_squad_to_post(sq.id, sq.post_id)
			elif sq.order_type == Squad.OrderType.LINE_FORMATION:
				_refresh_squad_slots(sq)
				sq.slot_map = compute_line_slots(sq.member_ids, sq.line_start, sq.line_end, sq.facing_dir, u_by_id, sq.leader_id, ground_clamp_fn)
				for uid in sq.member_ids:
					var lt_task := ensure_unit_task(uid)
					lt_task["pool"] = Pool.GARRISON
					lt_task["squad_id"] = sq.id
					lt_task["home_state"] = AssignState.GUARD
					lt_task["state"] = AssignState.MOVING_TO_POST
			elif sq.order_type == Squad.OrderType.POINT_GUARD:
				_refresh_squad_slots(sq)
				sq.slot_map = compute_point_slots(sq.member_ids, sq.anchor_pos, sq.facing_dir, u_by_id, sq.leader_id, ground_clamp_fn)
				for uid in sq.member_ids:
					var pt_task := ensure_unit_task(uid)
					pt_task["pool"] = Pool.GARRISON
					pt_task["squad_id"] = sq.id
					pt_task["home_state"] = AssignState.GUARD
					pt_task["state"] = AssignState.MOVING_TO_POST
			else:
				sq.order_type = Squad.OrderType.IN_CAMP
				sq.post_id = -1
				_refresh_squad_slots(sq)
				for uid in sq.member_ids:
					var ct := ensure_unit_task(uid)
					ct["pool"] = Pool.GARRISON
					ct["squad_id"] = sq.id
					ct["home_state"] = AssignState.GARRISON
					ct["state"] = AssignState.GARRISON

	# Migrate legacy loose expedition_ids (from pre-M39 saves) into Expedition squads (<=10 each)
	var loose_exp: Array[int] = []
	for eid in expedition_ids:
		if not squad_member_set.has(eid) and u_by_id.has(eid):
			loose_exp.append(eid)
	var exp_idx := 1
	while not loose_exp.is_empty() and squads.size() < int(cfg.get("max_squads", 12)):
		var batch: Array[int] = []
		for _i in range(mini(10, loose_exp.size())):
			batch.append(int(loose_exp.pop_front()))
		var m_sq := create_squad(batch, "Đội Viễn Chinh %d" % exp_idx, -1)
		if m_sq != null:
			set_squad_role(m_sq.id, Squad.Role.EXPEDITION, 0.0)
			exp_idx += 1
	changed.emit()
