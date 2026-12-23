extends GutTest


func test_ac77_place_upgrade_and_demolish_builder_hut_and_shelter() -> void:
	assert_true(ResourceLoader.exists("res://assets/models/builder_hut.glb"), "builder_hut.glb imported")
	assert_true(ResourceLoader.exists("res://assets/models/shelter.glb"), "shelter.glb imported")

	var sp := Stockpile.new()
	var eco := Economy.new(3000, 0)
	var c := Construction.new()
	sp.warehouse_count = 3
	for k in ["wood", "stone", "plank", "stone_block", "iron_ingot"]:
		sp.add_stored(k, 800, true)

	# Place 2x2 builder_hut and 4x4 shelter without overlap
	var hut_id := c.start("builder_hut", Vector2i(2, 2), 0, sp, eco)
	assert_gt(hut_id, 0, "Builder Hut (2x2) placed on grid")
	assert_eq(int(c.buildings[hut_id]["max_hp"]), 800)

	# Overlap check on (3, 3) which is occupied by builder_hut (2..3, 2..3)
	var overlap_id := c.start("shelter", Vector2i(3, 3), 0, sp, eco)
	assert_eq(overlap_id, -1, "4x4 Shelter rejects overlapping cells")

	var sh_id := c.start("shelter", Vector2i(13, 2), 0, sp, eco)
	assert_gt(sh_id, 0, "4x4 Shelter placed cleanly on open 4x4 cells")
	assert_eq(int(c.buildings[sh_id]["max_hp"]), 2000)

	# Cannot upgrade to Lv2 while Town Hall is Lv1
	assert_false(c.upgrade(hut_id, sp, eco), "Builder Hut Lv2 requires Town Hall Lv2")
	assert_false(c.upgrade(sh_id, sp, eco), "Shelter Lv2 requires Town Hall Lv2")

	assert_true(c.upgrade(1, sp, eco), "Town Hall -> Lv2")
	assert_true(c.upgrade(1, sp, eco), "Town Hall -> Lv3")

	assert_true(c.upgrade(hut_id, sp, eco), "Builder Hut -> Lv2")
	assert_eq(int(c.buildings[hut_id]["max_hp"]), 1100)
	assert_true(c.upgrade(hut_id, sp, eco), "Builder Hut -> Lv3")
	assert_eq(int(c.buildings[hut_id]["max_hp"]), 1500)

	assert_true(c.upgrade(sh_id, sp, eco), "Shelter -> Lv2")
	assert_eq(int(c.buildings[sh_id]["max_hp"]), 2800)
	assert_true(c.upgrade(sh_id, sp, eco), "Shelter -> Lv3")
	assert_eq(int(c.buildings[sh_id]["max_hp"]), 3800)

	# Demolish 50% refund check on a fresh Lv1 Builder Hut (50 wood, 30 stone -> +25 wood, +15 stone)
	var sp2 := Stockpile.new()
	var eco2 := Economy.new(500, 0)
	var c2 := Construction.new()
	sp2.add_stored("wood", 50, true)
	sp2.add_stored("stone", 30, true)
	var hid2 := c2.start("builder_hut", Vector2i(1, 1), 0, sp2, eco2)
	assert_gt(hid2, 0)
	assert_eq(sp2.stored("wood"), 0)
	assert_true(c2.demolish(hid2, sp2, eco2))
	assert_eq(sp2.stored("wood"), 25, "50% wood refunded on Builder Hut demolish")
	assert_eq(sp2.stored("stone"), 15, "50% stone refunded on Builder Hut demolish")


