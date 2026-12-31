extends GutTest


func test_ac60_1_mass_raid_240_vs_180_mobilizes_and_demobilizes_garrison() -> void:
	var rd := RaidDirector.new(42)
	assert_eq(rd.max_enemies_for_wave(15), 226, "AC60.1: RaidDirector scales waves up toward 240 cap")

	var army := Army.new()
	var gar_units := army.recruit_batch(CombatRules.UnitType.INFANTRY, 240)
	var cc := CommandCenter.new()
	for u in gar_units:
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.GARRISON

	var bridge := WorldBattleBridge.new()
	bridge.sync_player_army(army, cc, Vector3.ZERO, Vector3.ZERO)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 0, "AC60.1: Peacetime hides un-assigned Reserve units (0 rendered)")

	# Dai Tap Kich 180 quan dich (120 MELEE + 60 RANGED) tien ve thanh
	var spawned := bridge.spawn_mass_raid_wave(Vector3(0.0, 0.0, -32.0), 120, 60, Vector3.ZERO)
	assert_eq(spawned, 180, "AC60.1: Spawned 180 MultiMesh raiders")
	assert_true(bridge.garrison_mobilized, "AC60.1: Garrison auto-mobilizes on raid")
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 240, "AC60.1: All 240 garrison defenders mobilized")

	# Cho 2 ben giao chien toi khi sach quan tap kich
	for _t in range(900):
		bridge.step(1.0 / 30.0, CombatRules.Command.ADVANCE, Vector3.ZERO, Vector3.ZERO)
		if not bridge.has_active_raid_units():
			break

	assert_false(bridge.has_active_raid_units(), "AC60.1: All 180 raiders defeated by 240 garrison")
	# Thu quan ve 30 linh canh dai dien sau khi thang dot tap kich
	bridge.set_garrison_mobilized(false)
	assert_lte(bridge.count_alive(WorldBattleBridge.FACTION_PLAYER), 30, "AC60.1: Demobilizes back to <= 30 guards")
	bridge.free()
