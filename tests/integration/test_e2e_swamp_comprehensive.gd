extends GutTest

# ==============================================================================
# Comprehensive Swamp Stage Integration Suite (UC41-UC47)
# Exercises the real World scene + SwampRegion + unified StrategicMap + HUD
# + TerrainView + SoundFX + Expedition Army + CrocodileAI + SwampStageState.
# ==============================================================================

var _real_save_path: String = ""
var _had_real_save: bool = false
var _real_save_backup: PackedByteArray = PackedByteArray()
var _w: World = null


func before_all() -> void:
	_real_save_path = AccountManager.save_path_for("thi")
	_had_real_save = FileAccess.file_exists(_real_save_path)
	if _had_real_save:
		_real_save_backup = FileAccess.get_file_as_bytes(_real_save_path)

	_w = load("res://scenes/map/world.tscn").instantiate() as World
	add_child(_w)
	_w._save_path = ""
	_restore_real_save()


func after_all() -> void:
	if is_instance_valid(_w):
		_w.free()
	_w = null
	Engine.time_scale = 1.0
	_restore_real_save()


func before_each() -> void:
	Engine.time_scale = 1.0
	_w._save_path = ""
	_w._save_dirty = false
	if _w.strategic_map != null:
		_w.strategic_map.close_map()
	if _w.hud != null:
		_w.hud.close_shop()
		_w.hud.close_bag()
	for s in _w._soldier_nodes:
		if is_instance_valid(s):
			s.free()
	_w._soldier_nodes.clear()
	_w.army = Army.new()
	for _i in range(6):
		_w._create_soldier(_w.army.add_unit(CombatRules.UnitType.INFANTRY))
	for _i in range(4):
		_w._create_soldier(_w.army.add_unit(CombatRules.UnitType.ARCHER))
	for _i in range(2):
		_w._create_soldier(_w.army.add_unit(CombatRules.UnitType.CAVALRY))
	_w.command_center = CommandCenter.new()
	_w._recalc_warehouse_count()
	for rid in Stockpile.IDS:
		_w.stockpile._stored[rid] = 0
		_w.stockpile._pending[rid] = 0
		_w.stockpile.add_stored(rid, 10, true)
	if _w._swamp_region != null:
		_w._swamp_region._cmd_ref = _w.command_center
		_w._swamp_region._soldiers_ref = _w._soldier_nodes
		_w._swamp_region.reset_stage_for_replay(true)
		_w._swamp_region._scouting_shown = true
		if _w._swamp_region._scouting_panel != null:
			_w._swamp_region._scouting_panel.visible = false
	_w.general.unit_state.restore()
	_w.general.global_position = Vector3(0.0, _w._ground_y(0.0, 6.0) + 0.25, 6.0)
	_w.general.velocity = Vector3.ZERO
	_w._revive_all_soldiers(true)
	for s in _w._soldier_nodes:
		if is_instance_valid(s):
			s.global_position = Vector3(2.0, _w._ground_y(2.0, 6.0) + 0.25, 6.0)
	_step_swamp_and_world(2, 0.05)


func after_each() -> void:
	Engine.time_scale = 1.0
	_restore_real_save()


func _restore_real_save() -> void:
	if _had_real_save:
		var f := FileAccess.open(_real_save_path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_real_save_backup)
			f.close()
	elif FileAccess.file_exists(_real_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_real_save_path))


func _step_swamp_and_world(frames: int, dt: float = 0.05) -> void:
	for _i in range(frames):
		_w._physics_process(dt)
		if _w._swamp_region != null:
			_w._swamp_region._process(dt)
		if _w._tview != null:
			_w._tview._process(dt)


