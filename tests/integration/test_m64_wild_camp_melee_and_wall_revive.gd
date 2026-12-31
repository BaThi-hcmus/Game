extends GutTest


func test_ac64_1_guard_post_detect_radius_scales_by_level_1_2_3_and_engages() -> void:
	var cc := CommandCenter.new()
	cc.register_post(Vector3(-40.0, 0.0, -40.0), 0, -1, 1, 1)
	cc.register_post(Vector3(0.0, 0.0, -50.0), 0, -1, 2, 2)
	cc.register_post(Vector3(40.0, 0.0, -40.0), 0, -1, 3, 3)

	assert_eq(cc.post_detect_radius(1), 22.0, "AC64.1: Level 1 Guard Post detect_radius == 22m")
	assert_eq(cc.post_detect_radius(2), 34.0, "AC64.1: Level 2 Guard Post detect_radius == 34m")
	assert_eq(cc.post_detect_radius(3), 48.0, "AC64.1: Level 3 Guard Post detect_radius == 48m")
	assert_eq(cc.post_leash_radius(1), 28.0)
	assert_eq(cc.post_leash_radius(2), 36.0)
	assert_eq(cc.post_leash_radius(3), 44.0)

	# Doi canh gac o Tram Cap 3 (40, -40) phat hien va lao ra danh dich o khoang cach 38m (>12m mac dinh, <=48m Cap 3)
	var army := Army.new()
	army.recruit_batch(CombatRules.UnitType.INFANTRY, 20)
	cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 20}, army, "Đội Trạm Lv3", Squad.Role.GARRISON)
	cc.assign_squad_to_post(1, 3)

	var bridge := WorldBattleBridge.new()
	bridge.sync_player_army(army, cc, Vector3.ZERO, Vector3.ZERO, true)

	var esid := bridge.brain.create_squad(WorldBattleBridge.FACTION_ENEMY, CombatRules.UnitType.INFANTRY, Vector3(40.0, 0.0, -76.0), CombatRules.Command.HOLD, CommandCenter.Pool.GARRISON)
	for ei in range(6):
		bridge.store.spawn_unit(WorldBattleBridge.FACTION_ENEMY, CombatRules.UnitType.INFANTRY, esid, ei, 40.0 + float(ei), 0.0, -76.0, 0.0, 1, 80, 8, 1.5, 5.0, 1.0)

	for _t in range(18):
		bridge.step(1.0 / 30.0, CombatRules.Command.HOLD, Vector3.ZERO, Vector3.ZERO)

	var locked_targets := 0
	for i in range(bridge.store.high_water):
		if bridge.store.alive[i] == 1 and bridge.store.faction[i] == WorldBattleBridge.FACTION_PLAYER and bridge.store.target_unit[i] >= 0:
			locked_targets += 1
	assert_gt(locked_targets, 0, "AC64.1: Lv3 Guard Post squad locks onto enemy 36m away within 48m detect radius")
	bridge.free()


