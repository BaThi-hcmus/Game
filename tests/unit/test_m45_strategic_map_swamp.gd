extends GutTest


func test_ac45_1_time_scale_on_open_and_close() -> void:
	var map := StrategicMap.new()
	add_child_autofree(map)
	map.set_swamp_mode(true)
	Engine.time_scale = 1.0

	map.open_map()
	assert_almost_eq(Engine.time_scale, 0.2, 0.001, "AC45.1: Opening StrategicMap in swamp_mode sets Engine.time_scale to 0.2")

	map.close_map()
	assert_almost_eq(Engine.time_scale, 1.0, 0.001, "AC45.1: Closing StrategicMap restores Engine.time_scale to 1.0")


func test_swamp_action_selection_creates_plan() -> void:
	var map := StrategicMap.new()
	add_child_autofree(map)
	map.set_swamp_mode(true)

	map.set_swamp_action(TeamPlan.ActionType.NHU)
	var p_lure := map.create_swamp_plan(1, true, Vector3(18.0, 0.0, 0.0), Vector3(18.0, 0.0, 0.0), -1, Vector3(1.0, 0.0, 0.0))
	assert_eq(p_lure.action_type, TeamPlan.ActionType.NHU)
	assert_true(p_lure.has_wait_point)

	map.set_swamp_action(TeamPlan.ActionType.TAN_CONG)
	var p_atk := map.create_swamp_plan(2, false, Vector3.ZERO, Vector3(30.0, 0.0, -28.0), 5)
	assert_eq(p_atk.action_type, TeamPlan.ActionType.TAN_CONG)
	assert_eq(p_atk.target_id, 5)
