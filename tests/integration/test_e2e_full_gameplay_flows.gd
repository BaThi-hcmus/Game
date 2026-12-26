extends GutTest

# ==============================================================================
# Comprehensive End-to-End (E2E) & Boundary Gameplay Integration Suite
# - Exercises the real World._physics_process(delta) loop across hundreds of frames
# - Tests multi-system interactions, UI signal chains, diagonal/water/wall boundaries,
#   mid-battle state mutations, full save/load persistence, and zero SCRIPT ERRORs.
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

	# Immediately restore real save file in case _ready() touched anything
	_restore_real_save()


func after_all() -> void:
	if is_instance_valid(_w):
		_w.free()
	_w = null
	_restore_real_save()


func before_each() -> void:
	_reset_world_clean()


func after_each() -> void:
	_restore_real_save()


func _restore_real_save() -> void:
	if _had_real_save:
		var f := FileAccess.open(_real_save_path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_real_save_backup)
			f.close()
	elif FileAccess.file_exists(_real_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_real_save_path))


func _reset_world_clean() -> void:
	_w._save_path = ""
	_w._save_dirty = false
	_w._edit_mode = false
	_w._territory_mode = false
	_w._placing_type = ""
	_w._placing_rot = 0
	_w._placing_from_inventory = false
	_w._selected_bid = -1
	_w._selected_bids.clear()
	_w._selected_outpost_pid = -1
	_w._moving_bid = -1
	_w._moving_outpost_pid = -1

	if _w.hud != null:
		_w.hud.close_shop()
		_w.hud.close_bag()
		_w.hud.close_feature_menu()
	if _w.tactical_hud != null:
		_w.tactical_hud.close_all_modals()
		_w.tactical_hud.hide_sos_prompt()
	if _w.strategic_map != null:
		_w.strategic_map.close_map()

	# Clear raiders
	for re in _w._raiders.duplicate():
		if is_instance_valid(re):
			re.free()
	_w._raiders.clear()
	_w.raid_director = RaidDirector.new(20261225)
	_w.raid_director.raid_warning.connect(_w._on_raid_warning)
	_w.raid_director.raid_started.connect(_w._on_raid_started)
	_w.raid_director.raid_group_due.connect(_w._on_raid_group_due)
	_w.raid_director.raid_ended.connect(_w._on_raid_ended)

	# Clear buildings > 1
	for bid in _w.construction.buildings.keys().duplicate():
		if int(bid) > 1:
			_w.construction.grid.remove(int(bid))
			_w.construction.buildings.erase(int(bid))
			_w._cleanup_removed_building_visuals(int(bid))
	_w._watchtowers.clear()
	_w.construction.buildings[1]["level"] = 1
	_w.construction.buildings[1]["max_hp"] = 1500
	_w.construction.buildings[1]["hp"] = 1500
	_w.construction.buildings[1]["ruined"] = false

	# Reset territory & inventory
	_w.territory_system = TerritorySystem.new()
	_w.construction.grid.set_owned_plots(_w.territory_system.owned_plots)
	if _w._tgen != null:
		_w._tgen.set_owned_plots(_w.territory_system.owned_plots)
	_w.building_inventory = BuildingInventory.new()

	# Clear workers & civilians
	for wc in _w._woodcutters:
		if is_instance_valid(wc.get("node")):
			(wc["node"] as Node).free()
	_w._woodcutters.clear()
	for mn in _w._miners:
		if is_instance_valid(mn.get("node")):
			(mn["node"] as Node).free()
	_w._miners.clear()
	for bd in _w._builders:
		if is_instance_valid(bd.get("node")):
			(bd["node"] as Node).free()
	_w._builders.clear()
	_w.civilian_shelter = CivilianShelterSystem.new()
	_w.civilian_shelter.alarm_changed.connect(_w._on_shelter_alarm_changed)
	_w.civilian_shelter.worker_killed_permanently.connect(_w._on_civilian_killed_permanently)
	_w.civilian_shelter.worker_wounded.connect(_w._on_civilian_wounded)
	_w.civilian_shelter.worker_recovered.connect(_w._on_civilian_recovered)
	_w.civilian_shelter.shelter_collapsed.connect(_w._on_shelter_collapsed)
	_w.repair_system = RepairSystem.new()

	# Clear outpost guard posts
	for pid in _w.command_center.posts.keys().duplicate():
		_w.command_center.remove_post(int(pid))
	for pn in _w._outpost_post_nodes.values():
		if is_instance_valid(pn):
			pn.free()
	_w._outpost_post_nodes.clear()

	# Reset soldiers cleanly to 6 Infantry + 4 Archers + 2 Cavalry (12 units)
	for s in _w._soldier_nodes:
		if is_instance_valid(s):
			s.free()
	_w._soldier_nodes.clear()
	_w.army = Army.new()
	_w.equipment = Equipment.new()
	_w.expedition = Expedition.new(_w.economy, _w.army)
	_w.expedition.returned.connect(_w._on_returned_to_camp)
	_w.expedition.defeated.connect(_w._on_defeated)
	_w.expedition.victory.connect(_w._on_victory)
	_w.battle_tracker.reset()
	for camp in _w._camps:
		camp.respawn_all()
		camp._set_dormant(false)
	for _i in range(6):
		_w._create_soldier(_w.army.add_unit(CombatRules.UnitType.INFANTRY))
	for _i in range(4):
		_w._create_soldier(_w.army.add_unit(CombatRules.UnitType.ARCHER))
	for _i in range(2):
		_w._create_soldier(_w.army.add_unit(CombatRules.UnitType.CAVALRY))

	_w.command_center = CommandCenter.new()
	_w.alert_system = AlertSystem.new()
	_w.alert_system.alert_created.connect(_w._on_alert_created)
	_w.alert_system.alert_resolved.connect(_w._on_alert_resolved)

	_w.garrison_commander = GarrisonCommander.new()
	_w.garrison_commander.troops_dispatched.connect(_w._on_commander_dispatched)
	_w.garrison_commander.sos_requested.connect(_w._on_commander_sos_requested)
	_w.garrison_commander.commander_downed.connect(_w._on_commander_downed)
	_w.garrison_commander.commander_recovered.connect(_w._on_commander_recovered)
	_w._sync_commander_visuals()

	# Reset Economy & Stockpile generously
	_w.economy.banked = 8000
	_w.economy.pending = 0
	_w._recalc_warehouse_count()
	for rid in Stockpile.IDS:
		_w.stockpile._stored[rid] = 0
		_w.stockpile._pending[rid] = 0
		_w.stockpile.add_stored(rid, 600, true)

	if _w.general != null:
		_w.general.unit_state.restore()
		_w.general.global_position = Vector3(0.0, _w._ground_y(0.0, 6.0) + 0.25, 6.0)
		_w.general.velocity = Vector3.ZERO
	_w.was_in_camp = true
	_w._revive_all_soldiers(true)
	if _w.hud != null:
		_w.hud.refresh_commander_shop_ui(_w.garrison_commander)


