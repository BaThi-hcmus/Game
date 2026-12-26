extends GutTest

var _real_save_path: String = ""
var _had_real_save: bool = false
var _real_save_backup: PackedByteArray = PackedByteArray()


func before_each() -> void:
	_real_save_path = AccountManager.save_path_for("thi")
	_had_real_save = FileAccess.file_exists(_real_save_path)
	if _had_real_save:
		_real_save_backup = FileAccess.get_file_as_bytes(_real_save_path)


func after_each() -> void:
	if _had_real_save:
		var f := FileAccess.open(_real_save_path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_real_save_backup)
			f.close()
	elif FileAccess.file_exists(_real_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_real_save_path))


func _spawn_clean_world() -> World:
	var w := load("res://scenes/map/world.tscn").instantiate() as World
	add_child_autofree(w)
	w._save_path = ""
	for bid in w.construction.buildings.keys().duplicate():
		if int(bid) > 1:
			w.construction.grid.remove(int(bid))
			w.construction.buildings.erase(int(bid))
			w._cleanup_removed_building_visuals(int(bid))
	for pid in w.command_center.posts.keys().duplicate():
		w.command_center.remove_post(int(pid))
	for pn in w._outpost_post_nodes.values():
		if is_instance_valid(pn):
			pn.queue_free()
	w._outpost_post_nodes.clear()
	w.command_center.squads.clear()
	w.command_center.expedition_ids.clear()
	w.command_center.unit_tasks.clear()
	w.command_center.lieutenants.clear()
	w.command_center.commander_delegated = false
	w.garrison_commander.level = 0
	w.garrison_commander.state = GarrisonCommander.State.UNAPPOINTED
	w.alert_system.alerts.clear()
	w.territory_system = TerritorySystem.new()
	w.construction.grid.set_owned_plots(w.territory_system.owned_plots)
	return w


func test_ac100_commander_shop_recruit_lock_and_upgrade_tab() -> void:
	var w := _spawn_clean_world()
	w.economy.banked = 5000
	for rid in Stockpile.IDS:
		w.stockpile.add_stored(rid, 500, true)
	while w.construction.town_hall_level() < 3:
		w.construction.upgrade(1, w.stockpile, w.economy)
	w.construction.start("smelter", Vector2i(2, 10), 0, w.stockpile, w.economy)
	w.construction.start("forge", Vector2i(2, 13), 0, w.stockpile, w.economy)
	w.construction.update(60.0, w.stockpile)

	w.hud.refresh_commander_shop_ui(w.garrison_commander)
	assert_false(w.hud._gc_recruit_btn.disabled, "AC100: Recruit Commander button enabled before recruiting")
	assert_true(w.hud._gc_upgrade_btn.disabled, "AC100: Upgrade Commander button disabled before recruiting")

	# Recruit Lv1 via Shop signal
	w.hud.commander_action_pressed.emit()
	assert_eq(w.garrison_commander.level, 1, "AC100: Commander recruited to Lv1")
	assert_true(w.hud._gc_recruit_btn.disabled, "AC100: Recruit button locked after recruiting 1 Commander")
	assert_false(w.hud._gc_upgrade_btn.disabled, "AC100: Upgrade button enabled in Forging & Army tab")

	# Upgrade Lv1 -> Lv2 -> Lv3 via Shop signal
	w.hud.commander_action_pressed.emit()
	assert_eq(w.garrison_commander.level, 2, "AC100: Upgraded to Lv2")
	w.hud.commander_action_pressed.emit()
	assert_eq(w.garrison_commander.level, 3, "AC100: Upgraded to Lv3")
	assert_true(w.hud._gc_upgrade_btn.disabled, "AC100: Upgrade button locked at max Lv3")