func test_ac78_builder_hut_regional_staging_and_repair_buffs() -> void:
	var rep := RepairSystem.new()
	var sp := Stockpile.new()
	var eco := Economy.new(2000, 0)
	var c := Construction.new()
	sp.warehouse_count = 3
	for k in ["wood", "stone", "plank", "stone_block", "iron_ingot"]:
		sp.add_stored(k, 600, true)
	c.upgrade(1, sp, eco)
	c.upgrade(1, sp, eco)

	# No Builder Hut -> speed mul 1.0, cost mul 1.0
	assert_almost_eq(rep.builder_hut_speed_multiplier(c.buildings), 1.0, 0.001)
	assert_almost_eq(rep.builder_hut_cost_multiplier(c.buildings), 1.0, 0.001)

	var h1 := c.start("builder_hut", Vector2i(2, 2), 0, sp, eco)
	var h2 := c.start("builder_hut", Vector2i(16, 16), 0, sp, eco)
	var bpos := {1: Vector3.ZERO, h1: Vector3(-14, 0, -14), h2: Vector3(14, 0, 14)}

	# 12 builders split evenly: 6 near North-West hut (-14, -14) and 6 near South-East hut (14, 14)
	var near_h1 := 0
	var near_h2 := 0
	for bi in range(12):
		var slot := rep.builder_idle_slot_pos(bi, c.buildings, bpos, Vector3.ZERO)
		if slot.distance_to(bpos[h1]) < 6.0:
			near_h1 += 1
		elif slot.distance_to(bpos[h2]) < 6.0:
			near_h2 += 1
	assert_eq(near_h1, 6, "6 builders stage at North-West Builder Hut")
	assert_eq(near_h2, 6, "6 builders stage at South-East Builder Hut")

	# Buffs scale by highest intact Builder Hut level (Lv1: +15%, Lv2: +30%, Lv3: +45%, non-stacking across 2 Lv1 huts)
	assert_almost_eq(rep.builder_hut_speed_multiplier(c.buildings), 1.15, 0.001, "Two Lv1 huts give +15% (non-stacking)")
	c.upgrade(h1, sp, eco)
	assert_almost_eq(rep.builder_hut_speed_multiplier(c.buildings), 1.30, 0.001, "Lv2 hut gives +30% speed")
	assert_almost_eq(rep.builder_hut_cost_multiplier(c.buildings), 0.85, 0.001, "Lv2 hut gives -15% material cost")
	c.upgrade(h1, sp, eco)
	assert_almost_eq(rep.builder_hut_speed_multiplier(c.buildings), 1.45, 0.001, "Lv3 hut gives +45% speed")
	assert_almost_eq(rep.builder_hut_cost_multiplier(c.buildings), 0.80, 0.001, "Lv3 hut gives -20% material cost")

	# Ruining Lv3 hut drops buff back to intact h2 (Lv1 = 1.15), ruining both drops to 1.0
	c.take_damage(h1, 9999)
	assert_almost_eq(rep.builder_hut_speed_multiplier(c.buildings), 1.15, 0.001, "Ruined Lv3 hut falls back to intact Lv1 hut")
	c.take_damage(h2, 9999)
	assert_almost_eq(rep.builder_hut_speed_multiplier(c.buildings), 1.0, 0.001, "All huts ruined -> 1.0x speed")


func test_ac79_ac80_alarm_trigger_capacity_split_and_overflow() -> void:
	var sys := CivilianShelterSystem.new()
	var sp := Stockpile.new()
	var eco := Economy.new(1000, 0)
	var c := Construction.new()
	sp.add_stored("wood", 400, true)
	sp.add_stored("stone", 400, true)

	var sh1 := c.start("shelter", Vector2i(2, 2), 0, sp, eco) # Lv1 = 12 capacity
	var bpos := {1: Vector3.ZERO, sh1: Vector3(-12, 0, -12)}
	sys.sync_shelters(c.buildings, bpos)

	# Register 16 civilians
	for uid in range(1, 17):
		sys.register_civilian(uid, "woodcutter" if uid <= 8 else "miner")

	# Countdown at 25s (> 20s): alarm NOT active yet
	assert_false(sys.evaluate_alarm(true, 25.0, false, 999.0), "No alarm at 25s warning")
	# Countdown reaches 19.5s (<= 20s): auto-alarm turns ON!
	assert_true(sys.evaluate_alarm(true, 19.5, false, 999.0), "Auto-alarm triggers at <= 20s warning")

	var sheltered_cnt := 0
	var exposed_cnt := 0
	for uid in range(1, 17):
		var dest := sys.assign_shelter_target(uid, Vector3(-10, 0, -10))
		if bool(dest["has_shelter"]):
			assert_true(sys.notify_arrived_at_shelter(uid))
			sheltered_cnt += 1
		else:
			exposed_cnt += 1
	assert_eq(sheltered_cnt, 12, "Lv1 Shelter holds exactly 12 civilians")
	assert_eq(exposed_cnt, 4, "Remaining 4 civilians are EXPOSED outside")

	# Build a second Lv1 Shelter -> remaining 4 exposed civilians now find room in Shelter #2!
	var sh2 := c.start("shelter", Vector2i(13, 2), 0, sp, eco)
	bpos[sh2] = Vector3(12, 0, -12)
	sys.sync_shelters(c.buildings, bpos)
	for uid in range(13, 17):
		var dest2 := sys.assign_shelter_target(uid, Vector3(10, 0, -10))
		assert_true(bool(dest2["has_shelter"]), "Overflow civilian assigned to 2nd shelter")
		assert_eq(int(dest2["shelter_bid"]), sh2)
		assert_true(sys.notify_arrived_at_shelter(uid))
	assert_eq(int(sys.summary_stats()["sheltered"]), 16, "All 16 civilians now sheltered across 2 shelters")