func _step_frames(count: int, dt: float = 0.05) -> void:
	for _i in range(count):
		_w._physics_process(dt)


func _upgrade_hall_to_lv3_with_workshops() -> void:
	while _w.construction.town_hall_level() < 3:
		assert_true(_w.construction.upgrade(1, _w.stockpile, _w.economy))
	for pair in [["sawmill", Vector2i(2, 2)], ["stoneworks", Vector2i(6, 2)], ["smelter", Vector2i(2, 10)], ["forge", Vector2i(2, 14)], ["armory", Vector2i(6, 14)]]:
		var bt: String = pair[0]
		var cell: Vector2i = pair[1]
		var bid := _w.construction.start(bt, cell, 0, _w.stockpile, _w.economy)
		assert_gt(bid, 0, "Built %s" % bt)
		var wpos := _w._placement_world_pos(bt, cell, 0)
		_w._spawn_building_visual(bid, bt, wpos, 0, 1)
	_w.construction.update(120.0, _w.stockpile)


# ==============================================================================
# E2E 01: 100% Soldiers in Squads (0 Reserve), All Placed via Strategic Map on
#         Diagonal Boundaries (-50,-50) & (50,-50), THEN Toggle Delegation ON,
#         Scout Runs Back -> Commander Dispatches -> Victory -> Return to Line!
# ==============================================================================
func test_e2e_01_zero_reserve_mapped_squads_then_delegate_and_diagonal_scout_battle() -> void:
	_upgrade_hall_to_lv3_with_workshops()

	# 1. Recruit & upgrade Garrison Commander Lv1 -> Lv3 via actual Shop UI signal!
	for expected_lvl in [1, 2, 3]:
		_w.hud.commander_action_pressed.emit()
		assert_eq(_w.garrison_commander.level, expected_lvl, "Commander upgraded to Lv%d via Shop" % expected_lvl)
	assert_true(_w.hud._gc_recruit_btn.disabled, "Shop recruit button locked once Commander exists")

	# 2. Upgrade Infantry & Archers to Lv2 via Shop signals so Lieutenants can be promoted
	_w._on_upgrade_unit_pressed(CombatRules.UnitType.INFANTRY)
	_w._on_upgrade_unit_pressed(CombatRules.UnitType.ARCHER)
	assert_eq(_w.army.level_of(CombatRules.UnitType.INFANTRY), 2)

	# 3. Register 2 Diagonal Lv3 Guard Posts right on |x| == |z| boundaries: (-50, -50) and (50, -50)
	var pid_nw := _w.command_center.register_post(Vector3(-50, 0, -50), 270, -1, -1, 3)
	var pid_ne := _w.command_center.register_post(Vector3(50, 0, -50), 90, -1, -1, 3)
	assert_gt(pid_nw, 0)
	assert_gt(pid_ne, 0)

	# 4. Pack 100% of all 12 soldiers into 3 Squads via TacticalHUD signals (Reserve MUST hit 0!)
	_w.tactical_hud.create_squad_by_counts_requested.emit({1: 2, 2: 0, 3: 1}, "Trinh Sát Tây Bắc")
	_w.tactical_hud.create_squad_by_counts_requested.emit({1: 2, 2: 0, 3: 1}, "Trinh Sát Đông Bắc")
	_w.tactical_hud.create_squad_by_counts_requested.emit({1: 2, 2: 4, 3: 0}, "Chủ Lực Phòng Tuyến")
	var rc := _w.command_center.reserve_counts_by_type(_w.army)
	assert_eq(int(rc[1]) + int(rc[2]) + int(rc[3]), 0, "E2E-01: Reserve Pool is strictly 0 (100% in squads)")

	var sids := _w.command_center.squads.keys()
	var sq_nw: Squad = _w.command_center.squads[sids[0]]
	var sq_ne: Squad = _w.command_center.squads[sids[1]]
	var sq_main: Squad = _w.command_center.squads[sids[2]]

	# Promote Lieutenant in sq_main via TacticalHUD signal
	_w.tactical_hud.appoint_lieutenant_requested.emit(sq_main.id)
	assert_gt(sq_main.leader_id, 0, "Lieutenant promoted in sq_main")

	# 5. Open StrategicMap & deploy ALL 3 squads via StrategicMap interaction!
	_w._on_open_strategic_map()
	assert_true(_w.strategic_map.visible)

	# Snap sq_nw to (-50, -50) post (click within <=6m)
	_w.strategic_map._select_squad(sq_nw.id)
	_w.strategic_map._update_preview_from_drag(Vector3(-48.5, 0, -49.0), Vector3(-48.5, 0, -49.0))
	assert_eq(_w.strategic_map._pending_mode, "post")
	_w.strategic_map.confirm_pending_order()

	# Snap sq_ne to (50, -50) post
	_w.strategic_map._select_squad(sq_ne.id)
	_w.strategic_map._update_preview_from_drag(Vector3(49.0, 0, -51.0), Vector3(49.0, 0, -51.0))
	_w.strategic_map.confirm_pending_order()

	# Draw 2-row Line Formation for sq_main at South courtyard (-12, 22) -> (12, 22)
	_w.strategic_map._select_squad(sq_main.id)
	_w.strategic_map._update_preview_from_drag(Vector3(-12.0, 0, 22.0), Vector3(12.0, 0, 22.0))
	assert_eq(_w.strategic_map._pending_mode, "line")
	_w.strategic_map.confirm_pending_order()

	# 6. NOW user toggles Delegation ON via StrategicMap signal (AFTER placing all squads!)
	_w.strategic_map.toggle_delegation_requested.emit()
	_w.strategic_map.close_map()
	assert_true(_w.command_center.commander_delegated, "Delegation enabled AFTER squad placement")

	# Position post squads at their posts so they are ready on station
	for s in _w._soldier_nodes:
		if s.unit_state.id in sq_nw.member_ids:
			s.global_position = Vector3(-50.0, _w._ground_y(-50, -50) + 0.3, -50.0)
		elif s.unit_state.id in sq_ne.member_ids:
			s.global_position = Vector3(50.0, _w._ground_y(50, -50) + 0.3, -50.0)

	# 7. Start active raid on diagonal (-53, -76) & (-48, -78) with a real 5-raider pack (including a tanky BRUTE so the 2 post guards don't solo-wipe the wave before the messenger reaches Town Hall!)
	_w.raid_director.state = RaidDirector.State.ACTIVE
	_w.raid_director.planned_groups = [{"index": 0, "direction": 0, "spawned": true}]
	_w._spawn_raider_enemy("BRUTE", Vector3(-53.0, 0, -76.0), 0)
	_w._spawn_raider_enemy("MELEE", Vector3(-48.0, 0, -78.0), 0)
	_w._spawn_raider_enemy("MELEE", Vector3(-51.0, 0, -79.0), 0)
	_w._spawn_raider_enemy("RANGED", Vector3(-49.0, 0, -80.0), 0)

	# Step real 60Hz _physics_process frames (up to 10s = 600 frames so move_and_slide() & timers share the exact 1/60s clock!)
	var main_dispatched := false
	var messenger_seen := false
	for _f in range(600):
		_w._physics_process(1.0 / 60.0)
		if int(_w.command_center.posts[pid_nw].get("messenger_uid", -1)) > 0:
			messenger_seen = true
		for uid in sq_main.member_ids:
			if int(_w.command_center.ensure_unit_task(uid).get("state", 0)) == CommandCenter.AssignState.RESPOND:
				main_dispatched = true
				break
		if main_dispatched:
			break

	assert_true(messenger_seen, "E2E-01: Diagonal Guard Post (-50,-50) dispatched Scout Messenger")
	assert_true(main_dispatched, "E2E-01: Delegated Commander dispatched LINE_FORMATION squad upon scout arrival")

	# 8. Kill remaining raiders -> verify instant raid victory & sq_main returns to its exact LINE_FORMATION!
	for r in _w._raiders.duplicate():
		if is_instance_valid(r) and not r.unit_state.is_down():
			r.take_damage(99999)
	_step_frames(20, 0.05)

	assert_eq(_w.raid_director.state, RaidDirector.State.COOLDOWN, "E2E-01: Raid concluded cleanly")
	assert_eq(_w.alert_system.alerts.size(), 0, "E2E-01: All alerts cleared")
	assert_eq(sq_main.order_type, Squad.OrderType.LINE_FORMATION, "E2E-01: sq_main preserved LINE_FORMATION order")
	for uid in sq_main.member_ids:
		var st_after := int(_w.command_center.ensure_unit_task(uid).get("state", 0))
		assert_true(st_after in [CommandCenter.AssignState.MOVING_TO_POST, CommandCenter.AssignState.GUARD], "E2E-01: Soldier returning/holding pre-raid line slot")


