class_name GarrisonCommander
extends RefCounted

signal appointed_or_upgraded(new_level: int)
signal troops_dispatched(alert_id: int, unit_ids: Array, reason: String)
signal sos_requested(alert: Dictionary, enemy_power: float, garrison_power: float)
signal commander_downed
signal commander_recovered

enum State { UNAPPOINTED, STANDBY, ASSESSING, COMMANDING, DOWN }

var level: int = 0 # 0 = Unappointed, 1..3 = Appointed
var state: int = State.UNAPPOINTED
var max_hp: int = 450
var hp: int = 450
var home_pos: Vector3 = Vector3(4.2, 0.0, 4.2)

var reaction_timer: float = 0.0
var decision_cooldown_timer: float = 0.0
var sos_cooldown_timer: float = 0.0
var attack_cooldown: float = 0.0
var _battle_warm_timer: float = 0.0
var _last_sos_hall_low: bool = false
var _recover_quiet_timer: float = 0.0
var cfg: Dictionary = {}


func _init(custom_cfg: Dictionary = {}) -> void:
	if not custom_cfg.is_empty():
		cfg = custom_cfg.duplicate(true)
	elif FileAccess.file_exists("res://config/garrison.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.open("res://config/garrison.json", FileAccess.READ).get_as_text())
		if parsed is Dictionary:
			cfg = parsed


func level_cfg(lvl: int = -1) -> Dictionary:
	var target := level if lvl < 0 else lvl
	var lvls: Dictionary = cfg.get("levels", {})
	return lvls.get(str(clampi(target, 1, 3)), {})


func is_appointed() -> bool:
	return level >= 1


func is_active() -> bool:
	return level >= 1 and state != State.DOWN and state != State.UNAPPOINTED


func reaction_delay() -> float:
	if level <= 0:
		return 999.0
	return float(level_cfg(level).get("reaction_delay_sec", 10.0))


func decision_cooldown() -> float:
	if level <= 0:
		return 999.0
	return float(level_cfg(level).get("decision_cooldown_sec", 12.0))


func max_commit_ratio() -> float:
	if level <= 0:
		return 0.0
	return float(level_cfg(level).get("max_commit_ratio", 0.50))


func cap_threshold() -> float:
	if level <= 0:
		return 0.0
	return float(level_cfg(level).get("cap_threshold", 0.50))


func max_fronts() -> int:
	if level <= 0:
		return 0
	return int(level_cfg(level).get("max_fronts", 1))


func dispatch_speed_mul() -> float:
	if level <= 0:
		return 1.0
	return float(level_cfg(level).get("dispatch_speed_mul", 1.0))


func aura_multipliers(unit_pos: Vector3, hall_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	if not is_active() or level < 2:
		return {"dmg_mul": 1.0, "dr_mul": 1.0}
	var lc := level_cfg(level)
	var r := float(lc.get("aura_radius", 45.0))
	if Vector2(unit_pos.x - hall_pos.x, unit_pos.z - hall_pos.z).length() <= r + 0.01:
		return {
			"dmg_mul": float(lc.get("aura_dmg_mul", 1.0)),
			"dr_mul": float(lc.get("aura_dr_mul", 1.0)),
		}
	return {"dmg_mul": 1.0, "dr_mul": 1.0}


func next_upgrade_info() -> Dictionary:
	if level >= 3:
		return {}
	return level_cfg(level + 1)


func appoint_or_upgrade(
	hall_level: int,
	built_types: Array,
	economy: Economy,
	stockpile: Stockpile
) -> Dictionary:
	if level >= 3:
		return {"ok": false, "reason": "Đồn Trưởng đã đạt cấp tối đa (Cấp 3)!"}
	var nxt := level + 1
	var lc := level_cfg(nxt)
	if lc.is_empty():
		return {"ok": false, "reason": "Thiếu cấu hình Đồn Trưởng!"}

	var req_hall := int(lc.get("min_hall_level", 1))
	if hall_level < req_hall:
		return {"ok": false, "reason": "Cần nâng cấp Nhà chính lên Cấp %d trước!" % req_hall}

	var req_b := str(lc.get("require_building", ""))
	if req_b != "" and not (req_b in built_types):
		return {"ok": false, "reason": "Cần xây %s trong thành trước!" % GameCatalog.building_name(req_b)}

	var cost: Dictionary = lc.get("cost", {}).duplicate()
	var gold_cost := int(cost.get("gold", 0))
	cost.erase("gold")

	if economy == null or economy.banked < gold_cost:
		return {"ok": false, "reason": "Cần %d Vàng để bổ nhiệm/nâng cấp Đồn Trưởng Cấp %d!" % [gold_cost, nxt]}
	if stockpile == null or not stockpile.can_afford(cost):
		return {"ok": false, "reason": "Không đủ Ván gỗ / Đá khối / Thỏi sắt để nâng cấp Đồn Trưởng Cấp %d!" % nxt}

	if gold_cost > 0:
		economy.spend(gold_cost)
	if not cost.is_empty():
		stockpile.spend(cost)

	level = nxt
	max_hp = int(lc.get("hp", 450))
	hp = max_hp
	if state == State.UNAPPOINTED:
		state = State.STANDBY
	appointed_or_upgraded.emit(level)
	return {"ok": true, "reason": "🎖️ Đã bổ nhiệm/nâng cấp %s (Cấp %d)!" % [str(lc.get("name", "")), level]}


func take_damage(amount: int) -> void:
	if not is_active() or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	if hp <= 0:
		state = State.DOWN
		reaction_timer = 0.0
		decision_cooldown_timer = 0.0
		_recover_quiet_timer = 0.0
		commander_downed.emit()


func recover_after_battle() -> void:
	if level <= 0:
		return
	hp = max_hp
	_battle_warm_timer = 0.0
	if state == State.DOWN:
		state = State.STANDBY
		reaction_timer = 0.0
		decision_cooldown_timer = 0.0
		_last_sos_hall_low = false
		commander_recovered.emit()
	elif state == State.COMMANDING or state == State.ASSESSING:
		state = State.STANDBY
		reaction_timer = 0.0
		decision_cooldown_timer = 0.0
		_last_sos_hall_low = false


func step_recovery(delta: float, threats_in_city: bool) -> void:
	if level <= 0 or state != State.DOWN:
		return
	if threats_in_city:
		_recover_quiet_timer = 0.0
		return
	_recover_quiet_timer += delta
	if _recover_quiet_timer >= 5.0:
		recover_after_battle()


func step_ai(
	delta: float,
	alerts: Array,
	command_center: CommandCenter,
	army: Army,
	unit_positions: Dictionary,
	tower_power_near_fn: Callable = Callable(),
	town_hall_hp_frac: float = 1.0,
	delegated: bool = true
) -> void:
	if sos_cooldown_timer > 0.0:
		sos_cooldown_timer = maxf(0.0, sos_cooldown_timer - delta)
	if attack_cooldown > 0.0:
		attack_cooldown = maxf(0.0, attack_cooldown - delta)

	if not is_active():
		return

	if not delegated:
		if state == State.ASSESSING or state == State.COMMANDING:
			state = State.STANDBY
			reaction_timer = 0.0
			decision_cooldown_timer = 0.0
		return

	var max_alert_r := float(cfg.get("alert_radius_from_hall", 220.0))
	var valid_alerts: Array[Dictionary] = []
	for a_var in alerts:
		var a: Dictionary = a_var
		if bool(a.get("resolved", false)):
			continue
		var apos: Vector3 = a.get("pos", Vector3.ZERO)
		if Vector2(apos.x, apos.z).length() <= max_alert_r:
			valid_alerts.append(a)

	if valid_alerts.is_empty():
		if _battle_warm_timer > 0.0:
			_battle_warm_timer = maxf(0.0, _battle_warm_timer - delta)
		if state == State.ASSESSING or state == State.COMMANDING:
			state = State.STANDBY
			reaction_timer = 0.0
			decision_cooldown_timer = 0.0
			_last_sos_hall_low = false
		return

	if state == State.STANDBY:
		if _battle_warm_timer > 0.0:
			state = State.COMMANDING
			_battle_warm_timer = 35.0
			decision_cooldown_timer = decision_cooldown()
			_execute_dispatch(valid_alerts, command_center, army, unit_positions, tower_power_near_fn, town_hall_hp_frac)
			return
		state = State.ASSESSING
		reaction_timer = reaction_delay()
		return

	if state == State.ASSESSING:
		reaction_timer -= delta
		if reaction_timer > 0.0:
			return
		state = State.COMMANDING
		_battle_warm_timer = 35.0
		decision_cooldown_timer = decision_cooldown()
		_execute_dispatch(valid_alerts, command_center, army, unit_positions, tower_power_near_fn, town_hall_hp_frac)
		return

	if state == State.COMMANDING:
		_battle_warm_timer = 35.0
		decision_cooldown_timer -= delta
		if decision_cooldown_timer <= 0.0 or _has_unanswered_front(valid_alerts, command_center, army):
			decision_cooldown_timer = decision_cooldown()
			_execute_dispatch(valid_alerts, command_center, army, unit_positions, tower_power_near_fn, town_hall_hp_frac)


func _is_delegatable_garrison_unit(u: UnitState, command_center: CommandCenter, include_guard_posts: bool = false) -> bool:
	if u == null or u.is_down() or command_center == null:
		return false
	var t := command_center.ensure_unit_task(u.id)
	if int(t.get("pool", CommandCenter.Pool.GARRISON)) == CommandCenter.Pool.EXPEDITION:
		return false
	if int(t.get("state", 0)) == CommandCenter.AssignState.MESSENGER:
		return false
	var sid := int(t.get("squad_id", -1))
	if sid > 0 and command_center.squads.has(sid):
		var sq: Squad = command_center.squads[sid]
		if sq.role == Squad.Role.EXPEDITION:
			return false
		if sq.order_type == Squad.OrderType.GUARD_POST and not include_guard_posts:
			return false
		return true
	return int(t.get("pool", CommandCenter.Pool.GARRISON)) == CommandCenter.Pool.GARRISON


func _has_non_post_garrison(command_center: CommandCenter, army: Army) -> bool:
	if command_center == null or army == null:
		return false
	for u in army.get_units():
		if _is_delegatable_garrison_unit(u, command_center, false):
			return true
	return false


func _has_unanswered_front(valid_alerts: Array[Dictionary], command_center: CommandCenter, army: Army) -> bool:
	if command_center == null or army == null or valid_alerts.is_empty():
		return false
	var use_post_fallback := not _has_non_post_garrison(command_center, army)
	var garrison_total := 0
	var idle_available := 0
	var responding_by_alert: Dictionary = {}
	var total_responding := 0
	for u in army.get_units():
		if not _is_delegatable_garrison_unit(u, command_center, use_post_fallback):
			continue
		var t := command_center.ensure_unit_task(u.id)
		garrison_total += 1
		if int(t.get("state", CommandCenter.AssignState.GARRISON)) == CommandCenter.AssignState.RESPOND:
			total_responding += 1
			var aid := int(t.get("alert_id", -1))
			responding_by_alert[aid] = int(responding_by_alert.get(aid, 0)) + 1
		elif not bool(t.get("manual_override", false)):
			idle_available += 1
	var sorted_alerts := valid_alerts.duplicate()
	sorted_alerts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ah := bool(a.get("hitting_hall", false))
		var bh := bool(b.get("hitting_hall", false))
		if ah != bh:
			return ah
		if int(a.get("level", 0)) != int(b.get("level", 0)):
			return int(a.get("level", 0)) > int(b.get("level", 0))
		return Vector3(a["pos"]).length_squared() < Vector3(b["pos"]).length_squared()
	)
	var any_hall := false
	var check_n := mini(max_fronts(), sorted_alerts.size())
	for i in range(check_n):
		if bool(sorted_alerts[i].get("hitting_hall", false)):
			any_hall = true
	var max_allowed := garrison_total if any_hall else maxi(1, int(floor(float(garrison_total) * max_commit_ratio() + 0.0001)))
	var can_send_new := idle_available > 0 and total_responding < max_allowed
	var can_rebalance := check_n > 1 and total_responding > 1
	if not can_send_new and not can_rebalance:
		return false
	for i in range(check_n):
		var aid_chk := int(sorted_alerts[i].get("id", -1))
		if int(responding_by_alert.get(aid_chk, 0)) == 0:
			return true
	return false


func _execute_dispatch(
	valid_alerts: Array[Dictionary],
	command_center: CommandCenter,
	army: Army,
	unit_positions: Dictionary,
	tower_power_near_fn: Callable,
	town_hall_hp_frac: float
) -> void:
	if command_center == null or army == null:
		return

	# Sort alerts: Town Hall direct attack first, then highest level, then closest to Town Hall
	valid_alerts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ah := bool(a.get("hitting_hall", false))
		var bh := bool(b.get("hitting_hall", false))
		if ah != bh:
			return ah
		if int(a.get("level", 0)) != int(b.get("level", 0)):
			return int(a.get("level", 0)) > int(b.get("level", 0))
		return Vector3(a["pos"]).length_squared() < Vector3(b["pos"]).length_squared()
	)

	var fronts := mini(max_fronts(), valid_alerts.size())
	var active_fronts: Array[Dictionary] = []
	var total_enemy_pow := 0.0
	var any_hitting_hall := false
	for i in range(fronts):
		var a := valid_alerts[i]
		active_fronts.append(a)
		total_enemy_pow += float(a.get("enemy_power", 6.0))
		if bool(a.get("hitting_hall", false)):
			any_hitting_hall = true

	# Gather all delegatable Garrison units (Reserve + Garrison-role squads in camp / point-guard / line-formation;
	# plus Guard Post squads if Town Hall is hit or no non-post garrison exists). Never touch Expedition units!
	var use_post_fallback := any_hitting_hall or not _has_non_post_garrison(command_center, army)
	var garrison_units: Array[UnitState] = []
	var available_garrison: Array[UnitState] = []
	var total_garrison_pow := 0.0
	for u in army.get_units():
		if not _is_delegatable_garrison_unit(u, command_center, use_post_fallback):
			continue
		var t := command_center.ensure_unit_task(u.id)
		var upow := Power.unit_power(u.type, u.level, u.weapon_level, u.armor_level, u.id in command_center.lieutenants)
		garrison_units.append(u)
		total_garrison_pow += upow
		if not bool(t.get("manual_override", false)) and int(t.get("state", CommandCenter.AssignState.GARRISON)) != CommandCenter.AssignState.RESPOND:
			available_garrison.append(u)

	var tower_pow := float(tower_power_near_fn.call(active_fronts[0]["pos"])) if tower_power_near_fn.is_valid() else 0.0
	var eff_garrison_pow := maxf(1.0, total_garrison_pow + tower_pow)
	var pressure_r := total_enemy_pow / eff_garrison_pow

	var max_allowed := int(floor(float(garrison_units.size()) * max_commit_ratio() + 0.0001))
	if max_allowed == 0 and not garrison_units.is_empty():
		max_allowed = 1
	if any_hitting_hall:
		max_allowed = garrison_units.size()

	var already_responding := 0
	for u in garrison_units:
		var t := command_center.ensure_unit_task(u.id)
		if int(t.get("state", CommandCenter.AssignState.GARRISON)) == CommandCenter.AssignState.RESPOND:
			already_responding += 1
	var budget_slots := maxi(0, max_allowed - already_responding)

	var want_total := 0
	var need_sos := false
	if any_hitting_hall or town_hall_hp_frac < 0.60 or pressure_r > cap_threshold():
		want_total = budget_slots
		need_sos = true
	elif pressure_r <= 0.40:
		# Send a small balanced force ~1.35x enemy power (at least 2 if available)
		var target_pow := total_enemy_pow * 1.35
		var acc_pow := 0.0
		var need_cnt := 0
		for u in available_garrison:
			acc_pow += Power.unit_power(u.type, u.level, u.weapon_level, u.armor_level, false)
			need_cnt += 1
			if need_cnt >= 2 and acc_pow >= target_pow:
				break
		want_total = mini(budget_slots, maxi(mini(2, available_garrison.size()), need_cnt))
	else:
		var commit_frac := minf(max_commit_ratio(), 1.25 * pressure_r)
		var target_commit := int(ceil(float(garrison_units.size()) * commit_frac))
		want_total = mini(budget_slots, maxi(0, target_commit - already_responding))

	if want_total > 0 and not available_garrison.is_empty():
		var used_ids: Dictionary = {}
		for fi in range(active_fronts.size()):
			var fa := active_fronts[fi]
			var f_share := float(fa.get("enemy_power", 6.0)) / maxf(1.0, total_enemy_pow)
			var f_want := want_total if fi == active_fronts.size() - 1 else maxi(1, int(round(float(want_total) * f_share)))
			f_want = mini(f_want, want_total)
			var pool_left: Array[UnitState] = []
			for u in available_garrison:
				if not used_ids.has(u.id):
					pool_left.append(u)
			var picked := command_center.pick_responders(f_want, 0, fa["pos"], pool_left, unit_positions, [], true)
			if not picked.is_empty():
				for pid in picked:
					used_ids[pid] = true
				command_center.dispatch_to_alert(int(fa["id"]), fa["pos"], picked)
				want_total -= picked.size()
				troops_dispatched.emit(int(fa["id"]), picked, "Đồn Trưởng Cấp %d điều %d quân Đồn trú" % [level, picked.size()])

	# Rebalance across multiple active fronts if one front got all responders earlier and another front has 0
	if active_fronts.size() > 1:
		var resp_by_front: Dictionary = {}
		for fa in active_fronts:
			resp_by_front[int(fa["id"])] = []
		for u in garrison_units:
			var t := command_center.ensure_unit_task(u.id)
			if int(t.get("state", 0)) == CommandCenter.AssignState.RESPOND:
				var aid := int(t.get("alert_id", -1))
				if resp_by_front.has(aid):
					resp_by_front[aid].append(u)
		for fa in active_fronts:
			var target_aid := int(fa["id"])
			if (resp_by_front[target_aid] as Array).is_empty():
				var donor_aid := -1
				var donor_max := 1
				for other_aid in resp_by_front.keys():
					var cnt := (resp_by_front[other_aid] as Array).size()
					if cnt > donor_max:
						donor_max = cnt
						donor_aid = int(other_aid)
				if donor_aid > 0:
					var donor_list: Array = resp_by_front[donor_aid]
					var transfer_cnt := maxi(1, donor_list.size() / active_fronts.size())
					var target_pos: Vector3 = fa["pos"]
					donor_list.sort_custom(func(a: UnitState, b: UnitState) -> bool:
						var pa: Vector3 = unit_positions.get(a.id, Vector3.ZERO)
						var pb: Vector3 = unit_positions.get(b.id, Vector3.ZERO)
						return pa.distance_to(target_pos) < pb.distance_to(target_pos)
					)
					var moved_ids: Array[int] = []
					for i in range(mini(transfer_cnt, donor_list.size() - 1)):
						var mu: UnitState = donor_list[i]
						moved_ids.append(mu.id)
					if not moved_ids.is_empty():
						command_center.dispatch_to_alert(target_aid, target_pos, moved_ids)
						for mid in moved_ids:
							for j in range(donor_list.size() - 1, -1, -1):
								if (donor_list[j] as UnitState).id == mid:
									donor_list.remove_at(j)
									break
						troops_dispatched.emit(target_aid, moved_ids, "Đồn Trưởng Cấp %d điều chuyển %d quân sang hướng bị bỏ ngỏ" % [level, moved_ids.size()])

	var hall_crit := town_hall_hp_frac < 0.40 and not _last_sos_hall_low
	if need_sos and (sos_cooldown_timer <= 0.0 or hall_crit):
		sos_cooldown_timer = float(cfg.get("sos_cooldown_sec", 35.0))
		if town_hall_hp_frac < 0.40:
			_last_sos_hall_low = true
		sos_requested.emit(active_fronts[0], total_enemy_pow, eff_garrison_pow)


func to_save_dict() -> Dictionary:
	return {
		"level": level,
		"hp": hp,
		"max_hp": max_hp,
		"state": "DOWN" if state == State.DOWN else ("UNAPPOINTED" if level <= 0 else "STANDBY"),
	}


func load_save_dict(d: Dictionary) -> void:
	level = clampi(int(d.get("level", 0)), 0, 3)
	if level <= 0:
		state = State.UNAPPOINTED
		max_hp = 450
		hp = 450
		return
	var lc := level_cfg(level)
	max_hp = int(lc.get("hp", 450))
	hp = clampi(int(d.get("hp", max_hp)), 0, max_hp)
	state = State.DOWN if (str(d.get("state", "")) == "DOWN" or hp <= 0) else State.STANDBY
	reaction_timer = 0.0
	decision_cooldown_timer = 0.0
	sos_cooldown_timer = 0.0
