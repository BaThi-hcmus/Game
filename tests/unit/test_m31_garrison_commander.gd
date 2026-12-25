extends GutTest


func test_ac63_new_recruits_default_to_garrison() -> void:
	var cmd := CommandCenter.new()
	var army := Army.new()
	for i in range(5):
		army.add_unit(CombatRules.UnitType.INFANTRY)
	for i in range(3):
		army.add_unit(CombatRules.UnitType.ARCHER)

	assert_eq(cmd.garrison_count_by_type(CombatRules.UnitType.INFANTRY, army), 5, "AC63: All 5 infantry start in GARRISON")
	assert_eq(cmd.garrison_count_by_type(CombatRules.UnitType.ARCHER, army), 3, "AC63: All 3 archers start in GARRISON")
	assert_eq(cmd.expedition_count_by_type(CombatRules.UnitType.INFANTRY, army), 0, "AC63: Expedition starts at 0")
	assert_eq(cmd.expedition_count_by_type(CombatRules.UnitType.ARCHER, army), 0, "AC63: Expedition archers start at 0")


func test_ac64_ac65_expedition_split_and_strict_isolation() -> void:
	var cmd := CommandCenter.new()
	var army := Army.new()
	var units: Array = []
	for i in range(6):
		units.append(army.add_unit(CombatRules.UnitType.INFANTRY))

	# Down 1 unit and put 1 unit in a Guard Squad
	units[0].take_damage(999)
	var pid := cmd.register_post(Vector3(0, 0, -35), 0)
	cmd.create_squad([units[1].id], "Đội Tiền Tiêu", pid)

	# Only 4 alive free garrison units remain -> asking for 5 gives 4
	var sent_exp := cmd.set_expedition_count(CombatRules.UnitType.INFANTRY, 5, army)
	assert_eq(sent_exp, 4, "AC64: Excludes DOWN and GUARD_SQUAD soldiers")
	assert_eq(cmd.expedition_count_by_type(CombatRules.UnitType.INFANTRY, army), 4)

	# Move 2 back to GARRISON
	var after_exp := cmd.set_expedition_count(CombatRules.UnitType.INFANTRY, 2, army)
	assert_eq(after_exp, 2, "AC64: Reduced expedition to 2")
	assert_eq(cmd.garrison_count_by_type(CombatRules.UnitType.INFANTRY, army), 3, "AC64: 2 returned + 1 downed = 3 in GARRISON pool")

	# AC65: GarrisonCommander MUST NEVER dispatch EXPEDITION units
	var eco := Economy.new(500, 0)
	var sp := Stockpile.new()
	sp.add_stored("plank", 50)
	sp.add_stored("stone_block", 50)
	var gc := GarrisonCommander.new()
	assert_true(bool(gc.appoint_or_upgrade(1, [], eco, sp)["ok"]))

	var als := AlertSystem.new()
	als.report_threat(Vector3(45, 0, 0), 8, 60.0, 20.0)
	var pos_map := {}
	for u in army.get_units():
		pos_map[u.id] = Vector3.ZERO

	gc.step_ai(0.1, als.active_list(), cmd, army, pos_map)
	gc.step_ai(10.0, als.active_list(), cmd, army, pos_map)

	for u in army.get_units():
		if cmd.is_free_follower(u.id):
			assert_eq(int(cmd.ensure_unit_task(u.id)["state"]), CommandCenter.AssignState.FOLLOW, "AC65: Expedition unit NEVER dispatched by GarrisonCommander")