# ==============================================================================
# E2E 02: Manual Command (Delegation OFF), Reserve Emergency Line Draw on Map,
#         2-Row Separation, Recall All to Camp (Expedition Untouched) & Restore!
# ==============================================================================
func test_e2e_02_manual_command_reserve_line_draw_recall_and_restore() -> void:
	_upgrade_hall_to_lv3_with_workshops()
	for _l in range(3):
		_w.garrison_commander.appoint_or_upgrade(3, ["smelter", "forge"], _w.economy, _w.stockpile)
	assert_false(_w.command_center.commander_delegated, "Delegation defaults to OFF")

	# Put 2 Cavalry into an EXPEDITION squad following General far outside city (95, 0, -40)
	var exp_res := _w.command_center.create_squad_by_counts({1: 0, 2: 0, 3: 2}, _w.army, "Kỵ Binh Viễn Chinh", Squad.Role.EXPEDITION)
	assert_true(bool(exp_res["ok"]))
	var sq_exp: Squad = exp_res["squad"]
	_w.general.global_position = Vector3(95.0, _w._ground_y(95, -40) + 0.3, -40.0)
	for s in _w._soldier_nodes:
		if s.unit_state.id in sq_exp.member_ids:
			s.global_position = _w.general.global_position + Vector3(2.0, 0, 2.0)

	# Remaining 10 units (6 Infantry + 4 Archers) are ungrouped in Reserve Pool!
	# Open StrategicMap -> pick RESERVE_CARD_ID -> draw North defensive line on dry plain (-15, -48) -> (15, -48) (north of the z=-30 river!)
	_w._on_open_strategic_map()
	_w.strategic_map._select_squad(StrategicMap.RESERVE_CARD_ID)
	_w.strategic_map._update_preview_from_drag(Vector3(-15.0, 0, -48.0), Vector3(15.0, 0, -48.0))
	var f_orig := _w.strategic_map._pending_facing
	_w.strategic_map.flip_pending_facing()
	assert_almost_eq(_w.strategic_map._pending_facing.dot(-f_orig), 1.0, 0.01, "Flip facing inverts 180 deg")
	_w.strategic_map.flip_pending_facing()
	_w.strategic_map.confirm_pending_order()

	var sq_line: Squad = null
	for sq in _w.command_center.squads.values():
		if sq.id != sq_exp.id:
			sq_line = sq
	assert_not_null(sq_line, "E2E-02: Reserve emergency line deployment created a 10-man squad")
	assert_eq(sq_line.size(), 10)
	assert_eq(sq_line.order_type, Squad.OrderType.LINE_FORMATION)

	# Trigger an alert on East (70, 0, 0) while Delegation is OFF -> Commander Lv3 MUST NOT pull sq_line away!
	_w.alert_system.report_threat(Vector3(70, 0, 0), 6, 40.0, 20.0)
	_step_frames(60, 0.05) # 3.0s
	for uid in sq_line.member_ids:
		assert_ne(int(_w.command_center.ensure_unit_task(uid)["state"]), CommandCenter.AssignState.RESPOND, "E2E-02: Commander does NOT touch manual line when Delegation is OFF")

	# Click "🏰 Triệu hồi vào Thành" -> sq_line returns to IN_CAMP, sq_exp stays EXPEDITION at ~95m!
	_w.strategic_map.recall_all_to_camp_requested.emit()
	assert_eq(sq_line.order_type, Squad.OrderType.IN_CAMP, "E2E-02: Garrison line squad recalled to IN_CAMP")
	assert_eq(sq_exp.role, Squad.Role.EXPEDITION, "E2E-02: Expedition squad untouched by Recall Garrison")
	for uid_e in sq_exp.member_ids:
		assert_eq(int(_w.command_center.ensure_unit_task(uid_e)["pool"]), CommandCenter.Pool.EXPEDITION)

	# Click "↩️ Trở về vị trí cũ" -> sq_line restores exact (-15,-48)->(15,-48) 2-row line!
	_w.strategic_map.restore_previous_deployments_requested.emit()
	assert_eq(sq_line.order_type, Squad.OrderType.LINE_FORMATION, "E2E-02: Restored exact LINE_FORMATION")
	for uid in sq_line.member_ids:
		var u := _find_unit(uid)
		var sp: Vector3 = sq_line.slot_map[uid]
		if u.type == CombatRules.UnitType.ARCHER:
			assert_almost_eq(sp.z, -45.0, 2.0, "E2E-02: Restored Archer row 3m behind line")
		else:
			assert_almost_eq(sp.z, -48.0, 2.0, "E2E-02: Restored Infantry front row on line")


