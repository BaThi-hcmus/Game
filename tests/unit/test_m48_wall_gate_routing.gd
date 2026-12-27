extends GutTest


func test_wall_blocks_and_routes_to_nearest_gate() -> void:
	var grid := BaseGrid.new()
	# Build a north wall row at z cell 2 (world z = -15), with a gate at cell (10, 2) (world x = 2, z = -15)
	for cx in range(5, 16):
		if cx == 10 or cx == 11:
			continue
		grid.place(100 + cx, "wall_stone", Vector2i(cx, 2), 0)
	grid.place(200, "gate_stone", Vector2i(10, 2), 0)

	assert_true(grid.is_wall_blocked_at(BaseGrid.cell_to_world(Vector2i(6, 2))))
	assert_false(grid.is_wall_blocked_at(BaseGrid.cell_to_world(Vector2i(10, 2))))

	var from_p := Vector3(-7.0, 0.0, -11.0)
	var dest_p := Vector3(-7.0, 0.0, -25.0)
	var routed := grid.route_around_walls(from_p, dest_p)
	assert_almost_eq(routed.x, 2.0, 0.1)
	assert_almost_eq(routed.z, -15.0, 0.1)

	var at_gate := Vector3(2.0, 0.0, -15.0)
	assert_eq(grid.route_around_walls(at_gate, dest_p), dest_p)


func test_closed_box_wall_with_only_north_gate_routes_soldier_to_south() -> void:
	var grid := BaseGrid.new()
	var bid := 100
	# Closed square box around city: cells x in 5..15, z in 5..15 with ONLY ONE gate at (9, 5) (North)
	for cx in range(5, 16):
		for cz in range(5, 16):
			if cx != 5 and cx != 15 and cz != 5 and cz != 15:
				continue
			if cz == 5 and (cx == 9 or cx == 10):
				continue
			grid.place(bid, "wall_stone", Vector2i(cx, cz), 0)
			bid += 1
	grid.place(500, "gate_stone", Vector2i(9, 5), 0)

	var s_gd := load("res://scenes/soldiers/soldier.gd")
	var s: Soldier = s_gd.new()
	s.setup(UnitState.new(1, CombatRules.UnitType.INFANTRY, 1, 100))
	s.grid_ref = grid
	s.position = Vector3(0.0, 0.0, 0.0) # Inside walled box

	var south_target := Vector3(0.0, 0.0, 22.0) # Outside South wall (cz=15 -> z=11)
	for _i in range(400):
		s._move_towards(south_target, 0.05, south_target, false)
	assert_lt(s.position.distance_to(south_target), 1.5, "Soldier exits North gate and marches around to South target without huddling")
	s.free()


func test_garrison_commander_rebalances_troops_to_unanswered_south_front() -> void:
	var gc := GarrisonCommander.new()
	gc.level = 3
	gc.state = GarrisonCommander.State.STANDBY
	var cc := CommandCenter.new()
	var army := Army.new()
	var pos_map: Dictionary = {}
	for i in range(6):
		var u := army.add_unit(CombatRules.UnitType.INFANTRY)
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.GARRISON
		pos_map[u.id] = Vector3(float(i), 0.0, 0.0)

	var alert_n := {"id": 1, "pos": Vector3(0.0, 0.0, -70.0), "direction": 0, "level": AlertSystem.Level.CRITICAL, "enemy_power": 120.0, "hitting_hall": false, "resolved": false}
	# Trigger STANDBY -> ASSESSING -> COMMANDING so North takes all 6 units
	gc.step_ai(0.1, [alert_n], cc, army, pos_map, Callable(), 1.0, true)
	gc.step_ai(3.0, [alert_n], cc, army, pos_map, Callable(), 1.0, true)

	# South alert arrives later -> commander must rebalance so South alert gets defenders!
	var alert_s := {"id": 2, "pos": Vector3(0.0, 0.0, 80.0), "direction": 2, "level": AlertSystem.Level.DANGER, "enemy_power": 20.0, "hitting_hall": false, "resolved": false}
	gc.step_ai(0.25, [alert_n, alert_s], cc, army, pos_map, Callable(), 1.0, true)

	var south_count := 0
	for u in army.get_units():
		var t := cc.ensure_unit_task(u.id)
		if int(t.get("state", 0)) == CommandCenter.AssignState.RESPOND and int(t.get("alert_id", -1)) == 2:
			south_count += 1
	assert_gt(south_count, 0, "South front must receive defenders even when North front already mobilized")
