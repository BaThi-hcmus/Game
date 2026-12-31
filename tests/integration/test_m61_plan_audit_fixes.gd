extends GutTest


func test_audit_watchtower_shoots_mass_raiders_and_citadel_clears_on_victory() -> void:
	var bridge := WorldBattleBridge.new()
	var cit := EnemyCitadel.new()
	cit.structures.append({
		"id": 1,
		"kind": "main_hall",
		"hp": 6000,
		"max_hp": 6000,
		"gold": 500,
		"pos": Vector3(430.0, 21.5, -304.0),
		"radius": 10.0,
		"node": null,
		"alive": true,
	})
	bridge.spawn_citadel_garrison(cit)
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_ENEMY), 390)

	# Spawn 30 Mass Raiders near Watchtower at (0, 0, -20)
	bridge.spawn_mass_raid_wave(Vector3(0.0, 0.0, -28.0), 30, 0, Vector3.ZERO)
	assert_eq(bridge.count_active_raiders(), 30)
	bridge.grid.rebuild(bridge.store)

	# Watchtower at (0, 0, -20) fires lethal arrow (200 dmg) into Mass Raider
	var hit_p := bridge.try_tower_shot(Vector3(0.0, 0.0, -20.0), 22.0, 200)
	assert_lt(hit_p.x, 1000.0, "Audit: Watchtower acquires and shoots Mass Raider in WorldBattleBridge")
	for _t in range(30):
		bridge.sim._step_arrows(1.0 / 30.0)
	assert_eq(bridge.count_active_raiders(), 29, "Audit: Watchtower arrow kills targeted Mass Raider")

	# Clearing Citadel enemies upon Main Hall fall leaves active raiders intact (or clears all 390 Citadel troops)
	bridge.clear_citadel_enemies()
	assert_eq(bridge.count_alive(WorldBattleBridge.FACTION_ENEMY), 29, "Audit: clear_citadel_enemies wipes all 390 Citadel troops cleanly")

	# HUD Expedition / Garrison breakdown string check
	var hud := HUD.new()
	add_child_autofree(hud)
	var army := Army.new()
	var exp_u := army.recruit_batch(CombatRules.UnitType.INFANTRY, 60)
	var gar_u := army.recruit_batch(CombatRules.UnitType.ARCHER, 30)
	var cc := CommandCenter.new()
	for u in exp_u:
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.EXPEDITION
	for u in gar_u:
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.GARRISON
	hud.on_army_changed(army, cc)
	assert_true(hud.army_summary.contains("Viễn chinh: 60"), "Audit: HUD displays Viễn chinh count")
	assert_true(hud.army_summary.contains("Đồn trú: 30"), "Audit: HUD displays Đồn trú count")

	bridge.free()
	cit.free()