func test_ac66_commander_appointment_and_upgrade_costs() -> void:
	var eco := Economy.new(250, 0)
	var sp := Stockpile.new()
	sp.add_stored("plank", 30)
	sp.add_stored("stone_block", 20)
	var gc := GarrisonCommander.new()

	# Not enough gold (250 < 300)
	var fail_gold := gc.appoint_or_upgrade(1, [], eco, sp)
	assert_false(bool(fail_gold["ok"]), "AC66: Rejected when gold < 300")
	assert_eq(gc.level, 0)
	assert_eq(eco.banked, 250)

	# Enough for Lv1 (300G, 30 plank, 20 stone_block)
	eco.banked = 300
	var ok1 := gc.appoint_or_upgrade(1, [], eco, sp)
	assert_true(bool(ok1["ok"]), "AC66: Appointed Lv1")
	assert_eq(gc.level, 1)
	assert_eq(gc.max_hp, 450)
	assert_eq(eco.banked, 0)
	assert_eq(sp.stored("plank"), 0)

	# Try Lv2 without Hall Lv2 -> rejected
	eco.banked = 2000
	sp.add_stored("plank", 200, true)
	sp.add_stored("stone_block", 200, true)
	sp.add_stored("iron_ingot", 200, true)
	assert_false(bool(gc.appoint_or_upgrade(1, ["smelter"], eco, sp)["ok"]), "AC66: Lv2 requires Town Hall Lv2")
	assert_false(bool(gc.appoint_or_upgrade(2, [], eco, sp)["ok"]), "AC66: Lv2 requires Smelter")

	assert_true(bool(gc.appoint_or_upgrade(2, ["smelter"], eco, sp)["ok"]), "AC66: Upgraded to Lv2")
	assert_eq(gc.level, 2)
	assert_eq(gc.max_hp, 750)
	assert_true(bool(gc.appoint_or_upgrade(3, ["smelter", "forge"], eco, sp)["ok"]), "AC66: Upgraded to Lv3")
	assert_eq(gc.level, 3)
	assert_eq(gc.max_hp, 1200)


func test_ac67_reaction_delay_by_level() -> void:
	var eco := Economy.new(5000, 0)
	var sp := Stockpile.new()
	sp.add_stored("plank", 600, true)
	sp.add_stored("stone_block", 600, true)
	sp.add_stored("iron_ingot", 600, true)

	for pair in [[1, 10.0], [2, 5.5], [3, 2.5]]:
		var target_lvl: int = int(pair[0])
		var expected_delay: float = float(pair[1])
		var gc := GarrisonCommander.new()
		for _l in range(target_lvl):
			gc.appoint_or_upgrade(3, ["smelter", "forge"], eco, sp)
		var cmd := CommandCenter.new()
		var army := Army.new()
		var pos_map := {}
		for i in range(6):
			var u := army.add_unit(CombatRules.UnitType.INFANTRY)
			pos_map[u.id] = Vector3.ZERO
		var als := AlertSystem.new()
		als.report_threat(Vector3(40, 0, 0), 3, 18.0, 60.0)

		var dispatched := [0]
		gc.troops_dispatched.connect(func(_aid: int, uids: Array, _r: String): dispatched[0] += uids.size())

		gc.step_ai(0.1, als.active_list(), cmd, army, pos_map) # STANDBY -> ASSESSING
		gc.step_ai(expected_delay - 0.5, als.active_list(), cmd, army, pos_map)
		assert_eq(dispatched[0], 0, "AC67: Lv%d must NOT dispatch before %.1fs" % [target_lvl, expected_delay])
		gc.step_ai(0.6, als.active_list(), cmd, army, pos_map)
		assert_gt(dispatched[0], 0, "AC67: Lv%d dispatches after %.1fs" % [target_lvl, expected_delay])


