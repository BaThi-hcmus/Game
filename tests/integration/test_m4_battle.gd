extends GutTest


func test_ac06_1_aggro_at_9_9m_alerts_entire_camp() -> void:
	var camp := EnemyCamp.new()
	add_child_autofree(camp)
	var e1 := Enemy.new()
	e1.setup(1, "MELEE", Vector3(20, 0, 0))
	var e2 := Enemy.new()
	e2.setup(2, "MELEE", Vector3(25, 0, 0))
	camp.add_enemy(e1)
	camp.add_enemy(e2)

	var player_units := [{"id": 0, "position": Vector3(10.1, 0, 0), "radius": 0.4, "hp": 300, "type": CombatRules.UnitType.NONE}]
	camp.step(0.1, player_units)
	assert_eq(e1.state, Enemy.State.CHASE, "AC06.1: e1 enters CHASE at 9.9m")
	assert_eq(e2.state, Enemy.State.CHASE, "AC06.1: e2 in same camp enters CHASE")


func test_ac06_2_return_beyond_30m_from_home() -> void:
	var e := Enemy.new()
	add_child_autofree(e)
	e.setup(1, "MELEE", Vector3(0, 0, 0))
	e.state = Enemy.State.CHASE
	e.global_position = Vector3(30.1, 0, 0)
	e.step(0.1, [])
	assert_eq(e.state, Enemy.State.RETURN, "AC06.2: Enemy > 30m from home switches to RETURN")


func test_ac06_3_hit_from_outside_10m_alerts_camp() -> void:
	var camp := EnemyCamp.new()
	add_child_autofree(camp)
	var e1 := Enemy.new()
	e1.setup(1, "MELEE", Vector3(20, 0, 0))
	var e2 := Enemy.new()
	e2.setup(2, "MELEE", Vector3(25, 0, 0))
	camp.add_enemy(e1)
	camp.add_enemy(e2)

	e1.take_damage(10)
	assert_eq(e1.state, Enemy.State.CHASE, "AC06.3: Hit enemy enters CHASE")
	assert_eq(e2.state, Enemy.State.CHASE, "AC06.3: Entire camp enters CHASE when one is hit")


func test_ac07_1_and_ac07_2_battle_end_revives_soldiers_after_3s() -> void:
	var tracker := BattleTracker.new()
	var army := Army.new()
	var s1 := army.add_unit(CombatRules.UnitType.INFANTRY)
	var s2 := army.add_unit(CombatRules.UnitType.INFANTRY)
	var s3 := army.add_unit(CombatRules.UnitType.ARCHER)
	s1.take_damage(100)
	s2.take_damage(100)
	s3.take_damage(60)
	tracker.battle_ended.connect(army.restore_all)

	tracker.update(0.1, true)
	assert_true(tracker.in_battle(), "In battle when enemy within 20m")

	tracker.update(2.9, false)
	assert_true(tracker.in_battle(), "AC07.2: Still in battle at 2.9s")
	assert_true(s1.is_down(), "AC07.2: Soldiers not revived at 2.9s")

	tracker.update(0.1, false)
	assert_false(tracker.in_battle(), "AC07.1: Battle ended at 3.0s")
	assert_false(s1.is_down(), "AC07.1: s1 revived")
	assert_eq(s1.hp, s1.max_hp, "AC07.1: s1 full HP")
	assert_eq(s2.hp, s2.max_hp, "AC07.1: s2 full HP")
	assert_eq(s3.hp, s3.max_hp, "AC07.1: s3 full HP")


func test_ac07_3_boss_restores_1500_hp_and_returns_on_battle_end() -> void:
	var camp := EnemyCamp.new()
	add_child_autofree(camp)
	var boss := Enemy.new()
	boss.setup(99, "BOSS", Vector3(100, 0, 0))
	camp.add_enemy(boss)
	boss.state = Enemy.State.CHASE
	boss.take_damage(1000)
	assert_eq(boss.unit_state.hp, 500, "Boss at 500 HP")

	camp.on_battle_ended()
	assert_eq(boss.unit_state.hp, 1500, "AC07.3: Boss restored to 1500 HP")
	assert_eq(boss.state, Enemy.State.RETURN, "AC07.3: Boss returning home")