func test_ac81_ac82_builder_combat_exit_and_shelter_collapse_ejection() -> void:
	var sys := CivilianShelterSystem.new()
	var sp := Stockpile.new()
	var eco := Economy.new(1000, 0)
	var c := Construction.new()
	sp.add_stored("wood", 300, true)
	sp.add_stored("stone", 300, true)

	var sh := c.start("shelter", Vector2i(2, 2), 0, sp, eco)
	var bpos := {1: Vector3.ZERO, sh: Vector3(-12, 0, -12)}
	sys.sync_shelters(c.buildings, bpos)

	sys.register_civilian(1, "builder")
	for uid in range(2, 10):
		sys.register_civilian(uid, "woodcutter")

	sys.evaluate_alarm(false, 0.0, true, 15.0)
	# 1. Builder has NO repair job initially -> enters shelter
	var b_idle := sys.set_builder_working_in_raid(1, false, Vector3.ZERO, Vector3.ZERO)
	assert_false(bool(b_idle["working"]), "Idle builder evacuates during raid")
	assert_true(sys.notify_arrived_at_shelter(1))
	assert_eq(int(sys.civilians[1]["state"]), CivilianShelterSystem.CivState.SHELTERED)

	# 2. Safe wall repair job appears -> Builder steps OUT of shelter to repair!
	var b_work := sys.set_builder_working_in_raid(1, true, Vector3.ZERO, Vector3.ZERO)
	assert_true(bool(b_work["working"]), "Builder exits shelter when safe repair job is assigned")
	assert_eq(int(sys.civilians[1]["state"]), CivilianShelterSystem.CivState.WORKING)
	assert_eq(int(sys.shelter_occupancy(sh)["occupied"]), 0, "Builder vacated shelter slot")

	# 3. Put 8 woodcutters inside shelter, then smash shelter to 0 HP -> all 8 ejected!
	for uid in range(2, 10):
		sys.assign_shelter_target(uid, Vector3(-12, 0, -16))
		sys.notify_arrived_at_shelter(uid)
	assert_eq(int(sys.shelter_occupancy(sh)["occupied"]), 8)

	c.take_damage(sh, 5000)
	assert_true(bool(c.buildings[sh]["ruined"]))
	sys.sync_shelters(c.buildings, bpos)
	for uid in range(2, 10):
		assert_eq(int(sys.civilians[uid]["state"]), CivilianShelterSystem.CivState.EXPOSED, "Occupants ejected to EXPOSED on collapse")