func test_ac64_2_wild_monster_camp_20_enemies_runs_smoothly_to_melee_without_teleporting() -> void:
	var army := Army.new()
	var cc := CommandCenter.new()
	army.recruit_batch(CombatRules.UnitType.INFANTRY, 30)
	cc.create_squad_by_counts({CombatRules.UnitType.INFANTRY: 30}, army, "Đội Viễn Chinh", Squad.Role.EXPEDITION)

	var bridge := WorldBattleBridge.new()
	var gen_pos := Vector3(0.0, 0.0, -82.0)
	bridge.sync_player_army(army, cc, gen_pos, Vector3.ZERO, true)

	# Tao 1 ai quai vat hoang da gom 20 Node Enemy dung sat nhau tai (0, 0, -96) (~11-14m phia truoc linh)
	var monsters: Array = []
	for m_i in range(20):
		var e := Enemy.new()
		var mx := -4.0 + float(m_i % 5) * 2.0
		var mz := -94.0 - float(m_i / 5) * 1.8
		e.setup(8000 + m_i, "MELEE", Vector3(mx, 0.0, mz))
		monsters.append(e)

	# O lenh HOLD [2]: bo binh giu nguyen doi hinh, khong lao vao ai quai
	for _t in range(10):
		bridge.step(1.0 / 30.0, CombatRules.Command.HOLD, gen_pos, Vector3.ZERO, null, 0.0, false, Vector3(99999, 0, 99999), null, monsters)

	var prev_px := PackedFloat32Array()
	var prev_pz := PackedFloat32Array()
	prev_px.resize(bridge.store.high_water)
	prev_pz.resize(bridge.store.high_water)
	var start_min_z := 999.0
	for i in range(bridge.store.high_water):
		prev_px[i] = bridge.store.pos_x[i]
		prev_pz[i] = bridge.store.pos_z[i]
		if bridge.store.alive[i] == 1:
			start_min_z = minf(start_min_z, bridge.store.pos_z[i])

	# Bam [1] TIEN CONG: kiem tra TUNG TICK 1/30s khong co linh nao dich chuyen tuc thoi (>0.40m/tick)!
	var max_step_per_tick := 0.0
	var min_z_after_0_2s := 999.0
	for t in range(120):
		bridge.step(1.0 / 30.0, CombatRules.Command.ADVANCE, gen_pos, Vector3.ZERO, null, 0.0, false, Vector3(99999, 0, 99999), null, monsters)
		for i in range(bridge.store.high_water):
			if bridge.store.alive[i] == 1 and bridge.store.faction[i] == WorldBattleBridge.FACTION_PLAYER:
				var d_tick := Vector2(bridge.store.pos_x[i] - prev_px[i], bridge.store.pos_z[i] - prev_pz[i]).length()
				if d_tick > max_step_per_tick:
					max_step_per_tick = d_tick
				prev_px[i] = bridge.store.pos_x[i]
				prev_pz[i] = bridge.store.pos_z[i]
				if t == 5:
					min_z_after_0_2s = minf(min_z_after_0_2s, bridge.store.pos_z[i])

	# 5.5 m/s * (1/30s) = 0.183m/tick (+ tach hang xom nho <= 0.36m/tick). Truoc khi sua bug 20x speed no nhay >3.6m/tick!
	assert_lt(max_step_per_tick, 0.25, "AC64.2: Soldiers run at normal 5.5 m/s speed with ZERO instant teleport (max_step=%.3fm)" % max_step_per_tick)
	assert_lt(absf(min_z_after_0_2s - start_min_z), 1.6, "AC64.2: After 0.2s soldiers only ran ~1.1m, not teleported 12m inside camp")

	var total_dmg_dealt := 0
	for m_var in monsters:
		var m_e: Enemy = m_var
		total_dmg_dealt += (m_e.unit_state.max_hp - m_e.unit_state.hp)
		m_e.free()
	assert_gt(total_dmg_dealt, 100, "AC64.2: Soldiers ran up and engaged monsters in close melee combat")
	bridge.free()


func test_ac64_3_fallen_expedition_units_only_revive_inside_city_walls_not_on_battle_ended_or_outer_plots() -> void:
	var w := World.new()
	# Dung tuong thanh khep kin [-19 .. +19] (cell 0..19) va mua them o dat mo rong ngoai tuong [0, -1] (Z = -40..-20)
	w.territory_system.owned_plots[Vector2i(0, -1)] = true
	for cx in range(0, 20):
		w.construction.grid.place(500 + cx, "wall_stone", Vector2i(cx, 0), 0)
		w.construction.grid.place(600 + cx, "wall_stone", Vector2i(cx, 19), 0)
	for cy in range(1, 19):
		w.construction.grid.place(700 + cy, "wall_stone", Vector2i(0, cy), 0)
		w.construction.grid.place(800 + cy, "wall_stone", Vector2i(19, cy), 0)

	var u_exp := w.army.recruit_batch(CombatRules.UnitType.INFANTRY, 10)
	u_exp[0].hp = 0
	u_exp[1].hp = 0
	assert_true(u_exp[0].is_down() and u_exp[1].is_down())

	# 1. Ket thuc giao tranh giua duong (_on_battle_ended) -> TUYET DOI KHONG hoi sinh!
	w.was_in_camp = false
	w._on_battle_ended()
	assert_true(u_exp[0].is_down() and u_exp[1].is_down(), "AC64.3: _on_battle_ended out in the field MUST NOT revive soldiers")

	# 2. Tuong di vao vung dat mo rong NGOAI tuong thanh (Z = -28, nam trong plot [0,-1] nhung CHUA QUA TUONG Z = -19) -> KHONG hoi sinh!
	w.check_camp_entry(Vector3(-5.0, 0.0, -28.0))
	assert_true(u_exp[0].is_down() and u_exp[1].is_down(), "AC64.3: Standing outside city walls (Z=-28) MUST NOT revive soldiers early")

	# 3. Tuong buoc qua cong vao BEN TRONG tuong thanh (Z = -15, nam trong [-19..+19]) -> HOI SINH NGAY!
	w.check_camp_entry(Vector3(-5.0, 0.0, -15.0))
	assert_false(u_exp[0].is_down() or u_exp[1].is_down(), "AC64.3: Stepping inside city walls revives fallen expedition soldiers")
	w.free()
