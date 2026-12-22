class_name Equipment
extends RefCounted

const WEAPON_COSTS := {
	1: {"iron_ingot": 10, "plank": 10, "gold": 50},
	2: {"iron_ingot": 20, "plank": 20, "gold": 100},
	3: {"iron_ingot": 40, "plank": 30, "gold": 200},
}

const ARMOR_COSTS := {
	1: {"iron_ingot": 10, "stone_block": 5, "gold": 50},
	2: {"iron_ingot": 20, "stone_block": 10, "gold": 100},
	3: {"iron_ingot": 40, "stone_block": 20, "gold": 200},
}

var weapon_levels: Dictionary = {
	CombatRules.UnitType.INFANTRY: 0,
	CombatRules.UnitType.ARCHER: 0,
	CombatRules.UnitType.CAVALRY: 0,
}

var armor_levels: Dictionary = {
	CombatRules.UnitType.INFANTRY: 0,
	CombatRules.UnitType.ARCHER: 0,
	CombatRules.UnitType.CAVALRY: 0,
}


func upgrade_weapon(type: int, forge_level: int, stockpile: Stockpile, economy: Economy) -> bool:
	var cur: int = weapon_levels.get(type, 0)
	var nxt := cur + 1
	if nxt > 3 or nxt > forge_level:
		return false
	var cost: Dictionary = WEAPON_COSTS[nxt].duplicate()
	var gold: int = cost.get("gold", 0)
	cost.erase("gold")
	if economy.banked < gold or not stockpile.can_afford(cost):
		return false
	economy.spend(gold)
	stockpile.spend(cost)
	weapon_levels[type] = nxt
	return true


func upgrade_armor(type: int, armory_level: int, stockpile: Stockpile, economy: Economy) -> bool:
	var cur: int = armor_levels.get(type, 0)
	var nxt := cur + 1
	if nxt > 3 or nxt > armory_level:
		return false
	var cost: Dictionary = ARMOR_COSTS[nxt].duplicate()
	var gold: int = cost.get("gold", 0)
	cost.erase("gold")
	if economy.banked < gold or not stockpile.can_afford(cost):
		return false
	economy.spend(gold)
	stockpile.spend(cost)
	armor_levels[type] = nxt
	return true