func test_ac83_ac84_max_2_permanent_deaths_wounded_recovery_and_all_clear() -> void:
	var sys := CivilianShelterSystem.new()
	sys.reset_raid_death_counter()
	for uid in range(1, 6):
		sys.register_civilian(uid, "woodcutter")
	sys.register_civilian(10, "miner")

	var sp := Stockpile.new()
	var eco := Economy.new(500, 0)
	var c := Construction.new()
	sp.add_stored("wood", 200, true)
	sp.add_stored("stone", 200, true)
	var sh := c.start("shelter", Vector2i(2, 2), 0, sp, eco)
	sys.sync_shelters(c.buildings, {sh: Vector3(-10, 0, -10)})
	sys.evaluate_alarm(false, 0.0, true, 12.0)

	# Put miner #10 inside Shelter -> 100% immune to damage!
	sys.assign_shelter_target(10, Vector3(-10, 0, -14))
	sys.notify_arrived_at_shelter(10)
	assert_eq(sys.apply_damage_to_civilian(10, 500), "", "Sheltered civilian takes 0 damage")
	assert_eq(int(sys.civilians[10]["hp"]), 80)

	# Raiders kill 4 exposed woodcutters outside Shelter in the same raid:
	# First 2 die permanently ("dead"), 3rd & 4th become "wounded" (45s recovery)!
	assert_eq(sys.apply_damage_to_civilian(1, 100), "dead", "1st exposed casualty dies permanently")
	assert_eq(sys.apply_damage_to_civilian(2, 100), "dead", "2nd exposed casualty dies permanently")
	assert_eq(sys.apply_damage_to_civilian(3, 100), "wounded", "3rd casualty capped -> WOUNDED instead of dead")
	assert_eq(sys.apply_damage_to_civilian(4, 100), "wounded", "4th casualty capped -> WOUNDED instead of dead")
	assert_eq(sys.raid_permanent_deaths, 2, "Permanent deaths strictly capped at 2 per raid")

	# Raid ends (all clear!) -> sheltered miner #10 & surviving woodcutter #5 return to WORKING; wounded recover after 45s
	assert_false(sys.evaluate_alarm(false, 0.0, false, 999.0), "Alarm clears after raid")
	assert_eq(int(sys.civilians[10]["state"]), CivilianShelterSystem.CivState.WORKING, "Sheltered miner released to work")
	assert_eq(int(sys.civilians[3]["state"]), CivilianShelterSystem.CivState.WOUNDED, "Wounded worker still resting at t=0")

	sys.step_wounded(45.5, false)
	assert_eq(int(sys.civilians[3]["state"]), CivilianShelterSystem.CivState.WORKING, "Wounded worker recovers after 45s")
	assert_eq(int(sys.civilians[3]["hp"]), 80, "Recovered worker restored to full HP")


func test_world_workers_work_in_peacetime_and_disperse_immediately_after_raid() -> void:
	var real_save := AccountManager.save_path_for("thi")
	var backup_bytes := PackedByteArray()
	var had_real_save := FileAccess.file_exists(real_save)
	if had_real_save:
		backup_bytes = FileAccess.get_file_as_bytes(real_save)

	var w := load("res://scenes/map/world.tscn").instantiate() as World
	add_child_autofree(w)
	w._save_path = ""
	if w._woodcutters.is_empty():
		var wc_n := Node3D.new()
		w.add_child(wc_n)
		w._woodcutters.append(w._make_worker_dict(wc_n, "wood"))

	# 1. Peacetime with wild Camp #1 at (0, -55) (55m away): must NOT trigger evacuation!
	w.raid_director.state = RaidDirector.State.IDLE
	w._step_civilian_shelters(0.2, w._gather_enemy_dicts())
	assert_false(w.civilian_shelter.evacuation_active, "Wild camp at 55m must NOT trigger shelter alarm in peacetime")

	# 2. Start an active raid (even without a Shelter built -> workers huddle behind Town Hall)
	w.raid_director.start_active(90.0, 60.0)
	w.raid_director.step(65.0, 90.0, 2, 60.0)
	w._step_civilian_shelters(0.2, w._gather_enemy_dicts())
	assert_true(w.civilian_shelter.evacuation_active, "Evacuation active during raid")
	for _k in range(10):
		w._step_woodcutters(0.3)

	# 3. Kill all raiders -> alarm MUST turn off immediately and woodcutters fan out away from Town Hall!
	for i in range(w._raiders.size()):
		var r: Enemy = w._raiders[i]
		if is_instance_valid(r) and not r.unit_state.is_down():
			r.take_damage(99999)

	assert_false(w.civilian_shelter.evacuation_active, "Shelter alarm clears immediately when last raider dies")
	var wc0: Dictionary = w._woodcutters[0]
	var n0: Node3D = wc0["node"]
	var start_p := n0.global_position
	for _k in range(15):
		w._step_civilian_shelters(0.3, w._gather_enemy_dicts())
		w._step_woodcutters(0.3)
	assert_gt(n0.global_position.distance_to(start_p), 5.0, "Woodcutter immediately fans out to forest after raid ends")

	if had_real_save:
		var wf := FileAccess.open(real_save, FileAccess.WRITE)
		if wf != null:
			wf.store_buffer(backup_bytes)
			wf.close()