# ==============================================================================
# E2E 03: Mid-Raid Delegation Toggle + Opposite 175m Multi-Front Continuous Pivot
# ==============================================================================
func test_e2e_03_mid_raid_delegation_flip_and_opposite_175m_multifront_pivot() -> void:
	_upgrade_hall_to_lv3_with_workshops()
	for _l in range(3):
		_w.garrison_commander.appoint_or_upgrade(3, ["smelter", "forge"], _w.economy, _w.stockpile)

	_w.command_center.auto_group_reserve_into_squads(_w.army)
	assert_false(_w.command_center.commander_delegated)

	# Spawn active 2-front raid: North pack at (0, 0, -48) and far South pack at (0, 0, +124) (172m apart!)
	_w.raid_director.state = RaidDirector.State.ACTIVE
	_w.raid_director.planned_groups = [
		{"index": 0, "direction": 0, "spawned": true},
		{"index": 1, "direction": 2, "spawned": true},
	]
	var north_raiders: Array[Enemy] = []
	for ni in range(4):
		_w._spawn_raider_enemy("MELEE", Vector3(float(ni) * 1.5, 0, -48.0), 0)
		north_raiders.append(_w._raiders.back())
	var south_ids: Array[int] = []
	for si in range(5):
		_w._spawn_raider_enemy("MELEE", Vector3(float(si) * 1.5, 0, 124.0), 1)
		south_ids.append((_w._raiders.back() as Enemy).unit_state.id)
	_w.alert_system.report_threat(Vector3(0, 0, -48), 4, 48.0, 20.0)

	# 1. Step 1.5s with Delegation OFF -> nobody auto-responds
	_step_frames(90, 1.0 / 60.0)
	for u in _w.army.get_units():
		assert_ne(int(_w.command_center.ensure_unit_task(u.id)["state"]), CommandCenter.AssignState.RESPOND)

	# 2. Toggle Delegation ON mid-raid! Step 3.2s (past Lv3 2.5s initial reaction_delay) -> troops dispatch North!
	_w._on_toggle_commander_delegation()
	_step_frames(200, 1.0 / 60.0)
	var responding_north := 0
	for s in _w._soldier_nodes:
		if int(_w.command_center.ensure_unit_task(s.unit_state.id)["state"]) == CommandCenter.AssignState.RESPOND:
			responding_north += 1
			var idx := responding_north
			s.global_position = Vector3(float((idx % 4) - 1.5) * 1.8, _w._ground_y(0, -47) + 0.3, -47.0 - float(idx / 4) * 1.6)
	assert_gt(responding_north, 0, "E2E-03: Troops dispatched after mid-raid delegation toggle")

	# 3. Wipe out North pack -> step 150 frames at 1/60s (2.5s true physics time) -> soldiers MUST immediately march South (+Z)!
	var z_before := {}
	for s in _w._soldier_nodes:
		z_before[s.unit_state.id] = s.global_position.z
	for nr in north_raiders:
		if is_instance_valid(nr) and not nr.unit_state.is_down():
			nr.take_damage(99999)
	_step_frames(150, 1.0 / 60.0)

	var marched_south := 0
	for s in _w._soldier_nodes:
		var dz := s.global_position.z - float(z_before[s.unit_state.id])
		if dz > 6.5 and (s.current_target_id in south_ids):
			marched_south += 1
	assert_gte(marched_south, 2, "E2E-03: Soldiers immediately pivoted 172m across map toward South raiders without stalling")


