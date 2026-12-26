extends GutTest


func test_e2e_swamp_phase2_directional_combat() -> void:
	var croc_hp := 200
	var croc_pos := Vector3(0.0, 0.0, 0.0)
	var croc_facing := Vector3(0.0, 0.0, -1.0)

	# Infantry hits head: -2 HP -> 198
	var m_head := CombatRules.directional_armor_multiplier(Vector3(0.0, 0.0, -1.5), croc_pos, croc_facing)
	croc_hp -= CombatRules.damage_with_direction(10, 1, CombatRules.UnitType.INFANTRY, CombatRules.UnitType.NONE, 0, m_head)
	assert_eq(croc_hp, 198)

	# Archer hits flank from 10m: -9 HP -> 189
	var m_flank := CombatRules.directional_armor_multiplier(Vector3(10.0, 0.0, 0.0), croc_pos, croc_facing)
	croc_hp -= CombatRules.damage_with_direction(9, 1, CombatRules.UnitType.ARCHER, CombatRules.UnitType.NONE, 0, m_flank)
	assert_eq(croc_hp, 189)

	# Cavalry hits tail: -18 HP -> 171
	var m_tail := CombatRules.directional_armor_multiplier(Vector3(0.0, 0.0, 1.8), croc_pos, croc_facing)
	croc_hp -= CombatRules.damage_with_direction(14, 1, CombatRules.UnitType.CAVALRY, CombatRules.UnitType.NONE, 0, m_tail)
	assert_eq(croc_hp, 171)
