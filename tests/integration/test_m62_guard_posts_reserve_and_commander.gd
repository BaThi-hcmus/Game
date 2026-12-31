extends GutTest


func test_ac62_1_assign_two_squads_to_posts_spawns_and_marches_out_while_buying_30_stays_hidden() -> void:
	var eco := Economy.new(5000, 0)
	var army := Army.new()
	var cc := CommandCenter.new()
	var gc := GarrisonCommander.new()
	gc.level = 3
	gc.state = GarrisonCommander.State.STANDBY
	cc.commander_delegated = true

	# Dang ky 2 Tram gac ngoai thanh giong save cua nguoi choi
	var pid2 := cc.register_post(Vector3(37.0, 0.0, -60.0), 0, -1, 2, 3)
	var pid3 := cc.register_post(Vector3(-50.0, 0.0, -50.0), 0, -1, 3, 3)
	assert_eq(pid2, 2)
	assert_eq(pid3, 3)

	# Tuyen 90 linh chia lam 3 Doi Noi Thanh (30 linh/Doi)
	Barracks.recruit_batch(CombatRules.UnitType.INFANTRY, 90, eco, army)
	var sq1_res := cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 30}, army, "Đội 1", Squad.Role.GARRISON)
	var sq2_res := cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 30}, army, "Đội 2", Squad.Role.GARRISON)
	var sq3_res := cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 30}, army, "Đội 3", Squad.Role.GARRISON)
	assert_true(bool(sq1_res["ok"]) and bool(sq2_res["ok"]) and bool(sq3_res["ok"]))

	var bridge := WorldBattleBridge.new()
	bridge.commander_controlled = true
	bridge.sync_player_army(army, cc, Vector3(0.0, 0.0, 6.0), Vector3.ZERO, true)

	# Ban dau ca 3 Doi deu trong thanh -> chi hien TOI DA 1 Doi (30 linh), 60 linh an trong doanh trai
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 30, "AC62.1: Only 1 inner-camp squad (30) rendered initially")

	# Nguoi choi mo Map dieu phoi Doi 1 va Doi 2 ra 2 Tram gac #2 va #3
	assert_true(cc.assign_squad_to_post(1, 2))
	assert_true(cc.assign_squad_to_post(2, 3))
	bridge.sync_player_army(army, cc, Vector3(0.0, 0.0, 6.0), Vector3.ZERO, false)

	# Ca 2 Doi Tram gac (60 linh) + 1 Doi giu thanh (30 linh) = 90 linh XUAT HIEN NGAY!
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 90, "AC62.1: Both Guard Post squads (60) + 1 inner squad (30) appear")

	# Nguoi choi bam Mua +30 linh -> vao Du Bi -> PHAI AN HOAN TOAN (van giu nguyen 90 linh, KHONG chen chuc!)
	var bought := Barracks.recruit_batch(CombatRules.UnitType.INFANTRY, 30, eco, army)
	assert_eq(bought, 30)
	bridge.sync_player_army(army, cc, Vector3(0.0, 0.0, 6.0), Vector3.ZERO, false)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 90, "AC62.1: Buying +30 Reserve soldiers keeps them 100% hidden (still 90 rendered)")

	# Ke ca khi bat garrison_mobilized nhung Don Truong chua dieu dong 30 linh Du Bi nay, ho van an trong doanh trai!
	bridge.set_garrison_mobilized(true)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 90, "AC62.1: Undispatched Reserve stays hidden in barracks under Commander control")
	bridge.set_garrison_mobilized(false)

	# Cho mo phong chay 21s (~93m qua cau song o toc do 5.5 m/s) -> kiem tra 2 Doi Tram gac THUC SU DI CHUYEN tu Thanh ra toi 2 Tram gac!
	for _t in range(630):
		bridge.step(1.0 / 30.0, CombatRules.Command.HOLD, Vector3(0.0, 0.0, 6.0), Vector3.ZERO)

	var near_post2 := 0
	var near_post3 := 0
	for mk in bridge.get_map_squad_markers():
		var mp: Vector3 = mk["pos"]
		if mp.distance_to(Vector3(37.0, 0.0, -60.0)) < 10.0:
			near_post2 += int(mk["count"])
		elif mp.distance_to(Vector3(-50.0, 0.0, -50.0)) < 10.0:
			near_post3 += int(mk["count"])
	assert_eq(near_post2, 30, "AC62.1: Squad 1 marched from Camp to Guard Post #2 (37, -60)")
	assert_eq(near_post3, 30, "AC62.1: Squad 2 marched from Camp to Guard Post #3 (-50, -50)")
	bridge.free()