func test_e2e_swamp_01_atmosphere_world_env_water_fog_vignette_audio() -> void:
	var sr := _w._swamp_region
	assert_not_null(sr, "World spawns SwampRegion")

	var we := _w.find_child("WorldEnvironment", true, false) as WorldEnvironment
	assert_not_null(we, "AC47.1: WorldEnvironment must be discoverable by name")
	var sw_water := _w._tview.get_node_or_null("SwampWaterMesh") as MeshInstance3D
	assert_not_null(sw_water, "UC47.2: TerrainView builds dedicated SwampWaterMesh")
	var sw_mat := sw_water.material_override as StandardMaterial3D
	assert_not_null(sw_mat)
	assert_eq(sw_mat.albedo_color, Color("#2f4438"), "UC47.2: Swamp water is murky #2f4438")
	assert_eq(sw_mat.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, "UC47.2: Swamp water is opaque")
	assert_ne(sw_mat.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "UC47.2: Swamp water reacts to dim lighting")
	var uv_before := sw_mat.uv1_offset.x

	sr._scouting_shown = false
	_w.general.global_position = SwampTerrain.WORLD_DOCK_POS + Vector3(0.0, 0.2, 5.0)
	_step_swamp_and_world(5, 0.1)

	assert_gt(sw_mat.uv1_offset.x, uv_before, "UC47.2: Swamp water UV scrolls at 0.02/s")
	assert_eq(we.environment.background_color, Color("#3a4a44"), "AC47.1: Swamp background color applied")
	assert_eq(we.environment.ambient_light_color, Color("#5d7468"), "AC47.1: Swamp ambient color applied")
	assert_true(we.environment.fog_enabled, "AC47.1: Swamp fog enabled")
	assert_almost_eq(we.environment.fog_density, 0.012, 0.0005, "AC47.1: Swamp fog density 0.012")
	assert_eq(_w._sun_light.light_color, Color("#c9b87a"), "UC47.1: Dim sickly yellow sun applied")
	assert_true(_w.sfx._swamp_suppressed, "UC47.5: Camp music/nature muted inside swamp")
	assert_true(sr._vignette_rect.visible, "UC47: Creepy screen vignette visible in swamp")
	assert_true(sr._hud_banner.visible, "Swamp HUD banner visible")
	assert_true(sr._scouting_panel.visible, "UC45.1: Scouting briefing modal opens on first swamp entry")
	assert_lt(sr._hud_banner.offset_top, 100.0, "Swamp HUD banner positioned at top-center, not overlapping top-left quick bar")

	for ch in sr.get_children():
		if str(ch.name).begins_with("SwampFogSheet_"):
			var fmi := ch as MeshInstance3D
			var fmat := (fmi.mesh as PlaneMesh).material as StandardMaterial3D
			assert_not_null(fmat.albedo_texture, "UC47.4: Fog sheets use soft radial alpha texture")
			break
	for bub in sr._mud_bubbles:
		assert_eq(SwampTerrain.get_world_zone(bub.position, false), SwampTerrain.Zone.MUD, "UC47.4: Mud bubbles strictly inside MUD zone")
		assert_true(bub.emitting)

	_w.general.global_position = Vector3(0.0, _w._ground_y(0.0, 6.0) + 0.25, 6.0)
	_step_swamp_and_world(3, 0.1)
	assert_eq(we.environment.background_mode, Environment.BG_SKY, "AC47.1: Sky restored on leaving swamp")
	assert_almost_eq(we.environment.fog_density, 0.0018, 0.0002, "AC47.1: Fog density restored on leaving swamp")
	assert_false(_w.sfx._swamp_suppressed, "UC47.5: Camp audio restored on leaving swamp")
	assert_false(sr._vignette_rect.visible, "Vignette hidden outside swamp")


func test_e2e_swamp_02_bamboo_concealment_attack_reveal_and_pack_alert() -> void:
	var sr := _w._swamp_region
	_w.general.global_position = SwampTerrain.WORLD_DOCK_POS
	var scout := _w._soldier_nodes[0]
	scout.global_position = Vector3(130.0, _w._ground_y(130.0, 68.0) + 0.2, 68.0)
	var croc0: CrocodileAI = sr._crocs[0]["ai"]
	croc0.position = Vector3(138.0, 0.0, 68.0)

	_step_swamp_and_world(4, 0.1)
	assert_eq(croc0.state, CrocodileAI.State.IDLE, "AC41.3: Scout concealed in bamboo is NOT detected at 8m")

	sr.mark_unit_attacked(scout.unit_state.id)
	_step_swamp_and_world(2, 0.1)
	assert_eq(croc0.state, CrocodileAI.State.CHASE, "UC41 Alt 2: Attacking reveals unit in bamboo")
	var group_a_chasing := 0
	for c in sr._crocs:
		var ai: CrocodileAI = c["ai"]
		if not ai.is_boss and ai.group_id == croc0.group_id and ai.state == CrocodileAI.State.CHASE:
			group_a_chasing += 1
	assert_eq(group_a_chasing, 4, "UC43.2: Entire Group A pack chases when 1 croc spots target")