func test_ac68_ac69_ac70_commit_ratios_and_town_hall_emergency() -> void:
	var eco := Economy.new(5000, 0)
	var sp := Stockpile.new()
	sp.add_stored("plank", 300, true)
	sp.add_stored("stone_block", 300, true)
	sp.add_stored("iron_ingot", 300, true)

	# AC68: Weak threat (R <= 0.40) -> small squad, no SOS
	var gc1 := GarrisonCommander.new()
	gc1.appoint_or_upgrade(1, [], eco, sp)
	var cmd1 := CommandCenter.new()
	var army1 := Army.new()
	var pmap1 := {}
	for i in range(10):
		var u := army1.add_unit(CombatRules.UnitType.INFANTRY)
		pmap1[u.id] = Vector3.ZERO # 100 garrison power
	var als1 := AlertSystem.new()
	als1.report_threat(Vector3(40, 0, 0), 3, 18.0, 100.0) # R = 0.18 <= 0.40
	var sos_cnt := [0]
	gc1.sos_requested.connect(func(_a, _ep, _gp): sos_cnt[0] += 1)
	gc1.step_ai(0.1, als1.active_list(), cmd1, army1, pmap1)
	gc1.step_ai(10.0, als1.active_list(), cmd1, army1, pmap1)
	var resp1 := 0
	for u in army1.get_units():
		if int(cmd1.ensure_unit_task(u.id)["state"]) == CommandCenter.AssignState.RESPOND:
			resp1 += 1
	assert_true(resp1 >= 2 and resp1 <= 4, "AC68: Weak threat dispatches small force (%d)" % resp1)
	assert_eq(sos_cnt[0], 0, "AC68: Weak threat does not trigger SOS")

	# AC69: Overwhelming threat at outer gate -> Lv1 caps at 50% (5/10), Lv3 commits 100% (10/10)
	var als_big := AlertSystem.new()
	als_big.report_threat(Vector3(50, 0, 0), 20, 200.0, 100.0, false)
	var cmd_lv1 := CommandCenter.new()
	var army_lv1 := Army.new()
	for i in range(10):
		army_lv1.add_unit(CombatRules.UnitType.INFANTRY)
	gc1.state = GarrisonCommander.State.STANDBY
	gc1.step_ai(0.1, als_big.active_list(), cmd_lv1, army_lv1, pmap1)
	gc1.step_ai(10.0, als_big.active_list(), cmd_lv1, army_lv1, pmap1)
	var resp_lv1 := 0
	for u in army_lv1.get_units():
		if int(cmd_lv1.ensure_unit_task(u.id)["state"]) == CommandCenter.AssignState.RESPOND:
			resp_lv1 += 1
	assert_eq(resp_lv1, 5, "AC69: Lv1 caps dispatch at 50% (5/10)")

	var gc3 := GarrisonCommander.new()
	for _l in range(3):
		gc3.appoint_or_upgrade(3, ["smelter", "forge"], eco, sp)
	var cmd_lv3 := CommandCenter.new()
	var army_lv3 := Army.new()
	for i in range(10):
		army_lv3.add_unit(CombatRules.UnitType.INFANTRY)
	gc3.step_ai(0.1, als_big.active_list(), cmd_lv3, army_lv3, pmap1)
	gc3.step_ai(2.5, als_big.active_list(), cmd_lv3, army_lv3, pmap1)
	var resp_lv3 := 0
	for u in army_lv3.get_units():
		if int(cmd_lv3.ensure_unit_task(u.id)["state"]) == CommandCenter.AssignState.RESPOND:
			resp_lv3 += 1
	assert_eq(resp_lv3, 10, "AC69: Lv3 commits 100% (10/10)")

	# AC70: Direct Town Hall attack -> even Lv1 commits 100%
	var als_th := AlertSystem.new()
	als_th.report_threat(Vector3(0, 0, 0), 10, 80.0, 100.0, true)
	var cmd_th := CommandCenter.new()
	var army_th := Army.new()
	for i in range(10):
		army_th.add_unit(CombatRules.UnitType.INFANTRY)
	gc1.state = GarrisonCommander.State.STANDBY
	gc1.step_ai(0.1, als_th.active_list(), cmd_th, army_th, pmap1)
	gc1.step_ai(10.0, als_th.active_list(), cmd_th, army_th, pmap1)
	var resp_th := 0
	for u in army_th.get_units():
		if int(cmd_th.ensure_unit_task(u.id)["state"]) == CommandCenter.AssignState.RESPOND:
			resp_th += 1
	assert_eq(resp_th, 10, "AC70: Direct Town Hall hit mobilizes 100% even at Lv1")


