extends GutTest


func test_ac54_1_army_500_cap_and_garrison_preservation_in_bridge() -> void:
	var army := Army.new()
	var added_inf := army.recruit_batch(CombatRules.UnitType.INFANTRY, 60)
	var added_arc := army.recruit_batch(CombatRules.UnitType.ARCHER, 30)
	assert_eq(added_inf.size(), 60, "AC54.1: recruit_batch adds 60 Infantry")
	assert_eq(added_arc.size(), 30, "AC54.1: recruit_batch adds 30 Archers")
	assert_eq(army.total(), 90)
	assert_eq(Army.MAX_SOLDIERS, 500, "AC54.1: Army cap is 500")

	var cc := CommandCenter.new()
	for u in added_inf:
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.EXPEDITION
	for u in added_arc:
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.GARRISON

	var bridge := WorldBattleBridge.new()
	bridge.sync_player_army(army, cc, Vector3(100, 0, 0), Vector3(0, 0, 0))
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 90, "AC54.1: All 90 player units synced")

	# Step 15 frames with general far away at (100, 0, 0) -> GARRISON squads stay near camp (0, 0, 0)
	for _i in range(15):
		bridge.step(1.0 / 30.0, CombatRules.Command.ADVANCE, Vector3(100, 0, 0), Vector3(0, 0, 0))

	var garrison_near_camp := 0
	for sid in bridge.brain.squads.keys():
		var sq: Dictionary = bridge.brain.squads[sid]
		if int(sq["pool"]) == CommandCenter.Pool.GARRISON:
			var anc: Vector3 = sq["anchor"]
			if anc.distance_to(Vector3.ZERO) < 12.0:
				garrison_near_camp += 1
	assert_gt(garrison_near_camp, 0, "AC54.1: GARRISON squad must stay at camp and not follow General")
	bridge.free()


func test_ac54_2_general_melee_and_citadel_main_hall_integration() -> void:
	var bridge := WorldBattleBridge.new()
	var cit := EnemyCitadel.new()
	cit.structures.append({
		"id": 42,
		"kind": "main_hall",
		"hp": 1200,
		"max_hp": 1200,
		"gold": 500,
		"pos": Vector3(430.0, 21.5, -304.0),
		"radius": 10.0,
		"node": null,
		"alive": true,
	})
	var spawned := bridge.spawn_citadel_garrison(cit)
	assert_eq(spawned, 390, "AC54.2: Citadel spawns 390 tiered defenders (13 squads x 30)")

	# General slashes directly at front ramp defender (545, 0, -116)
	bridge.grid.rebuild(bridge.store)
	var hits := bridge.query_general_melee_hits(Vector3(545.0, 0.0, -114.5), Vector3(0.0, 0.0, -1.0), 3.0, 50)
	assert_gt(hits, 0, "AC54.2: General melee hits BattleSim citadel defenders")

	# Spawn 150 player infantry near Main Hall -> clear keep guards, destroy structure, and emit main_hall_destroyed
	var army := Army.new()
	var inf := army.recruit_batch(CombatRules.UnitType.INFANTRY, 150)
	var cc := CommandCenter.new()
	for u in inf:
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.EXPEDITION
	bridge.sync_player_army(army, cc, Vector3(430.0, 19.0, -286.0), Vector3.ZERO)

	var destroyed_flag := [false]
	cit.main_hall_destroyed.connect(func(): destroyed_flag[0] = true)
	for _t in range(450):
		bridge.step(1.0 / 30.0, CombatRules.Command.ADVANCE, Vector3(430.0, 21.5, -304.0), Vector3.ZERO)
		if destroyed_flag[0]:
			break

	assert_true(destroyed_flag[0], "AC54.2: BattleSim army destroys EnemyCitadel main_hall and emits main_hall_destroyed")
	bridge.free()
	cit.free()
