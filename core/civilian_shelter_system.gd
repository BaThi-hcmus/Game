class_name CivilianShelterSystem
extends RefCounted

signal alarm_changed(active: bool, manual: bool)
signal worker_killed_permanently(worker_uid: int, kind: String)
signal worker_wounded(worker_uid: int, kind: String)
signal worker_recovered(worker_uid: int, kind: String)
signal shelter_collapsed(shelter_bid: int, ejected_uids: Array)

enum CivState {
	WORKING = 0,
	EVACUATING = 1,
	SHELTERED = 2,
	EXPOSED = 3,
	WOUNDED = 4,
	DEAD = 5,
}

var cfg: Dictionary = {}
var manual_alarm: bool = false
var evacuation_active: bool = false
var raid_permanent_deaths: int = 0

# uid -> {"uid": int, "kind": String, "hp": int, "max_hp": int, "state": int, "shelter_bid": int, "wounded_left": float}
var civilians: Dictionary = {}
# bid -> {"bid": int, "pos": Vector3, "door_pos": Vector3, "rot": int, "capacity": int, "occupants": Array[int], "reserved": Array[int]}
var shelters: Dictionary = {}


func _init(custom_cfg: Dictionary = {}) -> void:
	if not custom_cfg.is_empty():
		cfg = custom_cfg.duplicate(true)
	elif FileAccess.file_exists("res://config/shelter.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.open("res://config/shelter.json", FileAccess.READ).get_as_text())
		if parsed is Dictionary:
			cfg = parsed


func evac_warning_sec() -> float:
	return float(cfg.get("evac_warning_sec", 20.0))


func threat_radius() -> float:
	return float(cfg.get("threat_radius", 60.0))


func sprint_multiplier() -> float:
	return float(cfg.get("sprint_multiplier", 1.35))


func door_enter_radius() -> float:
	return float(cfg.get("door_enter_radius", 2.4))


func raider_chase_civilian_range() -> float:
	return float(cfg.get("raider_chase_civilian_range", 6.5))


func max_permanent_deaths_per_raid() -> int:
	return int(cfg.get("max_permanent_deaths_per_raid", 2))


func wounded_recovery_sec() -> float:
	return float(cfg.get("wounded_recovery_sec", 45.0))


func shelter_capacity_for_level(level: int) -> int:
	var cap_map: Dictionary = cfg.get("shelter_capacity", {"1": 12, "2": 24, "3": 40})
	return int(cap_map.get(str(clampi(level, 1, 3)), 12))


func max_hp_for_kind(kind: String) -> int:
	var hp_map: Dictionary = cfg.get("worker_hp", {"woodcutter": 80, "miner": 80, "workshop": 80, "builder": 110})
	return int(hp_map.get(kind, 80))


func reset_raid_death_counter() -> void:
	raid_permanent_deaths = 0


func register_civilian(uid: int, kind: String) -> Dictionary:
	var mhp := max_hp_for_kind(kind)
	var entry := {
		"uid": uid,
		"kind": kind,
		"hp": mhp,
		"max_hp": mhp,
		"state": CivState.WORKING,
		"shelter_bid": -1,
		"wounded_left": 0.0,
	}
	civilians[uid] = entry
	return entry


func unregister_civilian(uid: int) -> void:
	_release_shelter_slot(uid)
	civilians.erase(uid)


func _release_shelter_slot(uid: int) -> void:
	if not civilians.has(uid):
		return
	var bid := int(civilians[uid].get("shelter_bid", -1))
	if bid > 0 and shelters.has(bid):
		var sh: Dictionary = shelters[bid]
		(sh["occupants"] as Array).erase(uid)
		(sh["reserved"] as Array).erase(uid)
	civilians[uid]["shelter_bid"] = -1


static func compute_shelter_door_pos(center_pos: Vector3, rot_deg: int) -> Vector3:
	return center_pos + Vector3(0.0, 0.0, -4.15).rotated(Vector3.UP, deg_to_rad(float(rot_deg)))


func sync_shelters(buildings: Dictionary, building_positions: Dictionary) -> void:
	var valid_bids: Dictionary = {}
	for bid in buildings.keys():
		var b: Dictionary = buildings[bid]
		if str(b.get("type", "")) != "shelter":
			continue
		if bool(b.get("ruined", false)) or int(b.get("hp", 0)) <= 0 or float(b.get("build_left", 0.0)) > 0.0:
			continue
		var ib := int(bid)
		valid_bids[ib] = true
		var spos: Vector3 = building_positions.get(bid, Vector3.ZERO)
		var srot := int(b.get("rot", 0))
		var cap := shelter_capacity_for_level(int(b.get("level", 1)))
		var dpos := compute_shelter_door_pos(spos, srot)
		if not shelters.has(ib):
			var occ: Array[int] = []
			var resv: Array[int] = []
			shelters[ib] = {
				"bid": ib,
				"pos": spos,
				"door_pos": dpos,
				"rot": srot,
				"capacity": cap,
				"occupants": occ,
				"reserved": resv,
			}
		else:
			shelters[ib]["pos"] = spos
			shelters[ib]["door_pos"] = dpos
			shelters[ib]["rot"] = srot
			shelters[ib]["capacity"] = cap

	# Check collapsed/removed shelters and eject any occupants!
	var existing_ids := shelters.keys()
	for sbid_v in existing_ids:
		var sbid := int(sbid_v)
		if not valid_bids.has(sbid):
			var sh_old: Dictionary = shelters[sbid]
			var ejected: Array = []
			for u_occ in sh_old["occupants"]:
				var uid := int(u_occ)
				if civilians.has(uid) and int(civilians[uid]["state"]) == CivState.SHELTERED:
					civilians[uid]["state"] = CivState.EXPOSED
					civilians[uid]["shelter_bid"] = -1
					ejected.append(uid)
			for u_res in sh_old["reserved"]:
				var uid2 := int(u_res)
				if civilians.has(uid2) and int(civilians[uid2]["state"]) == CivState.EVACUATING:
					civilians[uid2]["state"] = CivState.EXPOSED
					civilians[uid2]["shelter_bid"] = -1
			shelters.erase(sbid)
			if not ejected.is_empty():
				shelter_collapsed.emit(sbid, ejected)


func toggle_manual_alarm() -> bool:
	manual_alarm = not manual_alarm
	return manual_alarm


func set_manual_alarm(enabled: bool) -> void:
	manual_alarm = enabled


func evaluate_alarm(
	raid_is_warning: bool,
	raid_countdown: float,
	raid_is_active: bool,
	nearest_enemy_dist_to_city: float
) -> bool:
	var auto_on := (
		(raid_is_warning and raid_countdown <= evac_warning_sec())
		or raid_is_active
		or (nearest_enemy_dist_to_city <= threat_radius())
	)
	var next_active := manual_alarm or auto_on
	if next_active != evacuation_active:
		evacuation_active = next_active
		if not evacuation_active:
			release_all_from_shelters()
		alarm_changed.emit(evacuation_active, manual_alarm)
	return evacuation_active


func release_all_from_shelters() -> void:
	for sbid in shelters.keys():
		(shelters[sbid]["occupants"] as Array).clear()
		(shelters[sbid]["reserved"] as Array).clear()
	for uid in civilians.keys():
		var civ: Dictionary = civilians[uid]
		var st := int(civ["state"])
		if st in [CivState.EVACUATING, CivState.SHELTERED, CivState.EXPOSED]:
			civ["state"] = CivState.WORKING
			civ["shelter_bid"] = -1
			civ["hp"] = int(civ["max_hp"])


func assign_shelter_target(uid: int, cur_pos: Vector3, fallback_huddle: Vector3 = Vector3(0.0, 0.0, 4.5)) -> Dictionary:
	if not civilians.has(uid):
		return {"has_shelter": false, "shelter_bid": -1, "target_pos": fallback_huddle}
	var civ: Dictionary = civilians[uid]
	var st := int(civ["state"])
	if st in [CivState.WOUNDED, CivState.DEAD]:
		return {"has_shelter": false, "shelter_bid": -1, "target_pos": cur_pos}
	if st == CivState.SHELTERED:
		var cur_sb := int(civ["shelter_bid"])
		if shelters.has(cur_sb):
			return {"has_shelter": true, "shelter_bid": cur_sb, "target_pos": shelters[cur_sb]["door_pos"]}
		civ["state"] = CivState.EXPOSED
		civ["shelter_bid"] = -1

	var cur_bid := int(civ.get("shelter_bid", -1))
	if cur_bid > 0 and shelters.has(cur_bid):
		var sh_cur: Dictionary = shelters[cur_bid]
		if (uid in sh_cur["reserved"]) or (uid in sh_cur["occupants"]):
			civ["state"] = CivState.EVACUATING
			return {"has_shelter": true, "shelter_bid": cur_bid, "target_pos": sh_cur["door_pos"]}

	# Find nearest shelter with open capacity (occupants + reserved < capacity)
	var best_bid := -1
	var best_d := INF
	for sbid in shelters.keys():
		var sh: Dictionary = shelters[sbid]
		var used := (sh["occupants"] as Array).size() + (sh["reserved"] as Array).size()
		if used >= int(sh["capacity"]):
			continue
		var dpos: Vector3 = sh["door_pos"]
		var d := cur_pos.distance_to(dpos)
		if d < best_d:
			best_d = d
			best_bid = int(sbid)

	if best_bid > 0:
		(shelters[best_bid]["reserved"] as Array).append(uid)
		civ["shelter_bid"] = best_bid
		civ["state"] = CivState.EVACUATING
		return {"has_shelter": true, "shelter_bid": best_bid, "target_pos": shelters[best_bid]["door_pos"]}

	civ["shelter_bid"] = -1
	civ["state"] = CivState.EXPOSED
	return {"has_shelter": false, "shelter_bid": -1, "target_pos": fallback_huddle}


func notify_arrived_at_shelter(uid: int) -> bool:
	if not civilians.has(uid):
		return false
	var civ: Dictionary = civilians[uid]
	var bid := int(civ.get("shelter_bid", -1))
	if bid <= 0 or not shelters.has(bid):
		civ["state"] = CivState.EXPOSED
		civ["shelter_bid"] = -1
		return false
	var sh: Dictionary = shelters[bid]
	(sh["reserved"] as Array).erase(uid)
	if (sh["occupants"] as Array).size() >= int(sh["capacity"]):
		civ["state"] = CivState.EXPOSED
		civ["shelter_bid"] = -1
		return false
	if not (uid in sh["occupants"]):
		(sh["occupants"] as Array).append(uid)
	civ["state"] = CivState.SHELTERED
	return true


func set_builder_working_in_raid(uid: int, has_safe_repair_job: bool, cur_pos: Vector3, fallback_pos: Vector3) -> Dictionary:
	if not civilians.has(uid):
		return {"working": has_safe_repair_job, "target_pos": fallback_pos}
	var civ: Dictionary = civilians[uid]
	var st := int(civ["state"])
	if st in [CivState.WOUNDED, CivState.DEAD]:
		return {"working": false, "target_pos": cur_pos}
	if not evacuation_active:
		if st in [CivState.SHELTERED, CivState.EVACUATING, CivState.EXPOSED]:
			_release_shelter_slot(uid)
			civ["state"] = CivState.WORKING
		return {"working": true, "target_pos": fallback_pos}

	if has_safe_repair_job:
		if st in [CivState.SHELTERED, CivState.EVACUATING, CivState.EXPOSED]:
			_release_shelter_slot(uid)
		civ["state"] = CivState.WORKING
		return {"working": true, "target_pos": cur_pos}

	var dest := assign_shelter_target(uid, cur_pos, fallback_pos)
	return {"working": false, "target_pos": dest["target_pos"], "has_shelter": dest["has_shelter"]}


func apply_damage_to_civilian(uid: int, amount: int) -> String:
	if amount <= 0 or not civilians.has(uid):
		return ""
	var civ: Dictionary = civilians[uid]
	var st := int(civ["state"])
	if st in [CivState.SHELTERED, CivState.WOUNDED, CivState.DEAD]:
		return ""
	civ["hp"] = maxi(0, int(civ["hp"]) - amount)
	if int(civ["hp"]) > 0:
		return "hit"

	_release_shelter_slot(uid)
	var kind := str(civ["kind"])
	var can_perm_die := (kind in ["woodcutter", "miner", "builder"]) and (raid_permanent_deaths < max_permanent_deaths_per_raid())
	if can_perm_die:
		raid_permanent_deaths += 1
		civ["state"] = CivState.DEAD
		worker_killed_permanently.emit(uid, kind)
		return "dead"

	civ["state"] = CivState.WOUNDED
	civ["wounded_left"] = wounded_recovery_sec()
	worker_wounded.emit(uid, kind)
	return "wounded"


func step_wounded(delta: float, raid_is_active: bool) -> void:
	if raid_is_active or delta <= 0.0:
		return
	for uid in civilians.keys():
		var civ: Dictionary = civilians[uid]
		if int(civ["state"]) == CivState.WOUNDED:
			civ["wounded_left"] = maxf(0.0, float(civ["wounded_left"]) - delta)
			if float(civ["wounded_left"]) <= 0.0:
				civ["hp"] = int(civ["max_hp"])
				civ["state"] = CivState.WORKING
				worker_recovered.emit(int(uid), str(civ["kind"]))


func shelter_occupancy(bid: int) -> Dictionary:
	if not shelters.has(bid):
		return {"occupied": 0, "capacity": 0}
	var sh: Dictionary = shelters[bid]
	return {
		"occupied": (sh["occupants"] as Array).size(),
		"capacity": int(sh["capacity"]),
	}


func exit_fan_position(bid: int, index_in_fan: int) -> Vector3:
	if not shelters.has(bid):
		return Vector3(0.0, 0.0, 4.5)
	var sh: Dictionary = shelters[bid]
	var dpos: Vector3 = sh["door_pos"]
	var srot := deg_to_rad(float(sh.get("rot", 0)))
	var outward := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, srot)
	var right := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, srot)
	var col := float((index_in_fan % 5) - 2) * 1.15
	var row := 0.8 + float(int(index_in_fan / 5)) * 1.1
	return dpos + outward * row + right * col


func summary_stats() -> Dictionary:
	var total_alive := 0
	var sheltered := 0
	var exposed := 0
	var wounded := 0
	for uid in civilians.keys():
		var st := int(civilians[uid]["state"])
		if st == CivState.DEAD:
			continue
		total_alive += 1
		if st == CivState.SHELTERED:
			sheltered += 1
		elif st == CivState.WOUNDED:
			wounded += 1
		elif evacuation_active:
			exposed += 1
	var total_cap := 0
	for sbid in shelters.keys():
		total_cap += int(shelters[sbid]["capacity"])
	return {
		"total_alive": total_alive,
		"sheltered": sheltered,
		"capacity": total_cap,
		"exposed": exposed,
		"wounded": wounded,
		"evacuation_active": evacuation_active,
		"manual_alarm": manual_alarm,
	}