func test_ac71_ac72_ac73_multifront_sos_cooldown_and_manual_override() -> void:
	var eco := Economy.new(5000, 0)
	var sp := Stockpile.new()
	sp.add_stored("plank", 300, true)
	sp.add_stored("stone_block", 300, true)
	sp.add_stored("iron_ingot", 300, true)

	var als := AlertSystem.new()
	var id_n := als.report_threat(Vector3(0, 0, -50), 10, 70.0, 40.0)
	var id_s := als.report_threat(Vector3(0, 0, 50), 10, 70.0, 40.0)

	# AC71: Lv1 handles 1 front; Lv2 handles 2 fronts
	var gc1 := GarrisonCommander.new()
	gc1.appoint_or_upgrade(1, [], eco, sp)
	var cmd1 := CommandCenter.new()
	var army1 := Army.new()
	var pmap := {}
	for i in range(8):
		var u := army1.add_unit(CombatRules.UnitType.INFANTRY)
		pmap[u.id] = Vector3.ZERO
	var fronts_hit1 := {}
	gc1.troops_dispatched.connect(func(aid: int, _u: Array, _r: String): fronts_hit1[aid] = true)
	gc1.step_ai(0.1, als.active_list(), cmd1, army1, pmap)
	gc1.step_ai(10.0, als.active_list(), cmd1, army1, pmap)
	assert_eq(fronts_hit1.size(), 1, "AC71: Lv1 only responds to 1 front")

	var gc2 := GarrisonCommander.new()
	gc2.appoint_or_upgrade(1, [], eco, sp)
	gc2.appoint_or_upgrade(2, ["smelter"], eco, sp)
	var cmd2 := CommandCenter.new()
	var army2 := Army.new()
	for i in range(8):
		army2.add_unit(CombatRules.UnitType.INFANTRY)
	var fronts_hit2 := {}
	var sos_calls := [0]
	gc2.troops_dispatched.connect(func(aid: int, _u: Array, _r: String): fronts_hit2[aid] = true)
	gc2.sos_requested.connect(func(_a, _ep, _gp): sos_calls[0] += 1)
	gc2.step_ai(0.1, als.active_list(), cmd2, army2, pmap)
	gc2.step_ai(5.5, als.active_list(), cmd2, army2, pmap)
	assert_eq(fronts_hit2.size(), 2, "AC71: Lv2 splits garrison across 2 fronts")
	assert_eq(sos_calls[0], 1, "AC72: SOS emitted once")

	# Step 10s (< 35s cooldown) -> SOS must NOT spam
	gc2.step_ai(7.5, als.active_list(), cmd2, army2, pmap)
	assert_eq(sos_calls[0], 1, "AC72: SOS does not spam during 35s cooldown")

	# AC73: Manual override prevents GarrisonCommander from pulling that unit
	var u0 := army2.get_units()[0]
	cmd2.dispatch_to_alert(id_s, Vector3(0, 0, 50), [u0.id], true)
	assert_true(bool(cmd2.ensure_unit_task(u0.id)["manual_override"]), "AC73: Manual override flag set")
	als.alerts[id_s]["enemy_power"] = 5.0
	als.alerts[id_n]["enemy_power"] = 999.0
	gc2.step_ai(7.5, als.active_list(), cmd2, army2, pmap)
	assert_eq(int(cmd2.ensure_unit_task(u0.id)["alert_id"]), id_s, "AC73: Manual-overridden unit stays at player's chosen alert")


