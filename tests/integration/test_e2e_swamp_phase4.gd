extends GutTest


func test_e2e_swamp_phase4_group_chase_and_leash() -> void:
	var croc_a1 := CrocodileAI.new(1, 0, Vector3(-16.0, 0.0, 0.0), false)
	var u1 := {"id": 1, "hp": 100, "position": Vector3(-8.0, 0.0, 0.0), "last_attack_age_s": 5.0} # 8m away
	croc_a1.step_ai(0.1, [u1])
	assert_eq(croc_a1.state, CrocodileAI.State.CHASE)
	assert_eq(croc_a1.target_id, 1)

	# Move crocodile 36m from home -> RETURNING
	croc_a1.position = Vector3(20.0, 0.0, 0.0) # 36m from (-16, 0, 0)
	croc_a1.step_ai(0.1, [u1])
	assert_eq(croc_a1.state, CrocodileAI.State.RETURNING)
