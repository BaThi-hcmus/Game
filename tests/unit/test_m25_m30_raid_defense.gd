extends GutTest


func test_ac40_ac41_squad_guard_post_detect_and_leash() -> void:
	var cmd := CommandCenter.new()
	var army := Army.new()
	var u1 := army.add_unit(CombatRules.UnitType.INFANTRY)
	var u2 := army.add_unit(CombatRules.UnitType.INFANTRY)
	var u3 := army.add_unit(CombatRules.UnitType.ARCHER)

	var pid := cmd.register_post(Vector3(0, 0, -45), 0)
	assert_gt(pid, 0, "AC40: Outpost guard post registered within 90m")
	var sq := cmd.create_squad([u1.id, u2.id, u3.id], "Đội Nhất", pid)
	assert_not_null(sq, "AC40: 3-soldier squad created")
	assert_eq(sq.post_id, pid, "AC40: Squad assigned to post")

	var s := Soldier.new()
	s.setup(u1)
	var task := cmd.ensure_unit_task(u1.id)
	var pcenter: Vector3 = cmd.posts[pid]["pos"]
	var pslot := cmd.post_slot_pos(pid, int(task["slot_idx"]), u1.type)
	s.position = pslot

	# No enemies -> settles into GUARD state
	s.step_tactical(0.2, task, pcenter, pslot, cmd.detect_radius(), cmd.leash_radius(), cmd.regen_per_sec(), [])
	assert_eq(int(task["state"]), CommandCenter.AssignState.GUARD, "AC40: Soldier enters GUARD at post slot")

	# Enemy enters 22m detect_radius -> immediately switches to ENGAGE
	var enemies := [{"id": 501, "position": pcenter + Vector3(0, 0, -18), "radius": 0.4, "hp": 80, "type": CombatRules.UnitType.INFANTRY, "returning": false, "is_raider": true}]
	s.step_tactical(0.2, task, pcenter, pslot, cmd.detect_radius(), cmd.leash_radius(), cmd.regen_per_sec(), enemies)
	assert_eq(int(task["state"]), CommandCenter.AssignState.ENGAGE, "AC41: Soldier engages enemy inside 22m detect_radius")

	# Pulled beyond 30m leash_radius -> drops target and returns to post
	s.position = pcenter + Vector3(0, 0, -32.5)
	s.step_tactical(0.2, task, pcenter, pslot, cmd.detect_radius(), cmd.leash_radius(), cmd.regen_per_sec(), enemies)
	assert_eq(int(task["state"]), CommandCenter.AssignState.MOVING_TO_POST, "AC41: Soldier disengages when exceeding 30m leash")
	s.free()


func test_ac42_ac43_lieutenant_promotion_and_aura() -> void:
	var cmd := CommandCenter.new()
	var eco := Economy.new(300, 0)
	var army := Army.new()
	var u_lv1 := army.add_unit(CombatRules.UnitType.INFANTRY)
	var u_mate := army.add_unit(CombatRules.UnitType.INFANTRY)

	var fail_res := cmd.appoint_lieutenant(u_lv1, 1, eco)
	assert_false(bool(fail_res["ok"]), "AC42: Level 1 soldier rejected for Lieutenant")
	assert_eq(eco.banked, 300, "AC42: Gold untouched on failed promotion")

	army.set_type_level(CombatRules.UnitType.INFANTRY, 2) # base 100 * 1.2 = 120 HP
	var pid := cmd.register_post(Vector3(30, 0, 0), 0)
	var sq := cmd.create_squad([u_lv1.id, u_mate.id], "Đội Tiền Phong", pid)
	var ok_res := cmd.appoint_lieutenant(u_lv1, 1, eco, sq.id)
	assert_true(bool(ok_res["ok"]), "AC42: Level 2 soldier promoted to Lieutenant")
	assert_eq(eco.banked, 150, "AC42: Promotion costs 150 gold")
	assert_eq(u_lv1.max_hp, 180, "AC42: Lieutenant gets +50% max HP (120 -> 180)")

	var states := {u_lv1.id: u_lv1, u_mate.id: u_mate}
	var near_pos := {u_lv1.id: Vector3(30, 0, 0), u_mate.id: Vector3(38, 0, 0)} # 8m <= 12m
	var aura_in := cmd.aura_multipliers_for(u_mate.id, near_pos[u_mate.id], near_pos, states)
	assert_almost_eq(float(aura_in["dmg_mul"]), 1.1, 0.001, "AC43: +10% damage inside 12m aura")

	var far_pos := {u_lv1.id: Vector3(30, 0, 0), u_mate.id: Vector3(46, 0, 0)} # 16m > 12m
	var aura_out := cmd.aura_multipliers_for(u_mate.id, far_pos[u_mate.id], far_pos, states)
	assert_almost_eq(float(aura_out["dmg_mul"]), 1.0, 0.001, "AC43: No aura bonus outside 12m")


