extends GutTest


func test_ac47_2_crocodile_submersion_and_drained_mud() -> void:
	var croc := CrocodileAI.new(1, 0, Vector3.ZERO, false)
	# Stand idle on mud for 1.0s -> sinks to -0.55m
	for _i in range(10):
		croc.update_submersion(0.1, false, true)
	assert_almost_eq(croc.sink_offset_y, -0.55, 0.01, "AC47.2: Idle crocodile on mud sinks -0.55m")

	# Start chasing -> emerges to 0.0m in 0.4s
	croc.state = CrocodileAI.State.CHASE
	for _i in range(4):
		croc.update_submersion(0.1, false, true)
	assert_almost_eq(croc.sink_offset_y, 0.0, 0.01, "AC47.2: Chasing crocodile emerges to 0.0m in 0.4s")

	# Mud drained -> boss & regular stay at 0.0m
	var boss := CrocodileAI.new(2, 2, Vector3.ZERO, true)
	boss.update_submersion(1.0, false, true)
	assert_almost_eq(boss.sink_offset_y, -1.05, 0.01)
	boss.update_submersion(0.5, true, true)
	assert_almost_eq(boss.sink_offset_y, 0.0, 0.01, "AC47.2: Drained mud brings all crocodiles to 0.0m")


func test_ac47_3_audio_state_transitions_and_5s_calm_delay() -> void:
	var au := SwampAudioState.new()
	assert_eq(au.mode, SwampAudioState.Mode.CALM)
	au.notify_group_spotted()
	assert_eq(au.mode, SwampAudioState.Mode.FADE_OUT_FROGS)

	# 0.3s fadeout + 1.0s silence -> ALERT + croc_alert sfx
	au.step(0.3, true)
	assert_eq(au.mode, SwampAudioState.Mode.SILENCE)
	au.step(1.0, true)
	assert_eq(au.mode, SwampAudioState.Mode.ALERT)
	assert_true(au.consume_alert_sfx())

	# 4.9s without chasers -> still ALERT; at 5.0s -> CALM
	au.step(4.9, false)
	assert_eq(au.mode, SwampAudioState.Mode.ALERT, "AC47.3: At 4.9s without chasers still ALERT")
	au.step(0.15, false)
	assert_eq(au.mode, SwampAudioState.Mode.CALM, "AC47.3: At 5.0s without chasers returns to CALM")


func test_ac47_4_story_props_have_no_collision_shapes() -> void:
	var region := SwampRegion.new()
	add_child_autofree(region)
	region._build_story_props_and_atmosphere()
	for child in region.get_children():
		if str(child.name).begins_with("StoryProp_"):
			var col := child.find_child("CollisionShape3D", true, false)
			assert_null(col, "AC47.4: Story props must not have CollisionShape3D")
