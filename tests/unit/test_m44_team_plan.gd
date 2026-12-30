extends GutTest


func test_ac44_1_ready_state_does_not_auto_attack() -> void:
	var plan := TeamPlan.new(1)
	plan.set_plan(TeamPlan.ActionType.TAN_CONG, false, Vector3.ZERO, Vector3(0.0, 0.0, 0.0), 10)
	plan.start_battle()
	assert_eq(plan.state, TeamPlan.PlanState.SAN_SANG)
	assert_false(plan.can_auto_attack(), "AC44.1: SAN_SANG squad must not auto-attack before deploy")


func test_ac44_2_deploy_transitions_to_executing() -> void:
	var plan := TeamPlan.new(1)
	plan.set_plan(TeamPlan.ActionType.BO_TRI, false, Vector3.ZERO, Vector3(18.0, 0.0, 0.0))
	plan.start_battle()
	assert_eq(plan.state, TeamPlan.PlanState.SAN_SANG)
	plan.deploy()
	assert_eq(plan.state, TeamPlan.PlanState.DANG_THI_HANH, "AC44.2: Deploy immediately transitions to DANG_THI_HANH")


func test_ac44_3_lure_waits_when_chaser_beyond_8m() -> void:
	var plan := TeamPlan.new(1)
	plan.set_plan(TeamPlan.ActionType.NHU, false, Vector3.ZERO, Vector3.ZERO, -1, Vector3(1.0, 0.0, 0.0))
	plan.start_battle()
	plan.deploy()
	# Chaser enters 8m -> RUN
	assert_eq(plan.update_lure(7.5, true, 2.0), "RUN")
	# Chaser falls behind to 9m -> WAIT
	assert_eq(plan.update_lure(9.0, true, 0.0), "WAIT", "AC44.3: Lure squad stops and waits when nearest chaser is > 8m")


func test_plan_replacement_and_disband() -> void:
	var plan := TeamPlan.new(2)
	plan.set_plan(TeamPlan.ActionType.BO_TRI, true, Vector3(-25.0, 0.0, 0.0), Vector3(-25.0, 0.0, 0.0))
	plan.start_battle()
	assert_eq(plan.state, TeamPlan.PlanState.DANG_DEN)
	plan.deploy()
	assert_eq(plan.state, TeamPlan.PlanState.DANG_THI_HANH)
	# Replace plan mid-battle -> requires re-deploy
	plan.set_plan(TeamPlan.ActionType.TAN_CONG, false, Vector3.ZERO, Vector3(30.0, 0.0, -28.0), 99)
	assert_eq(plan.state, TeamPlan.PlanState.SAN_SANG)
	plan.on_soldiers_changed(0)
	assert_eq(plan.state, TeamPlan.PlanState.TAN_RA)