# ==============================================================================
# E2E 04: Extreme Geometry Stress — Lines Across Water, Lv3 Stone Walls,
#         Map Corners, Micro-Length (0.01m) & Ultra-Wide (190m) Formations
# ==============================================================================
func test_e2e_04_extreme_geometry_water_walls_corners_and_spacing_bounds() -> void:
	_upgrade_hall_to_lv3_with_workshops()
	var sq_res := _w.command_center.create_squad_by_counts({1: 4, 2: 3, 3: 1}, _w.army, "Đội Địa Hình")
	var sq: Squad = sq_res["squad"]

	# 1. Build a solid wall_stone Lv3 line across cells (3..12, 4)
	for cx in range(3, 13):
		var wid := _w.construction.start("wall_stone", Vector2i(cx, 4), 0, _w.stockpile, _w.economy)
		if wid > 0:
			_w.construction.upgrade(wid, _w.stockpile, _w.economy)
			var wpos := _w._placement_world_pos("wall_stone", Vector2i(cx, 4), 0)
			_w._spawn_building_visual(wid, "wall_stone", wpos, 0, 3)
	_w.construction.update(30.0, _w.stockpile)
	var wall_world_z := BaseGrid.cell_to_world(Vector2i(5, 4)).z

	# Draw line directly ON TOP of that impassable stone wall!
	assert_true(_w.command_center.assign_squad_line(
		sq.id,
		Vector3(-12.0, 0, wall_world_z),
		Vector3(6.0, 0, wall_world_z),
		Vector3(0, 0, -1),
		_w.army,
		_w._clamp_slot_to_valid_ground,
		true
	))
	for uid in sq.member_ids:
		var p: Vector3 = sq.slot_map[uid]
		assert_false(is_nan(p.x) or is_nan(p.y) or is_nan(p.z), "No NaN coordinates")
		var c := BaseGrid.world_to_cell(p)
		if _w.construction.grid._cells.has(c):
			assert_true(_w.construction.grid.is_passable(c), "E2E-04: Soldier slot pushed out of impassable stone wall")

	# 2. Find actual WATER tile on terrain (if present) and draw a line straight across it!
	var water_pt := Vector3.ZERO
	var found_water := false
	for wx in range(-170, 171, 6):
		for wz in range(-170, 141, 6):
			if _w._tgen.surface_at(float(wx), float(wz)) == TerrainGen.Surface.WATER:
				water_pt = Vector3(float(wx), 0.0, float(wz))
				found_water = true
				break
		if found_water:
			break
	if found_water:
		_w.command_center.assign_squad_line(
			sq.id,
			water_pt - Vector3(12, 0, 0),
			water_pt + Vector3(12, 0, 0),
			Vector3(0, 0, -1),
			_w.army,
			_w._clamp_slot_to_valid_ground,
			true
		)
		for uid in sq.member_ids:
			var pw: Vector3 = sq.slot_map[uid]
			assert_ne(_w._tgen.surface_at(pw.x, pw.z), TerrainGen.Surface.WATER, "E2E-04: Slot clamped off WATER onto dry land")

	# 3. Ultra-wide 190m line for 5 front-row melee units -> spacing MUST clamp <= 4.6m (total width <= ~20m, not 190m!)
	_w.command_center.assign_squad_line(
		sq.id,
		Vector3(-95.0, 0, 40.0),
		Vector3(95.0, 0, 40.0),
		Vector3(0, 0, 1),
		_w.army,
		Callable(),
		true
	)
	var min_x := INF
	var max_x := -INF
	for uid in sq.member_ids:
		var u := _find_unit(uid)
		if u.type != CombatRules.UnitType.ARCHER:
			min_x = minf(min_x, sq.slot_map[uid].x)
			max_x = maxf(max_x, sq.slot_map[uid].x)
	assert_lte(max_x - min_x, 4.55 * 4.0 + 0.2, "E2E-04: Ultra-wide line clamps melee spacing <= 4.5m so line has no huge gaps")

	# 4. Extreme map border & micro-length line -> step _physics_process with zero crashes
	_w.command_center.assign_squad_line(sq.id, Vector3(-202, 0, -222), Vector3(-201.99, 0, -221.99), Vector3(0, 0, 0), _w.army, _w._clamp_slot_to_valid_ground, true)
	_step_frames(15, 0.05)


# ==============================================================================
# E2E 05: Mid-Battle Mutation Torture — Messenger Killed Mid-Run (Relay Retry),
#         Edit Squad Counts Under Fire, Disband Expedition & Post Squads Cleanly
# ==============================================================================
func test_e2e_05_messenger_killed_mid_run_relay_edit_and_disband_cleanup() -> void:
	var pid := _w.command_center.register_post(Vector3(0, 0, -68), 0, -1, -1, 2)
	var sq_res := _w.command_center.create_squad_by_counts({1: 3, 2: 1, 3: 1}, _w.army, "Đội Tiền Tiêu")
	var sq: Squad = sq_res["squad"]
	_w.command_center.assign_squad_to_post(sq.id, pid)
	for s in _w._soldier_nodes:
		if s.unit_state.id in sq.member_ids:
			s.global_position = Vector3(0, _w._ground_y(0, -68) + 0.3, -68.0)

	_w.raid_director.state = RaidDirector.State.ACTIVE
	_w.raid_director.planned_groups = [{"index": 0, "direction": 0, "spawned": true}]
	_w._spawn_raider_enemy("BRUTE", Vector3(0, 0, -94), 0)
	_w._spawn_raider_enemy("BRUTE", Vector3(3, 0, -95), 0)

	_step_frames(4, 0.05)
	var first_muid := int(_w.command_center.posts[pid]["messenger_uid"])
	assert_gt(first_muid, 0, "First messenger (Cavalry) started running")

	# 1. Kill the Messenger mid-sprint at z=-40!
	var first_ms: Soldier = _find_soldier_node(first_muid)
	first_ms.global_position = Vector3(0, 1.0, -40.0)
	first_ms.unit_state.take_damage(99999)
	first_ms.visible = false

	# Step 3.5s -> pending_retry_timer (3.0s) expires and a surviving squadmate becomes the new messenger!
	_step_frames(75, 0.05)
	var second_muid := int(_w.command_center.posts[pid]["messenger_uid"])
	assert_gt(second_muid, 0, "E2E-05: Surviving squadmate automatically picked up the messenger relay after 3s")
	assert_ne(second_muid, first_muid)
	var badge_dead := first_ms.get_node_or_null("ScoutBadge") as Label3D
	assert_true(badge_dead == null or not badge_dead.visible, "Dead messenger's ScoutBadge hidden")

	# 2. Edit squad counts mid-battle (reinforce +2 Infantry from Reserve) -> post_id preserved!
	_w.tactical_hud.edit_squad_counts_requested.emit(sq.id, {1: 5, 2: 1, 3: 1}, "Đội Tiền Tiêu Cường Hóa")
	assert_eq(sq.size(), 7, "E2E-05: Reinforced squad to 7 mid-battle")
	assert_eq(sq.post_id, pid, "E2E-05: Post assignment preserved during reinforcement")

	# 3. Disband squad WHILE second messenger is mid-run -> post messenger_uid & ScoutBadge MUST clear!
	_w.tactical_hud.disband_squad_requested.emit(sq.id)
	assert_false(_w.command_center.squads.has(sq.id))
	assert_eq(int(_w.command_center.posts[pid]["messenger_uid"]), -1, "E2E-05: Post messenger_uid cleared when squad disbanded")
	var second_ms := _find_soldier_node(second_muid)
	var badge2 := second_ms.get_node_or_null("ScoutBadge") as Label3D
	assert_true(badge2 == null or not badge2.visible, "E2E-05: Disbanded messenger's ScoutBadge cleared")

	# 4. Create an EXPEDITION squad and disband it -> expedition_ids MUST be completely empty!
	var exp_sq: Squad = _w.command_center.create_squad_by_counts({1: 2, 2: 1, 3: 0}, _w.army, "Đội Viễn Chinh Tạm", Squad.Role.EXPEDITION)["squad"]
	assert_eq(_w.command_center.expedition_ids.size(), 3)
	_w.tactical_hud.disband_squad_requested.emit(exp_sq.id)
	assert_eq(_w.command_center.expedition_ids.size(), 0, "E2E-05: Disbanding Expedition squad cleans expedition_ids completely")


