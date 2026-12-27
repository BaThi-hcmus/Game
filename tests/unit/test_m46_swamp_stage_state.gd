extends GutTest


func test_ac46_1_dam_breaks_and_drains_mud_after_10s() -> void:
	var st := SwampStageState.new()
	assert_true(st.damage_dam(150))
	assert_true(st.dam_broken)
	assert_false(st.mud_drained)
	st.step_dam(9.9)
	assert_false(st.mud_drained)
	st.step_dam(0.2)
	assert_true(st.mud_drained, "AC46.1: Mud drains 10s after dam reaches 0 HP")


func test_ac46_2_victory_and_same_frame_defeat_precedence() -> void:
	var st := SwampStageState.new()
	st.blacksmith_pos = Vector3(0.0, 0.0, 35.0) # Dock
	st.blacksmith_hp = 60
	st.general_hp = 300
	assert_eq(st.evaluate_outcome(), SwampStageState.Result.VICTORY, "AC46.2: Blacksmith in dock with both alive wins")
	assert_eq(st.reward_iron_granted, 10)
	assert_gt(st.cooldown_remaining_s, 0.0)

	# Same-frame defeat precedence
	var st2 := SwampStageState.new()
	st2.blacksmith_pos = Vector3(0.0, 0.0, 35.0)
	st2.general_hp = 0
	assert_eq(st2.evaluate_outcome(), SwampStageState.Result.DEFEAT)


func test_carcass_stir_and_stars() -> void:
	var st := SwampStageState.new()
	assert_false(st.step_carcass(2.0, 2.5))
	assert_true(st.step_carcass(1.1, 2.5))
	assert_true(st.carcass_used)

	st.blacksmith_pos = Vector3(0.0, 0.0, 35.0)
	st.soldiers_lost = 2
	st.boss_killed = true
	st.evaluate_outcome()
	assert_eq(st.compute_stars(), 3)


func test_hit_direction_ratios_and_cooldown_save() -> void:
	var st := SwampStageState.new()
	st.record_hit_direction(0.2)  # head
	st.record_hit_direction(1.0)  # flank
	st.record_hit_direction(1.25) # tail
	st.record_hit_direction(1.25) # tail
	var r := st.hit_direction_ratios()
	assert_almost_eq(float(r["head_pct"]), 25.0, 0.01)
	assert_almost_eq(float(r["flank_pct"]), 25.0, 0.01)
	assert_almost_eq(float(r["tail_pct"]), 50.0, 0.01)

	st.cooldown_remaining_s = 120.0
	var saved := st.to_save_dict()
	var st2 := SwampStageState.new()
	st2.load_save_dict(saved)
	assert_almost_eq(st2.cooldown_remaining_s, 120.0, 0.01)
	st2.step_cooldown(20.0)
	assert_almost_eq(st2.cooldown_remaining_s, 100.0, 0.01)
