extends GutTest


func test_e2e_swamp_phase5_map_plan_and_deploy() -> void:
	var map := StrategicMap.new()
	add_child_autofree(map)
	map.set_swamp_mode(true)

	map.open_map()
	assert_almost_eq(Engine.time_scale, 0.2, 0.001)

	map.set_swamp_action(TeamPlan.ActionType.NHU)
	var plan1 := map.create_swamp_plan(1, true, Vector3(18.0, 0.0, 0.0), Vector3(18.0, 0.0, 0.0), -1, Vector3(1.0, 0.0, 0.0))
	map.set_swamp_action(TeamPlan.ActionType.BO_TRI)
	var plan2 := map.create_swamp_plan(2, false, Vector3.ZERO, Vector3(22.0, 0.0, 4.0))

	map.close_map()
	assert_almost_eq(Engine.time_scale, 1.0, 0.001)

	plan1.start_battle()
	plan2.start_battle()
	plan1.deploy()
	plan2.deploy()
	assert_eq(plan1.state, TeamPlan.PlanState.DANG_THI_HANH)
	assert_eq(plan2.state, TeamPlan.PlanState.DANG_THI_HANH)

	# Verify SwampRegion + StrategicMap signal integration
	var region := SwampRegion.new()
	add_child_autofree(region)
	var received: Array = []
	map.swamp_plan_assigned.connect(func(sid: int, pl: TeamPlan):
		region.assign_plan(sid, pl)
		received.append(sid)
	)
	map.selected_squad_id = 1
	map.set_swamp_action(TeamPlan.ActionType.BO_TRI)
	map._update_preview_from_drag(SwampTerrain.WORLD_DOCK_POS, SwampTerrain.WORLD_DOCK_POS)
	map.confirm_pending_order()
	assert_eq(received.size(), 1)
	assert_true(region.has_active_plan_for(1))
	assert_true(region.deploy_slot(0))
	var res := region.step_squad_plan(1, SwampTerrain.WORLD_DOCK_POS, 0.1)
	assert_true(bool(res.get("can_attack", false)))