func test_ac101_to_ac106_reserve_squad_creation_edit_autogroup_role_and_lieutenant() -> void:
	var cmd := CommandCenter.new()
	var army := Army.new()
	for _i in range(10):
		army.add_unit(CombatRules.UnitType.INFANTRY)
	for _i in range(8):
		army.add_unit(CombatRules.UnitType.ARCHER)
	for _i in range(5):
		army.add_unit(CombatRules.UnitType.CAVALRY)

	# AC101: All 23 new recruits start in Reserve Pool (squad_id == -1)
	var rc := cmd.reserve_counts_by_type(army)
	assert_eq(int(rc[CombatRules.UnitType.INFANTRY]), 10, "AC101: 10 infantry in reserve")
	assert_eq(int(rc[CombatRules.UnitType.ARCHER]), 8, "AC101: 8 archers in reserve")
	assert_eq(int(rc[CombatRules.UnitType.CAVALRY]), 5, "AC101: 5 cavalry in reserve")

	# AC102: Reject > 10 or 0 size
	var bad_big := cmd.create_squad_by_counts({1: 6, 2: 4, 3: 1}, army, "Quá Đông")
	assert_false(bool(bad_big["ok"]), "AC102: Rejects squad > 10")
	var bad_empty := cmd.create_squad_by_counts({1: 0, 2: 0, 3: 0}, army, "Rỗng")
	assert_false(bool(bad_empty["ok"]), "AC102: Rejects empty squad")

	# Create valid squad (4 Inf + 2 Arc + 1 Cav = 7)
	var ok_res := cmd.create_squad_by_counts({1: 4, 2: 2, 3: 1}, army, "Đội Tiên Phong")
	assert_true(bool(ok_res["ok"]), "AC102: Created 7-unit squad")
	var sq: Squad = ok_res["squad"]
	assert_eq(sq.size(), 7)

	# AC106: Appoint Lieutenant on squad member
	army.set_type_level(CombatRules.UnitType.INFANTRY, 2)
	var eco := Economy.new(500, 0)
	var lt_u: UnitState = null
	for u in army.get_units():
		if u.id in sq.member_ids and u.type == CombatRules.UnitType.INFANTRY:
			lt_u = u
			break
	assert_true(bool(cmd.appoint_lieutenant(lt_u, 2, eco, sq.id)["ok"]), "AC106: Appointed Lieutenant in squad")
	assert_eq(sq.leader_id, lt_u.id)

	# AC103: Edit squad counts (add 2 Inf + 1 Arc = 10/10) while keeping id, leader_id, and post_id
	var pid := cmd.register_post(Vector3(0, 0, -45), 0)
	assert_true(cmd.assign_squad_to_post(sq.id, pid))
	var edit_ok := cmd.edit_squad_counts(sq.id, {1: 6, 2: 3, 3: 1}, army, "Đội Tiên Phong Pro")
	assert_true(bool(edit_ok["ok"]), "AC103: Edited squad up to 10/10")
	assert_eq(sq.size(), 10)
	assert_eq(sq.name, "Đội Tiên Phong Pro")
	assert_eq(sq.leader_id, lt_u.id, "AC103: Lieutenant preserved after edit")
	assert_eq(sq.post_id, pid, "AC103: Guard post preserved after edit")

	# AC105: Switch role GARRISON -> EXPEDITION blocked at >45m, allowed at <=45m; EXPEDITION -> GARRISON always allowed
	var far_fail := cmd.set_squad_role(sq.id, Squad.Role.EXPEDITION, 60.0)
	assert_false(bool(far_fail["ok"]), "AC105: Cannot take squad to Expedition when General >45m away")
	var near_ok := cmd.set_squad_role(sq.id, Squad.Role.EXPEDITION, 20.0)
	assert_true(bool(near_ok["ok"]), "AC105: Switched squad to EXPEDITION within 45m")
	assert_eq(sq.role, Squad.Role.EXPEDITION)
	assert_eq(sq.post_id, -1, "AC105: Post cleared when joining Expedition")
	assert_true(bool(cmd.set_squad_role(sq.id, Squad.Role.GARRISON, 150.0)["ok"]), "AC105: Recall to GARRISON allowed anywhere")
	assert_eq(sq.role, Squad.Role.GARRISON)

	# AC104: Auto-group remaining 13 Reserve soldiers into squads (<=10 each)
	var created_auto := cmd.auto_group_reserve_into_squads(army)
	assert_eq(created_auto.size(), 2, "AC104: Remaining 13 reserve split into 2 squads (10 + 3)")
	var rc_after := cmd.reserve_counts_by_type(army)
	assert_eq(int(rc_after[1]) + int(rc_after[2]) + int(rc_after[3]), 0, "AC104: Reserve pool emptied")