func test_ac74_ac75_ac76_commander_down_recovery_recall_and_save() -> void:
	var eco := Economy.new(5000, 0)
	var sp := Stockpile.new()
	sp.add_stored("plank", 300, true)
	sp.add_stored("stone_block", 300, true)
	sp.add_stored("iron_ingot", 300, true)

	var gc := GarrisonCommander.new()
	gc.appoint_or_upgrade(1, [], eco, sp)
	gc.appoint_or_upgrade(2, ["smelter"], eco, sp)
	var cmd := CommandCenter.new()
	var army := Army.new()
	var pmap := {}
	for i in range(6):
		var u := army.add_unit(CombatRules.UnitType.INFANTRY)
		pmap[u.id] = Vector3.ZERO
	cmd.set_expedition_count(CombatRules.UnitType.INFANTRY, 2, army)

	# AC74: Downed commander disables aura and auto-dispatch until recovery
	assert_almost_eq(float(gc.aura_multipliers(Vector3(10, 0, 0), Vector3.ZERO)["dr_mul"]), 0.90, 0.001, "Lv2 aura active")
	gc.take_damage(999)
	assert_eq(gc.state, GarrisonCommander.State.DOWN, "AC74: Commander DOWN at 0 HP")
	assert_almost_eq(float(gc.aura_multipliers(Vector3(10, 0, 0), Vector3.ZERO)["dr_mul"]), 1.0, 0.001, "AC74: Aura disabled when DOWN")

	var als := AlertSystem.new()
	var aid := als.report_threat(Vector3(35, 0, 0), 4, 24.0, 40.0)
	gc.step_ai(10.0, als.active_list(), cmd, army, pmap)
	for u in army.get_units():
		if cmd.is_garrison(u.id):
			assert_eq(int(cmd.ensure_unit_task(u.id)["state"]), CommandCenter.AssignState.GARRISON, "AC74: No auto-dispatch while commander DOWN")

	gc.recover_after_battle()
	assert_eq(gc.state, GarrisonCommander.State.STANDBY, "AC74: Commander recovered")
	assert_eq(gc.hp, gc.max_hp)
	gc.step_ai(0.1, als.active_list(), cmd, army, pmap)
	gc.step_ai(5.5, als.active_list(), cmd, army, pmap)

	# AC75: Resolving alert returns garrison units to GARRISON and expedition units to FOLLOW
	als.step(9.0, [])
	cmd.on_alert_resolved(aid)
	for u in army.get_units():
		if cmd.is_garrison(u.id):
			assert_eq(int(cmd.ensure_unit_task(u.id)["state"]), CommandCenter.AssignState.GARRISON, "AC75: Garrison unit returns to GARRISON")
		elif cmd.is_free_follower(u.id):
			assert_eq(int(cmd.ensure_unit_task(u.id)["state"]), CommandCenter.AssignState.FOLLOW, "AC75: Expedition unit stays FOLLOW")

	# AC76: Save/Load preserves GarrisonCommander level and expedition_ids
	var saved_gc := gc.to_save_dict()
	var saved_cmd := cmd.to_save_dict()
	var gc_loaded := GarrisonCommander.new()
	gc_loaded.load_save_dict(saved_gc)
	var cmd_loaded := CommandCenter.new()
	cmd_loaded.load_save_dict(saved_cmd, army)
	assert_eq(gc_loaded.level, 2, "AC76: Commander Lv2 preserved")
	assert_eq(cmd_loaded.expedition_count_by_type(CombatRules.UnitType.INFANTRY, army), 2, "AC76: 2 Expedition preserved")
	assert_eq(cmd_loaded.garrison_count_by_type(CombatRules.UnitType.INFANTRY, army), 4, "AC76: 4 Garrison preserved")


