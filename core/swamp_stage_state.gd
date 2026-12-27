class_name SwampStageState
extends RefCounted

enum Result {
	ONGOING,
	VICTORY,
	DEFEAT,
}

const DAM_MAX_HP := 150
const DAM_DRAIN_DELAY_S := 10.0
const CARCASS_STIR_DIST := 3.0
const CARCASS_STIR_TIME_S := 3.0
const CARCASS_ATTRACT_RANGE := 40.0
const CARCASS_EAT_DURATION_S := 60.0
const ESCORT_PICKUP_DIST := 4.0
const IRON_REWARD := 10
const REPLAY_COOLDOWN_S := 300.0

var result: int = Result.ONGOING

# Dam
var dam_hp: int = DAM_MAX_HP
var dam_broken: bool = false
var dam_drain_timer: float = 0.0
var mud_drained: bool = false

# Carcass
var carcass_used: bool = false
var carcass_stir_timer: float = 0.0

# Blacksmith
var blacksmith_hp: int = 60
var blacksmith_pos: Vector3 = SwampTerrain.MOUND_CENTER
var escort_squad_id: int = -1

# Stats & Rewards
var general_hp: int = 300
var soldiers_lost: int = 0
var boss_killed: bool = false
var cooldown_remaining_s: float = 0.0
var reward_iron_granted: int = 0
var hit_counts: Dictionary = {"head": 0, "flank": 0, "tail": 0}


func record_hit_direction(dir_mult: float) -> void:
	if dir_mult < 0.5:
		hit_counts["head"] = int(hit_counts["head"]) + 1
	elif dir_mult > 1.1:
		hit_counts["tail"] = int(hit_counts["tail"]) + 1
	else:
		hit_counts["flank"] = int(hit_counts["flank"]) + 1


func hit_direction_ratios() -> Dictionary:
	var total := int(hit_counts["head"]) + int(hit_counts["flank"]) + int(hit_counts["tail"])
	if total <= 0:
		return {"head_pct": 0.0, "flank_pct": 0.0, "tail_pct": 0.0}
	return {
		"head_pct": float(hit_counts["head"]) * 100.0 / float(total),
		"flank_pct": float(hit_counts["flank"]) * 100.0 / float(total),
		"tail_pct": float(hit_counts["tail"]) * 100.0 / float(total),
	}


func step_cooldown(dt: float) -> void:
	if cooldown_remaining_s > 0.0:
		cooldown_remaining_s = maxf(0.0, cooldown_remaining_s - maxf(0.0, dt))


func to_save_dict() -> Dictionary:
	return {"cooldown_remaining_s": cooldown_remaining_s}


func load_save_dict(d: Dictionary) -> void:
	cooldown_remaining_s = maxf(0.0, float(d.get("cooldown_remaining_s", 0.0)))


func damage_dam(dmg: int) -> bool:
	if dam_broken:
		return false
	dam_hp = maxi(0, dam_hp - maxi(0, dmg))
	if dam_hp == 0:
		dam_broken = true
		dam_drain_timer = DAM_DRAIN_DELAY_S
		return true
	return false


func step_dam(dt: float) -> void:
	if dam_broken and not mud_drained:
		dam_drain_timer = maxf(0.0, dam_drain_timer - dt)
		if dam_drain_timer <= 0.0:
			mud_drained = true


func step_carcass(dt: float, nearest_ally_dist: float) -> bool:
	if carcass_used:
		return false
	if nearest_ally_dist <= CARCASS_STIR_DIST:
		carcass_stir_timer += dt
		if carcass_stir_timer >= CARCASS_STIR_TIME_S:
			carcass_used = true
			return true
	else:
		carcass_stir_timer = 0.0
	return false


func update_escort(ally_squads: Array) -> void:
	if escort_squad_id > 0:
		for s in ally_squads:
			if int(s.get("id", -1)) == escort_squad_id and int(s.get("alive_count", 0)) > 0:
				return
		escort_squad_id = -1

	for s in ally_squads:
		if int(s.get("alive_count", 0)) <= 0:
			continue
		var spos: Vector3 = s.get("position", Vector3.ZERO)
		if Vector2(spos.x - blacksmith_pos.x, spos.z - blacksmith_pos.z).length() <= ESCORT_PICKUP_DIST:
			escort_squad_id = int(s.get("id", -1))
			return


func evaluate_outcome() -> int:
	if result != Result.ONGOING:
		return result
	# Defeat takes precedence if both happen on the same frame.
	if blacksmith_hp <= 0 or general_hp <= 0:
		result = Result.DEFEAT
		return result
	if SwampTerrain.get_zone(blacksmith_pos, mud_drained) == SwampTerrain.Zone.DOCK:
		result = Result.VICTORY
		reward_iron_granted = IRON_REWARD
		cooldown_remaining_s = REPLAY_COOLDOWN_S
		return result
	return Result.ONGOING


func compute_stars() -> int:
	if result != Result.VICTORY:
		return 0
	var stars := 1
	if soldiers_lost <= 3:
		stars += 1
	if boss_killed:
		stars += 1
	return stars
