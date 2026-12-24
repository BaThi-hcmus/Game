class_name RaidDirector
extends RefCounted

signal raid_warning(wave: int, countdown: float, directions: Array, is_major: bool)
signal raid_started(wave: int, groups: Array, is_major: bool)
signal raid_group_due(group: Dictionary)
signal raid_ended(won: bool, reward_gold: int)

enum State { IDLE, WARNING, ACTIVE, COOLDOWN }

var state: int = State.IDLE
var next_wave: int = 1
var adapt_mul: float = 1.0
var mercy_active: bool = false
var difficulty_mul: float = 1.0
var play_time_sec: float = 0.0
var countdown: float = 0.0
var active_elapsed: float = 0.0
var cooldown_left: float = 0.0

var planned_groups: Array[Dictionary] = []
var planned_directions: Array[int] = []
var current_is_major: bool = false
var last_budget: float = 30.0
var cfg: Dictionary = {}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(seed_val: int = 12345, custom_cfg: Dictionary = {}) -> void:
	rng.seed = seed_val
	if not custom_cfg.is_empty():
		cfg = custom_cfg.duplicate(true)
	elif FileAccess.file_exists("res://config/raids.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.open("res://config/raids.json", FileAccess.READ).get_as_text())
		if parsed is Dictionary:
			cfg = parsed
	difficulty_mul = float(cfg.get("difficulty_mul", 1.0))


func ratio_for_wave(wave: int) -> float:
	var start_r := float(cfg.get("ratio_start", 0.45))
	var step_r := float(cfg.get("ratio_step", 0.07))
	var max_r := float(cfg.get("ratio_max", 1.0))
	return clampf(start_r + step_r * float(maxi(1, wave) - 1), start_r, max_r)


func max_enemies_for_wave(wave: int) -> int:
	var me: Dictionary = cfg.get("max_enemies", {})
	var base_n := int(me.get("base", 14))
	var per_w := int(me.get("per_wave", 2))
	var cap_n := int(me.get("cap", 40))
	return mini(base_n + per_w * maxi(1, wave), cap_n)


func is_major_wave(wave: int = -1) -> bool:
	var w := next_wave if wave <= 0 else wave
	var interval := maxi(2, int(cfg.get("major_wave_interval", 3)))
	return w >= interval and (w % interval) == 0


func compute_raid_budget(garrison_power: float, total_power: float, wave: int = -1) -> float:
	var w := next_wave if wave <= 0 else wave
	if is_major_wave(w):
		return compute_budget(maxf(garrison_power, total_power), w)
	var min_b := float(cfg.get("min_budget", 24.0))
	var mercy := float(cfg.get("mercy_mul", 0.6)) if mercy_active else 1.0
	# Normal raids are harassments scaled strictly so an appointed GarrisonCommander can handle them without a full wipe
	var normal_ratio := clampf(0.32 + 0.012 * float(maxi(1, w) - 1), 0.32, 0.48)
	var home_p := maxf(45.0, garrison_power)
	var raw := home_p * normal_ratio * difficulty_mul * clampf(adapt_mul, 0.7, 1.15) * mercy
	return clampf(maxf(min_b, raw), min_b, home_p * 0.52 * difficulty_mul)


func compute_budget(player_power: float, wave: int = -1) -> float:
	var w := next_wave if wave <= 0 else wave
	var min_b := float(cfg.get("min_budget", 30.0))
	var mercy := float(cfg.get("mercy_mul", 0.6)) if mercy_active else 1.0
	var raw := player_power * ratio_for_wave(w) * difficulty_mul * adapt_mul * mercy
	var hard_cap := maxf(min_b, player_power * 1.0 * difficulty_mul * 1.3)
	return clampf(maxf(min_b, raw), min_b, hard_cap)


func _weights_for_wave(wave: int) -> Dictionary:
	if wave <= 2:
		return {"MELEE": 1.0, "RANGED": 0.0, "BRUTE": 0.0}
	elif wave <= 4:
		return {"MELEE": 0.70, "RANGED": 0.30, "BRUTE": 0.0}
	elif wave <= 6:
		return {"MELEE": 0.55, "RANGED": 0.25, "BRUTE": 0.20}
	return {"MELEE": 0.50, "RANGED": 0.25, "BRUTE": 0.25}


func compose(budget: float, wave: int = -1) -> Dictionary:
	var w := next_wave if wave <= 0 else wave
	var target_b := maxf(12.0, budget)
	var weights := _weights_for_wave(w)
	var counts := {
		"MELEE": int(round(target_b * float(weights["MELEE"]) / Power.enemy_power("MELEE"))),
		"RANGED": int(round(target_b * float(weights["RANGED"]) / Power.enemy_power("RANGED"))),
		"BRUTE": int(round(target_b * float(weights["BRUTE"]) / Power.enemy_power("BRUTE"))),
	}

	# Compress count if exceeding concurrent enemy cap by upgrading 4 MELEE -> 1 BRUTE
	var cap_n := max_enemies_for_wave(w)
	while (int(counts["MELEE"]) + int(counts["RANGED"]) + int(counts["BRUTE"])) > cap_n and int(counts["MELEE"]) >= 4:
		counts["MELEE"] = int(counts["MELEE"]) - 4
		counts["BRUTE"] = int(counts["BRUTE"]) + 1

	# Fit total power strictly inside [0.90, 1.10] * target_b
	var guard_iters := 0
	while Power.group_enemy_power(counts) > target_b * 1.10 and guard_iters < 60:
		guard_iters += 1
		if int(counts["RANGED"]) > 0:
			counts["RANGED"] = int(counts["RANGED"]) - 1
		elif int(counts["MELEE"]) > 1:
			counts["MELEE"] = int(counts["MELEE"]) - 1
		elif int(counts["BRUTE"]) > 0:
			counts["BRUTE"] = int(counts["BRUTE"]) - 1
			counts["MELEE"] = int(counts["MELEE"]) + 2
		else:
			break

	guard_iters = 0
	while Power.group_enemy_power(counts) < target_b * 0.90 and guard_iters < 60:
		guard_iters += 1
		var deficit := target_b - Power.group_enemy_power(counts)
		if deficit >= 5.5:
			counts["MELEE"] = int(counts["MELEE"]) + 1
		else:
			counts["RANGED"] = int(counts["RANGED"]) + 1

	if int(counts["MELEE"]) + int(counts["RANGED"]) + int(counts["BRUTE"]) <= 0:
		counts["MELEE"] = 1
	return counts


func direction_count_for_wave(wave: int, force_normal: bool = false) -> int:
	if force_normal or not is_major_wave(wave):
		return 1 if wave <= 8 else 2
	if wave <= 5:
		return 1
	elif wave <= 11:
		return 2
	return 3


func pick_directions(count: int) -> Array[int]:
	var pool: Array[int] = [0, 1, 2, 3]
	var out: Array[int] = []
	var want := clampi(count, 1, 4)
	for i in range(want):
		var pick_i := rng.randi_range(0, pool.size() - 1)
		out.append(pool[pick_i])
		pool.remove_at(pick_i)
	return out


func plan_groups(player_power: float, wave: int = -1, prechosen_dirs: Array[int] = [], explicit_budget: float = -1.0) -> Array[Dictionary]:
	var w := next_wave if wave <= 0 else wave
	var total_b := explicit_budget if explicit_budget > 0.0 else compute_budget(player_power, w)
	last_budget = total_b
	var dcount := direction_count_for_wave(w, explicit_budget > 0.0 and not is_major_wave(w))
	var dirs: Array[int] = prechosen_dirs.duplicate() if not prechosen_dirs.is_empty() else pick_directions(dcount)
	planned_directions = dirs.duplicate()

	var total_cap := max_enemies_for_wave(w)
	var per_group_cap := maxi(4, int(ceil(float(total_cap) / float(maxi(1, dirs.size())))))

	var groups: Array[Dictionary] = []
	for i in range(dirs.size()):
		var share := 1.0
		if dirs.size() == 2:
			share = 0.55 if i == 0 else 0.45
		elif dirs.size() >= 3:
			share = 0.55 if i == 0 else (0.45 / float(dirs.size() - 1))
		var g_budget := maxf(12.0, total_b * share)
		var g_counts := compose(g_budget, w)
		while (int(g_counts["MELEE"]) + int(g_counts["RANGED"]) + int(g_counts["BRUTE"])) > per_group_cap and int(g_counts["MELEE"]) >= 5:
			g_counts["MELEE"] = int(g_counts["MELEE"]) - 5
			g_counts["BRUTE"] = int(g_counts["BRUTE"]) + 1
		groups.append({
			"index": i,
			"direction": dirs[i],
			"delay": float(i) * 20.0,
			"budget": g_budget,
			"counts": g_counts,
			"spawned": false,
		})
	planned_groups = groups
	return groups


func trigger_warning(player_power: float, custom_warning_sec: float = -1.0, garrison_power: float = -1.0) -> void:
	if state == State.ACTIVE or state == State.WARNING:
		return
	current_is_major = is_major_wave(next_wave)
	var dcount := direction_count_for_wave(next_wave, not current_is_major)
	planned_directions = pick_directions(dcount)
	var home_p := player_power if garrison_power < 0.0 else garrison_power
	last_budget = compute_raid_budget(home_p, player_power, next_wave)
	var default_w := float(cfg.get("major_warning_sec", 90.0)) if current_is_major else float(cfg.get("warning_sec", 60.0))
	countdown = custom_warning_sec if custom_warning_sec >= 0.0 else default_w
	state = State.WARNING
	raid_warning.emit(next_wave, countdown, planned_directions, current_is_major)


func start_active(player_power: float, garrison_power: float = -1.0) -> Array[Dictionary]:
	current_is_major = is_major_wave(next_wave)
	if planned_directions.is_empty():
		planned_directions = pick_directions(direction_count_for_wave(next_wave, not current_is_major))
	var home_p := player_power if garrison_power < 0.0 else garrison_power
	var budget := compute_raid_budget(home_p, player_power, next_wave)
	plan_groups(player_power, next_wave, planned_directions, budget)
	state = State.ACTIVE
	active_elapsed = 0.0
	raid_started.emit(next_wave, planned_groups, current_is_major)
	for g in planned_groups:
		if float(g["delay"]) <= 0.001 and not bool(g["spawned"]):
			g["spawned"] = true
			raid_group_due.emit(g)
	return planned_groups


func step(delta: float, player_power: float, hall_level: int, garrison_power: float = -1.0) -> void:
	play_time_sec += delta
	if state == State.IDLE:
		var min_sec := float(cfg.get("first_raid_min_play_sec", 450.0))
		var min_pow := float(cfg.get("min_power", 60.0))
		if play_time_sec >= min_sec and hall_level >= 2 and player_power >= min_pow:
			trigger_warning(player_power, -1.0, garrison_power)
	elif state == State.COOLDOWN:
		cooldown_left = maxf(0.0, cooldown_left - delta)
		if cooldown_left <= 0.0:
			state = State.IDLE
			if hall_level >= 2 and player_power >= float(cfg.get("min_power", 60.0)):
				trigger_warning(player_power, -1.0, garrison_power)
	elif state == State.WARNING:
		countdown = maxf(0.0, countdown - delta)
		if countdown <= 0.0:
			start_active(player_power, garrison_power)
	elif state == State.ACTIVE:
		active_elapsed += delta
		for g in planned_groups:
			if not bool(g["spawned"]) and active_elapsed + 0.0001 >= float(g["delay"]):
				g["spawned"] = true
				raid_group_due.emit(g)


func evaluate_adaptation(won: bool, alive_frac: float, damage_frac: float) -> void:
	var ad: Dictionary = cfg.get("adapt", {})
	var min_a := float(ad.get("min", 0.7))
	var max_a := float(ad.get("max", 1.3))
	if not won:
		adapt_mul = clampf(adapt_mul * float(ad.get("lose", 0.85)), min_a, max_a)
		mercy_active = true
		return
	mercy_active = false
	if alive_frac >= 0.70 and damage_frac <= 0.10:
		adapt_mul = clampf(adapt_mul * float(ad.get("win_big", 1.10)), min_a, max_a)
	elif alive_frac < 0.40 or damage_frac > 0.35:
		adapt_mul = clampf(adapt_mul * float(ad.get("win_hard", 0.90)), min_a, max_a)


func finish_raid(
	won: bool,
	killed_count: int,
	alive_frac: float,
	damage_frac: float,
	economy: Economy,
	stockpile: Stockpile,
	construction: Construction = null
) -> int:
	evaluate_adaptation(won, alive_frac, damage_frac)
	var reward := 0
	if won:
		reward = mini(300, 40 * next_wave + 3 * maxi(0, killed_count))
		if economy != null:
			economy.banked += reward
			economy.gold_changed.emit(economy.banked, economy.pending)
		if stockpile != null:
			var bonus_res := "wood" if (next_wave % 2 == 1) else "stone"
			stockpile.add_stored(bonus_res, 15)
		next_wave += 1
	else:
		var loss_frac := float(cfg.get("lose_resource_loss", 0.2))
		if stockpile != null:
			for id in Stockpile.IDS:
				var cur := stockpile.stored(id)
				var loss := int(floor(float(cur) * loss_frac))
				if loss > 0:
					stockpile.spend({id: loss})
		if construction != null and construction.buildings.has(1):
			var th: Dictionary = construction.buildings[1]
			var th_max := int(th.get("max_hp", 1500))
			th["hp"] = maxi(1, int(round(float(th_max) * float(cfg.get("town_hall_hp_after_lose", 0.25)))))
			th["ruined"] = false

	var cd_arr: Array = cfg.get("cooldown_sec", [300, 450])
	var cd_min := float(cd_arr[0]) if cd_arr.size() > 0 else 300.0
	var cd_max := float(cd_arr[1]) if cd_arr.size() > 1 else 450.0
	cooldown_left = rng.randf_range(cd_min, cd_max)
	planned_groups.clear()
	planned_directions.clear()
	state = State.COOLDOWN
	raid_ended.emit(won, reward)
	return reward


func to_save_dict() -> Dictionary:
	return {
		"state": "WARNING" if (state == State.WARNING or state == State.ACTIVE) else ("COOLDOWN" if state == State.COOLDOWN else "IDLE"),
		"next_wave": next_wave,
		"adapt_mul": adapt_mul,
		"mercy_active": mercy_active,
		"play_time_sec": play_time_sec,
		"countdown": 30.0 if state == State.ACTIVE else countdown,
		"cooldown_left": cooldown_left,
		"directions": planned_directions.duplicate(),
	}


func load_save_dict(d: Dictionary) -> void:
	next_wave = maxi(1, int(d.get("next_wave", 1)))
	adapt_mul = clampf(float(d.get("adapt_mul", 1.0)), 0.7, 1.3)
	mercy_active = bool(d.get("mercy_active", false))
	play_time_sec = maxf(0.0, float(d.get("play_time_sec", 0.0)))
	cooldown_left = maxf(0.0, float(d.get("cooldown_left", 0.0)))
	planned_directions.clear()
	for dv in d.get("directions", []):
		planned_directions.append(int(dv))
	var st_str := str(d.get("state", "IDLE"))
	if st_str == "WARNING":
		state = State.WARNING
		countdown = maxf(15.0, float(d.get("countdown", 30.0)))
	elif st_str == "COOLDOWN" and cooldown_left > 0.0:
		state = State.COOLDOWN
	else:
		state = State.IDLE