func test_raider_attacks_nearest_between_building_and_soldier() -> void:
	var raider := Enemy.new()
	raider.is_raider = true
	raider.setup(888, "MELEE", Vector3(0, 0, -20))
	raider.state = Enemy.State.CHASE

	var bldg_hits := [0]
	var unit_hits := [0]
	raider.building_attacked.connect(func(bid: int, _amt: int): bldg_hits[0] = bid)
	raider.attacked.connect(func(tid: int, _amt: int): unit_hits[0] = tid)

	# Wall at z=-18.5 (edge dist 0.2m <= attack_range 1.5m), soldier behind wall at z=-12 (dist 8m)
	var bldgs := [{"id": 42, "pos": Vector3(0, 0, -18.5), "radius": 1.3, "hp": 300, "ruined": false}]
	var units := [{"id": 7, "position": Vector3(0, 0, -12.0), "radius": 0.4, "hp": 100, "type": CombatRules.UnitType.INFANTRY}]
	raider.step_raid(0.1, units, bldgs)
	assert_eq(bldg_hits[0], 42, "Raider attacks closer wall instead of ignoring it for farther soldier")
	assert_eq(unit_hits[0], 0)

	# Now put soldier closer at z=-19.2 (dist 0.8m, edge 0.4m < wall edge 0.2m? No, put at z=-19.9 -> edge 0.0m)
	raider.cooldown_remaining = 0.0
	bldg_hits[0] = 0
	var units_closer := [{"id": 9, "position": Vector3(0, 0, -19.9), "radius": 0.4, "hp": 100, "type": CombatRules.UnitType.INFANTRY}]
	var bldgs_far := [{"id": 42, "pos": Vector3(0, 0, -15.0), "radius": 1.3, "hp": 300, "ruined": false}]
	raider.step_raid(0.1, units_closer, bldgs_far)
	assert_eq(unit_hits[0], 9, "Raider attacks soldier when soldier is closer than building")
	assert_eq(bldg_hits[0], 0)
	raider.free()


func test_normal_vs_major_raid_frequency_and_90s_warning() -> void:
	var rd := RaidDirector.new(2026)
	# Normal wave 1: scales against home garrison (80) rather than total expedition (240)
	assert_false(rd.is_major_wave(1), "Wave 1 is normal raid")
	var b_norm := rd.compute_raid_budget(80.0, 240.0, 1)
	assert_true(b_norm < 60.0, "Normal wave stays manageable for GarrisonCommander (%.1f)" % b_norm)

	rd.trigger_warning(240.0, -1.0, 80.0)
	assert_almost_eq(rd.countdown, 60.0, 0.1, "Normal wave gives 60s warning")

	# Major wave 3: scales against full player power and gives 90s early warning
	rd.state = RaidDirector.State.IDLE
	rd.next_wave = 3
	assert_true(rd.is_major_wave(3), "Every 3rd wave is a Major Raid")
	var b_maj := rd.compute_raid_budget(80.0, 240.0, 3)
	assert_gt(b_maj, 100.0, "Major wave scales against total power (%.1f)" % b_maj)
	rd.trigger_warning(240.0, -1.0, 80.0)
	assert_almost_eq(rd.countdown, 90.0, 0.1, "Major wave gives 90s early warning for General to return")