# ==============================================================================
# E2E 06: Expedition Out-of-City Isolation, Wild Camp Dormant LOD & Camp Revival
# ==============================================================================
func test_e2e_06_expedition_isolation_wild_camp_lod_and_camp_return_revival() -> void:
	var sq_exp: Squad = _w.command_center.create_squad_by_counts({1: 3, 2: 2, 3: 1}, _w.army, "Đội Chinh Phạt", Squad.Role.EXPEDITION)["squad"]
	var sq_home: Squad = _w.command_center.create_squad_by_counts({1: 3, 2: 2, 3: 0}, _w.army, "Đội Giữ Nhà", Squad.Role.GARRISON)["squad"]

	# General stands in camp -> remote camps (>52m) enter dormant LOD after stepping
	_step_frames(15, 0.05)
	var camp1: EnemyCamp = _w._camps[0] # at (-18, -96) ~97m from (0, 6)
	assert_true(camp1.is_dormant, "E2E-06: Far wild camp is dormant when General & soldiers are >52m away")

	# Move General + Expedition squad near Camp 1 (-18, -72) (~74m from camp, <=25m from Camp 1!)
	_w.general.global_position = Vector3(-18.0, _w._ground_y(-18, -72) + 0.3, -72.0)
	for s in _w._soldier_nodes:
		if s.unit_state.id in sq_exp.member_ids:
			s.global_position = _w.general.global_position + Vector3(1.5, 0, 1.5)
	_step_frames(12, 0.05)
	assert_false(camp1.is_dormant, "E2E-06: Wild camp wakes immediately when Expedition approaches <=52m")

	# Cannot pull sq_home into EXPEDITION while General is 74m (>45m) away!
	_w.tactical_hud.set_squad_role_requested.emit(sq_home.id, Squad.Role.EXPEDITION)
	assert_eq(sq_home.role, Squad.Role.GARRISON, "E2E-06: Blocked GARRISON -> EXPEDITION when General is >45m away")

	# Simulate casualties + unbanked loot on Expedition, then walk General home into Stronghold!
	_w.economy.add_pending(250)
	_w.stockpile.add_pending("wood", 40)
	var gold_before := _w.economy.banked
	var fallen_uid := sq_exp.member_ids[0]
	var fallen_node := _find_soldier_node(fallen_uid)
	fallen_node.unit_state.take_damage(99999)
	fallen_node.visible = false

	_w.general.global_position = Vector3(0.0, _w._ground_y(0, 5) + 0.3, 5.0)
	for s in _w._soldier_nodes:
		if s.unit_state.id in sq_exp.member_ids and not s.unit_state.is_down():
			s.global_position = Vector3(2.0, _w._ground_y(2, 6) + 0.3, 6.0)
	_step_frames(80, 0.05) # 4.0s (> BattleTracker 3.0s calm-down after sprinting into city!)

	assert_eq(_w.economy.banked, gold_before + 250, "E2E-06: Pending expedition gold banked on return to camp (even after 3s battle calm-down!)")
	assert_eq(_w.economy.pending, 0)
	assert_false(fallen_node.unit_state.is_down(), "E2E-06: Fallen expedition soldier revived on return to camp")
	assert_true(fallen_node.visible, "E2E-06: Revived soldier is visible")


# ==============================================================================
# E2E 07: Territory Purchase, Rotated Drag-Walls, Batch Multi-Select Upgrade to
#         Wall Lv3, Store to Personal Bag, Free Re-place & Guard Post Deletion
# ==============================================================================
func test_e2e_07_territory_drag_walls_batch_lv3_inventory_and_post_delete() -> void:
	_upgrade_hall_to_lv3_with_workshops()

	# 1. Purchase a valid adjacent territory plot -> flattens terrain & marks StrategicMap dirty
	var valid_plots := _w.territory_system.list_purchasable_plots(_w._tgen, _w._wcfg)
	var chosen_plot := Vector2i(2, 0)
	for vp in valid_plots:
		if _w.territory_system.is_adjacent_to_owned(vp):
			chosen_plot = vp
			break
	var buy_res := _w.territory_system.purchase_plot(chosen_plot, _w.economy, _w.stockpile, _w._tgen, _w._wcfg)
	assert_true(bool(buy_res["ok"]), "E2E-07: Purchased adjacent territory plot %s" % str(chosen_plot))
	_w.construction.grid.set_owned_plots(_w.territory_system.owned_plots)
	_w._tgen.set_owned_plots(_w.territory_system.owned_plots)
	_w.strategic_map.mark_terrain_dirty()
	_w.strategic_map.bake_terrain_texture(_w._tgen, _w.territory_system)
	assert_false(_w.strategic_map._baked_dirty, "E2E-07: StrategicMap rebaked expanded territory cleanly")

	# 2. Drag-place 4 rotated wood walls (rot = 90) along cells (4, 17)..(7, 17)
	_w._on_select_building("wall_wood")
	_w._placing_rot = 90
	_w._confirm_drag_walls(Vector2i(4, 17), Vector2i(7, 17))
	_w.construction.update(20.0, _w.stockpile)
	var wall_ids := _w.construction.ids_matching_type_and_level("wall_wood", 1, true)
	assert_eq(wall_ids.size(), 4, "E2E-07: Drag-placed 4 wood walls")
	for wid in wall_ids:
		assert_eq(int(_w.construction.buildings[wid]["rot"]), 90, "E2E-07: Dragged walls preserved user's 90-deg rotation")

	# 3. Enter Edit Mode -> select 1 wall -> Select All Same Type -> Batch Rotate -> Batch Upgrade to Stone Lv1 -> Stone Lv3!
	_w._on_toggle_edit_mode()
	_w._set_selected_bids([wall_ids[0]])
	_w._on_edit_select_all_same()
	assert_eq(_w._selected_bids.size(), 4, "Selected all 4 wood walls")
	_w._on_edit_rotate()
	for wid in wall_ids:
		assert_eq(int(_w.construction.buildings[wid]["rot"]), 180, "E2E-07: Batch rotate rotated all 4 walls +90 deg (90 -> 180)")

	_w._on_edit_upgrade() # wall_wood -> wall_stone Lv1
	for wid in wall_ids:
		assert_eq(str(_w.construction.buildings[wid]["type"]), "wall_stone")
	_w._on_edit_upgrade() # wall_stone Lv1 -> wall_stone Lv3 (Great Wall walkway!)
	for wid in wall_ids:
		assert_eq(int(_w.construction.buildings[wid]["level"]), 3)
		assert_eq(int(_w.construction.buildings[wid]["max_hp"]), 2000)

	# 4. Batch Store all 4 Lv3 stone walls into Personal Bag -> place 1 back for FREE!
	var stone_before := _w.stockpile.stored("stone_block")
	_w._on_edit_store_to_inventory()
	assert_eq(_w.building_inventory.count_of("wall_stone", 3), 4, "E2E-07: All 4 Lv3 walls stored in bag")
	_w._on_place_from_inventory("wall_stone", 3)
	assert_true(_w._placing_from_inventory)
	_w._cancel_place_building()
	assert_eq(_w.stockpile.stored("stone_block"), stone_before, "No extra stone spent")

	# 5. Assign a squad to an outpost Guard Post, then DELETE the Guard Post -> 50% refund + squad order_type == IN_CAMP!
	var pid := _w.command_center.register_post(Vector3(0, 0, -60), 0, -1, -1, 1)
	var sq: Squad = _w.command_center.create_squad_by_counts({1: 3, 2: 0, 3: 0}, _w.army, "Đội Trạm Xóa")["squad"]
	_w.command_center.assign_squad_to_post(sq.id, pid)
	var wood_pre_del := _w.stockpile.stored("wood")
	_w._on_delete_guard_post_by_pid(pid)
	assert_false(_w.command_center.posts.has(pid), "Guard Post deleted")
	assert_gt(_w.stockpile.stored("wood"), wood_pre_del, "50% wood refunded on Guard Post deletion")
	assert_eq(sq.post_id, -1, "Squad detached from deleted post")
	assert_eq(sq.order_type, Squad.OrderType.IN_CAMP, "E2E-07: Squad order_type cleanly reset to IN_CAMP when post deleted")
	_step_frames(10, 0.05)