func test_ac44_ac45_alert_merge_levels_and_expiry() -> void:
	var als := AlertSystem.new()
	assert_eq(AlertSystem.compute_level(30.0, 100.0, false), AlertSystem.Level.INFO, "AC45: 30% -> INFO")
	assert_eq(AlertSystem.compute_level(80.0, 100.0, false), AlertSystem.Level.DANGER, "AC45: 80% -> DANGER")
	assert_eq(AlertSystem.compute_level(120.0, 100.0, false), AlertSystem.Level.CRITICAL, "AC45: 120% -> CRITICAL")
	assert_eq(AlertSystem.compute_level(10.0, 200.0, true), AlertSystem.Level.CRITICAL, "AC45: Town Hall hit -> CRITICAL")

	var id1 := als.report_threat(Vector3(50, 0, 0), 4, 24.0, 40.0)
	var id2 := als.report_threat(Vector3(65, 0, 5), 5, 30.0, 40.0) # ~15.8m < 30m
	assert_eq(id1, id2, "AC44: Alerts within 20m merge into one")

	var id3 := als.report_threat(Vector3(-50, 0, 0), 3, 18.0, 40.0) # > 40m away
	assert_ne(id1, id3, "AC44: Alerts >40m apart stay separate")
	assert_eq(als.alerts.size(), 2)

	# Step 8.5s with no active enemies -> both alerts auto-resolve
	als.step(8.5, [])
	assert_eq(als.alerts.size(), 0, "AC44: Alerts auto-expire after 8s clear")


func test_ac46_ac47_pick_responders_and_return_home_state() -> void:
	var cmd := CommandCenter.new()
	var army := Army.new()
	var units: Array = []
	var pos_map := {}
	for i in range(6):
		var u := army.add_unit(CombatRules.UnitType.INFANTRY if i % 2 == 0 else CombatRules.UnitType.ARCHER)
		units.append(u)
		pos_map[u.id] = Vector3(float(i) * 5.0, 0, 0)

	# Down unit 0 so it must be excluded
	units[0].take_damage(999)
	# Put unit 1 in a Guard Post so its home_state is GUARD
	var pid := cmd.register_post(Vector3(5, 0, -10), 0)
	cmd.create_squad([units[1].id], "Đội Trạm", pid)

	# 5 alive total, reserve = 2 -> at most 3 can be dispatched even if we ask for 5
	var picked := cmd.pick_responders(5, 2, Vector3(0, 0, 0), units, pos_map)
	assert_eq(picked.size(), 3, "AC46: Respects min_reserve (5 alive - 2 reserve = 3)")
	assert_false(units[0].id in picked, "AC46: Excludes DOWN soldiers")
	assert_true(units[1].id in picked, "AC46: Nearest alive soldier selected")

	cmd.dispatch_to_alert(77, Vector3(40, 0, 0), picked)
	assert_eq(int(cmd.ensure_unit_task(units[1].id)["state"]), CommandCenter.AssignState.RESPOND)

	# Resolve alert -> guard soldier returns to post (MOVING_TO_POST), free soldier returns to FOLLOW
	cmd.on_alert_resolved(77)
	assert_eq(int(cmd.ensure_unit_task(units[1].id)["state"]), CommandCenter.AssignState.MOVING_TO_POST, "AC47: Guard responder returns to post")
	for uid in picked:
		if uid != units[1].id:
			assert_eq(int(cmd.ensure_unit_task(uid)["state"]), CommandCenter.AssignState.GARRISON, "AC47: Free garrison responder returns to GARRISON")


