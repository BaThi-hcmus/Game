extends GutTest


func test_ac43_1_target_lock_for_3_seconds() -> void:
	var croc := CrocodileAI.new(1, 0, Vector3.ZERO, false)
	var u1 := {"id": 10, "hp": 100, "position": Vector3(5.0, 0.0, 0.0), "last_attack_age_s": 10.0}
	croc.step_ai(0.1, [u1])
	assert_eq(croc.target_id, 10)

	# After 2.0s, closer unit u2 appears -> still locked onto u1
	var u2 := {"id": 11, "hp": 100, "position": Vector3(2.0, 0.0, 0.0), "last_attack_age_s": 10.0}
	croc.step_ai(2.0, [u1, u2])
	assert_eq(croc.target_id, 10, "AC43.1: Crocodile must keep target for at least 3s")

	# After another 1.1s (total > 3s), switches to closer u2
	croc.step_ai(1.1, [u1, u2])
	assert_eq(croc.target_id, 11)


func test_ac43_2_leash_beyond_35m_returns_without_healing() -> void:
	var croc := CrocodileAI.new(1, 0, Vector3.ZERO, false)
	croc.hp = 120
	croc.state = CrocodileAI.State.CHASE
	croc.position = Vector3(35.1, 0.0, 0.0)
	croc.step_ai(0.1, [])
	assert_eq(croc.state, CrocodileAI.State.RETURNING, "AC43.2: Crocodile beyond 35m returns home")
	assert_eq(croc.hp, 120, "AC43.2: Returning crocodile does not heal")


func test_boss_sleep_and_wake() -> void:
	var boss := CrocodileAI.new(99, 2, Vector3(6.0, 0.0, -27.0), true)
	assert_eq(boss.state, CrocodileAI.State.SLEEPING)
	boss.step_ai(0.1, [{"id": 1, "hp": 100, "position": Vector3(6.0, 0.0, -20.0)}]) # 7m away
	assert_eq(boss.state, CrocodileAI.State.SLEEPING)
	boss.step_ai(0.1, [{"id": 1, "hp": 100, "position": Vector3(6.0, 0.0, -23.0)}]) # 4m away
	assert_ne(boss.state, CrocodileAI.State.SLEEPING)


func test_turn_speed_limits_instant_rotation() -> void:
	var croc := CrocodileAI.new(1, 0, Vector3.ZERO, false)
	croc.facing = Vector3(0.0, 0.0, -1.0) # North
	# Target is directly behind (South): 180 deg away; in 1.0s at 60 deg/s, can only rotate ~60 deg
	croc.turn_towards(Vector3(0.0, 0.0, 1.0), 1.0)
	var ang := rad_to_deg(acos(clampf(croc.facing.dot(Vector3(0.0, 0.0, -1.0)), -1.0, 1.0)))
	assert_almost_eq(ang, 60.0, 1.0, "Crocodile must rotate at 60 deg/s, not instantaneously")