# ==============================================================================
# E2E 08: Civilian Shelter Evacuation (With Overflow), Wall Ruining, Victory
#         Audio/Minimap Reset & Builder Hut Auto-Repair Restoration
# ==============================================================================
func test_e2e_08_civilian_evacuation_wall_ruin_victory_and_builder_auto_repair() -> void:
	_upgrade_hall_to_lv3_with_workshops()

	# Build Shelter Lv1 (capacity 12), Builder Hut Lv1, and a Wood Wall
	var sh_id := _w.construction.start("shelter", Vector2i(11, 2), 0, _w.stockpile, _w.economy)
	_w._spawn_building_visual(sh_id, "shelter", _w._placement_world_pos("shelter", Vector2i(11, 2), 0), 0, 1)
	var bh_id := _w.construction.start("builder_hut", Vector2i(11, 14), 0, _w.stockpile, _w.economy)
	_w._spawn_building_visual(bh_id, "builder_hut", _w._placement_world_pos("builder_hut", Vector2i(11, 14), 0), 0, 1)
	var wall_cell := Vector2i(9, 6)
	var wid := _w.construction.start("wall_wood", wall_cell, 0, _w.stockpile, _w.economy)
	_w._spawn_building_visual(wid, "wall_wood", _w._placement_world_pos("wall_wood", wall_cell, 0), 0, 1)
	_w.construction.update(60.0, _w.stockpile)

	# Hire 4 woodcutters, 4 miners, 3 builders (+ workshop workers -> >12 civilians total!)
	for _i in range(4):
		_w._on_buy_woodcutter()
		_w._on_buy_miner()
	for _i in range(3):
		_w._on_buy_builder()
	assert_eq(_w._builders.size(), 3)

	# 1. Trigger raid warning -> skip to ACTIVE -> step until civilians evacuate into Shelter!
	_w._on_trigger_test_raid()
	_w._on_skip_raid_warning()
	_step_frames(90, 0.05) # 4.5s for workers inside city to sprint into Shelter
	assert_true(_w.civilian_shelter.evacuation_active, "E2E-08: Evacuation active during raid")
	var sh_stats := _w.civilian_shelter.summary_stats()
	assert_gt(int(sh_stats["sheltered"]), 0, "Civilians entered Shelter")
	assert_lte(int(sh_stats["sheltered"]), 12, "Shelter Lv1 respects capacity 12")
	assert_ne(_w.sfx._bgm_state, SoundFX.BgmState.PEACE, "BGM never PEACE during active raid")

	# 2. Raiders ruin the wood wall & damage Town Hall (-400 HP)
	_w._on_raider_attacked_building(wid, 9999)
	_w._on_raider_attacked_building(1, 400)
	assert_true(bool(_w.construction.buildings[wid]["ruined"]), "Wood wall ruined at 0 HP")
	assert_true(_w.construction.grid.is_passable(wall_cell), "Ruined wall becomes passable")
	var th_damaged_hp := int(_w.construction.buildings[1]["hp"])

	# 3. Defeat all raiders (and mark planned groups spawned) -> instant victory!
	for g in _w.raid_director.planned_groups:
		g["spawned"] = true
	for r in _w._raiders.duplicate():
		if is_instance_valid(r) and not r.unit_state.is_down():
			r.take_damage(99999)

	assert_eq(_w.raid_director.state, RaidDirector.State.COOLDOWN, "Instant victory on last raider death")
	assert_false(_w.civilian_shelter.evacuation_active, "E2E-08: Civilians immediately released from Shelter on victory")
	assert_eq(_w.sfx._bgm_state, SoundFX.BgmState.PEACE, "BGM restored to PEACE")
	if _w.tactical_hud != null and _w.tactical_hud._minimap != null:
		assert_eq(_w.tactical_hud._minimap.raider_points.size(), 0, "Minimap red dots cleared instantly")

	# 4. Step peace-time physics (~22s) -> 3 Builders walk out and auto-repair Town Hall & rebuild the ruined wall!
	_step_frames(440, 0.05)
	assert_gt(int(_w.construction.buildings[1]["hp"]), th_damaged_hp, "E2E-08: Builders repaired Town Hall")
	assert_false(bool(_w.construction.buildings[wid]["ruined"]), "E2E-08: Builders rebuilt ruined wall back to intact")
	assert_false(_w.construction.grid.is_passable(wall_cell), "Rebuilt wall blocks movement again")