func test_ac48_to_ac53_repair_system_and_ruined_walls() -> void:
	var rep := RepairSystem.new()
	var sp := Stockpile.new()
	var eco := Economy.new(200, 0)
	var c := Construction.new()

	# AC48: Wood wall (cost 5 wood) -> ruined repair = ceil(5*0.5) = 3; half repair = ceil(5*0.5*0.5) = 2
	var full_c := rep.repair_cost_for("wall_wood", 1, 0, 300)
	var half_c := rep.repair_cost_for("wall_wood", 1, 150, 300)
	assert_eq(int(full_c.get("wood", 0)), 3, "AC48: Ruined wood wall costs 3 wood")
	assert_eq(int(half_c.get("wood", 0)), 2, "AC48: Half-damaged wood wall costs 2 wood")

	# AC49: Watchtower lv2 ruined -> 1 worker: 22.5s; 3 workers: ~8.85s (within 0.1s of 8.9s)
	assert_almost_eq(rep.time_needed("watchtower", 2, 0, 800, 1), 22.5, 0.05, "AC49: 1 builder 22.5s")
	assert_almost_eq(rep.time_needed("watchtower", 2, 0, 800, 3), 8.85, 0.10, "AC49: 3 builders ~8.85s")

	# AC50, AC51, AC53: Place wall, watchtower, warehouse; damage them; test priority, cap, & passability
	sp.add_stored("wood", 300, true)
	sp.add_stored("stone", 300, true)
	var wall_id := c.start("wall_wood", Vector2i(3, 3), 0, sp, eco)
	var tow_id := c.start("watchtower", Vector2i(5, 3), 0, sp, eco)
	var wh_id := c.start("warehouse", Vector2i(2, 14), 0, sp, eco)
	c.update(30.0, sp)

	assert_false(c.grid.is_passable(Vector2i(3, 3)), "Intact wall is impassable")
	assert_true(c.take_damage(wall_id, 500), "AC53: Wall reaches 0 HP -> ruined")
	assert_true(c.grid.is_passable(Vector2i(3, 3)), "AC53: Ruined wall loses collision/becomes passable")

	c.take_damage(tow_id, 250)
	c.take_damage(wh_id, 300)

	var bpos := {1: Vector3.ZERO, wall_id: Vector3(-13, 0, -13), tow_id: Vector3(-9, 0, -13), wh_id: Vector3(-15, 0, 9)}
	var builders := [Vector3.ZERO, Vector3(1, 0, 0), Vector3(2, 0, 0), Vector3(3, 0, 0), Vector3(4, 0, 0)]
	var assign := rep.assign_builders(c.buildings, bpos, builders, [], false)

	var tow_workers := 0
	var wall_workers := 0
	for bi in assign.keys():
		if int(assign[bi]) == tow_id: tow_workers += 1
		elif int(assign[bi]) == wall_id: wall_workers += 1
	assert_eq(tow_workers, 3, "AC50 & AC51: Watchtower prioritized first and capped at 3 builders")
	assert_eq(wall_workers, 2, "AC50 & AC51: Remaining 2 builders spill over to ruined wall ( ahead of warehouse)")

	# AC52: Enemy within 20m of watchtower & wall -> builders evacuate those sites
	var danger_enemies := [{"id": 900, "hp": 80, "position": Vector3(-10, 0, -13)}]
	var assign_danger := rep.assign_builders(c.buildings, bpos, builders, danger_enemies, false)
	for bi in assign_danger.keys():
		assert_ne(int(assign_danger[bi]), tow_id, "AC52: Builders leave watchtower when enemy is within 20m")
		assert_ne(int(assign_danger[bi]), wall_id, "AC52: Builders leave wall when enemy is within 20m")

	# AC53: Complete repair on ruined wall -> restores HP and impassability
	var step_res := rep.step_building_repair(c.buildings[wall_id], 2, 10.0, sp, c)
	assert_true(bool(step_res["completed"]), "Wall repair finishes")
	assert_false(bool(c.buildings[wall_id]["ruined"]), "AC53: Wall no longer ruined")
	assert_false(c.grid.is_passable(Vector2i(3, 3)), "AC53: Repaired wall blocks movement again")


