class_name Army
extends RefCounted

signal army_changed

const MAX_SOLDIERS := 500
const MAX_LEVEL := 3

const BASE_HP := {
	CombatRules.UnitType.INFANTRY: 100,
	CombatRules.UnitType.ARCHER: 60,
	CombatRules.UnitType.CAVALRY: 130,
}

var _units: Array[UnitState] = []
var _levels: Dictionary = {
	CombatRules.UnitType.INFANTRY: 1,
	CombatRules.UnitType.ARCHER: 1,
	CombatRules.UnitType.CAVALRY: 1,
}
var _weapons: Dictionary = {
	CombatRules.UnitType.INFANTRY: 0,
	CombatRules.UnitType.ARCHER: 0,
	CombatRules.UnitType.CAVALRY: 0,
}
var _armors: Dictionary = {
	CombatRules.UnitType.INFANTRY: 0,
	CombatRules.UnitType.ARCHER: 0,
	CombatRules.UnitType.CAVALRY: 0,
}
var _next_id: int = 1


func add_unit(type: int) -> UnitState:
	if total() >= MAX_SOLDIERS:
		return null
	if not BASE_HP.has(type):
		return null
	var lvl: int = _levels.get(type, 1)
	var wp: int = _weapons.get(type, 0)
	var ar: int = _armors.get(type, 0)
	var u := UnitState.new(_next_id, type, lvl, BASE_HP[type], wp, ar)
	_next_id += 1
	_units.append(u)
	army_changed.emit()
	return u


func recruit_batch(type: int, batch_count: int) -> Array[UnitState]:
	var added: Array[UnitState] = []
	if not BASE_HP.has(type) or batch_count <= 0:
		return added
	var lvl: int = _levels.get(type, 1)
	var wp: int = _weapons.get(type, 0)
	var ar: int = _armors.get(type, 0)
	for _i in range(batch_count):
		if total() >= MAX_SOLDIERS:
			break
		var u := UnitState.new(_next_id, type, lvl, BASE_HP[type], wp, ar)
		_next_id += 1
		_units.append(u)
		added.append(u)
	if not added.is_empty():
		army_changed.emit()
	return added


func count(type: int) -> int:
	var c: int = 0
	for u in _units:
		if u.type == type:
			c += 1
	return c


func standing_count(type: int) -> int:
	var c: int = 0
	for u in _units:
		if u.type == type and not u.is_down():
			c += 1
	return c


func total() -> int:
	return _units.size()


func level_of(type: int) -> int:
	return _levels.get(type, 1)


func weapon_of(type: int) -> int:
	return _weapons.get(type, 0)


func armor_of(type: int) -> int:
	return _armors.get(type, 0)


func set_type_level(type: int, lvl: int) -> void:
	var clamped := clampi(lvl, 1, MAX_LEVEL)
	_levels[type] = clamped
	for u in _units:
		if u.type == type:
			u.set_level(clamped)
	army_changed.emit()


func apply_equipment(type: int, weapon_lvl: int, armor_lvl: int) -> void:
	_weapons[type] = clampi(weapon_lvl, 0, 3)
	_armors[type] = clampi(armor_lvl, 0, 3)
	for u in _units:
		if u.type == type:
			u.set_equipment(_weapons[type], _armors[type])
	army_changed.emit()


func upgrade(type: int) -> bool:
	var cur: int = level_of(type)
	if cur >= MAX_LEVEL:
		return false
	var nxt: int = cur + 1
	_levels[type] = nxt
	for u in _units:
		if u.type == type:
			u.set_level(nxt)
	army_changed.emit()
	return true


func restore_all() -> void:
	for u in _units:
		u.restore()
	army_changed.emit()


func get_units() -> Array[UnitState]:
	return _units
