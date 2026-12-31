extends GutTest


func test_ac52_1_spatial_grid_and_600_unit_movement_under_3_5ms() -> void:
	var store := UnitStore.new(1200)
	var grid := SpatialGrid.new(1200)
	var brain := SquadBrain.new()
	var tgen := TerrainGen.new()
	tgen.build_cache()

	# Spawn 20 doi (10 Ta + 10 Dich = 600 linh)
	for s in range(20):
		var fac := 0 if s < 10 else 1
		var base_x := 260.0 + float(s % 5) * 14.0
		var base_z := -40.0 + float(s / 5) * 14.0
		var sid := brain.create_squad(fac, CombatRules.UnitType.INFANTRY, Vector3(base_x, 0.0, base_z))
		for u in range(30):
			var px := base_x + float(u % 6) * 1.4
			var pz := base_z + float(u / 6) * 1.4
			store.spawn_unit(fac, CombatRules.UnitType.INFANTRY, sid, u, px, 0.0, pz, 0.0)
		brain.set_squad_destination(sid, Vector3(base_x + 30.0, 0.0, base_z + 20.0))

	grid.rebuild(store)
	var found := grid.query_radius(262.0, -38.0, 5.0, store)
	assert_gt(found.size(), 4, "AC52.1: SpatialGrid query_radius finds nearby units")

	# Warmup 5 ticks
	var dt := 1.0 / 30.0
	for _w in range(5):
		grid.rebuild(store)
		brain.step_movement(dt, store, grid, tgen)

	# Measure 60 ticks (2 seconds of 30Hz sim)
	var t0 := Time.get_ticks_usec()
	for _t in range(60):
		grid.rebuild(store)
		brain.step_movement(dt, store, grid, tgen)
	var avg_ms := (float(Time.get_ticks_usec() - t0) / 1000.0) / 60.0
	print("AC52.1_MOVEMENT_600_AVG_MS=%.3f" % avg_ms)
	assert_lt(avg_ms, 3.5, "AC52.1: 600-unit movement tick must average < 3.5 ms (got %.3f ms)" % avg_ms)


func test_ac52_2_300_units_march_up_citadel_ramp_and_gate_without_stuck() -> void:
	var store := UnitStore.new(1200)
	var grid := SpatialGrid.new(1200)
	var brain := SquadBrain.new()
	var tgen := TerrainGen.new()
	tgen.build_cache()

	# 10 doi (300 linh) xuat phat tu dong bang phia Dong (620..635, -124..-108) tien ve Dai dien (430, -304)
	for s in range(10):
		var ax := 620.0 + float(s % 2) * 10.0
		var az := -124.0 + float(s / 2) * 4.0
		var sid := brain.create_squad(0, CombatRules.UnitType.INFANTRY, Vector3(ax, 0.0, az))
		for u in range(30):
			var px := ax + float(u % 6) * 1.2
			var pz := az + float(u / 6) * 1.2
			var py := tgen.walkable_height_at(px, pz)
			store.spawn_unit(0, CombatRules.UnitType.INFANTRY, sid, u, px, py, pz, -PI * 0.5)
		brain.set_squad_destination(sid, Vector3(430.0, 0.0, -295.0))

	var dt := 1.0 / 30.0
	var lake_hits := 0
	var cliff_climbs := 0
	# Mo phong 60 giay (1800 ticks) cho toan bo 10 doi leo doc 24m -> qua cong Nam -> vong ho -> san noi thanh
	for _tick in range(1800):
		grid.rebuild(store)
		brain.step_movement(dt, store, grid, tgen, null, true)
		if _tick % 10 != 0:
			continue
		for i in range(store.high_water):
			if store.alive[i] == 0:
				continue
			var px := store.pos_x[i]
			var pz := store.pos_z[i]
			if Vector2(px, pz).distance_to(SquadBrain.CITADEL_LAKE) < 13.0:
				lake_hits += 1
			var en := Vector2((px - CitadelTerrain.CENTER.x) / CitadelTerrain.RX, (pz - CitadelTerrain.CENTER.y) / CitadelTerrain.RZ).length()
			if en > 1.02 and en < 1.11 and CitadelTerrain.ramp_closest(Vector2(px, pz)).x > CitadelTerrain.RAMP_HALF_W + 1.5:
				cliff_climbs += 1

	var inside_citadel := 0
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.pos_z[i] <= -175.0 and store.pos_y[i] >= 18.0:
			inside_citadel += 1

	var pct := float(inside_citadel) / 300.0 * 100.0
	print("AC52.2_MARCH_REACHED=%d/300 (%.1f%%) lake_hits=%d cliff_climbs=%d" % [inside_citadel, pct, lake_hits, cliff_climbs])
	assert_gte(inside_citadel, 294, "AC52.2: >= 98%% (294/300) units must enter Citadel courtyard")
	assert_eq(lake_hits, 0, "AC52.2: 0 units may enter center lake")
	assert_eq(cliff_climbs, 0, "AC52.2: 0 units may climb sheer cliff outside ramp")
