extends GutTest


func test_ac42_1_infantry_head_shot() -> void:
	var target_pos := Vector3.ZERO
	var target_facing := Vector3(0.0, 0.0, -1.0)
	var attacker_pos := Vector3(0.0, 0.0, -2.0) # theta = 0 deg
	var mult := CombatRules.directional_armor_multiplier(attacker_pos, target_pos, target_facing)
	assert_almost_eq(mult, 0.2, 0.001)
	var dmg := CombatRules.damage_with_direction(10, 1, CombatRules.UnitType.INFANTRY, CombatRules.UnitType.NONE, 0, mult)
	assert_eq(dmg, 2, "AC42.1: Infantry hitting head (0 deg) deals 2 damage")


func test_ac42_2_infantry_flank_shot() -> void:
	var target_pos := Vector3.ZERO
	var target_facing := Vector3(0.0, 0.0, -1.0)
	var attacker_pos := Vector3(2.0, 0.0, 0.0) # theta = 90 deg
	var mult := CombatRules.directional_armor_multiplier(attacker_pos, target_pos, target_facing)
	assert_almost_eq(mult, 1.0, 0.001)
	var dmg := CombatRules.damage_with_direction(10, 1, CombatRules.UnitType.INFANTRY, CombatRules.UnitType.NONE, 0, mult)
	assert_eq(dmg, 10, "AC42.2: Infantry hitting flank (90 deg) deals 10 damage")


func test_ac42_3_cavalry_tail_shot() -> void:
	var target_pos := Vector3.ZERO
	var target_facing := Vector3(0.0, 0.0, -1.0)
	var attacker_pos := Vector3(0.0, 0.0, 2.0) # theta = 180 deg
	var mult := CombatRules.directional_armor_multiplier(attacker_pos, target_pos, target_facing)
	assert_almost_eq(mult, 1.25, 0.001)
	var dmg := CombatRules.damage_with_direction(14, 1, CombatRules.UnitType.CAVALRY, CombatRules.UnitType.NONE, 0, mult)
	assert_eq(dmg, 18, "AC42.3: Cavalry hitting tail (180 deg) deals 18 damage (17.5 rounded up)")


func test_ac42_4_angle_boundaries_and_min_damage() -> void:
	var target_pos := Vector3.ZERO
	var target_facing := Vector3(0.0, 0.0, -1.0)
	# 60 deg -> head (0.2)
	var pos_60 := Vector3(sin(deg_to_rad(60.0)), 0.0, -cos(deg_to_rad(60.0)))
	assert_almost_eq(CombatRules.directional_armor_multiplier(pos_60, target_pos, target_facing), 0.2, 0.001, "AC42.4: 60 deg is head")
	# 135 deg -> flank (1.0)
	var pos_135 := Vector3(sin(deg_to_rad(135.0)), 0.0, -cos(deg_to_rad(135.0)))
	assert_almost_eq(CombatRules.directional_armor_multiplier(pos_135, target_pos, target_facing), 1.0, 0.001, "AC42.4: 135 deg is flank")
	# Minimum 1 damage
	assert_eq(CombatRules.damage_with_direction(1, 1, CombatRules.UnitType.INFANTRY, CombatRules.UnitType.NONE, 0, 0.2), 1)
