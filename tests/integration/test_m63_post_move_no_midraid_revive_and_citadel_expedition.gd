extends GutTest


func test_ac63_1_moving_guard_post_moves_stationed_squad_to_new_position() -> void:
	var army := Army.new()
	var cc := CommandCenter.new()
	var units := army.recruit_batch(CombatRules.UnitType.INFANTRY, 30)
	assert_eq(units.size(), 30)

	var pid := cc.register_post(Vector3(37.0, 0.0, -60.0), 0, -1, 2, 3)
	assert_eq(pid, 2)
	var sq_res := cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 30}, army, "Đội Gác", Squad.Role.GARRISON)
	assert_true(bool(sq_res["ok"]))
	assert_true(cc.assign_squad_to_post(1, 2))

	var bridge := WorldBattleBridge.new()
	bridge.sync_player_army(army, cc, Vector3(0.0, 0.0, 6.0), Vector3.ZERO, true)

	# Ban dau Doi dung tai Tram gac cu (37, -60)
	bridge.step(1.0 / 30.0, CombatRules.Command.HOLD, Vector3(0.0, 0.0, 6.0), Vector3.ZERO)
	var init_mk: Vector3 = bridge.get_map_squad_markers()[0]["pos"]
	assert_lt(init_mk.distance_to(Vector3(37.0, 0.0, -60.0)), 6.0, "AC63.1: Squad starts at old post (37, -60)")

	# Nguoi choi di chuyen Tram gac sang vi tri moi (65, -75)
	var changed_count := [0]
	cc.changed.connect(func(): changed_count[0] += 1)
	assert_true(cc.move_post(2, Vector3(65.0, 0.0, -75.0), 90))
	assert_eq(changed_count[0], 1, "AC63.1: move_post emits CommandCenter.changed")

	bridge.sync_player_army(army, cc, Vector3(0.0, 0.0, 6.0), Vector3.ZERO, false)
	for _t in range(260):
		bridge.step(1.0 / 30.0, CombatRules.Command.HOLD, Vector3(0.0, 0.0, 6.0), Vector3.ZERO)

	var moved_mk: Vector3 = bridge.get_map_squad_markers()[0]["pos"]
	assert_lt(moved_mk.distance_to(Vector3(65.0, 0.0, -75.0)), 6.0, "AC63.1: Stationed squad marched to moved Guard Post (65, -75)")
	bridge.free()


func test_ac63_2_wiped_guard_post_units_never_resurrect_mid_raid_until_restored() -> void:
	var army := Army.new()
	var cc := CommandCenter.new()
	var guards := army.recruit_batch(CombatRules.UnitType.INFANTRY, 12)
	assert_eq(guards.size(), 12)

	cc.register_post(Vector3(0.0, 0.0, -45.0), 0, -1, 1, 1)
	cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 12}, army, "Đội Chốt", Squad.Role.GARRISON)
	cc.assign_squad_to_post(1, 1)

	var bridge := WorldBattleBridge.new()
	bridge.sync_player_army(army, cc, Vector3.ZERO, Vector3.ZERO, true)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 12)

	# Quai tap kich dong ap dao tieu diet sach Doi canh gac
	bridge.spawn_mass_raid_wave(Vector3(0.0, 0.0, -48.0), 60, 30, Vector3(0.0, 0.0, -45.0))
	for _t in range(450):
		bridge.step(1.0 / 30.0, CombatRules.Command.HOLD, Vector3.ZERO, Vector3.ZERO)
		if bridge.count_alive(WorldBattleBridge.FACTION_PLAYER) == 0:
			break

	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 0, "AC63.2: Guard Post squad wiped out by overwhelming raid")
	for u in guards:
		assert_true(u.is_down(), "AC63.2: Dead MultiMesh soldier synced u.hp == 0 back to Army UnitState")

	# Giua dot tap kich: goi sync_player_army nhieu lan -> TUYET DOI KHONG hoi sinh linh da chet!
	bridge.sync_player_army(army, cc, Vector3.ZERO, Vector3.ZERO, false)
	bridge.step(1.0 / 30.0, CombatRules.Command.HOLD, Vector3.ZERO, Vector3.ZERO)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 0, "AC63.2: Dead units MUST NOT resurrect mid-raid on re-sync")

	# Chi khi dot tap kich ket thuc / Tuong ve thanh (army.restore_all) -> linh moi duoc hoi phuc!
	bridge.clear_raid_enemies()
	army.restore_all()
	bridge.sync_player_army(army, cc, Vector3.ZERO, Vector3.ZERO, false)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 12, "AC63.2: Units revive cleanly after raid ends / return to camp")
	bridge.free()