func test_ac54_to_ac61_raid_director_scaling_and_save() -> void:
	var rd1 := RaidDirector.new(777)
	var rd2 := RaidDirector.new(777)

	# AC54 & AC55: Budget scaling
	var b105 := rd1.compute_budget(105.0, 1)
	assert_almost_eq(b105, 47.25, 1.0, "AC54: Wave 1 with P=105 has budget ~47")
	assert_almost_eq(rd1.compute_budget(25.0, 1), 30.0, 0.01, "AC54: Low power floors at min_budget 30")
	rd1.adapt_mul = 1.3
	assert_true(rd1.compute_budget(200.0, 20) <= 200.0 * 1.3 + 0.01, "AC55: Budget never exceeds hard cap")
	rd1.adapt_mul = 1.0

	# AC56 & AC57: Deterministic composition within [0.9, 1.1] * budget
	var c1 := rd1.compose(95.0, 5)
	var c2 := rd2.compose(95.0, 5)
	assert_eq(c1, c2, "AC56: Same seed & budget produces identical wave composition")
	var cpow := Power.group_enemy_power(c1)
	assert_true(cpow >= 95.0 * 0.90 and cpow <= 95.0 * 1.10, "AC57: Composed wave power in [0.9, 1.1] * budget")

	# AC58: Adaptation & mercy
	rd1.evaluate_adaptation(true, 0.85, 0.05)
	assert_almost_eq(rd1.adapt_mul, 1.10, 0.001, "AC58: Easy win increases adapt_mul x1.10")
	rd1.evaluate_adaptation(false, 0.0, 0.8)
	assert_almost_eq(rd1.adapt_mul, 1.10 * 0.85, 0.001, "AC58: Loss scales adapt_mul x0.85")
	assert_true(rd1.mercy_active, "AC58: Mercy activated for next wave after loss")

	# AC59: Wave 6 has 2 directions, second group delayed by 20s
	var groups6 := rd1.plan_groups(180.0, 6)
	assert_eq(groups6.size(), 2, "AC59: Wave 6 attacks from 2 directions")
	assert_almost_eq(float(groups6[1]["delay"]), 20.0, 0.1, "AC59: Second group arrives after 20s")

	# AC60: Losing raid loses 20% stockpile, leaves Town Hall at 25% HP, keeps buildings & army
	var eco := Economy.new(100, 0)
	var sp := Stockpile.new()
	sp.add_stored("wood", 100)
	sp.add_stored("plank", 50)
	var c := Construction.new()
	c.take_damage(1, 1500) # Town hall knocked down
	rd1.finish_raid(false, 0, 0.5, 1.0, eco, sp, c)
	assert_eq(sp.stored("wood"), 80, "AC60: 20% wood lost")
	assert_eq(sp.stored("plank"), 40, "AC60: 20% plank lost")
	assert_eq(int(c.buildings[1]["hp"]), 375, "AC60: Town Hall restored to 25% HP (375/1500)")
	assert_false(bool(c.buildings[1]["ruined"]), "AC60: Town Hall not permanently ruined")

	# AC61: Save/load round-trip during ACTIVE converts safely to 30s WARNING
	rd1.next_wave = 4
	rd1.trigger_warning(150.0, 45.0)
	rd1.start_active(150.0)
	var saved_rd := rd1.to_save_dict()
	var rd_loaded := RaidDirector.new(777)
	rd_loaded.load_save_dict(saved_rd)
	assert_eq(rd_loaded.state, RaidDirector.State.WARNING, "AC61: Active raid reloads safely into WARNING countdown")
	assert_eq(rd_loaded.next_wave, 4, "AC61: Wave number preserved")


func test_game_catalog_explanations_complete() -> void:
	for btype in ["town_hall", "warehouse", "sawmill", "stoneworks", "smelter", "forge", "armory", "watchtower", "guard_post", "wall_wood", "wall_stone", "gate_wood", "gate_stone"]:
		assert_gt(GameCatalog.building_name(btype).length(), 2, "Building Vietnamese name exists for " + btype)
		assert_gt(GameCatalog.building_desc(btype).length(), 15, "Building description exists for " + btype)
	assert_gt(GameCatalog.LIEUTENANT_INFO.length(), 40, "Lieutenant buff explanation present")
	assert_gt(GameCatalog.RULES_GUIDE_TEXT.length(), 100, "Full rules guide present")