# ==============================================================================
# E2E 09: Town Hall Defeat Path — 20% Resource Penalty, 25% HP Recovery,
#         Commander & Army Full Revival, Mercy Adaptation (Never Soft-Locked!)
# ==============================================================================
func test_e2e_09_town_hall_defeat_recovery_penalty_and_mercy_scaling() -> void:
	_upgrade_hall_to_lv3_with_workshops()
	_w.garrison_commander.appoint_or_upgrade(3, [], _w.economy, _w.stockpile)
	_w.garrison_commander.take_damage(99999)
	assert_eq(_w.garrison_commander.state, GarrisonCommander.State.DOWN)

	_w.stockpile._stored["wood"] = 500
	var adapt_before := _w.raid_director.adapt_mul

	_w._on_trigger_test_raid()
	_w._on_skip_raid_warning()
	_w._soldier_nodes[0].unit_state.take_damage(99999)
	_w._soldier_nodes[0].visible = false

	# Destroy Town Hall -> triggers defeat flow!
	_w._on_raider_attacked_building(1, 999999)
	_step_frames(4, 0.05)

	assert_eq(_w.raid_director.state, RaidDirector.State.COOLDOWN, "E2E-09: Raid ended on Town Hall collapse")
	assert_eq(_w._living_raider_count(), 0, "All raiders cleared after defeat")
	assert_false(bool(_w.construction.buildings[1]["ruined"]), "E2E-09: Town Hall recovered (not left ruined)")
	assert_gt(int(_w.construction.buildings[1]["hp"]), 0, "Town Hall restored to 25% HP")
	assert_eq(_w.stockpile.stored("wood"), 400, "E2E-09: 20% stockpile penalty applied (500 -> 400)")
	assert_eq(_w.garrison_commander.state, GarrisonCommander.State.STANDBY, "Downed Commander recovered after battle")
	assert_false(_w._soldier_nodes[0].unit_state.is_down(), "Downed soldiers revived after defeat")
	assert_lt(_w.raid_director.adapt_mul, adapt_before, "E2E-09: Mercy scaling lowers next raid difficulty")


# ==============================================================================
# E2E 10: Full Disk Save & Load Roundtrip With Complex M39 State
# ==============================================================================
func test_e2e_10_full_disk_save_and_load_roundtrip_all_systems() -> void:
	var temp_save := "user://test_e2e_full_roundtrip_temp.json"
	if FileAccess.file_exists(temp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_save))

	_upgrade_hall_to_lv3_with_workshops()
	var valid_plots_10 := _w.territory_system.list_purchasable_plots(_w._tgen, _w._wcfg)
	var save_plot := valid_plots_10[0] if not valid_plots_10.is_empty() else Vector2i(0, 2)
	_w.territory_system.purchase_plot(save_plot, _w.economy, _w.stockpile, _w._tgen, _w._wcfg)
	_w.building_inventory.store_building("watchtower", 3)
	_w.building_inventory.store_building("watchtower", 3)
	for _l in range(3):
		_w.garrison_commander.appoint_or_upgrade(3, ["smelter", "forge"], _w.economy, _w.stockpile)
	_w._on_upgrade_unit_pressed(CombatRules.UnitType.INFANTRY)

	var pid := _w.command_center.register_post(Vector3(-45, 0, -45), 180, -1, -1, 3)
	var sq1: Squad = _w.command_center.create_squad_by_counts({1: 2, 2: 1, 3: 0}, _w.army, "Đội Trạm 1")["squad"]
	var sq2: Squad = _w.command_center.create_squad_by_counts({1: 2, 2: 2, 3: 0}, _w.army, "Đội Phòng Tuyến")["squad"]
	var sq3: Squad = _w.command_center.create_squad_by_counts({1: 0, 2: 0, 3: 2}, _w.army, "Đội Kỵ Viễn Chinh", Squad.Role.EXPEDITION)["squad"]
	# Remaining 3 units stay in Reserve Pool!

	_w.tactical_hud.appoint_lieutenant_requested.emit(sq2.id)
	_w.command_center.assign_squad_to_post(sq1.id, pid)
	_w.command_center.assign_squad_line(sq2.id, Vector3(-18, 0, -34), Vector3(18, 0, -34), Vector3(0, 0, -1), _w.army, _w._clamp_slot_to_valid_ground, false)
	_w.command_center.commander_delegated = true

	# Flush to disk!
	_w._save_path = temp_save
	assert_true(_w.flush_auto_save_now(), "E2E-10: Flushed full save to disk")
	_w._save_path = ""

	# Wipe world completely clean, then load temp_save back via _on_authenticated!
	_reset_world_clean()
	_w._on_authenticated("e2e_tester", temp_save)
	_w._save_path = ""
	_step_frames(20, 0.05)

	assert_eq(_w.construction.town_hall_level(), 3, "Town Hall Lv3 restored")
	assert_true(_w.territory_system.is_plot_owned(save_plot), "Expanded territory plot restored")
	assert_eq(_w.building_inventory.count_of("watchtower", 3), 2, "Personal Bag items restored")
	assert_eq(_w.garrison_commander.level, 3, "Garrison Commander Lv3 restored")
	assert_true(_w.command_center.commander_delegated, "commander_delegated == true restored")
	assert_eq(_w.command_center.post_level(pid), 3, "Outpost Guard Post Lv3 restored")
	assert_eq(_w.command_center.squads.size(), 3, "All 3 squads restored (3 reserve units kept ungrouped)")

	var l_sq1: Squad = _w.command_center.squads[sq1.id]
	var l_sq2: Squad = _w.command_center.squads[sq2.id]
	var l_sq3: Squad = _w.command_center.squads[sq3.id]
	assert_eq(l_sq1.order_type, Squad.OrderType.GUARD_POST)
	assert_eq(l_sq2.order_type, Squad.OrderType.LINE_FORMATION)
	assert_gt(l_sq2.leader_id, 0, "Lieutenant restored on sq2")
	assert_eq(l_sq2.slot_map.size(), 4, "Line formation slot_map recomputed on load")
	assert_eq(l_sq3.role, Squad.Role.EXPEDITION)

	var rc := _w.command_center.reserve_counts_by_type(_w.army)
	assert_eq(int(rc[1]) + int(rc[2]) + int(rc[3]), 3, "3 ungrouped Reserve soldiers preserved on load")

	if FileAccess.file_exists(temp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_save))


func _find_unit(uid: int) -> UnitState:
	for u in _w.army.get_units():
		if u.id == uid:
			return u
	return null


func _find_soldier_node(uid: int) -> Soldier:
	for s in _w._soldier_nodes:
		if s.unit_state.id == uid:
			return s
	return null