func test_ac63_3_citadel_expedition_advance_climbs_ramp_without_wall_teleport_and_retreat_disengages() -> void:
	var tgen := TerrainGen.new()
	var army := Army.new()
	var cc := CommandCenter.new()
	army.recruit_batch(CombatRules.UnitType.INFANTRY, 60)
	cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 30}, army, "Đội Viễn Chinh 1", Squad.Role.EXPEDITION)
	cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 30}, army, "Đội Viễn Chinh 2", Squad.Role.EXPEDITION)

	var bridge := WorldBattleBridge.new()
	bridge.setup_world_refs(tgen, null)

	# Dat cong trinh & quan dich tren cao nguyen Hac Thanh (y = 19m) sat mep tuong Nam-Dong
	bridge.sim.register_structure(9001, WorldBattleBridge.FACTION_ENEMY, Vector3(470.0, 19.0, -188.0), 4.0, 2000, false)
	var esid := bridge.brain.create_squad(WorldBattleBridge.FACTION_ENEMY, CombatRules.UnitType.INFANTRY, Vector3(430.0, 0.0, -192.0), CombatRules.Command.HOLD, CommandCenter.Pool.GARRISON)
	for ei in range(25):
		var epx := 424.0 + float(ei % 5) * 2.0
		var epz := -190.0 - float(ei / 5) * 2.0
		bridge.store.spawn_unit(WorldBattleBridge.FACTION_ENEMY, CombatRules.UnitType.INFANTRY, esid, ei, epx, tgen.walkable_height_at(epx, epz), epz, 0.0, 2, 220, 10, 1.5, 5.5, 1.0)

	# Tuong xuat phat duoi dong bang sat chan vach da phia Nam-Dong (480, -96, y ~ 0) -> di vong ra chan doc (615, -118) -> leo doc -> qua cong Nam (430, -168) -> vao san (-190)
	var gen_waypoints := [
		Vector3(560.0, 0.0, -108.0),
		Vector3(612.0, 0.0, -118.0),
		Vector3(544.0, 0.0, -116.0),
		Vector3(472.0, 0.0, -124.0),
		Vector3(434.0, 0.0, -148.0),
		Vector3(430.0, 0.0, -166.0),
		Vector3(430.0, 0.0, -186.0),
	]
	var gen_pos := Vector3(480.0, 0.0, -96.0)
	bridge.sync_player_army(army, cc, gen_pos, Vector3.ZERO, true)

	var wp_i := 0
	var max_dy_per_tick := 0.0
	var illegal_wall_cross := false
	var prev_y := PackedFloat32Array()
	prev_y.resize(bridge.store.high_water)
	var prev_in_wall := PackedByteArray()
	prev_in_wall.resize(bridge.store.high_water)
	for i in range(bridge.store.high_water):
		prev_y[i] = bridge.store.pos_y[i]
		prev_in_wall[i] = 1 if SquadBrain._citadel_wall_norm(bridge.store.pos_x[i], bridge.store.pos_z[i]) < 1.0 else 0

	for _t in range(1850):
		var target_wp: Vector3 = gen_waypoints[wp_i]
		var to_wp := target_wp - gen_pos
		var d_wp := Vector2(to_wp.x, to_wp.z).length()
		var gyaw := atan2(to_wp.x, -to_wp.z) if d_wp > 0.05 else 0.0
		if d_wp <= 0.35:
			if wp_i < gen_waypoints.size() - 1:
				wp_i += 1
		else:
			var step_g := minf(d_wp, 6.2 * (1.0 / 30.0))
			gen_pos += Vector3(to_wp.x / d_wp * step_g, 0.0, to_wp.z / d_wp * step_g)
		bridge.step(1.0 / 30.0, CombatRules.Command.ADVANCE, gen_pos, Vector3.ZERO, null, gyaw, true)

		for i in range(bridge.store.high_water):
			if bridge.store.alive[i] == 1 and bridge.store.faction[i] == WorldBattleBridge.FACTION_PLAYER:
				var dy := absf(bridge.store.pos_y[i] - prev_y[i])
				if dy > max_dy_per_tick:
					max_dy_per_tick = dy
				prev_y[i] = bridge.store.pos_y[i]
				var now_in := 1 if SquadBrain._citadel_wall_norm(bridge.store.pos_x[i], bridge.store.pos_z[i]) < 1.0 else 0
				if now_in != prev_in_wall[i]:
					# Moi lan vuot ranh tuong 18 canh PHAI di qua Cong Nam (|x - 430| <= 8.5, z > -184)
					if absf(bridge.store.pos_x[i] - 430.0) > 8.5 or bridge.store.pos_z[i] < -184.0:
						illegal_wall_cross = true
					prev_in_wall[i] = now_in

	assert_false(illegal_wall_cross, "AC63.3: No soldier ever phased/teleported through Citadel wall outside South Gate")
	assert_lt(max_dy_per_tick, 3.0, "AC63.3: Smooth ramp elevation climb with zero 19m cliff teleports (max_dy=%.2f)" % max_dy_per_tick)

	# Kiem tra quan da vao ben trong san Hac Thanh va dang giao chien
	var inside_before_retreat := 0
	for i in range(bridge.store.high_water):
		if bridge.store.alive[i] == 1 and bridge.store.faction[i] == WorldBattleBridge.FACTION_PLAYER:
			if SquadBrain._citadel_wall_norm(bridge.store.pos_x[i], bridge.store.pos_z[i]) < 1.0:
				inside_before_retreat += 1
	assert_gt(inside_before_retreat, 25, "AC63.3: Troops marched smoothly through South Gate into Citadel courtyard")

	# Nguoi choi bam [3] RUT LUI va chay nguoc ra ngoai Cong Nam xuong doc!
	var retreat_wps := [
		Vector3(430.0, 0.0, -162.0),
		Vector3(448.0, 0.0, -134.0),
		Vector3(506.0, 0.0, -118.0),
	]
	var r_i := 0
	var player_attacks_during_retreat := 0
	for t_ret in range(520):
		var r_wp: Vector3 = retreat_wps[r_i]
		var to_r := r_wp - gen_pos
		var d_r := Vector2(to_r.x, to_r.z).length()
		var ryaw := atan2(to_r.x, -to_r.z) if d_r > 0.05 else PI
		if d_r <= 0.4:
			if r_i < retreat_wps.size() - 1:
				r_i += 1
		else:
			var step_r := minf(d_r, 6.2 * (1.0 / 30.0))
			gen_pos += Vector3(to_r.x / d_r * step_r, 0.0, to_r.z / d_r * step_r)
		bridge.step(1.0 / 30.0, CombatRules.Command.RETREAT, gen_pos, Vector3.ZERO, null, ryaw, true)
		if t_ret >= 2:
			for i in range(bridge.store.high_water):
				if bridge.store.alive[i] == 1 and bridge.store.faction[i] == WorldBattleBridge.FACTION_PLAYER:
					if bridge.store.target_unit[i] >= 0 or bridge.store.target_struct[i] >= 0:
						player_attacks_during_retreat += 1

	assert_eq(player_attacks_during_retreat, 0, "AC63.3: On RETREAT, 100% of player soldiers drop targets immediately and stop fighting")

	var retreated_outside := 0
	var total_p_alive := 0
	for i in range(bridge.store.high_water):
		if bridge.store.alive[i] == 1 and bridge.store.faction[i] == WorldBattleBridge.FACTION_PLAYER:
			total_p_alive += 1
			if SquadBrain._citadel_wall_norm(bridge.store.pos_x[i], bridge.store.pos_z[i]) >= 1.0:
				retreated_outside += 1
	assert_gt(total_p_alive, 15)
	assert_eq(retreated_outside, total_p_alive, "AC63.3: All surviving soldiers retreated out of Citadel through South Gate and onto ramp")
	bridge.free()
