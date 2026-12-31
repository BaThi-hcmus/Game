extends GutTest


func test_ac59_1_strategic_map_detach_flank_and_reattach() -> void:
	var bridge := WorldBattleBridge.new()
	var army := Army.new()
	var units := army.recruit_batch(CombatRules.UnitType.INFANTRY, 30)
	var cc := CommandCenter.new()
	var res := cc.create_pure_squad(CombatRules.UnitType.INFANTRY, army, Squad.Role.EXPEDITION)
	var sq: Squad = res["squad"]
	for u in units:
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.EXPEDITION
	bridge.sync_player_army(army, cc, Vector3(430.0, 19.0, -180.0), Vector3.ZERO)

	# Tach canh doc lap toi (465, 19, -205) trong khi Tuong dung o (430, 19, -180)
	assert_true(bridge.detach_squad_to(sq.id, Vector3(465.0, 19.0, -205.0)), "AC59.1: Detach squad succeeds")
	for _t in range(240):
		bridge.step(1.0 / 30.0, CombatRules.Command.HOLD, Vector3(430.0, 19.0, -180.0), Vector3.ZERO)

	var markers := bridge.get_map_squad_markers()
	assert_eq(markers.size(), 1)
	var m_pos: Vector3 = markers[0]["pos"]
	assert_lt(Vector2(m_pos.x, m_pos.z).distance_to(Vector2(465.0, -205.0)), 6.0, "AC59.1: Detached squad marched to flank target")

	# Thu quan ve tran hinh quanh Tuong
	assert_eq(bridge.reattach_all_squads(), 1)
	for _t in range(240):
		bridge.step(1.0 / 30.0, CombatRules.Command.HOLD, Vector3(430.0, 19.0, -180.0), Vector3.ZERO)
	markers = bridge.get_map_squad_markers()
	var m_pos2: Vector3 = markers[0]["pos"]
	assert_lt(Vector2(m_pos2.x, m_pos2.z).distance_to(Vector2(430.0, -180.0)), 14.0, "AC59.1: Reattached squad returns to General formation")
	bridge.free()


func test_ac59_2_siege_hud_status_and_citadel_conquest() -> void:
	var bridge := WorldBattleBridge.new()
	var cit := EnemyCitadel.new()
	cit.structures.append({
		"id": 100,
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
	var st := bridge.get_citadel_siege_status()
	assert_eq(int(st["main_hall_hp"]), 6000, "AC59.2: Siege status reads 6000 HP Main Hall")
	assert_eq(int(st["enemy_alive"]), 390, "AC59.2: Siege status reads 390 Citadel defenders")
	assert_false(bool(st["conquered"]))

	var hud := HUD.new()
	add_child_autofree(hud)
	hud.update_citadel_siege(true, st)
	assert_true(hud._siege_panel.visible, "AC59.2: CitadelSiegeBar visible when near Citadel")
	hud.show_citadel_victory_banner(2500)
	assert_false(hud._siege_panel.visible, "AC59.2: CitadelSiegeBar hides on victory")
	bridge.free()
	cit.free()
