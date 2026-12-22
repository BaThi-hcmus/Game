extends GutTest


func test_ac03_1_general_melee_damage_in_range() -> void:
	var enemy := UnitState.new(1, CombatRules.UnitType.INFANTRY, 1, 80)
	var candidates := [{"id": 1, "position": Vector3(0, 0, -1.9), "radius": 0.4, "hp": enemy.hp}]
	var target_id := CombatRules.pick_melee_target(Vector3.ZERO, Vector3.FORWARD, candidates)
	assert_eq(target_id, 1, "AC03.1: Should pick enemy at 1.5m edge distance")
	var dmg := CombatRules.damage(25, 1, CombatRules.UnitType.NONE, CombatRules.UnitType.INFANTRY)
	enemy.take_damage(dmg)
	assert_eq(enemy.hp, 55, "AC03.1: Enemy 80 HP takes 25 dmg -> 55 HP")


func test_ac03_2_general_melee_out_of_range() -> void:
	# Center at 2.5m, radius 0.4m -> edge at 2.1m > 2.0m
	var candidates := [{"id": 1, "position": Vector3(0, 0, -2.5), "radius": 0.4, "hp": 80}]
	var target_id := CombatRules.pick_melee_target(Vector3.ZERO, Vector3.FORWARD, candidates)
	assert_eq(target_id, -1, "AC03.2: Enemy at 2.1m edge distance is out of range")


func test_ac05_1_infantry_lvl1_vs_cavalry() -> void:
	var dmg := CombatRules.damage(10, 1, CombatRules.UnitType.INFANTRY, CombatRules.UnitType.CAVALRY)
	assert_eq(dmg, 15, "AC05.1: Infantry lvl 1 vs Cavalry -> 15")


func test_ac05_2_archer_lvl2_vs_infantry() -> void:
	var dmg := CombatRules.damage(9, 2, CombatRules.UnitType.ARCHER, CombatRules.UnitType.INFANTRY)
	assert_eq(dmg, 16, "AC05.2: Archer lvl 2 vs Infantry -> 16")


func test_ac05_3_cavalry_lvl1_vs_infantry() -> void:
	var dmg := CombatRules.damage(14, 1, CombatRules.UnitType.CAVALRY, CombatRules.UnitType.INFANTRY)
	assert_eq(dmg, 14, "AC05.3: Cavalry lvl 1 vs Infantry -> 14")


func test_ac05_4_ranged_enemy_vs_infantry() -> void:
	var dmg := CombatRules.damage(7, 1, CombatRules.UnitType.ARCHER, CombatRules.UnitType.INFANTRY)
	assert_eq(dmg, 11, "AC05.4: Ranged enemy (7 * 1.5 = 10.5) -> 11")


func test_ac05_5_all_9_counter_pairs() -> void:
	var types := [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY]
	for a in types:
		for t in types:
			var expected_counter: bool = (
				(a == CombatRules.UnitType.INFANTRY and t == CombatRules.UnitType.CAVALRY) or
				(a == CombatRules.UnitType.CAVALRY and t == CombatRules.UnitType.ARCHER) or
				(a == CombatRules.UnitType.ARCHER and t == CombatRules.UnitType.INFANTRY)
			)
			var mult := CombatRules.counter_multiplier(a, t)
			if expected_counter:
				assert_eq(mult, 1.5, "Counter pair %d -> %d should be 1.5" % [a, t])
			else:
				assert_eq(mult, 1.0, "Non-counter pair %d -> %d should be 1.0" % [a, t])


func test_melee_tie_break_smaller_id() -> void:
	var candidates := [
		{"id": 5, "position": Vector3(0, 0, -1.5), "radius": 0.4, "hp": 80},
		{"id": 2, "position": Vector3(0, 0, -1.5), "radius": 0.4, "hp": 80},
	]
	var target_id := CombatRules.pick_melee_target(Vector3.ZERO, Vector3.FORWARD, candidates)
	assert_eq(target_id, 2, "Tie-break picks smaller id")
