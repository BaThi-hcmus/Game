class_name Barracks
extends RefCounted

const RECRUIT_COSTS := {
	CombatRules.UnitType.INFANTRY: 50,
	CombatRules.UnitType.ARCHER: 70,
	CombatRules.UnitType.CAVALRY: 100,
}

const UPGRADE_COSTS := {
	2: 200,
	3: 500,
}


static func recruit_cost(type: int) -> int:
	return RECRUIT_COSTS.get(type, 0)


static func upgrade_cost(current_level: int) -> int:
	return UPGRADE_COSTS.get(current_level + 1, 0)


static func recruit(type: int, economy: Economy, army: Army) -> bool:
	if army.total() >= Army.MAX_SOLDIERS:
		return false
	var cost := recruit_cost(type)
	if cost <= 0 or economy.banked < cost:
		return false
	if not economy.spend(cost):
		return false
	var u := army.add_unit(type)
	return u != null


static func upgrade(type: int, economy: Economy, army: Army) -> bool:
	var cur := army.level_of(type)
	if cur >= Army.MAX_LEVEL:
		return false
	var cost := upgrade_cost(cur)
	if cost <= 0 or economy.banked < cost:
		return false
	if not economy.spend(cost):
		return false
	return army.upgrade(type)