func test_ac62_2_garrison_commander_dispatches_front_troops_to_back_wall_and_kills_brutes_and_raiders() -> void:
	var army := Army.new()
	var cc := CommandCenter.new()
	var alerts := AlertSystem.new()
	var gc := GarrisonCommander.new()
	gc.level = 3
	gc.state = GarrisonCommander.State.STANDBY
	cc.commander_delegated = true

	# 60 linh dang ranh o thanh phia truoc (2 Doi Noi Thanh + 30 Du Bi)
	var u_all := army.recruit_batch(CombatRules.UnitType.INFANTRY, 90)
	assert_eq(u_all.size(), 90)
	cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 30}, army, "Đội Trước 1", Squad.Role.GARRISON)
	cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 30}, army, "Đội Trước 2", Squad.Role.GARRISON)

	var bridge := WorldBattleBridge.new()
	bridge.commander_controlled = true
	bridge.commander_speed_mul = gc.dispatch_speed_mul()
	bridge.sync_player_army(army, cc, Vector3(0.0, 0.0, 12.0), Vector3(0.0, 0.0, 8.0), true)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 30, "AC62.2: Peacetime shows 1 squad (30) at front of camp")

	# Dich tan cong TUONG PHIA SAU (z = -38): gom ca MultiMesh Raiders + Node Enemy (BRUTE)
	var back_wall_pos := Vector3(0.0, 0.0, -38.0)
	bridge.spawn_mass_raid_wave(Vector3(0.0, 0.0, -42.0), 20, 10, back_wall_pos)
	var brute := Enemy.new()
	brute.is_raider = true
	brute.setup(9001, "BRUTE", back_wall_pos)

	# Bao dong o tuong phia sau & cho Don Truong step_ai
	alerts.report_threat(back_wall_pos, 31, 240.0, 0.0, false)
	var upos := {}
	bridge.fill_player_unit_positions(upos)
	gc.step_ai(0.3, alerts.active_list(), cc, army, upos, Callable(), 1.0, cc.commander_delegated)
	gc.step_ai(3.0, alerts.active_list(), cc, army, upos, Callable(), 1.0, cc.commander_delegated)

	# Sync sau khi Don Truong phat lenh dieu quan
	bridge.sync_player_army(army, cc, Vector3(0.0, 0.0, 12.0), Vector3(0.0, 0.0, 8.0), false)
	assert_gt(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 30, "AC62.2: Commander mobilizes additional squads/reserves from barracks")

	# Mo phong giao tranh: quan tu phia truoc (z=+13) chay ra tuong phia sau (z=-38) va tieu diet ca Brute lan Raiders!
	var enemy_nodes := [brute]
	for _t in range(600):
		bridge.step(1.0 / 30.0, CombatRules.Command.HOLD, Vector3(0.0, 0.0, 12.0), Vector3(0.0, 0.0, 8.0), null, PI, false, back_wall_pos, alerts)
		bridge.step_node_enemies_combat(1.0 / 30.0, enemy_nodes)
		if brute.unit_state.is_down() and not bridge.has_active_raid_units():
			break

	assert_true(brute.unit_state.is_down(), "AC62.2: Dispatched MultiMesh troops killed the back-wall BRUTE node enemy")
	assert_false(bridge.has_active_raid_units(), "AC62.2: Dispatched MultiMesh troops wiped out all back-wall MultiMesh raiders")
	brute.free()
	bridge.free()
