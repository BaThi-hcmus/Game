class_name Power
extends RefCounted

const UNIT_VALUES := {
	CombatRules.UnitType.INFANTRY: 10.0,
	CombatRules.UnitType.ARCHER: 9.0,
	CombatRules.UnitType.CAVALRY: 15.0,
}

const GENERAL_POWER := 25.0
const LIEUTENANT_BONUS := 5.0

const TOWER_POWER := {
	1: 12.0,
	2: 20.0,
	3: 32.0,
}

const ENEMY_POWER := {
	"MELEE": 6.0,
	"RANGED": 5.0,
	"BRUTE": 32.0,
	"SIEGE": 18.0,
}


static func unit_power(type: int, level: int, weapon: int = 0, armor: int = 0, is_lieutenant: bool = false) -> float:
	var base_val: float = float(UNIT_VALUES.get(type, 0.0))
	if base_val <= 0.0:
		return 0.0
	var p := base_val * CombatRules.level_multiplier(level) * (1.0 + 0.1 * float(maxi(0, weapon))) * (1.0 + 0.1 * float(maxi(0, armor)))
	if is_lieutenant:
		p += LIEUTENANT_BONUS
	return p


static func army_power(army: Army, lieutenants: Array = [], include_general: bool = true) -> float:
	var total := GENERAL_POWER if include_general else 0.0
	if army == null:
		return total
	for u in army.get_units():
		if not u.is_down():
			var is_lt := u.id in lieutenants
			total += unit_power(u.type, u.level, u.weapon_level, u.armor_level, is_lt)
	return total


static func building_power(buildings: Dictionary) -> float:
	var towers := 0.0
	var wall_count := 0
	var gate_count := 0
	for bid in buildings.keys():
		var b: Dictionary = buildings[bid]
		if bool(b.get("ruined", false)) or float(b.get("build_left", 0.0)) > 0.0:
			continue
		var bt: String = str(b.get("type", ""))
		if bt == "watchtower":
			var lvl := clampi(int(b.get("level", 1)), 1, 3)
			towers += float(TOWER_POWER.get(lvl, 12.0))
		elif bt.begins_with("wall_"):
			wall_count += 1
		elif bt.begins_with("gate_"):
			gate_count += 1
	var wall_p := minf(15.0, 0.5 * float(wall_count)) + 2.0 * float(gate_count)
	return towers + wall_p


static func total_player_power(army: Army, buildings: Dictionary, lieutenants: Array = [], include_general: bool = true) -> float:
	return army_power(army, lieutenants, include_general) + building_power(buildings)


static func enemy_power(kind: String) -> float:
	return float(ENEMY_POWER.get(kind, 6.0))


static func group_enemy_power(counts: Dictionary) -> float:
	var total := 0.0
	for k in counts.keys():
		total += enemy_power(str(k)) * float(int(counts[k]))
	return total
