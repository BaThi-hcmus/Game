extends GutTest


func test_ac48_1_not_met_to_guiding() -> void:
	var st := SwampStoryState.new()
	assert_eq(st.state, SwampStoryState.State.NOT_MET)
	assert_false(st.can_ask_farmer(4.5))
	assert_true(st.can_ask_farmer(4.0))
	assert_true(st.start_guiding())
	assert_eq(st.state, SwampStoryState.State.GUIDING)


func test_ac48_2_guiding_wait_and_10s_timeout() -> void:
	var st := SwampStoryState.new()
	st.start_guiding()
	assert_eq(st.step_guiding(1.0, 12.1), "wait")
	assert_true(st.is_waiting_for_general)
	assert_eq(st.step_guiding(8.9, 12.1), "wait")
	assert_eq(st.state, SwampStoryState.State.GUIDING)
	assert_eq(st.step_guiding(0.2, 12.1), "return_home")
	assert_eq(st.state, SwampStoryState.State.NOT_MET)


func test_ac48_3_decline_and_reask_elder() -> void:
	var st := SwampStoryState.new()
	st.start_guiding()
	st.arrive_at_elder()
	assert_eq(st.state, SwampStoryState.State.AT_ELDER)
	assert_true(st.village_met)
	st.decline_quest()
	assert_eq(st.state, SwampStoryState.State.DECLINED)
	assert_false(st.fang_weapon_owned)
	assert_true(st.can_ask_elder_again(3.5))
	st.arrive_at_elder()
	st.accept_quest()
	assert_eq(st.state, SwampStoryState.State.ARMED)
	assert_true(st.fang_weapon_owned)


func test_ac48_4_and_5_fang_weapon_directional_damage() -> void:
	var croc_pos := Vector3.ZERO
	var croc_facing := Vector3(0.0, 0.0, 1.0)
	var head_attacker := Vector3(0.0, 0.0, 5.0)
	var flank_attacker := Vector3(5.0, 0.0, 0.0)

	var head_mult := CombatRules.directional_armor_multiplier(head_attacker, croc_pos, croc_facing, true)
	var flank_mult := CombatRules.directional_armor_multiplier(flank_attacker, croc_pos, croc_facing, true)
	assert_almost_eq(head_mult, 0.7, 0.001, "AC48.4: Fang weapon head multiplier = 0.7")
	assert_almost_eq(flank_mult, 1.0, 0.001, "AC48.5: Flank multiplier stays 1.0")

	var inf_head := CombatRules.damage_with_direction(10, 1, CombatRules.UnitType.INFANTRY, CombatRules.UnitType.NONE, 0, head_mult)
	var cav_head := CombatRules.damage_with_direction(14, 1, CombatRules.UnitType.CAVALRY, CombatRules.UnitType.NONE, 0, head_mult)
	var arc_head := CombatRules.damage_with_direction(9, 1, CombatRules.UnitType.ARCHER, CombatRules.UnitType.NONE, 0, head_mult)
	var inf_flank := CombatRules.damage_with_direction(10, 1, CombatRules.UnitType.INFANTRY, CombatRules.UnitType.NONE, 0, flank_mult)

	assert_eq(inf_head, 7, "AC48.4: Lv1 Infantry head hit with Fang = 7")
	assert_eq(cav_head, 10, "AC48.4: Lv1 Cavalry head hit with Fang = 10")
	assert_eq(arc_head, 6, "AC48.4: Lv1 Archer head hit with Fang = 6")
	assert_eq(inf_flank, 10, "AC48.5: Lv1 Infantry flank hit = 10")


func test_ac48_6_save_and_load_story_state() -> void:
	var st := SwampStoryState.new()
	st.start_guiding()
	var d_guiding := st.to_save_dict()
	var reloaded := SwampStoryState.new()
	reloaded.load_save_dict(d_guiding)
	assert_eq(reloaded.state, SwampStoryState.State.NOT_MET, "GUIDING reloads as NOT_MET")

	st.arrive_at_elder()
	st.accept_quest()
	var d_armed := st.to_save_dict()
	var reloaded2 := SwampStoryState.new()
	reloaded2.load_save_dict(d_armed)
	assert_true(reloaded2.fang_weapon_owned)
	assert_true(reloaded2.village_met)
	assert_eq(reloaded2.state, SwampStoryState.State.ARMED)

	var old_save := SaveData.new_game()
	assert_false(bool(old_save.get("fang_weapon_owned", true)))
	assert_false(bool(old_save.get("village_met", true)))


func test_dialogue_panel_flow_and_skip() -> void:
	var dp := DialoguePanel.new()
	add_child_autofree(dp)
	var accepted := [false]
	var declined := [false]
	dp.quest_accepted.connect(func(): accepted[0] = true)
	dp.quest_declined.connect(func(): declined[0] = true)

	dp.open(false)
	assert_true(dp.visible)
	assert_false(dp._btn_accept.visible)
	dp.skip_to_end()
	assert_true(dp._btn_accept.visible)
	assert_true(dp._btn_decline.visible)
	dp._btn_accept.pressed.emit()
	assert_true(accepted[0])
	assert_false(dp.visible)

	# Farmer close-up dialogue mode
	accepted[0] = false
	dp.open_custom("farmer", "🎣 Người Nông Dân", DialoguePanel.ELDER_MODEL_PATH, ["Hãy đi theo tôi."], "🚶 Đi theo người nông dân", "Để sau")
	assert_true(dp.visible)
	assert_eq(dp.current_mode(), "farmer")
	assert_eq(dp._btn_accept.text, "🚶 Đi theo người nông dân")
	dp.skip_to_end()
	dp._btn_accept.pressed.emit()
	assert_true(accepted[0])
	assert_false(dp.visible)