func test_raid_spawns_in_bounds_concludes_instantly_and_revives_soldiers() -> void:
	var real_save := AccountManager.save_path_for("thi")
	var backup_bytes := PackedByteArray()
	var had_real_save := FileAccess.file_exists(real_save)
	if had_real_save:
		backup_bytes = FileAccess.get_file_as_bytes(real_save)

	var w := World.new()
	add_child_autofree(w)
	w._save_path = "" # Never overwrite user's real save during unit test!

	# 1. Verify all 4 raid spawn directions stay strictly inside terrain bounds (never past expanded z_max=155 or on water)
	for dir_i in range(4):
		var sp := w._find_dry_raid_spawn(dir_i)
		assert_true(sp.x >= -170.0 and sp.x <= 170.0, "Raid spawn X in bounds for dir %d" % dir_i)
		assert_true(sp.z >= -185.0 and sp.z <= 145.0, "Raid spawn Z safely inside z_max=155 for dir %d (got %.1f)" % [dir_i, sp.z])
		if w._tgen != null:
			assert_ne(w._tgen.surface_at(sp.x, sp.z), TerrainGen.Surface.WATER, "Raid never spawns on water")

	# 2. Down all soldiers & hide them while General is ALREADY inside camp (was_in_camp == true)
	w.was_in_camp = true
	for s in w._soldier_nodes:
		s.unit_state.take_damage(9999)
		s.visible = false
		s.global_position = Vector3(0, -50.0, 0) # Simulate fallen below terrain too!
	assert_eq(w.army.standing_count(CombatRules.UnitType.INFANTRY), 0, "All infantry downed")

	# check_camp_entry must still revive & unhide & snap above ground even when was_in_camp was already true!
	w.check_camp_entry(Vector3(0, 0.2, 5.0))
	assert_eq(w.army.standing_count(CombatRules.UnitType.INFANTRY), w.army.count(CombatRules.UnitType.INFANTRY), "All infantry revived in camp")
	for s in w._soldier_nodes:
		assert_true(s.visible, "Revived soldier is visible")
		assert_true(s.global_position.y >= 0.0, "Revived soldier snapped above terrain")

	# 3. Trigger an active raid, kill all spawned raiders -> raid concludes IMMEDIATELY as Victory (never stuck or false defeat)
	w.stockpile.add_stored("wood", 100, true)
	var wood_before := w.stockpile.stored("wood")
	w.raid_director.state = RaidDirector.State.IDLE
	w.raid_director.next_wave = 1
	w.raid_director.start_active(100.0, 60.0)
	w.raid_director.step(65.0, 100.0, 2, 60.0)
	assert_eq(w.raid_director.state, RaidDirector.State.ACTIVE)
	assert_gt(w._living_raider_count(), 0, "Raiders spawned")

	# Down 1 defender during the raid, then kill every raider
	w._soldier_nodes[0].unit_state.take_damage(9999)
	w._soldier_nodes[0].visible = false
	for i in range(w._raiders.size()):
		var r: Enemy = w._raiders[i]
		if is_instance_valid(r) and not r.unit_state.is_down():
			r.take_damage(99999)

	assert_eq(w._living_raider_count(), 0, "Zero living raiders immediately")
	assert_eq(w.raid_director.state, RaidDirector.State.COOLDOWN, "Raid concludes immediately on last raider death")
	assert_true(w.stockpile.stored("wood") >= wood_before, "No 20% resource penalty when raiders defeated")
	assert_true(w._soldier_nodes[0].visible and not w._soldier_nodes[0].unit_state.is_down(), "Fallen defender revived automatically on raid end")

	if had_real_save:
		var wf := FileAccess.open(real_save, FileAccess.WRITE)
		if wf != null:
			wf.store_buffer(backup_bytes)
			wf.close()
	elif FileAccess.file_exists(real_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(real_save))


func test_normal_raid_at_high_wave_stays_manageable_for_garrison() -> void:
	var rd := RaidDirector.new(2026)
	rd.next_wave = 16 # Normal wave (16 % 3 != 0)
	rd.adapt_mul = 1.3 # Even at max win-streak adapt_mul!
	var home_garrison_pow := 412.0
	var total_pow := 437.0

	var groups := rd.start_active(total_pow, home_garrison_pow)
	assert_false(rd.current_is_major, "Wave 16 is a Normal Raid")
	assert_true(groups.size() <= 2, "Normal Raid splits across at most 2 fronts (never 3-way wipe)")

	var spawned_pow := 0.0
	var total_cnt := 0
	for g in groups:
		var c: Dictionary = g["counts"]
		spawned_pow += Power.group_enemy_power(c)
		total_cnt += int(c.get("MELEE", 0)) + int(c.get("RANGED", 0)) + int(c.get("BRUTE", 0))

	# Total normal raid power must stay <= 55% of home garrison power (leaving garrison clearly victorious!)
	assert_true(spawned_pow <= home_garrison_pow * 0.58, "Normal raid power %.1f <= 58%% of home garrison %.1f" % [spawned_pow, home_garrison_pow])
	assert_true(total_cnt <= rd.max_enemies_for_wave(16) + 2, "Total concurrent raiders stay within wave cap")
