class_name RepairSystem
extends RefCounted

signal building_repaired(id: int)
signal material_shortage(id: int, resource_id: String)

var auto_repair: bool = true
var manual_queue: Dictionary = {} # bid -> true (priority_override)
var cfg: Dictionary = {}
var builder_mastery_mul: float = 1.0


func _init(custom_cfg: Dictionary = {}) -> void:
	if not custom_cfg.is_empty():
		cfg = custom_cfg.duplicate(true)
	elif FileAccess.file_exists("res://config/repair.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.open("res://config/repair.json", FileAccess.READ).get_as_text())
		if parsed is Dictionary:
			cfg = parsed


func max_builders_for_hall(hall_level: int) -> int:
	var by_hall: Dictionary = cfg.get("builders_by_hall", {"1": 2, "2": 3, "3": 4})
	return int(by_hall.get(str(clampi(hall_level, 1, 3)), 4))


const HUT_SPEED_BONUS := {1: 0.15, 2: 0.30, 3: 0.45}
const HUT_COST_DISCOUNT := {1: 0.10, 2: 0.15, 3: 0.20}


func highest_active_builder_hut_level(buildings: Dictionary) -> int:
	var best := 0
	for bid in buildings.keys():
		var b: Dictionary = buildings[bid]
		if str(b.get("type", "")) == "builder_hut" and not bool(b.get("ruined", false)) and float(b.get("build_left", 0.0)) <= 0.0:
			best = maxi(best, clampi(int(b.get("level", 1)), 1, 3))
	return best


func builder_hut_speed_multiplier(buildings: Dictionary) -> float:
	var lvl := highest_active_builder_hut_level(buildings)
	if lvl <= 0:
		return 1.0
	return 1.0 + float(HUT_SPEED_BONUS.get(lvl, 0.0))


func builder_hut_cost_multiplier(buildings: Dictionary) -> float:
	var lvl := highest_active_builder_hut_level(buildings)
	if lvl <= 0:
		return 1.0
	return clampf(1.0 - float(HUT_COST_DISCOUNT.get(lvl, 0.0)), 0.5, 1.0)


func builder_idle_slot_pos(
	builder_idx: int,
	buildings: Dictionary,
	building_positions: Dictionary,
	fallback_center: Vector3 = Vector3.ZERO
) -> Vector3:
	var hut_ids: Array[int] = []
	for bid in buildings.keys():
		var b: Dictionary = buildings[bid]
		if str(b.get("type", "")) == "builder_hut" and not bool(b.get("ruined", false)) and float(b.get("build_left", 0.0)) <= 0.0:
			hut_ids.append(int(bid))
	hut_ids.sort()
	if hut_ids.is_empty():
		return fallback_center + Vector3(float((builder_idx % 4) - 1.5) * 1.4, 0.0, 3.2 + float(int(builder_idx / 4)) * 1.35)
	var chosen_bid: int = hut_ids[builder_idx % hut_ids.size()]
	var local_i: int = int(builder_idx / hut_ids.size())
	var hpos: Vector3 = building_positions.get(chosen_bid, fallback_center)
	var hrot: float = deg_to_rad(float(buildings[chosen_bid].get("rot", 0)))
	var front := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, hrot)
	var right := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, hrot)
	var col := float((local_i % 3) - 1) * 1.15
	var row := 2.45 + float(int(local_i / 3)) * 1.15
	return hpos + front * row + right * col


func builder_cost() -> int:
	return int(cfg.get("builder_cost", 40))


func repair_cost_for(btype: String, level: int, hp: int, max_hp: int, mul: float = 0.5) -> Dictionary:
	var out: Dictionary = {}
	if hp >= max_hp or max_hp <= 0:
		return out
	var missing_frac := clampf(float(max_hp - maxi(0, hp)) / float(max_hp), 0.0, 1.0)
	var base_cost: Dictionary = Construction.COSTS.get(btype, {}).get(maxi(1, level), {})
	for k in base_cost.keys():
		if str(k) == "gold":
			continue
		var amt := int(ceil(float(base_cost[k]) * mul * missing_frac))
		if amt > 0:
			out[str(k)] = amt
	return out


func work_total_for(btype: String, level: int, hp: int, max_hp: int) -> float:
	if hp >= max_hp or max_hp <= 0:
		return 0.0
	var missing_frac := clampf(float(max_hp - maxi(0, hp)) / float(max_hp), 0.0, 1.0)
	var bt_map: Dictionary = cfg.get("base_time", {})
	var base_t := float(bt_map.get(btype, 15.0))
	var lf_step := float(cfg.get("level_factor_step", 0.5))
	var level_factor := 1.0 + lf_step * float(maxi(1, level) - 1)
	return base_t * level_factor * missing_frac


