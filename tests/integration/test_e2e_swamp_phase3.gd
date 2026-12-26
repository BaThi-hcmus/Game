extends GutTest


func test_e2e_swamp_phase3_lure_lifecycle() -> void:
	var plan := TeamPlan.new(1)
	plan.set_plan(TeamPlan.ActionType.NHU, true, Vector3(18.0, 0.0, 0.0), Vector3(18.0, 0.0, 0.0), -1, Vector3(1.0, 0.0, 0.0))
	plan.start_battle()
	assert_eq(plan.state, TeamPlan.PlanState.DANG_DEN)
	assert_false(plan.can_auto_attack())

	plan.on_arrived_wait_point()
	assert_eq(plan.state, TeamPlan.PlanState.SAN_SANG)

	plan.deploy()
	assert_eq(plan.state, TeamPlan.PlanState.DANG_THI_HANH)
	assert_true(plan.can_auto_attack())

	# Crocodile approaches within 8m -> run 25m total
	assert_eq(plan.update_lure(6.0, true, 10.0), "RUN")
	assert_eq(plan.update_lure(9.5, true, 0.0), "WAIT")
	assert_eq(plan.update_lure(7.0, true, 15.0), "RUN")
	assert_eq(plan.update_lure(7.0, true, 1.0), "DONE_FIGHT")
	assert_eq(plan.state, TeamPlan.PlanState.XONG)
