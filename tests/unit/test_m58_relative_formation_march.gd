extends GutTest


func test_ac58_1_squads_keep_relative_formation_when_general_moves_and_turns() -> void:
	var store := UnitStore.new(256)
	var grid := SpatialGrid.new(256)
	var brain := SquadBrain.new()

	# 4 Doi quanh Tuong: Truoc (0, +10), Sau (0, -8), Trai (-12, 0), Phai (+12, 0)
	var offsets := [
		Vector2(0.0, 10.0),
		Vector2(0.0, -8.0),
		Vector2(-12.0, 0.0),
		Vector2(12.0, 0.0),
	]
	var sids: Array[int] = []
	for k in range(4):
		var sid := brain.create_squad(0, CombatRules.UnitType.INFANTRY, Vector3.ZERO, CombatRules.Command.HOLD, CommandCenter.Pool.EXPEDITION)
		brain.squads[sid]["formation_offset"] = offsets[k]
		brain.squads[sid]["has_custom_formation"] = true
		sids.append(sid)
		for u in range(12):
			store.spawn_unit(0, CombatRules.UnitType.INFANTRY, sid, u, 0.0, 0.0, 0.0)

	# 1. Tuong di thang 40m ve huong Bac (yaw = 0.0 -> forward=(0, -1), right=(1, 0))
	var gen_pos := Vector3.ZERO
	var dt := 1.0 / 30.0
	for _t in range(240):
		gen_pos.z -= 6.0 * dt
		if gen_pos.z <= -40.0:
			gen_pos.z = -40.0
		brain.update_expedition_formations(dt, gen_pos, 0.0, null, true)
		grid.rebuild(store)
		brain.step_movement(dt, store, grid, null, null, false)

	# 2. Tuong re 90 do sang Dong (+X -> yaw = PI * 0.5, forward=(1, 0), right=(0, 1)) di tiep 40m
	for _t in range(300):
		gen_pos.x = minf(40.0, gen_pos.x + 6.0 * dt)
		brain.update_expedition_formations(dt, gen_pos, PI * 0.5, null, true)
		grid.rebuild(store)
		brain.step_movement(dt, store, grid, null, null, false)

	var fwd := Vector2(sin(brain.smoothed_formation_yaw), -cos(brain.smoothed_formation_yaw))
	var right := Vector2(cos(brain.smoothed_formation_yaw), sin(brain.smoothed_formation_yaw))
	for k in range(4):
		var anc: Vector3 = brain.squads[sids[k]]["anchor"]
		var expected := Vector3(
			gen_pos.x + right.x * offsets[k].x + fwd.x * offsets[k].y,
			0.0,
			gen_pos.z + right.y * offsets[k].x + fwd.y * offsets[k].y
		)
		assert_lt(anc.distance_to(expected), 2.0, "AC58.1: Squad %d keeps relative formation after 90-deg turn" % k)


func test_ac58_2_wide_wing_formation_squeezes_through_south_gate_and_reexpands() -> void:
	var store := UnitStore.new(256)
	var grid := SpatialGrid.new(256)
	var brain := SquadBrain.new()
	var tgen := TerrainGen.new()
	tgen.build_cache()

	# 2 Doi canh Trai/Phai cach ±14m (tong be ngang 28m > cong Nam 12m!)
	var sid_l := brain.create_squad(0, CombatRules.UnitType.CAVALRY, Vector3(416.0, 19.0, -158.0), CombatRules.Command.HOLD, CommandCenter.Pool.EXPEDITION)
	var sid_r := brain.create_squad(0, CombatRules.UnitType.CAVALRY, Vector3(444.0, 19.0, -158.0), CombatRules.Command.HOLD, CommandCenter.Pool.EXPEDITION)
	brain.squads[sid_l]["formation_offset"] = Vector2(-14.0, 0.0)
	brain.squads[sid_r]["formation_offset"] = Vector2(14.0, 0.0)
	for u in range(12):
		store.spawn_unit(0, CombatRules.UnitType.CAVALRY, sid_l, u, 416.0, 19.0, -158.0)
		store.spawn_unit(0, CombatRules.UnitType.CAVALRY, sid_r, u, 444.0, 19.0, -158.0)

	# Tuong di tu ngoai cong Nam (430, -158) xuyen qua cong (430, -168) vao san trong (430, -210)
	var gen_pos := Vector3(430.0, 19.0, -158.0)
	var dt := 1.0 / 30.0
	for _t in range(420):
		gen_pos.z = maxf(-210.0, gen_pos.z - 5.0 * dt)
		brain.update_expedition_formations(dt, gen_pos, 0.0, null, true)
		grid.rebuild(store)
		brain.step_movement(dt, store, grid, tgen, null, true)

	var inside_cnt := 0
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.pos_z[i] <= -176.0:
			inside_cnt += 1
	assert_eq(inside_cnt, 24, "AC58.2: 100% (24/24) wing units squeeze through 12m South Gate into courtyard")
	var sep_x := absf((brain.squads[sid_l]["anchor"] as Vector3).x - (brain.squads[sid_r]["anchor"] as Vector3).x)
	assert_gt(sep_x, 22.0, "AC58.2: Wing squads re-expand to ~28m width once inside courtyard (got %.1f)" % sep_x)


func test_ac58_3_squad_serialization_and_ghost_node() -> void:
	var sq := Squad.new(5, "Đội Xung Kích")
	sq.formation_offset = Vector2(-11.5, 8.2)
	sq.formation_cols = 10
	sq.has_custom_formation = true
	var d := sq.to_dict()
	var sq2 := Squad.from_dict(d)
	assert_almost_eq(sq2.formation_offset.x, -11.5, 0.001, "AC58.3: formation_offset.x preserved")
	assert_almost_eq(sq2.formation_offset.y, 8.2, 0.001, "AC58.3: formation_offset.y preserved")
	assert_eq(sq2.formation_cols, 10, "AC58.3: formation_cols preserved")
	assert_true(sq2.has_custom_formation, "AC58.3: has_custom_formation preserved")

	var ghost := SquadFormationGhost.new()
	ghost.show_ghost(30, UnitMeshBaker.VisualKind.SOLDIER_INFANTRY, 10, Vector3.ZERO, 0.0, true, null)
	assert_true(ghost.visible)
	ghost.hide_ghost()
	assert_false(ghost.visible)
	ghost.free()