func test_ac107_to_ac111_line_formation_two_rows_snap_and_terrain_clamp() -> void:
	var w := _spawn_clean_world()
	# AC107: New Guard Post starts empty (0 squads)
	var pid := w.command_center.register_post(Vector3(0, 0, -55), 0, -1)
	assert_eq(w.command_center.squad_unit_ids_at_post(pid).size(), 0, "AC107: Newly placed Guard Post starts empty")

	# Prepare 6 Infantry + 4 Archers in Reserve -> deploy via Strategic Map Reserve Card!
	while w.army.count(CombatRules.UnitType.INFANTRY) < 6:
		w._create_soldier(w.army.add_unit(CombatRules.UnitType.INFANTRY))
	while w.army.count(CombatRules.UnitType.ARCHER) < 4:
		w._create_soldier(w.army.add_unit(CombatRules.UnitType.ARCHER))

	# AC111: Deploy directly from Reserve card via StrategicMap line drag (-20, -45) -> (20, -45)
	w._on_open_strategic_map()
	w.strategic_map.selected_squad_id = StrategicMap.RESERVE_CARD_ID
	w.strategic_map._update_preview_from_drag(Vector3(-20, 0, -45), Vector3(20, 0, -45))
	assert_eq(w.strategic_map._pending_mode, "line", "Drag >= 4m enters LINE mode")
	w.strategic_map.confirm_pending_order()

	assert_eq(w.command_center.squads.size(), 1, "AC111: Reserve auto-packed into a new squad on confirm")
	var sq: Squad = w.command_center.squads.values()[0]
	assert_eq(sq.size(), 10, "AC111: Squad capped at 10")
	assert_eq(sq.order_type, Squad.OrderType.LINE_FORMATION, "AC109: Line formation assigned")
	assert_gt(sq.facing_dir.dot(Vector3(0, 0, -1)), 0.9, "AC109: Facing outward North")

	# Verify AC109: Front units on z~-45, Archers 3m behind at z~-42
	for uid in sq.member_ids:
		var u := _find_unit(w.army, uid)
		var slot_p: Vector3 = sq.slot_map[uid]
		assert_ne(w._tgen.surface_at(slot_p.x, slot_p.z), TerrainGen.Surface.WATER, "AC110: Slot never on water")
		if u.type == CombatRules.UnitType.ARCHER:
			assert_almost_eq(slot_p.z, -42.0, 2.0, "AC109: Archer stands 3m behind front line")
		else:
			assert_almost_eq(slot_p.z, -45.0, 2.0, "AC109: Infantry/Cavalry stands directly on drawn line")

	# AC107: Click within <= 6m of Guard Post #pid -> snaps squad to GUARD_POST
	w.strategic_map.selected_squad_id = sq.id
	w.strategic_map._update_preview_from_drag(Vector3(3.0, 0, -54.0), Vector3(3.5, 0, -54.0))
	assert_eq(w.strategic_map._pending_mode, "post", "AC107: Single click <=6m from Guard Post snaps to post")
	w.strategic_map.confirm_pending_order()
	assert_eq(sq.order_type, Squad.OrderType.GUARD_POST)
	assert_eq(sq.post_id, pid)

	# AC108: Single click away from Guard Post -> POINT_GUARD
	w.strategic_map.selected_squad_id = sq.id
	w.strategic_map._update_preview_from_drag(Vector3(45.0, 0, 0.0), Vector3(45.5, 0, 0.0))
	assert_eq(w.strategic_map._pending_mode, "point", "AC108: Single click away from post sets POINT_GUARD")
	w.strategic_map.confirm_pending_order()
	assert_eq(sq.order_type, Squad.OrderType.POINT_GUARD)


