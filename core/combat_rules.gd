class_name CombatRules
extends RefCounted

enum UnitType { NONE, INFANTRY, ARCHER, CAVALRY }
enum Command { ADVANCE, HOLD, RETREAT, HARVEST }

const LEVEL_STEP := 0.2
const COUNTER_MULT := 1.5
const NEUTRAL_MULT := 1.0
const MELEE_CONE_COS := 0.7071067811865476 # cos(45 deg) -> 90 deg cone
const GENERAL_ATTACK_RANGE := 2.0
const ADVANCE_GENERAL_RADIUS := 12.0


static func level_multiplier(level: int) -> float:
	return 1.0 + LEVEL_STEP * float(maxi(1, level) - 1)


static func is_counter(attacker_type: int, target_type: int) -> bool:
	if attacker_type == UnitType.INFANTRY and target_type == UnitType.CAVALRY:
		return true
	if attacker_type == UnitType.CAVALRY and target_type == UnitType.ARCHER:
		return true
	if attacker_type == UnitType.ARCHER and target_type == UnitType.INFANTRY:
		return true
	return false


static func counter_multiplier(attacker_type: int, target_type: int) -> float:
	if is_counter(attacker_type, target_type):
		return COUNTER_MULT
	return NEUTRAL_MULT


static func damage(base: int, level: int, attacker_type: int, target_type: int, weapon: int = 0) -> int:
	var w_mult: float = 1.0 + 0.1 * float(maxi(0, weapon))
	var raw: float = float(base) * level_multiplier(level) * w_mult * counter_multiplier(attacker_type, target_type)
	return int(floor(raw + 0.5))


static func max_hp(base: int, level: int, armor: int = 0) -> int:
	var a_mult: float = 1.0 + 0.1 * float(maxi(0, armor))
	var raw: float = float(base) * level_multiplier(level) * a_mult
	return int(floor(raw + 0.5))


static func in_range(from: Vector3, to: Vector3, target_radius: float, attack_range: float) -> bool:
	var dist_to_edge: float = maxf(0.0, from.distance_to(to) - target_radius)
	return dist_to_edge <= attack_range + 0.0001


static func pick_melee_target(origin: Vector3, facing: Vector3, candidates: Array) -> int:
	var flat_facing := Vector3(facing.x, 0.0, facing.z)
	if flat_facing.length_squared() < 0.00001:
		flat_facing = Vector3.FORWARD
	else:
		flat_facing = flat_facing.normalized()

	var best_id: int = -1
	var best_dist: float = INF

	for c in candidates:
		var cid: int = c.get("id", -1)
		var chp: int = c.get("hp", 0)
		if cid < 0 or chp <= 0:
			continue
		var cpos: Vector3 = c.get("position", Vector3.ZERO)
		var cradius: float = c.get("radius", 0.4)
		if not in_range(origin, cpos, cradius, GENERAL_ATTACK_RANGE):
			continue

		var to_target := Vector3(cpos.x - origin.x, 0.0, cpos.z - origin.z)
		if to_target.length_squared() > 0.00001:
			var dir := to_target.normalized()
			if flat_facing.dot(dir) < MELEE_CONE_COS - 0.0001:
				continue

		var dist: float = origin.distance_to(cpos)
		if dist < best_dist - 0.0001 or (absf(dist - best_dist) <= 0.0001 and cid < best_id):
			best_dist = dist
			best_id = cid

	return best_id


static func pick_target(soldier: Dictionary, command: int, general_pos: Vector3, enemies: Array) -> int:
	if command == Command.RETREAT:
		return -1

	var spos: Vector3 = soldier.get("position", Vector3.ZERO)
	var srange: float = soldier.get("range", 1.5)

	var best_id: int = -1
	var best_dist: float = INF

	for e in enemies:
		var eid: int = e.get("id", -1)
		var ehp: int = e.get("hp", 0)
		var returning: bool = e.get("returning", false)
		if eid < 0 or ehp <= 0 or returning:
			continue

		var epos: Vector3 = e.get("position", Vector3.ZERO)
		var eradius: float = e.get("radius", 0.4)

		if command == Command.ADVANCE:
			if epos.distance_to(general_pos) > ADVANCE_GENERAL_RADIUS + 0.0001:
				continue
		elif command == Command.HOLD:
			if not in_range(spos, epos, eradius, srange):
				continue

		var dist: float = spos.distance_to(epos)
		if dist < best_dist - 0.0001 or (absf(dist - best_dist) <= 0.0001 and eid < best_id):
			best_dist = dist
			best_id = eid

	return best_id


static func directional_armor_multiplier(attacker_pos: Vector3, target_pos: Vector3, target_facing: Vector3) -> float:
	var flat_facing := Vector2(target_facing.x, target_facing.z)
	if flat_facing.length_squared() < 0.00001:
		flat_facing = Vector2(0.0, -1.0)
	else:
		flat_facing = flat_facing.normalized()

	var to_attacker := Vector2(attacker_pos.x - target_pos.x, attacker_pos.z - target_pos.z)
	if to_attacker.length_squared() < 0.00001:
		return 0.2
	to_attacker = to_attacker.normalized()

	var dot_val := clampf(flat_facing.dot(to_attacker), -1.0, 1.0)
	var angle_deg := rad_to_deg(acos(dot_val))
	if angle_deg <= 60.0 + 0.0001:
		return 0.2
	if angle_deg <= 135.0 + 0.0001:
		return 1.0
	return 1.25


static func damage_with_direction(base: int, level: int, attacker_type: int, target_type: int, weapon: int, dir_mult: float) -> int:
	var w_mult: float = 1.0 + 0.1 * float(maxi(0, weapon))
	var raw: float = float(base) * level_multiplier(level) * w_mult * counter_multiplier(attacker_type, target_type) * dir_mult
	return maxi(1, int(floor(raw + 0.5)))