func rate_for_workers(n_workers: int) -> float:
	if n_workers <= 0:
		return 0.0
	var exp_val := float(cfg.get("rate_exponent", 0.85))
	return pow(float(n_workers), exp_val)


func time_needed(btype: String, level: int, hp: int, max_hp: int, n_workers: int) -> float:
	if n_workers <= 0:
		return INF
	var wt := work_total_for(btype, level, hp, max_hp)
	if wt <= 0.0:
		return 0.0
	return wt / rate_for_workers(mini(n_workers, worker_cap_for(btype)))


func worker_cap_for(btype: String) -> int:
	var wc_map: Dictionary = cfg.get("worker_cap", {})
	if wc_map.has(btype):
		return int(wc_map[btype])
	if btype.begins_with("wall_"):
		return 2
	if btype.begins_with("gate_"):
		return 3
	if btype == "town_hall":
		return 6
	if btype in ["watchtower", "guard_post"]:
		return 3
	return 4


func priority_score(b: Dictionary, world_pos: Vector3 = Vector3.ZERO) -> float:
	var btype: String = str(b.get("type", ""))
	var tw_map: Dictionary = cfg.get("type_weight", {})
	var w := float(tw_map.get(btype, 3.0))
	if not tw_map.has(btype):
		if btype == "town_hall": w = 6.0
		elif btype.begins_with("gate_") or btype == "watchtower": w = 5.0
		elif btype.begins_with("wall_") or btype == "guard_post": w = 4.0
		else: w = 3.0
	var max_hp := maxi(1, int(b.get("max_hp", 500)))
	var hp := clampi(int(b.get("hp", max_hp)), 0, max_hp)
	var missing_frac := float(max_hp - hp) / float(max_hp)
	var override_bonus := 1000.0 if manual_queue.has(int(b.get("id", -1))) else 0.0
	return override_bonus + w * 100.0 + missing_frac * 30.0 - world_pos.length() * 0.2


func is_site_safe(site_pos: Vector3, enemies: Array, radius: float = -1.0) -> bool:
	var r := radius if radius > 0.0 else float(cfg.get("danger_radius", 20.0))
	for e in enemies:
		if int(e.get("hp", 0)) <= 0:
			continue
		var epos: Vector3 = e.get("position", Vector3.ZERO)
		if site_pos.distance_to(epos) <= r:
			return false
	return true


func queue_repair(bid: int) -> void:
	manual_queue[bid] = true


func queue_all_damaged(buildings: Dictionary) -> int:
	var cnt := 0
	for bid in buildings.keys():
		var b: Dictionary = buildings[bid]
		if int(b.get("hp", 0)) < int(b.get("max_hp", 0)):
			manual_queue[int(bid)] = true
			cnt += 1
	return cnt


func missing_material_for_building(b: Dictionary, stockpile: Stockpile, buildings: Dictionary = {}) -> String:
	if stockpile == null:
		return ""
	var max_hp := maxi(1, int(b.get("max_hp", 500)))
	var cur_hp := clampi(int(b.get("hp", max_hp)), 0, max_hp)
	if cur_hp >= max_hp:
		return ""
	var btype := str(b.get("type", ""))
	var lvl := maxi(1, int(b.get("level", 1)))
	var start_hp := int(b.get("repair_start_hp", cur_hp))
	var cur_prog := float(b.get("repair_progress", 0.0))
	var paid_map: Dictionary = b.get("repair_paid", {})
	var cost_mul := 0.5 * (builder_hut_cost_multiplier(buildings) if not buildings.is_empty() else 1.0)
	var total_cost := repair_cost_for(btype, lvl, start_hp, max_hp, cost_mul)
	var next_milestone := minf(1.0, (floorf(cur_prog * 20.0) + 1.0) / 20.0)
	for res_id in total_cost.keys():
		var rk := str(res_id)
		var tot := int(total_cost[res_id])
		var already_paid := int(paid_map.get(rk, 0))
		if already_paid >= tot:
			continue
		if already_paid == 0 and stockpile.stored(rk) < 1:
			return rk
		var target_paid := int(ceil(float(tot) * next_milestone - 0.0001))
		if target_paid > already_paid and stockpile.stored(rk) < (target_paid - already_paid):
			return rk
	return ""


