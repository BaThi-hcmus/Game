extends GutTest


func test_ac56_1_batch_recruit_costs_discount_and_max_affordable() -> void:
	assert_eq(Barracks.recruit_cost(CombatRules.UnitType.INFANTRY), 15)
	assert_eq(Barracks.recruit_cost(CombatRules.UnitType.ARCHER), 20)
	assert_eq(Barracks.recruit_cost(CombatRules.UnitType.CAVALRY), 30)

	# Tuyen nguyen Doi +30 Bo binh duoc giam 10%: 30 * 15 * 0.9 = 405 vang
	assert_eq(Barracks.batch_cost(CombatRules.UnitType.INFANTRY, 30), 405, "AC56.1: 30 Infantry gets 10% discount (405g)")

	var eco := Economy.new(1000, 0)
	var army := Army.new()
	var n1 := Barracks.recruit_batch(CombatRules.UnitType.INFANTRY, 30, eco, army)
	assert_eq(n1, 30, "AC56.1: Recruited 30 Infantry")
	assert_eq(eco.banked, 595, "AC56.1: Banked 1000 - 405 = 595")

	# Nut Toi da (999) voi 595 vang tuyen Cung thu (20g, giam 10% = 18g/linh) -> 33 linh (594g)
	var n2 := Barracks.recruit_batch(CombatRules.UnitType.ARCHER, 999, eco, army)
	assert_eq(n2, 33, "AC56.1: Max button recruits 33 Archers with 595g")
	assert_eq(army.total(), 63)
	assert_eq(eco.banked, 1)


func test_ac56_2_garrison_visual_cap_30_and_mobilize_on_raid() -> void:
	var army := Army.new()
	var exp_units := army.recruit_batch(CombatRules.UnitType.INFANTRY, 120)
	var gar_sq1 := army.recruit_batch(CombatRules.UnitType.INFANTRY, 30)
	var gar_sq2 := army.recruit_batch(CombatRules.UnitType.INFANTRY, 30)
	var gar_res := army.recruit_batch(CombatRules.UnitType.ARCHER, 240)

	var cc := CommandCenter.new()
	for u in exp_units:
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.EXPEDITION
	cc.create_squad([gar_sq1[0].id], "Đội Thành 1", -1)
	var sq1: Squad = cc.squads[1]
	for u in gar_sq1:
		sq1.add_member(u.id)
		cc.ensure_unit_task(u.id)["squad_id"] = sq1.id
	cc.create_squad([gar_sq2[0].id], "Đội Thành 2", -1)
	var sq2: Squad = cc.squads[2]
	for u in gar_sq2:
		sq2.add_member(u.id)
		cc.ensure_unit_task(u.id)["squad_id"] = sq2.id
	for u in gar_res:
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.GARRISON

	var bridge := WorldBattleBridge.new()
	bridge.sync_player_army(army, cc, Vector3(40, 0, 0), Vector3.ZERO)
	# Binh thoi: 120 Expedition + toi da 1 Doi trong thanh (30) = 150 active; 270 dormant (Du bi + Doi 2)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 150, "AC56.2: Peacetime renders 120 Expedition + 1 inner Garrison squad (30)")
	assert_eq(bridge.dormant_garrison_count, 270, "AC56.2: 270 Garrison/Reserve units remain dormant")

	# Khi co Tap kich: xuat quan toan bo 420 linh
	bridge.set_garrison_mobilized(true)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 420, "AC56.2: Mobilized garrison spawns all 420 units")
	assert_eq(bridge.dormant_garrison_count, 0)

	# Het Tap kich: thu gon lai ve 1 Doi trong thanh (30)
	bridge.set_garrison_mobilized(false)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 150, "AC56.2: Demobilizes back to 1 inner Garrison squad")
	assert_eq(bridge.dormant_garrison_count, 270)
	bridge.free()
