extends GutTest


func _spawn_clash(sim: BattleSim, fac: int, utype: int, count: int, origin: Vector3, enemy_origin: Vector3) -> void:
	var sid := sim.brain.create_squad(fac, utype, origin, CombatRules.Command.ADVANCE)
	var hp := 100
	var dmg := 10
	var rng := 1.5
	var spd := 5.5
	var cd := 1.0
	if utype == CombatRules.UnitType.ARCHER:
		hp = 60
		dmg = 9
		rng = 15.0
		cd = 1.4
	elif utype == CombatRules.UnitType.CAVALRY:
		hp = 130
		dmg = 14
		rng = 1.8
		spd = 7.0
		cd = 1.2
	for u in range(count):
		var px := origin.x + float(u % 6) * 1.2
		var pz := origin.z + float(u / 6) * 1.2
		sim.store.spawn_unit(fac, utype, sid, u, px, 0.0, pz, 0.0, 1, hp, dmg, rng, spd, cd)
	sim.brain.set_squad_destination(sid, enemy_origin)


func test_ac53_1_counter_triangle_and_combat_rules_parity() -> void:
	# Bo binh (100HP, 10dmg x1.5 = 15) vs Ky binh (130HP, 14dmg) -> Bo binh thang
	var sim := BattleSim.new()
	assert_eq(sim.dmg_lut[0 * 36 + 0 * 12 + 0 * 4 + CombatRules.UnitType.CAVALRY], 15, "AC53.1: Infantry vs Cavalry damage LUT == 15")
	assert_eq(sim.dmg_lut[1 * 36 + 2 * 12 + 0 * 4 + CombatRules.UnitType.INFANTRY], 14, "AC53.1: Cavalry vs Infantry damage LUT == 14")
	_spawn_clash(sim, 0, CombatRules.UnitType.INFANTRY, 34, Vector3(0, 0, 3), Vector3(0, 0, -3))
	_spawn_clash(sim, 1, CombatRules.UnitType.CAVALRY, 30, Vector3(0, 0, -3), Vector3(0, 0, 3))
	for _t in range(900):
		sim.step(1.0 / 30.0, false)
	var p_alive := 0
	var e_alive := 0
	for i in range(sim.store.high_water):
		if sim.store.alive[i] == 1:
			if sim.store.faction[i] == 0:
				p_alive += 1
			else:
				e_alive += 1
	assert_gt(p_alive, 0, "AC53.1: Infantry (x1.5 counter) must beat Cavalry 30v30")
	assert_eq(e_alive, 0, "AC53.1: Enemy Cavalry must be defeated")

	# Ky binh vs Cung thu -> Ky binh thang ap dao
	var sim2 := BattleSim.new()
	_spawn_clash(sim2, 0, CombatRules.UnitType.CAVALRY, 30, Vector3(0, 0, 6), Vector3(0, 0, -6))
	_spawn_clash(sim2, 1, CombatRules.UnitType.ARCHER, 30, Vector3(0, 0, -6), Vector3(0, 0, 6))
	for _t in range(450):
		sim2.step(1.0 / 30.0, false)
	var cav_alive := 0
	var arc_alive := 0
	for i in range(sim2.store.high_water):
		if sim2.store.alive[i] == 1:
			if sim2.store.faction[i] == 0:
				cav_alive += 1
			else:
				arc_alive += 1
	assert_gt(cav_alive, 10, "AC53.1: Cavalry (x1.5 counter) must crush Archers")
	assert_eq(arc_alive, 0, "AC53.1: Enemy Archers must be defeated")


func test_ac53_2_units_surround_and_destroy_citadel_main_hall() -> void:
	var sim := BattleSim.new()
	sim.register_structure(999, 1, Vector3(430.0, 21.5, -304.0), 10.0, 6000, true)
	_spawn_clash(sim, 0, CombatRules.UnitType.INFANTRY, 60, Vector3(430.0, 19.0, -280.0), Vector3(430.0, 21.5, -304.0))

	var total_reported_dmg := 0
	for _t in range(900):
		sim.step(1.0 / 30.0, false)
		for ev in sim.struct_dmg_events:
			total_reported_dmg += int(ev["dmg"])
		if not bool(sim.structs[0]["alive"]):
			break

	assert_false(bool(sim.structs[0]["alive"]), "AC53.2: Main Hall (6000 HP) must be destroyed by 60 Infantry")
	assert_eq(int(sim.structs[0]["hp"]), 0, "AC53.2: Main Hall HP reaches 0")
	assert_gte(total_reported_dmg, 6000, "AC53.2: Damage events sum >= 6000")


func test_ac53_3_600_unit_combat_cpu_under_4_5ms() -> void:
	var sim := BattleSim.new()
	for s in range(10):
		var ut: int = [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY][s % 3]
		_spawn_clash(sim, 0, ut, 30, Vector3(-40.0 + float(s) * 8.0, 0.0, 8.0), Vector3(-40.0 + float(s) * 8.0, 0.0, -8.0))
		_spawn_clash(sim, 1, ut, 30, Vector3(-40.0 + float(s) * 8.0, 0.0, -8.0), Vector3(-40.0 + float(s) * 8.0, 0.0, 8.0))

	# Warmup 10 ticks de cac doi vao tam giao chien
	for _w in range(10):
		sim.step(1.0 / 30.0, false)

	var t0 := Time.get_ticks_usec()
	for _t in range(60):
		sim.step(1.0 / 30.0, false)
	var avg_ms := (float(Time.get_ticks_usec() - t0) / 1000.0) / 60.0
	print("AC53.3_COMBAT_600_AVG_MS=%.3f active_arrows=%d" % [avg_ms, sim.active_arrow_count])
	assert_lt(avg_ms, 4.5, "AC53.3: 600-unit combat tick must average < 4.5 ms (got %.3f ms)" % avg_ms)
