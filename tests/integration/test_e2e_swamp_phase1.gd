extends GutTest


func test_e2e_swamp_phase1_movement_across_zones() -> void:
	var cav_pos := Vector3(0.0, 0.0, 35.0) # Dock
	var inf_pos := Vector3(0.0, 0.0, 35.0)
	var dt := 1.0

	# Move north into mud (0, 0, 10)
	cav_pos = Vector3(0.0, 0.0, 10.0)
	inf_pos = Vector3(0.0, 0.0, 10.0)
	var cav_step := SwampTerrain.effective_speed(7.0, CombatRules.UnitType.CAVALRY, cav_pos, false) * dt
	var inf_step := SwampTerrain.effective_speed(5.5, CombatRules.UnitType.INFANTRY, inf_pos, false) * dt
	assert_almost_eq(cav_step, 2.8, 0.001)
	assert_almost_eq(inf_step, 2.75, 0.001)

	# Move into bamboo (-30, 0, 0) -> dry & concealed
	var bamboo_pos := Vector3(-30.0, 0.0, 0.0)
	assert_almost_eq(SwampTerrain.effective_speed(5.5, CombatRules.UnitType.INFANTRY, bamboo_pos, false), 5.5, 0.001)
	assert_true(SwampTerrain.is_concealed_in_bamboo(bamboo_pos, 3.0))
