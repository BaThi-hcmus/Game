class_name Barracks
extends RefCounted

const RECRUIT_COSTS := {
	CombatRules.UnitType.INFANTRY: 15,
	CombatRules.UnitType.ARCHER: 20,
	CombatRules.UnitType.CAVALRY: 30,
}

const UPGRADE_COSTS := {
	2: 200,
	3: 500,
}


static func recruit_cost(type: int) -> int:
	return RECRUIT_COSTS.get(type, 0)


static func batch_cost(type: int, count: int) -> int:
	var unit_c := recruit_cost(type)
	if unit_c <= 0 or count <= 0:
		return 0
	var raw := unit_c * count
	if count >= 30:
		return int(floor(float(raw) * 0.9))
	return raw


static func upgrade_cost(current_level: int) -> int:
	return UPGRADE_COSTS.get(current_level + 1, 0)


static func recruit(type: int, economy: Economy, army: Army) -> bool:
	return recruit_batch(type, 1, economy, army) == 1


static func recruit_batch(type: int, requested_count: int, economy: Economy, army: Army) -> int:
	if economy == null or army == null or requested_count <= 0:
		return 0
	var room := maxi(0, Army.MAX_SOLDIERS - army.total())
	if room <= 0:
		return 0
	var unit_c := recruit_cost(type)
	if unit_c <= 0 or economy.banked < unit_c:
		return 0

	var actual := 0
	if requested_count >= 999:
		# Tuyen toi da theo so vang hien co (uu tien tinh chiet khau 10% neu >= 30)
		var max_disc := int(floor(float(economy.banked) / (float(unit_c) * 0.9)))
		if max_disc >= 30:
			actual = mini(room, max_disc)
			while actual > 0 and batch_cost(type, actual) > economy.banked:
				actual -= 1
		else:
			actual = mini(room, economy.banked / unit_c)
	else:
		actual = mini(requested_count, room)

	if actual <= 0:
		return 0
	var cost := batch_cost(type, actual)
	if cost <= 0 or economy.banked < cost:
		return 0
	if not economy.spend(cost):
		return 0
	var added := army.recruit_batch(type, actual)
	return added.size()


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