func test_village_hover_labels_on_strategic_map() -> void:
	var map := StrategicMap.new()
	add_child_autofree(map)
	map._canvas.size = Vector2(1000.0, 800.0)
	var cmd := CommandCenter.new()
	var army := Army.new()
	map.sync_world_state(cmd, army, null, {}, Callable(), [], SwampTerrain.WORLD_DOCK_POS, {}, [], [])
	map.sync_swamp_landmarks([], SwampTerrain.WORLD_MOUND_CENTER, false, false)

	var v_lbl := map._canvas.update_hover_at(map._canvas.world_to_screen(Vector3(180.0, 0.0, -84.0)))
	var e_lbl := map._canvas.update_hover_at(map._canvas.world_to_screen(Vector3(175.6, 0.0, -66.2)))
	assert_true("Ngôi làng" in v_lbl)
	assert_true("Lão làng" in e_lbl)


func test_fang_weapon_glow_and_aura_smoke() -> void:
	var sr := SwampRegion.new()
	add_child_autofree(sr)
	var dummy_unit := Node3D.new()
	var arm_r := Node3D.new()
	arm_r.name = "arm_r"
	dummy_unit.add_child(arm_r)
	add_child_autofree(dummy_unit)

	sr.equip_fang_weapon_on_unit(dummy_unit)
	var fw := dummy_unit.find_child("FangWeaponMesh", true, false)
	assert_not_null(fw, "Fang weapon attached to arm_r")
	var aura := fw.find_child("FangAuraSmoke", true, false) as CPUParticles3D
	assert_not_null(aura, "Smoking aura particles attached to Fang weapon")
	assert_true(aura.emitting)


func test_dam_only_targetable_on_advance_and_soldier_death_anim() -> void:
	var sr := SwampRegion.new()
	add_child_autofree(sr)
	assert_false(sr.has_target(SwampRegion.DAM_TARGET_ID, false), "Dam ignored when command is not ADVANCE")
	assert_true(sr.has_target(SwampRegion.DAM_TARGET_ID, true), "Dam targetable when command is ADVANCE (key 1)")

	var s := Soldier.new()
	var us := UnitState.new(1, CombatRules.UnitType.INFANTRY, 100, 1)
	s.setup(us)
	add_child_autofree(s)
	us.take_damage(200)
	assert_true(us.is_down())
	s.play_death_and_hide()
	assert_true(s._dying_visual, "Soldier enters dying fall animation before hiding")
	us.restore()
	s.reset_death_visual()
	assert_false(s._dying_visual)
	assert_true(s.visible)


func test_boss_knockback_and_crocodile_reinforcements() -> void:
	# 1. Boss knockback launches soldier ~7.2m backward
	var s := Soldier.new()
	var us := UnitState.new(1, CombatRules.UnitType.INFANTRY, 200, 1)
	s.setup(us)
	add_child_autofree(s)
	s.global_position = Vector3(240.0, 0.0, 92.0)
	var start_pos := s.global_position
	s.apply_knockback(Vector3(0.0, 0.0, 1.0), SwampRegion.BOSS_KNOCKBACK_DIST, 0.38)
	for _i in range(19):
		s.step(0.02, CombatRules.Command.ADVANCE, start_pos, start_pos, [], false)
	var moved_dist := Vector2(s.global_position.x - start_pos.x, s.global_position.z - start_pos.z).length()
	assert_gt(moved_dist, 8.0, "Boss knockback launches soldier far backward (> 8m)")

	# 2. Reinforcement spawning when regular crocodile count drops below threshold
	var sr := SwampRegion.new()
	add_child_autofree(sr)
	sr._spawn_crocodiles()
	assert_gt(sr.living_regular_croc_count(), SwampRegion.CROC_REINFORCE_THRESHOLD)
	# Kill regular crocs until only 10 remain (< 15 threshold)
	var kept := 0
	for c in sr._crocs:
		var ai: CrocodileAI = c["ai"]
		if ai.is_boss:
			continue
		if kept < 10:
			kept += 1
		else:
			ai.state = CrocodileAI.State.DEAD
			ai.hp = 0
	assert_eq(sr.living_regular_croc_count(), 10)
	var spawned := sr.check_and_spawn_reinforcements(0.1, true)
	assert_eq(spawned, SwampRegion.CROC_REINFORCE_BATCH, "Spawns reinforcement batch when count < threshold")
	assert_eq(sr.living_regular_croc_count(), 10 + SwampRegion.CROC_REINFORCE_BATCH)
	assert_true((sr._crocs.back()["ai"] as CrocodileAI).is_boss, "Boss remains at _crocs.back() after reinforcement spawn")