func assign_builders(
	buildings: Dictionary,
	building_positions: Dictionary,
	builder_positions: Array,
	enemies: Array,
	raid_active: bool = false,
	current_assignments: Array = [],
	stockpile: Stockpile = null
) -> Dictionary:
	var assignments: Dictionary = {}
	for bi in range(builder_positions.size()):
		assignments[bi] = -1
	if builder_positions.is_empty():
		return assignments

	var danger_r := float(cfg.get("danger_radius", 20.0))
	var safe_auto_r := float(cfg.get("safe_radius_auto", 40.0))

	var cand_by_id: Dictionary = {}
	var candidates: Array[Dictionary] = []
	var max_priority_tier := 0
	for bid in buildings.keys():
		var b: Dictionary = buildings[bid]
		if float(b.get("build_left", 0.0)) > 0.0:
			continue
		var hp := int(b.get("hp", 0))
		var mhp := int(b.get("max_hp", 0))
		if hp >= mhp or mhp <= 0:
			manual_queue.erase(int(bid))
			continue
		var is_manual := manual_queue.has(int(bid))
		if not auto_repair and not is_manual:
			continue
		var bpos: Vector3 = building_positions.get(bid, Vector3.ZERO)
		var check_r := danger_r if (not raid_active or is_manual) else safe_auto_r
		if not is_site_safe(bpos, enemies, check_r):
			continue
		if stockpile != null and missing_material_for_building(b, stockpile, buildings) != "":
			continue
		var sc := priority_score(b, bpos)
		var tier := 2 if is_manual else (1 if int(bid) == 1 else 0)
		max_priority_tier = maxi(max_priority_tier, tier)
		var c_entry := {
			"id": int(bid),
			"type": str(b.get("type", "")),
			"pos": bpos,
			"score": sc,
			"tier": tier,
		}
		candidates.append(c_entry)
		cand_by_id[int(bid)] = c_entry

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["id"]) != int(b["id"]) and absf(float(a["score"]) - float(b["score"])) > 0.001:
			return float(a["score"]) > float(b["score"])
		return int(a["id"]) < int(b["id"])
	)

	var assigned_counts: Dictionary = {}
	var free_builders: Array[int] = []

	# 1. Keep sticky assignments so builders finish their current wall/building instead of ping-ponging
	for bi in range(builder_positions.size()):
		var cur_bid := int(current_assignments[bi]) if bi < current_assignments.size() else -1
		if cur_bid > 0 and cand_by_id.has(cur_bid):
			var c_info: Dictionary = cand_by_id[cur_bid]
			var cap := worker_cap_for(str(c_info["type"]))
			var cur_cnt := int(assigned_counts.get(cur_bid, 0))
			if cur_cnt < cap and int(c_info["tier"]) >= max_priority_tier:
				assignments[bi] = cur_bid
				assigned_counts[cur_bid] = cur_cnt + 1
				continue
		free_builders.append(bi)

	# 2. Assign remaining free builders to highest-priority targets with open slots
	for cand in candidates:
		if free_builders.is_empty():
			break
		var bid := int(cand["id"])
		var cap := worker_cap_for(str(cand["type"]))
		var already := int(assigned_counts.get(bid, 0))
		var need := maxi(0, cap - already)
		if need <= 0:
			continue
		var cpos: Vector3 = cand["pos"]
		free_builders.sort_custom(func(i1: int, i2: int) -> bool:
			return builder_positions[i1].distance_to(cpos) < builder_positions[i2].distance_to(cpos)
		)
		var take := mini(need, free_builders.size())
		for t in range(take):
			var chosen_bi: int = free_builders[0]
			free_builders.remove_at(0)
			assignments[chosen_bi] = bid
			assigned_counts[bid] = int(assigned_counts.get(bid, 0)) + 1

	return assignments