func test_ac112_to_ac116_delegation_recall_restore_warmap_projection_and_migration() -> void:
	var w := _spawn_clean_world()
	w.economy.banked = 5000
	for rid in Stockpile.IDS:
		w.stockpile.add_stored(rid, 500, true)
	w.garrison_commander.appoint_or_upgrade(3, [], w.economy, w.stockpile)

	var sq_res := w.command_center.create_squad_by_counts({1: 4, 2: 2, 3: 0}, w.army, "Đội Cửa Bắc")
	var sq: Squad = sq_res["squad"]
	w.command_center.assign_squad_line(sq.id, Vector3(-15, 0, -45), Vector3(15, 0, -45), Vector3(0, 0, -1), w.army, w._clamp_slot_to_valid_ground, true)

	# AC112: Default commander_delegated == false -> GarrisonCommander MUST NOT move user's squad!
	assert_false(w.command_center.commander_delegated, "AC112: User controls army by default")
	w.alert_system.report_threat(Vector3(70, 0, 0), 5, 30.0, 20.0)
	w.garrison_commander.step_ai(0.1, w.alert_system.active_list(), w.command_center, w.army, {}, Callable(), 1.0, w.command_center.commander_delegated)
	w.garrison_commander.step_ai(11.0, w.alert_system.active_list(), w.command_center, w.army, {}, Callable(), 1.0, w.command_center.commander_delegated)
	for uid in sq.member_ids:
		assert_ne(int(w.command_center.ensure_unit_task(uid)["state"]), CommandCenter.AssignState.RESPOND, "AC112: Commander does NOT move squads when delegation is OFF")

	# AC113 & AC114: Recall all garrison to camp -> saved_deployment preserved -> Restore returns exact line formation!
	var recalled := w.command_center.recall_all_garrison_to_camp()
	assert_eq(recalled, 1, "AC113: Recalled 1 garrison squad to camp")
	assert_eq(sq.order_type, Squad.OrderType.IN_CAMP)
	var restored := w.command_center.restore_previous_deployments(w.army, w._clamp_slot_to_valid_ground)
	assert_eq(restored, 1, "AC114: Restored previous line deployment")
	assert_eq(sq.order_type, Squad.OrderType.LINE_FORMATION)
	assert_almost_eq(sq.line_start.x, -15.0, 0.01)

	# AC115: StrategicMap texture bake & screen<->world inverse projection accuracy (<0.5m)
	w._on_open_strategic_map()
	assert_not_null(w.strategic_map._canvas.map_texture, "AC115: Baked terrain texture exists")
	w.strategic_map._canvas.size = Vector2(800, 600)
	w.strategic_map._canvas.zoom = 2.1
	w.strategic_map._canvas.pan_world = Vector2(25.0, -40.0)
	var sample_w := Vector3(42.5, 0.0, -68.2)
	var sp := w.strategic_map._canvas.world_to_screen(sample_w)
	var back_w := w.strategic_map._canvas.screen_to_world(sp)
	assert_almost_eq(back_w.x, sample_w.x, 0.25, "AC115: Inverse X accurate")
	assert_almost_eq(back_w.z, sample_w.z, 0.25, "AC115: Inverse Z accurate")

	# AC116: Save/Load roundtrip + legacy pre-M39 expedition_ids migration
	var saved := w.command_center.to_save_dict()
	var cc_new := CommandCenter.new()
	cc_new.load_save_dict(saved, w.army, w._clamp_slot_to_valid_ground)
	assert_true(cc_new.squads.has(sq.id), "AC116: Squad preserved after load")
	assert_eq((cc_new.squads[sq.id] as Squad).order_type, Squad.OrderType.LINE_FORMATION, "AC116: Line formation preserved")

	# Legacy save with loose expedition_ids and no squads
	var legacy_dict := {
		"lieutenants": [],
		"expedition_ids": [w.army.get_units()[0].id, w.army.get_units()[1].id],
		"squads": [],
		"posts": [],
	}
	var cc_legacy := CommandCenter.new()
	cc_legacy.load_save_dict(legacy_dict, w.army)
	assert_eq(cc_legacy.squads.size(), 1, "AC116: Legacy expedition_ids auto-migrated into an Expedition squad")
	assert_eq((cc_legacy.squads.values()[0] as Squad).role, Squad.Role.EXPEDITION)