func test_delete_guard_post_refunds_50_percent_and_returns_squad() -> void:
	var sp := Stockpile.new()
	var eco := Economy.new(100, 0)
	var c := Construction.new()
	var cmd := CommandCenter.new()
	var army := Army.new()
	var u1 := army.add_unit(CombatRules.UnitType.INFANTRY)

	# 1. City guard_post placed & demolished via Construction
	sp.add_stored("wood", 30)
	sp.add_stored("stone", 20)
	var bid := c.start("guard_post", Vector2i(2, 2), 0, sp, eco)
	assert_gt(bid, 0, "City guard_post built")
	assert_eq(sp.stored("wood"), 0)
	assert_eq(sp.stored("stone"), 0)
	var pid_city := cmd.register_post(BaseGrid.cell_to_world(Vector2i(2, 2)), 0, bid)
	var sq := cmd.create_squad([u1.id], "Đội Gác", pid_city)
	assert_eq(int(cmd.ensure_unit_task(u1.id)["state"]), CommandCenter.AssignState.MOVING_TO_POST)

	assert_true(c.demolish(bid, sp, eco), "City guard_post demolished")
	cmd.remove_post_by_building(bid)
	assert_eq(sp.stored("wood"), 15, "50% wood refunded (+15)")
	assert_eq(sp.stored("stone"), 10, "50% stone refunded (+10)")
	assert_false(cmd.posts.has(pid_city), "Guard post removed from CommandCenter")
	assert_eq(sq.post_id, -1, "Squad unassigned from deleted post")
	assert_eq(int(cmd.ensure_unit_task(u1.id)["state"]), CommandCenter.AssignState.GARRISON, "Squad returns to GARRISON")

	# 2. Outpost guard_post outside CityZone removed via World._on_delete_guard_post_by_pid
	var w := World.new()
	w.stockpile.add_stored("wood", 0)
	var pid_out := w.command_center.register_post(Vector3(0, 0, -45), 0, -1)
	assert_gt(pid_out, 0, "Outpost guard post registered outside CityZone")
	w._on_delete_guard_post_by_pid(pid_out)
	assert_false(w.command_center.posts.has(pid_out), "Outpost guard post deleted")
	assert_eq(w.stockpile.stored("wood"), 15, "Outpost guard post deletion refunds 15 wood")
	assert_eq(w.stockpile.stored("stone"), 10, "Outpost guard post deletion refunds 10 stone")
	w.army_controller.free()
	w.sfx.free()
	w.free()


func test_sticky_builder_assignment_prevents_wall_ping_pong() -> void:
	var rep := RepairSystem.new()
	var sp := Stockpile.new()
	var eco := Economy.new(200, 0)
	var c := Construction.new()
	sp.add_stored("wood", 100, true)

	var w1 := c.start("wall_wood", Vector2i(2, 2), 0, sp, eco)
	var w2 := c.start("wall_wood", Vector2i(3, 2), 0, sp, eco)
	var w3 := c.start("wall_wood", Vector2i(4, 2), 0, sp, eco)
	c.take_damage(w1, 300)
	c.take_damage(w2, 300)
	c.take_damage(w3, 300)

	var bpos := {1: Vector3.ZERO, w1: Vector3(-15, 0, -15), w2: Vector3(-13, 0, -15), w3: Vector3(-11, 0, -15)}
	var builders := [Vector3(-15, 0, -14)]
	var a1 := rep.assign_builders(c.buildings, bpos, builders, [], false, [-1])
	var first_target := int(a1[0])
	assert_true(first_target in [w1, w2, w3], "Builder picks a ruined wall")

	# Partially repair first_target so its missing_frac drops below the other 2 ruined walls
	rep.step_building_repair(c.buildings[first_target], 1, 0.5, sp, c)
	assert_lt(int(c.buildings[first_target]["hp"]), 300)
	assert_gt(int(c.buildings[first_target]["hp"]), 0)

	# With sticky current_assignments, builder MUST stay on first_target instead of ping-ponging
	var a2 := rep.assign_builders(c.buildings, bpos, builders, [], false, [first_target])
	assert_eq(int(a2[0]), first_target, "Builder stays locked on current wall until 100% repaired")


