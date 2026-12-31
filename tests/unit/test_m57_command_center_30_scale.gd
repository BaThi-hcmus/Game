extends GutTest


func test_ac57_1_500_soldiers_group_into_17_squads_of_30() -> void:
	var army := Army.new()
	army.recruit_batch(CombatRules.UnitType.INFANTRY, 260)
	army.recruit_batch(CombatRules.UnitType.ARCHER, 150)
	army.recruit_batch(CombatRules.UnitType.CAVALRY, 90)
	assert_eq(army.total(), 500)

	var cc := CommandCenter.new()
	assert_eq(cc.max_squad_size(), 30, "AC57.1: CommandCenter max_squad_size is 30")
	var created := cc.auto_group_reserve_into_squads(army)
	assert_eq(created.size(), 17, "AC57.1: 500 units divide into 17 squads (16x30 + 1x20)")
	var res := cc.reserve_counts_by_type(army)
	assert_eq(int(res[1]) + int(res[2]) + int(res[3]), 0, "AC57.1: 0 units left ungrouped in reserve")


func test_ac57_2_pure_squad_and_bulk_role_switch_preserve_garrison() -> void:
	var army := Army.new()
	army.recruit_batch(CombatRules.UnitType.INFANTRY, 60)
	army.recruit_batch(CombatRules.UnitType.ARCHER, 30)
	var cc := CommandCenter.new()

	var r1 := cc.create_pure_squad(CombatRules.UnitType.INFANTRY, army)
	var r2 := cc.create_pure_squad(CombatRules.UnitType.INFANTRY, army)
	var r3 := cc.create_pure_squad(CombatRules.UnitType.ARCHER, army)
	assert_true(bool(r1["ok"]) and bool(r2["ok"]) and bool(r3["ok"]), "AC57.2: Pure squads created")
	assert_eq((r1["squad"] as Squad).size(), 30)

	var moved := cc.set_all_squads_role(Squad.Role.EXPEDITION, 0.0)
	assert_eq(moved, 3, "AC57.2: Bulk moved all 3 squads to EXPEDITION")

	# Move squad 3 back to GARRISON, serialize & restore -> squad 3 stays GARRISON
	var sq3: Squad = r3["squad"]
	cc.set_squad_role(sq3.id, Squad.Role.GARRISON, 0.0)
	var saved: Dictionary = cc.to_save_dict()
	var cc2 := CommandCenter.new()
	cc2.load_save_dict(saved, army)
	assert_eq((cc2.squads[sq3.id] as Squad).role, Squad.Role.GARRISON, "AC57.2: GARRISON preserved across save/load")
	assert_eq((cc2.squads[(r1["squad"] as Squad).id] as Squad).role, Squad.Role.EXPEDITION)


func test_ac57_3_lieutenant_hall3_limit_and_radius() -> void:
	var cc := CommandCenter.new()
	assert_eq(cc.max_lieutenants(1), 2, "AC57.3: Hall Lv1 allows 2 Lieutenants")
	assert_eq(cc.max_lieutenants(2), 4, "AC57.3: Hall Lv2 allows 4 Lieutenants")
	assert_eq(cc.max_lieutenants(3), 6, "AC57.3: Hall Lv3 allows 6 Lieutenants")
	var lt_cfg: Dictionary = cc.cfg.get("lieutenant", {})
	assert_almost_eq(float(lt_cfg.get("aura_radius", 0.0)), 22.0, 0.01, "AC57.3: Lieutenant aura radius is 22.0m")