func test_delegated_commander_dispatches_deployed_garrison_squads_on_scout_report() -> void:
	var w := _spawn_clean_world()
	w.economy.banked = 5000
	for rid in Stockpile.IDS:
		w.stockpile.add_stored(rid, 500, true)
	while w.construction.town_hall_level() < 3:
		w.construction.upgrade(1, w.stockpile, w.economy)

	# Ensure enough soldiers to mirror real player setup: 1 Guard Post squad at (-50, -50) + 1 main POINT_GUARD squad at (10, 34), 0 Reserve!
	while w.army.total() < 12:
		w._create_soldier(w.army.add_unit(CombatRules.UnitType.INFANTRY))

	# Appoint Garrison Commander Lv3
	for _l in range(3):
		w.garrison_commander.appoint_or_upgrade(3, ["smelter", "forge"], w.economy, w.stockpile)

	# Squad 1: 3 soldiers at diagonal Lv3 Guard Post (-50, 0, -50)
	var pid := w.command_center.register_post(Vector3(-50, 0, -50), 270, -1, -1, 3)
	var s_post_res := w.command_center.create_squad_by_counts({1: 3, 2: 0, 3: 0}, w.army, "Đội Trạm Tây Bắc")
	var sq_post: Squad = s_post_res["squad"]
	w.command_center.assign_squad_to_post(sq_post.id, pid)

	# Put ALL remaining soldiers into squads deployed via Strategic Map (POINT_GUARD) so Reserve == 0!
	var main_squads := w.command_center.auto_group_reserve_into_squads(w.army)
	assert_gt(main_squads.size(), 0, "Auto-grouped remaining soldiers into main garrison squads")
	var sq_main: Squad = main_squads[0]
	for msq in main_squads:
		w.command_center.assign_squad_point(msq.id, Vector3(10.6, 0.0, 34.6), Vector3(0, 0, 1), w.army, w._clamp_slot_to_valid_ground, true)

	# Now user turns ON Delegation!
	w._on_toggle_commander_delegation()
	assert_true(w.command_center.commander_delegated, "Delegation toggled ON")

	# Start active raid & spawn raiders near (-50, 0, -82) within 48m Lv3 Guard Post range (across diagonal boundary (-53, -80)!)
	w.raid_director.state = RaidDirector.State.ACTIVE
	w.raid_director.planned_groups = [{"index": 0, "direction": 0, "spawned": true}]
	for r_old in w._raiders.duplicate():
		if is_instance_valid(r_old):
			r_old.queue_free()
	w._raiders.clear()
	w._spawn_raider_enemy("MELEE", Vector3(-53, 0, -80), 0)
	w._spawn_raider_enemy("MELEE", Vector3(-51, 0, -82), 0)

	# 1. Guard Post spots raiders & sends Scout Messenger
	for s in w._soldier_nodes:
		if s.unit_state.id in sq_post.member_ids:
			s.global_position = Vector3(-50, 0, -50)
	w.step_scout_messengers(0.1, w._gather_enemy_dicts())
	var muid := int(w.command_center.posts[pid]["messenger_uid"])
	assert_gt(muid, 0, "Scout messenger dispatched from (-50, -50)")

	# 2. Messenger arrives within <=22m of Town Hall & reports!
	for s in w._soldier_nodes:
		if s.unit_state.id == muid:
			s.global_position = Vector3(-12, 0, -12)
	var upos := {}
	var ustate := {}
	for s in w._soldier_nodes:
		upos[s.unit_state.id] = s.global_position
		ustate[s.unit_state.id] = s.unit_state
	w.step_scout_messengers(0.1, w._gather_enemy_dicts())
	w._step_tactical_systems(0.1, upos, ustate)

	assert_eq(w.alert_system.alerts.size(), 1, "Scout alert MUST stay alive (not prematurely erased on diagonal outpost)")
	var dispatched_main := 0
	for uid in sq_main.member_ids:
		if int(w.command_center.ensure_unit_task(uid)["state"]) == CommandCenter.AssignState.RESPOND:
			dispatched_main += 1
	assert_gt(dispatched_main, 0, "Delegated Garrison Commander IMMEDIATELY dispatches POINT_GUARD squad soldiers when scout reports!")



func _find_unit(army: Army, uid: int) -> UnitState:
	for u in army.get_units():
		if u.id == uid:
			return u
	return null