func step_building_repair(
	b: Dictionary,
	n_workers_on_site: int,
	delta: float,
	stockpile: Stockpile,
	construction: Construction = null
) -> Dictionary:
	var max_hp := maxi(1, int(b.get("max_hp", 500)))
	var cur_hp := clampi(int(b.get("hp", max_hp)), 0, max_hp)
	if cur_hp >= max_hp:
		b.erase("repair_progress")
		b.erase("repair_start_hp")
		b.erase("repair_paid")
		manual_queue.erase(int(b.get("id", -1)))
		return {"completed": true, "waiting_material": false}
	if n_workers_on_site <= 0 or delta <= 0.0:
		return {"completed": false, "waiting_material": false}

	var btype := str(b.get("type", ""))
	var lvl := maxi(1, int(b.get("level", 1)))
	if not b.has("repair_start_hp"):
		b["repair_start_hp"] = cur_hp
		b["repair_progress"] = 0.0
		b["repair_paid"] = {}

	var start_hp := int(b["repair_start_hp"])
	var all_bldgs: Dictionary = construction.buildings if construction != null else {}
	var cost_mul := 0.5 * (builder_hut_cost_multiplier(all_bldgs) if not all_bldgs.is_empty() else 1.0)
	var speed_mul := (builder_hut_speed_multiplier(all_bldgs) if not all_bldgs.is_empty() else 1.0) * maxf(1.0, builder_mastery_mul)
	var total_cost := repair_cost_for(btype, lvl, start_hp, max_hp, cost_mul)
	var work_total := maxf(0.5, work_total_for(btype, lvl, start_hp, max_hp))
	var capped_n := mini(n_workers_on_site, worker_cap_for(btype))
	var next_prog := clampf(float(b["repair_progress"]) + rate_for_workers(capped_n) * speed_mul * delta / work_total, 0.0, 1.0)

	# Incremental material payment every 5% milestone
	var paid_map: Dictionary = b.get("repair_paid", {})
	var milestone := floorf(next_prog * 20.0) / 20.0
	if next_prog >= 0.999:
		milestone = 1.0

	var needed_now: Dictionary = {}
	for res_id in total_cost.keys():
		var target_paid := int(ceil(float(total_cost[res_id]) * milestone - 0.0001))
		var already_paid := int(paid_map.get(res_id, 0))
		if target_paid > already_paid:
			needed_now[res_id] = target_paid - already_paid

	if not needed_now.is_empty() and stockpile != null:
		if not stockpile.can_afford(needed_now):
			for rk in needed_now.keys():
				if stockpile.stored(str(rk)) < int(needed_now[rk]):
					material_shortage.emit(int(b.get("id", -1)), str(rk))
					break
			return {"completed": false, "waiting_material": true}
		stockpile.spend(needed_now)
		for rk in needed_now.keys():
			paid_map[rk] = int(paid_map.get(rk, 0)) + int(needed_now[rk])
		b["repair_paid"] = paid_map

	b["repair_progress"] = next_prog
	b["hp"] = clampi(int(round(float(start_hp) + float(max_hp - start_hp) * next_prog)), start_hp, max_hp)

	if next_prog >= 0.999 or int(b["hp"]) >= max_hp:
		b["hp"] = max_hp
		b["ruined"] = false
		b.erase("repair_progress")
		b.erase("repair_start_hp")
		b.erase("repair_paid")
		var bid := int(b.get("id", -1))
		manual_queue.erase(bid)
		if construction != null and bid > 0:
			construction.set_ruined_passable(bid, false)
		building_repaired.emit(bid)
		return {"completed": true, "waiting_material": false}

	return {"completed": false, "waiting_material": false}


func quick_repair(id: int, construction: Construction, stockpile: Stockpile) -> bool:
	if construction == null or not construction.buildings.has(id):
		return false
	var b: Dictionary = construction.buildings[id]
	var btype := str(b.get("type", ""))
	if btype == "town_hall":
		return false
	var mhp := int(b.get("max_hp", 500))
	var hp := int(b.get("hp", mhp))
	if hp >= mhp:
		return false
	var mul := 0.5 * float(cfg.get("quick_repair_cost_mul", 2.0))
	var cost := repair_cost_for(btype, int(b.get("level", 1)), hp, mhp, mul)
	if stockpile != null and not stockpile.can_afford(cost):
		return false
	if stockpile != null and not cost.is_empty():
		stockpile.spend(cost)
	b["hp"] = mhp
	b["ruined"] = false
	b.erase("repair_progress")
	b.erase("repair_start_hp")
	b.erase("repair_paid")
	manual_queue.erase(id)
	construction.set_ruined_passable(id, false)
	building_repaired.emit(id)
	return true


func estimate_summary(buildings: Dictionary, total_builders: int, stockpile: Stockpile = null) -> Dictionary:
	var count := 0
	var total_work := 0.0
	var blocked_btype := ""
	var missing_res := ""
	for bid in buildings.keys():
		var b: Dictionary = buildings[bid]
		var hp := int(b.get("hp", 0))
		var mhp := int(b.get("max_hp", 0))
		if hp < mhp and float(b.get("build_left", 0.0)) <= 0.0:
			count += 1
			var miss := missing_material_for_building(b, stockpile, buildings)
			if miss != "":
				if blocked_btype == "" or int(bid) == 1:
					blocked_btype = str(b.get("type", ""))
					missing_res = miss
			else:
				total_work += work_total_for(str(b.get("type", "")), int(b.get("level", 1)), hp, mhp)
	var est_sec := 0.0
	if total_work > 0.0 and total_builders > 0:
		var speed_mul := builder_hut_speed_multiplier(buildings) * maxf(1.0, builder_mastery_mul)
		est_sec = total_work / maxf(1.0, rate_for_workers(total_builders) * speed_mul)
	return {
		"damaged_count": count,
		"eta_sec": est_sec,
		"blocked_btype": blocked_btype,
		"missing_res": missing_res,
	}
