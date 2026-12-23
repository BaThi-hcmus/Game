class_name UnitState
extends RefCounted

signal downed(id: int)

var id: int = 0
var type: int = CombatRules.UnitType.NONE
var level: int = 1
var weapon_level: int = 0
var armor_level: int = 0
var is_lieutenant: bool = false
var base_hp: int = 100
var max_hp: int = 100
var hp: int = 100


func _init(p_id: int = 0, p_type: int = CombatRules.UnitType.NONE, p_level: int = 1, p_base_hp: int = 100, p_weapon: int = 0, p_armor: int = 0) -> void:
	id = p_id
	type = p_type
	level = p_level
	weapon_level = p_weapon
	armor_level = p_armor
	base_hp = p_base_hp
	max_hp = CombatRules.max_hp(base_hp, level, armor_level)
	hp = max_hp


func take_damage(amount: int) -> void:
	if hp <= 0:
		return
	hp = maxi(0, hp - maxi(0, amount))
	if hp <= 0:
		downed.emit(id)


func is_down() -> bool:
	return hp <= 0


func restore() -> void:
	hp = max_hp


func _recalc_max_hp() -> int:
	var m := CombatRules.max_hp(base_hp, level, armor_level)
	if is_lieutenant:
		m = int(round(float(m) * 1.5))
	return m


func set_level(new_level: int) -> void:
	level = new_level
	max_hp = _recalc_max_hp()
	hp = max_hp


func set_equipment(new_weapon: int, new_armor: int) -> void:
	weapon_level = maxi(0, new_weapon)
	armor_level = maxi(0, new_armor)
	max_hp = _recalc_max_hp()
	hp = max_hp


func set_lieutenant(active: bool) -> void:
	is_lieutenant = active
	max_hp = _recalc_max_hp()
	hp = max_hp
