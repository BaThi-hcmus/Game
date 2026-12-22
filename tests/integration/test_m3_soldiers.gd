extends GutTest


func test_ac04_1_retreat_stops_attack_within_0_2s() -> void:
	var ctrl := ArmyController.new()
	add_child_autofree(ctrl)
	ctrl.set_command(CombatRules.Command.ADVANCE)

	var s := Soldier.new()
	add_child_autofree(s)
	s.setup(UnitState.new(1, CombatRules.UnitType.INFANTRY, 1, 100))

	var enemies := [{"id": 10, "position": Vector3(0, 0, -1.2), "radius": 0.4, "hp": 80, "type": CombatRules.UnitType.INFANTRY}]
	s.step(0.05, ctrl.current_command, Vector3.ZERO, Vector3(0, 0, -2), enemies)
	assert_eq(s.current_target_id, 10, "Soldier targets enemy in ADVANCE")

	ctrl.set_command(CombatRules.Command.RETREAT)
	s.step(0.1, ctrl.current_command, Vector3.ZERO, Vector3(0, 0, -2), enemies)
	assert_eq(s.current_target_id, -1, "AC04.1: Soldier stops attacking immediately on RETREAT")


func test_ac04_2_hold_does_not_chase_enemy_at_5m() -> void:
	var s := Soldier.new()
	add_child_autofree(s)
	s.setup(UnitState.new(1, CombatRules.UnitType.INFANTRY, 1, 100))
	var slot := Vector3(0, 0, -2.0)
	s.global_position = slot

	var enemies := [{"id": 10, "position": Vector3(0, 0, -7.0), "radius": 0.4, "hp": 80, "type": CombatRules.UnitType.INFANTRY}]
	s.step(0.1, CombatRules.Command.HOLD, Vector3.ZERO, slot, enemies)
	assert_eq(s.current_target_id, -1, "AC04.2: Infantry in HOLD does not target enemy 5m away")
	assert_almost_eq(s.global_position.distance_to(slot), 0.0, 0.2, "AC04.2: Infantry stays at formation slot")


func test_ac04_3_advance_ignores_enemy_beyond_12m_from_general() -> void:
	var s := Soldier.new()
	add_child_autofree(s)
	s.setup(UnitState.new(1, CombatRules.UnitType.INFANTRY, 1, 100))
	var enemies := [{"id": 10, "position": Vector3(0, 0, -13.0), "radius": 0.4, "hp": 80, "type": CombatRules.UnitType.INFANTRY}]
	s.step(0.1, CombatRules.Command.ADVANCE, Vector3.ZERO, Vector3(0, 0, -2.0), enemies)
	assert_eq(s.current_target_id, -1, "AC04.3: ADVANCE ignores enemy 13m from general")


func test_ac04_4_formation_does_not_rotate_when_general_faces_back_to_attack() -> void:
	var gen := General.new()
	add_child_autofree(gen)
	gen.move_heading = Vector3.FORWARD
	var slot_before := ArmyController.formation_slot(CombatRules.UnitType.INFANTRY, 0, gen.global_position, gen.move_heading)
	gen.try_attack(Vector3.BACK, [])
	var slot_after := ArmyController.formation_slot(CombatRules.UnitType.INFANTRY, 0, gen.global_position, gen.move_heading)
	assert_almost_eq(slot_before.distance_to(slot_after), 0.0, 0.001, "AC04.4: Formation does not rotate when general turns to attack")
