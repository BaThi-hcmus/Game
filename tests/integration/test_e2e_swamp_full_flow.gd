extends GutTest


func test_e2e_swamp_full_flow() -> void:
	var st := SwampStageState.new()
	# 1. Break dam -> 10s -> mud drained
	st.damage_dam(150)
	st.step_dam(10.0)
	assert_true(st.mud_drained)

	# 2. Escort blacksmith
	st.update_escort([{"id": 1, "alive_count": 5, "position": Vector3(0.0, 0.0, -30.0)}])
	assert_eq(st.escort_squad_id, 1)

	# 3. Reach dock -> Victory + 10 iron + cooldown
	st.blacksmith_pos = Vector3(0.0, 0.0, 35.0)
	assert_eq(st.evaluate_outcome(), SwampStageState.Result.VICTORY)
	assert_eq(st.reward_iron_granted, 10)
	assert_eq(st.compute_stars(), 2)