func test_builder_glb_model_anims_and_preserves_saved_builders() -> void:
	assert_true(ResourceLoader.exists("res://assets/models/builder.glb"), "builder.glb exists in assets/models")
	var sc := load("res://assets/models/builder.glb") as PackedScene
	assert_not_null(sc, "builder.glb loads as PackedScene")
	var inst := sc.instantiate() as Node3D
	add_child_autofree(inst)
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	assert_not_null(ap, "builder.glb has AnimationPlayer")
	assert_true(ap.has_animation("idle"), "builder.glb has idle animation")
	assert_true(ap.has_animation("walk"), "builder.glb has walk animation")
	assert_true(ap.has_animation("work"), "builder.glb has work animation")

	# Verify World spawns & preserves all saved builders using builder.glb in staggered slots
	var real_save := "user://save_thi.json"
	var backup_txt := ""
	if FileAccess.file_exists(real_save):
		backup_txt = FileAccess.open(real_save, FileAccess.READ).get_as_text()

	var w := load("res://scenes/map/world.tscn").instantiate() as World
	add_child_autofree(w)
	if backup_txt != "":
		assert_eq(w._builders.size(), int(JSON.parse_string(backup_txt).get("workers", {}).get("builder", 0)), "All existing saved builders preserved")
	else:
		for _i in range(6):
			w._spawn_builder_worker()
		assert_eq(w._builders.size(), 6, "6 builders spawned")
	assert_gt(w._builders.size(), 0, "At least 1 builder present")
	var bn0: Node3D = w._builders[0]["node"]
	assert_not_null(bn0.get_node_or_null("builder"), "Builder visual uses dedicated builder.glb mesh root")

	if backup_txt != "":
		var wf := FileAccess.open(real_save, FileAccess.WRITE)
		wf.store_string(backup_txt)
		wf.close()


func test_town_hall_lv3_repair_pauses_when_missing_stone_block_and_completes_when_supplied() -> void:
	var rep := RepairSystem.new()
	var sp := Stockpile.new()
	var eco := Economy.new(2000, 0)
	var c := Construction.new()
	sp.add_stored("wood", 500, true)
	sp.add_stored("plank", 500, true)
	sp.add_stored("iron_ingot", 500, true)
	# Upgrade Town Hall to Lv3, then set stone_block to 0 and damage Town Hall to 3184/4000
	sp.add_stored("stone_block", 100, true)
	assert_true(c.upgrade(1, sp, eco))
	assert_true(c.upgrade(1, sp, eco))
	sp.spend({"stone_block": sp.stored("stone_block")})
	assert_eq(sp.stored("stone_block"), 0)

	c.buildings[1]["hp"] = 3184
	var w_wood := c.start("wall_wood", Vector2i(2, 2), 0, sp, eco)
	c.take_damage(w_wood, 150)

	var bpos := {1: Vector3.ZERO, w_wood: Vector3(-12, 0, -12)}
	var builders := [Vector3(0, 0, 3), Vector3(1, 0, 3), Vector3(2, 0, 3), Vector3(3, 0, 3), Vector3(4, 0, 3), Vector3(5, 0, 3)]

	# 1. With stone_block == 0, Town Hall Lv3 reports missing "stone_block", builders do NOT fake-hammer Town Hall and instead repair affordable wood wall!
	assert_eq(rep.missing_material_for_building(c.buildings[1], sp), "stone_block", "Detects missing stone_block on Town Hall Lv3")
	var est := rep.estimate_summary(c.buildings, 6, sp)
	assert_eq(str(est["missing_res"]), "stone_block", "Summary reports missing stone_block")
	var assign_blocked := rep.assign_builders(c.buildings, bpos, builders, [], false, [], sp)
	for bi in assign_blocked.keys():
		assert_ne(int(assign_blocked[bi]), 1, "No builder fake-hammers Town Hall while stone_block == 0")

	# 2. Once stone_block is supplied, builders immediately prioritize & repair Town Hall Lv3 to 4000/4000!
	sp.add_stored("stone_block", 25, true)
	assert_eq(rep.missing_material_for_building(c.buildings[1], sp), "", "Town Hall Lv3 now affordable")
	var assign_ready := rep.assign_builders(c.buildings, bpos, builders, [], false, [], sp)
	var on_th := 0
	for bi in assign_ready.keys():
		if int(assign_ready[bi]) == 1:
			on_th += 1
	assert_eq(on_th, 6, "All 6 builders rally to repair Town Hall Lv3")

	for _step in range(25):
		rep.step_building_repair(c.buildings[1], 6, 0.5, sp, c)
	assert_eq(int(c.buildings[1]["hp"]), 4000, "Town Hall Lv3 fully repaired to 4000/4000 HP")