func test_e2e_swamp_03_unified_map_hover_labels_and_guard_post_dispatch() -> void:
	var sr := _w._swamp_region
	var pid := _w.command_center.register_post(Vector3(0.0, 0.0, -50.0), 0)
	var sq: Squad = _w.command_center.create_squad_by_counts({1: 3, 2: 2, 3: 0}, _w.army, "Đội Trạm Gác", Squad.Role.GARRISON)["squad"]
	assert_not_null(sq)

	_w.general.global_position = SwampTerrain.WORLD_DOCK_POS
	_step_swamp_and_world(2, 0.1)

	_w._on_open_strategic_map()
	_w.strategic_map._canvas.size = Vector2(1000.0, 800.0)
	assert_almost_eq(Engine.time_scale, 1.0, 0.001, "AC45.1: Unified map keeps time_scale = 1.0 even inside swamp")

	# Hovering landmarks on unified map shows clear labels
	var lbl_smith := _w.strategic_map._canvas.update_hover_at(_w.strategic_map._canvas.world_to_screen(sr.state.blacksmith_pos))
	assert_true("Thợ rèn" in lbl_smith, "AC45.2: Hovering Blacksmith shows label")
	var lbl_dam := _w.strategic_map._canvas.update_hover_at(_w.strategic_map._canvas.world_to_screen(SwampTerrain.world_dam_pos()))
	assert_true("Đập gỗ" in lbl_dam, "AC45.2: Hovering Dam shows label")

	# Dispatching garrison squad to Guard Post works cleanly
	_w.strategic_map._select_squad(sq.id)
	_w.strategic_map._try_select_post_at(Vector3(2.0, 0.0, -50.0))
	assert_eq(_w.strategic_map._pending_mode, "post")
	_w.strategic_map.confirm_pending_order()
	assert_eq(sq.order_type, Squad.OrderType.GUARD_POST)
	assert_eq(sq.post_id, pid)

	_w.strategic_map.close_map()
	assert_almost_eq(Engine.time_scale, 1.0, 0.001)


func test_e2e_swamp_04_unified_expedition_advance_hold_retreat_and_soldiers_lost() -> void:
	var sr := _w._swamp_region
	var sq_exp: Squad = _w.command_center.create_squad_by_counts({1: 2, 2: 1, 3: 0}, _w.army, "Viễn Chinh Đầm Lầy", Squad.Role.EXPEDITION)["squad"]
	assert_not_null(sq_exp)

	_w.general.global_position = SwampTerrain.WORLD_DOCK_POS
	# Expedition units follow General in swamp under unified ADVANCE / HOLD / RETREAT commands
	_w.army_controller.set_command(CombatRules.Command.ADVANCE)
	assert_eq(_w.army_controller.current_command, CombatRules.Command.ADVANCE, "AC44.1: ADVANCE works in swamp")
	_w.army_controller.set_command(CombatRules.Command.HOLD)
	assert_eq(_w.army_controller.current_command, CombatRules.Command.HOLD, "AC44.1: HOLD works in swamp")
	_w.army_controller.set_command(CombatRules.Command.RETREAT)
	assert_eq(_w.army_controller.current_command, CombatRules.Command.RETREAT, "AC44.1: RETREAT works in swamp")

	# Soldiers dying inside swamp increment soldiers_lost for star calculation
	for s in _w._soldier_nodes:
		if s.unit_state.id in sq_exp.member_ids:
			s.global_position = SwampTerrain.WORLD_MOUND_CENTER
			s.unit_state.take_damage(99999)
	_step_swamp_and_world(3, 0.1)
	assert_eq(sr.state.soldiers_lost, 3, "UC46: SwampStageState tracks soldiers_lost inside swamp")


func test_e2e_swamp_05_dam_break_mud_drain_boss_wake_and_carcass_bait() -> void:
	var sr := _w._swamp_region
	_w.general.global_position = SwampTerrain.WORLD_DOCK_POS
	var boss: CrocodileAI = sr._crocs.back()["ai"]
	assert_true(boss.is_boss)
	assert_eq(boss.state, CrocodileAI.State.SLEEPING)

	sr.apply_hit(SwampRegion.DAM_TARGET_ID, SwampStageState.DAM_MAX_HP, SwampTerrain.world_dam_pos(), 0)
	assert_true(sr.state.dam_broken)
	assert_eq(boss.state, CrocodileAI.State.CHASE, "UC46.1: Breaking dam wakes Crocodile King to chase")
	_step_swamp_and_world(20, 0.55)
	assert_true(sr.state.mud_drained, "AC46.1: Mud drains 10s after dam breaks")
	for bub in sr._mud_bubbles:
		assert_false(bub.emitting, "UC47.4: Mud bubbles stop emitting once mud drains")

	_w.general.global_position = SwampTerrain.WORLD_CARCASS_POS + Vector3(0.5, 0.2, 0.0)
	_step_swamp_and_world(8, 0.5)
	assert_true(sr.state.carcass_used, "UC46.2: Carcass stirred after 3s continuous proximity")
	var eating_cnt := 0
	for c in sr._crocs:
		var ai: CrocodileAI = c["ai"]
		if not ai.is_boss and ai.state == CrocodileAI.State.EATING:
			eating_cnt += 1
	assert_gt(eating_cnt, 0, "UC46.2: Nearby idle crocs lured to eat bait")


