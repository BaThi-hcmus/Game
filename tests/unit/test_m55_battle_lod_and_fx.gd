extends GutTest


func test_ac55_1_squad_banner_pool_zero_node_leaks_and_culling() -> void:
	var bridge := WorldBattleBridge.new()
	add_child(bridge)

	var army := Army.new()
	var units := army.recruit_batch(CombatRules.UnitType.INFANTRY, 300)
	var cc := CommandCenter.new()
	for u in units:
		cc.ensure_unit_task(u.id)["pool"] = CommandCenter.Pool.EXPEDITION
	bridge.sync_player_army(army, cc, Vector3.ZERO, Vector3.ZERO)

	var nodes_before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	# Mo phong 120 ticks (4 giay) giao tranh + cap nhat SquadBannerHud
	for _t in range(120):
		bridge.step(1.0 / 30.0, CombatRules.Command.ADVANCE, Vector3(0, 0, -20), Vector3.ZERO)

	var nodes_after := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	assert_lte(absi(nodes_after - nodes_before), 15, "AC55.1: Node count variation during 300-unit sim <= 15")
	assert_eq(orphans_after, orphans_before, "AC55.1: Zero orphan nodes leaked during combat")

	# Kiem tra distance culling cua ArmyRenderer
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = Vector3(0.0, 20.0, 400.0) # cach > 260m
	cam.look_at(Vector3.ZERO, Vector3.UP)
	bridge.army_renderer.set_camera(cam)
	bridge.army_renderer.begin_frame()
	bridge.army_renderer.push_unit(0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.5)
	bridge.army_renderer.commit_frame()
	assert_eq(bridge.army_renderer.get_total_visible(), 0, "AC55.1: Units > 260m from camera must be culled")

	bridge.queue_free()
	cam.queue_free()
	await get_tree().process_frame