func test_e2e_swamp_06_victory_escort_stars_cooldown_and_defeat_replay() -> void:
	var sr := _w._swamp_region
	_w.general.global_position = SwampTerrain.WORLD_DOCK_POS

	sr.state.record_hit_direction(0.2)
	sr.state.record_hit_direction(1.25)
	sr.state.blacksmith_hp = 0
	_step_swamp_and_world(2, 0.1)
	assert_eq(sr.state.result, SwampStageState.Result.DEFEAT)
	assert_true(sr._end_panel.visible, "UC46: End modal visible on defeat")
	assert_false(sr._end_replay_btn.disabled, "UC46 Alt 3: Replay immediately enabled on defeat")
	assert_true("50%" in sr._end_body_lbl.text, "UC46 Alt 3: End modal displays head/flank/tail hit ratios")

	sr._end_replay_btn.pressed.emit()
	sr.state.cooldown_remaining_s = 0.0
	assert_eq(sr.state.result, SwampStageState.Result.ONGOING, "Replay resets stage to ONGOING")
	assert_eq(sr.state.blacksmith_hp, 60)
	assert_false(sr._end_panel.visible)

	var iron_before := _w.stockpile.stored("iron_ingot")
	var boss_ai: CrocodileAI = sr._crocs.back()["ai"]
	sr.apply_hit(boss_ai.id, 99999, boss_ai.position - Vector3(0, 0, 1), 0)
	assert_true(sr.state.boss_killed)

	_w.general.global_position = sr.state.blacksmith_pos + Vector3(1.0, 0.2, 0.0)
	_step_swamp_and_world(2, 0.1)
	assert_eq(sr.state.escort_squad_id, 0, "UC46.3: Blacksmith attaches to General within 4m")

	sr.state.blacksmith_pos = SwampTerrain.WORLD_DOCK_POS
	_w.general.global_position = SwampTerrain.WORLD_DOCK_POS
	_step_swamp_and_world(2, 0.1)
	assert_eq(sr.state.result, SwampStageState.Result.VICTORY, "AC46.2: Blacksmith at Dock with General alive wins")
	assert_eq(sr.state.compute_stars(), 3, "UC46.4: 3/3 stars achieved")
	assert_eq(_w.stockpile.stored("iron_ingot"), iron_before + 10, "UC46.4: +10 iron ingot granted")
	assert_gt(sr.state.cooldown_remaining_s, 0.0, "UC46.4: Replay cooldown activated")
	assert_true(sr._end_replay_btn.disabled, "Replay button locked during victory cooldown")

	_step_swamp_and_world(31, 10.0)
	assert_true(sr.state.can_replay(), "Replay unlocks once cooldown reaches 0")
	assert_false(sr._end_replay_btn.disabled)


func test_e2e_swamp_07_audio_state_transitions_and_missing_files_safe() -> void:
	var sr := _w._swamp_region
	_w.general.global_position = SwampTerrain.WORLD_DOCK_POS
	_step_swamp_and_world(2, 0.1)
	assert_eq(sr.audio_state.mode, SwampAudioState.Mode.CALM)

	var croc0: CrocodileAI = sr._crocs[0]["ai"]
	croc0.position = _w.general.global_position + Vector3(0, 0, 5.0)
	_step_swamp_and_world(1, 0.1)
	assert_eq(sr.audio_state.mode, SwampAudioState.Mode.FADE_OUT_FROGS)
	_step_swamp_and_world(1, 0.3)
	assert_eq(sr.audio_state.mode, SwampAudioState.Mode.SILENCE)
	_step_swamp_and_world(1, 1.0)
	assert_eq(sr.audio_state.mode, SwampAudioState.Mode.ALERT)

	croc0.state = CrocodileAI.State.IDLE
	croc0.position = Vector3(165.0, 0.0, 68.0)
	_step_swamp_and_world(1, 4.9)
	assert_eq(sr.audio_state.mode, SwampAudioState.Mode.ALERT, "AC47.3: Still ALERT at 4.9s")
	_step_swamp_and_world(1, 0.2)
	assert_eq(sr.audio_state.mode, SwampAudioState.Mode.CALM, "AC47.3: Returns to CALM at 5.0s")
