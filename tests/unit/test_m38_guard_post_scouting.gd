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
	w.alert_system.alerts.clear()
	w.territory_system = TerritorySystem.new()
	w.construction.grid.set_owned_plots(w.territory_system.owned_plots)
	return w


func test_ac94_camp_1_relocated_and_south_map_expanded() -> void:
	var w := _spawn_clean_world()
	var c1: Vector3 = w._camps[0].camp_center
	assert_gte(Vector2(c1.x, c1.z).length(), 90.0, "Camp 1 relocated >= 90m from city center")
	assert_ne(w._tgen.surface_at(c1.x, c1.z), TerrainGen.Surface.WATER, "Camp 1 is on dry land")
	assert_gte(int(w._wcfg.get("map", {}).get("z_max", 0)), 150, "South map border expanded >= 150")
	assert_eq(w._tview.chunk_count(), 100, "Expanded map produces 100 chunks")


func test_ac95_raid_spawn_positions_beyond_90m_guard_ring() -> void:
	var w := _spawn_clean_world()
	for dir_idx in [0, 1, 2, 3]:
		var sp := w._find_dry_raid_spawn(dir_idx)
		var dist := Vector2(sp.x, sp.z).length()
		assert_gte(dist, 115.0, "Raid spawn dir %d is >= 115m (beyond 90m Guard Post ring)" % dir_idx)
		assert_ne(w._tgen.surface_at(sp.x, sp.z), TerrainGen.Surface.WATER, "Raid spawn dir %d is on dry land" % dir_idx)


func test_ac96_guard_post_3_levels_and_gate_lv3_upgrades() -> void:
	var w := _spawn_clean_world()
	w.economy.banked = 5000
	for rid in Stockpile.IDS:
		w.stockpile.add_stored(rid, 500, true)
	while w.construction.town_hall_level() < 3:
		assert_true(w.construction.upgrade(1, w.stockpile, w.economy), "Upgrade Town Hall toward Lv3")

	# Outpost Guard Post Lv1 -> Lv2 -> Lv3
	var pid := w.command_center.register_post(Vector3(0, 0, -70), 0, -1)
	assert_gt(pid, 0, "Outpost Guard Post registered")
	assert_almost_eq(w.command_center.post_detect_radius(pid), 22.0, 0.01, "Lv1 detect = 22m")
	assert_almost_eq(w.command_center.post_messenger_speed_mul(pid), 1.25, 0.01, "Lv1 messenger = 1.25x")

	var up2 := w.command_center.upgrade_outpost_post(pid, 3, w.stockpile, w.economy)
	assert_true(bool(up2.get("ok", false)), "Outpost Guard Post -> Lv2")
	assert_eq(int(w.command_center.posts[pid]["max_hp"]), 1200, "Lv2 HP = 1200")
	assert_almost_eq(w.command_center.post_detect_radius(pid), 34.0, 0.01, "Lv2 detect = 34m")
	assert_almost_eq(w.command_center.post_messenger_speed_mul(pid), 1.40, 0.01, "Lv2 messenger = 1.40x")

	var up3 := w.command_center.upgrade_outpost_post(pid, 3, w.stockpile, w.economy)
	assert_true(bool(up3.get("ok", false)), "Outpost Guard Post -> Lv3")
	assert_eq(int(w.command_center.posts[pid]["max_hp"]), 1900, "Lv3 HP = 1900")
	assert_almost_eq(w.command_center.post_detect_radius(pid), 48.0, 0.01, "Lv3 detect = 48m")
	assert_almost_eq(w.command_center.post_messenger_speed_mul(pid), 1.55, 0.01, "Lv3 messenger = 1.55x")

	# Save/Load round-trip preserves Guard Post Lv3
	var saved := w.command_center.to_save_dict()
	var cc2 := CommandCenter.new()
	cc2.load_save_dict(saved, w.army)
	assert_eq(cc2.post_level(pid), 3, "Guard Post Lv3 preserved in save")
	assert_eq(int(cc2.posts[pid]["max_hp"]), 1900, "Guard Post Lv3 max_hp preserved in save")

	# Gate Lv1 -> Gate Stone -> Gate Lv3
	var gid := w.construction.start("gate_wood", Vector2i(5, 5), 0, w.stockpile, w.economy)
	assert_gt(gid, 0, "Placed gate_wood")
	assert_true(w.construction.upgrade(gid, w.stockpile, w.economy), "gate_wood -> gate_stone Lv1")
	assert_true(w.construction.upgrade(gid, w.stockpile, w.economy), "gate_stone Lv1 -> Lv3")
	assert_eq(int(w.construction.buildings[gid]["level"]), 3, "Gate upgraded to Lv3")
	assert_eq(int(w.construction.buildings[gid]["max_hp"]), 3200, "Gate Lv3 has 3200 HP")


func test_ac97_fog_of_war_no_alert_at_spawn_until_near_city() -> void:
	var w := _spawn_clean_world()
	w._on_raid_group_due({"index": 0, "direction": 2, "counts": {"MELEE": 3}})
	assert_gt(w._raiders.size(), 0, "Raiders spawned")
	assert_eq(w.alert_system.alerts.size(), 0, "Fog of War: 0 alerts when raiders spawn at ~122m")

	# Raiders at 50m on unscouted South direction -> still 0 alerts
	for r in w._raiders:
		r.global_position = Vector3(0, 0, 55)
	w.step_scout_messengers(0.1, w._gather_enemy_dicts())
	assert_eq(w.alert_system.alerts.size(), 0, "Still 0 alerts at 55m without Guard Post")

	# Raider reaches <= 30m from city edge -> city perimeter alarm fires
	w._raiders[0].global_position = Vector3(0, 0, 35)
	w.step_scout_messengers(0.1, w._gather_enemy_dicts())
	assert_eq(w.alert_system.alerts.size(), 1, "Alert fires when unscouted raider reaches <= 30m of city")


func test_ac98_guard_post_scout_separates_messenger_and_reports_on_arrival() -> void:
	var w := _spawn_clean_world()
	w.economy.banked = 5000
	for rid in Stockpile.IDS:
		w.stockpile.add_stored(rid, 500, true)
	while w.construction.town_hall_level() < 3:
		w.construction.upgrade(1, w.stockpile, w.economy)

	# Ensure at least 1 cavalry + 2 other soldiers exist
	while w.army.count(CombatRules.UnitType.CAVALRY) < 1:
		w._create_soldier(w.army.add_unit(CombatRules.UnitType.CAVALRY))

	var pid := w.command_center.register_post(Vector3(0, 0, -70), 0, -1)
	w.command_center.upgrade_outpost_post(pid, 3, w.stockpile, w.economy) # Lv2: detect = 34m
	var picked_uids: Array[int] = []
	var cav_uid := -1
	for s in w._soldier_nodes:
		if s.unit_state.type == CombatRules.UnitType.CAVALRY and cav_uid < 0:
			cav_uid = s.unit_state.id
			picked_uids.append(cav_uid)
			s.global_position = Vector3(0, 0, -70)
		elif picked_uids.size() < 3 and s.unit_state.type != CombatRules.UnitType.CAVALRY:
			picked_uids.append(s.unit_state.id)
			s.global_position = Vector3(0, 0, -70)
	var sq := w.command_center.create_squad(picked_uids, "Đội Trinh Sát")
	w.command_center.assign_squad_to_post(sq.id, pid)

	# Spawn raider at (0, 0, -102) => dist = 32m <= 34m (Lv2 detect radius!)
	w._spawn_raider_enemy("MELEE", Vector3(0, 0, -102), 1)
	w.step_scout_messengers(0.05, w._gather_enemy_dicts())

	# Fastest unit (cavalry) becomes MESSENGER; alert NOT created until messenger reaches city!
	assert_eq(int(w.command_center.posts[pid]["messenger_uid"]), cav_uid, "Cavalry chosen as fastest messenger")
	assert_eq(int(w.command_center.ensure_unit_task(cav_uid)["state"]), CommandCenter.AssignState.MESSENGER, "Messenger enters MESSENGER state")
	assert_eq(w.alert_system.alerts.size(), 0, "Alert does NOT fire before messenger reaches Town Hall")
	for uid in picked_uids:
		if uid != cav_uid:
			assert_eq(int(w.command_center.ensure_unit_task(uid)["state"]), CommandCenter.AssignState.ENGAGE, "Other squad members stay to ENGAGE")

	# Move messenger to <= 22m of Town Hall -> alert fires & messenger returns to ENGAGE
	for s in w._soldier_nodes:
		if s.unit_state.id == cav_uid:
			s.global_position = Vector3(0, 0, -20)
			break
	w.step_scout_messengers(0.05, w._gather_enemy_dicts())
	assert_eq(w.alert_system.alerts.size(), 1, "Alert fires when messenger reaches city perimeter")
	assert_eq(int(w.command_center.posts[pid]["messenger_uid"]), -1, "Messenger cleared after reporting")
	assert_eq(int(w.command_center.ensure_unit_task(cav_uid)["state"]), CommandCenter.AssignState.ENGAGE, "Messenger returns to ENGAGE after reporting")


func test_ac99_single_soldier_guard_post_prioritizes_messenger_run() -> void:
	var w := _spawn_clean_world()
	var pid := w.command_center.register_post(Vector3(0, 0, -70), 0, -1)
	var solo := w._soldier_nodes[0]
	solo.global_position = Vector3(0, 0, -70)
	var sq := w.command_center.create_squad([solo.unit_state.id], "Đội Solo")
	w.command_center.assign_squad_to_post(sq.id, pid)

	w._spawn_raider_enemy("MELEE", Vector3(0, 0, -88), 2) # 18m <= 22m (Lv1)
	w.step_scout_messengers(0.05, w._gather_enemy_dicts())
	assert_eq(int(w.command_center.ensure_unit_task(solo.unit_state.id)["state"]), CommandCenter.AssignState.MESSENGER, "Solo guard prioritizes running back as MESSENGER")


func test_camp_1_props_relocated_with_camp() -> void:
	var w := _spawn_clean_world()
	var old_pos := Vector3(0, 0, -55)
	var new_c1: Vector3 = w._camps[0].camp_center
	var found_old := 0
	var found_new := 0
	for c in w.get_children():
		if c is Node3D and c.has_meta("camp_prop"):
			var p: Vector3 = (c as Node3D).position
			if Vector2(p.x - old_pos.x, p.z - old_pos.z).length() <= 10.0:
				found_old += 1
			if Vector2(p.x - new_c1.x, p.z - new_c1.z).length() <= 10.0:
				found_new += 1
	assert_eq(found_old, 0, "No camp props left behind at old (0, -55)")
	assert_eq(found_new, 4, "All 4 camp 1 props (tent, skull_pole, bone_pile, spike_fence) relocated to new camp 1")


func test_responders_track_moving_raiders_without_stalling_at_old_pos() -> void:
	var w := _spawn_clean_world()
	# Create alert at South +105m while raider has already marched in to +55m
	w._spawn_raider_enemy("MELEE", Vector3(0, 0, 55), 5)
	var aid := w.alert_system.report_threat(Vector3(0, 0, 105), 1, 10.0, 100.0, false)
	var s := w._soldier_nodes[0]
	var uid := s.unit_state.id
	var task := w.command_center.ensure_unit_task(uid)
	task["state"] = CommandCenter.AssignState.RESPOND
	task["alert_id"] = aid
	task["alert_pos"] = Vector3(0, 0, 105)

	# AlertSystem.step tracks fast-moving raiders on same front -> updates alert pos toward +55m
	w.alert_system.step(0.25, [{"id": w._raiders[0].unit_state.id, "position": Vector3(0, 0, 55), "hp": 50, "power": 6.0}], w._ally_power_near)
	assert_almost_eq(w.alert_system.alerts[aid]["pos"].z, 55.0, 1.0, "Alert tracks moving raider to +55m")

	# Soldier at old +105m with stale alert_pos still intercepts nearest living raider instead of idling
	s.global_position = Vector3(0, 0, 105)
	task["alert_pos"] = Vector3(0, 0, 105)
	s.step_tactical(0.1, task, w.CAMP_CENTER, w.CAMP_CENTER, 22.0, 30.0, 0.01, w._gather_enemy_dicts())
	assert_eq(s.current_target_id, w._raiders[0].unit_state.id, "Responder arriving at empty ground immediately targets living raider")


func test_battle_clamor_only_plays_on_actual_combat_clash() -> void:
	var w := _spawn_clean_world()
	# 1. Trigger test raid (WARNING 15s) -> BGM = TENSION, workers evacuate into shelter
	w._on_trigger_test_raid()
	assert_eq(w.raid_director.state, RaidDirector.State.WARNING, "Raid enters WARNING")
	w._step_civilian_shelters(0.1, w._gather_enemy_dicts())
	w._update_battlefield_audio_mix(0.1, false)
	assert_true(w.civilian_shelter.evacuation_active, "Workers evacuate during WARNING")
	assert_eq(w.sfx._bgm_state, SoundFX.BgmState.TENSION, "BGM is TENSION during WARNING")

	# 2. Skip warning -> ACTIVE (raiders spawn at ~122m unspotted):
	#    BGM must NEVER drop to PEACE (stays TENSION), workers must STAY in shelter, clamor = 0!
	w._on_skip_raid_warning()
	w.raid_director.step(0.5, 90.0, 3, 60.0) # spawn initial wave
	assert_eq(w.raid_director.state, RaidDirector.State.ACTIVE, "Raid is ACTIVE")
	assert_gt(w._raiders.size(), 0, "Raiders spawned at ~122m")
	w._step_civilian_shelters(0.1, w._gather_enemy_dicts())
	w._update_battlefield_audio_mix(0.1, false)
	assert_true(w.civilian_shelter.evacuation_active, "Workers MUST stay sheltered when raid starts ACTIVE")
	assert_ne(w.sfx._bgm_state, SoundFX.BgmState.PEACE, "BGM must NEVER drop back to PEACE during ACTIVE raid")
	assert_eq(w.sfx._bgm_state, SoundFX.BgmState.TENSION, "BGM holds TENSION while raiders march unseen from 122m")
	assert_eq(w._count_clashing_combatants(), 0, "0 clashing combatants while raiders march in from 122m")

	# 3. Once spotted / clashing -> BGM escalates to SIEGE/BOSS and clamor activates
	var s := w._soldier_nodes[0]
	while w._raiders.size() < 6:
		w._spawn_raider_enemy("MELEE", s.global_position + Vector3(0.5, 0, 0), 1)
	for i in range(6):
		w._raiders[i].global_position = s.global_position + Vector3(0.5, 0, 0)
		w._raiders[i].state = Enemy.State.ATTACK
	assert_gte(w._count_clashing_combatants(), 6, ">= 6 combatants once melee clash begins")
	w._update_battlefield_audio_mix(0.1, false)
	assert_true(w.sfx._bgm_state in [SoundFX.BgmState.SIEGE, SoundFX.BgmState.BOSS], "BGM escalates to SIEGE/BOSS on clash")

	# 4. Conclude raid -> returns to PEACE and releases workers
	w._conclude_active_raid(true)
	assert_false(w.civilian_shelter.evacuation_active, "Workers return to work only after raid ends")
	assert_eq(w.sfx._bgm_state, SoundFX.BgmState.PEACE, "BGM returns to PEACE after raid ends")


func test_gate_lv3_faces_outward_and_supports_360_rotation() -> void:
	var w := _spawn_clean_world()
	w.economy.banked = 5000
	for rid in Stockpile.IDS:
		w.stockpile.add_stored(rid, 500, true)
	while w.construction.town_hall_level() < 3:
		w.construction.upgrade(1, w.stockpile, w.economy)

	# North wall cell (5, 2) => world z < 0 -> auto outward rot should be 180 deg!
	var north_wpos := w._placement_world_pos("gate_stone", Vector2i(5, 2), 0)
	assert_eq(w._auto_outward_gate_rot(north_wpos, 0), 180, "North gate auto-faces 180 deg outward")

	# West wall cell (1, 5) => world x < 0 -> auto outward rot with rot=90 should be 270 deg!
	var west_wpos := w._placement_world_pos("gate_stone", Vector2i(1, 5), 90)
	assert_eq(w._auto_outward_gate_rot(west_wpos, 90), 270, "West gate auto-faces 270 deg outward")

	# 360-degree rotation check on gate_stone (0 -> 90 -> 180 -> 270 -> 0)
	var gid := w.construction.start("gate_stone", Vector2i(6, 6), 0, w.stockpile, w.economy)
	assert_gt(gid, 0, "Placed gate_stone")
	assert_true(w.construction.rotate_building(gid), "Rotate -> 90")
	assert_eq(int(w.construction.buildings[gid]["rot"]), 90)
	assert_true(w.construction.rotate_building(gid), "Rotate -> 180")
	assert_eq(int(w.construction.buildings[gid]["rot"]), 180)
	assert_true(w.construction.rotate_building(gid), "Rotate -> 270")
	assert_eq(int(w.construction.buildings[gid]["rot"]), 270)
	assert_true(w.construction.rotate_building(gid), "Rotate -> 0")
	assert_eq(int(w.construction.buildings[gid]["rot"]), 0)


func test_minimap_red_dots_and_messengers_clear_immediately_on_raid_end_and_ignore_wild_camps() -> void:
	var w := _spawn_clean_world()
	w.economy.banked = 5000
	for rid in Stockpile.IDS:
		w.stockpile.add_stored(rid, 500, true)
	while w.construction.town_hall_level() < 3:
		w.construction.upgrade(1, w.stockpile, w.economy)

	# 1. Place Lv3 Guard Post (48m detect) within 36m of wild Camp 1 (-18, -96): must NOT scout wild camp!
	var pid := w.command_center.register_post(Vector3(-18, 0, -60), 0, -1)
	w.command_center.upgrade_outpost_post(pid, 3, w.stockpile, w.economy)
	w.command_center.upgrade_outpost_post(pid, 3, w.stockpile, w.economy)
	var s0 := w._soldier_nodes[0]
	s0.global_position = Vector3(-18, 0, -60)
	var sq := w.command_center.create_squad([s0.unit_state.id], "Đội Bìa Rừng")
	w.command_center.assign_squad_to_post(sq.id, pid)

	w.step_scout_messengers(0.1, w._gather_enemy_dicts())
	assert_eq(int(w.command_center.posts[pid]["messenger_uid"]), -1, "Guard post must ignore stationary wild camp monsters")
	assert_eq(w.alert_system.alerts.size(), 0, "No false red alerts from wild camp")

	# 2. Spawn actual raider -> messenger starts running; then kill raider BEFORE messenger reaches Town Hall
	w.raid_director.start_active(90.0, 60.0)
	for r_init in w._raiders.duplicate():
		r_init.take_damage(99999)
	w._raiders.clear()
	for g in w.raid_director.planned_groups:
		g["spawned"] = true
	w._spawn_raider_enemy("MELEE", Vector3(-18, 0, -80), 1)
	w.step_scout_messengers(0.1, w._gather_enemy_dicts())
	assert_eq(int(w.command_center.posts[pid]["messenger_uid"]), s0.unit_state.id, "Messenger dispatched for real raider")
	if w.tactical_hud != null:
		w.tactical_hud.update_minimap(Vector3.ZERO, [], [], [Vector3(-18, 0, -80)], [Vector3(-18, 0, -80)])

	# Kill the last raider while messenger is at (0, 0, -30) -> raid concludes immediately!
	s0.global_position = Vector3(0, 0, -30)
	w._raiders[0].take_damage(99999)

	assert_eq(w.raid_director.state, RaidDirector.State.COOLDOWN, "Raid concluded")
	assert_eq(int(w.command_center.posts[pid]["messenger_uid"]), -1, "In-flight messenger cancelled immediately on raid end")
	assert_eq(w.alert_system.alerts.size(), 0, "All alerts cleared on raid end")
	if w.tactical_hud != null and w.tactical_hud._minimap != null:
		assert_eq(w.tactical_hud._minimap.raider_points.size(), 0, "Minimap red raider dots cleared on exact victory frame")
		assert_eq(w.tactical_hud._minimap.alert_points.size(), 0, "Minimap red alert rings cleared on exact victory frame")

	# Step messenger into Town Hall 1s later -> must NOT create any late phantom red dot!
	s0.global_position = Vector3(0, 0, -10)
	w.step_scout_messengers(0.2, w._gather_enemy_dicts())
	assert_eq(w.alert_system.alerts.size(), 0, "Zero late phantom red alerts after raid ends")


func test_soldiers_continuously_pivot_across_fronts_without_clustering_or_stalling() -> void:
	var w := _spawn_clean_world()
	w.economy.banked = 5000
	for rid in Stockpile.IDS:
		w.stockpile.add_stored(rid, 500, true)
	while w.construction.town_hall_level() < 3:
		w.construction.upgrade(1, w.stockpile, w.economy)

	# Reset commander & unit tasks cleanly (independent of loaded save_thi.json state)
	w.garrison_commander.level = 0
	w.garrison_commander.state = GarrisonCommander.State.UNAPPOINTED
	w.command_center.expedition_ids.clear()
	w.command_center.unit_tasks.clear()

	# Appoint Garrison Commander Lv2 (previously had 7.0s decision_cooldown + 5.5s reaction_delay + 95m radius cap!)
	assert_true(bool(w.garrison_commander.appoint_or_upgrade(3, ["smelter"], w.economy, w.stockpile)["ok"]), "Appoint Garrison Commander Lv1")
	assert_true(bool(w.garrison_commander.appoint_or_upgrade(3, ["smelter"], w.economy, w.stockpile)["ok"]), "Upgrade Garrison Commander Lv2")
	w.command_center.commander_delegated = true
	w.garrison_commander.state = GarrisonCommander.State.COMMANDING
	w.garrison_commander._battle_warm_timer = 35.0
	w.garrison_commander.decision_cooldown_timer = 7.0

	# Start active raid manually with Front A at North (0, 0, -55) and Front B marching from East (115, 0, 0)
	w.raid_director.state = RaidDirector.State.ACTIVE
	w.raid_director.planned_groups = [{"index": 0, "direction": 0, "spawned": true}, {"index": 1, "direction": 1, "spawned": true}]
	for r_old in w._raiders.duplicate():
		if is_instance_valid(r_old):
			r_old.queue_free()
	w._raiders.clear()

	w._spawn_raider_enemy("MELEE", Vector3(0, 0, -55), 0)
	w._spawn_raider_enemy("MELEE", Vector3(115, 0, 0), 1)
	var north_raider: Enemy = w._raiders[0]
	var east_raider: Enemy = w._raiders[1]

	var aid_north := w.alert_system.report_threat(Vector3(0, 0, -55), 1, 12.0, 20.0, false)
	var responders: Array[Soldier] = []
	var start_x_by_uid: Dictionary = {}
	for s in w._soldier_nodes:
		if not s.unit_state.is_down():
			var idx_r := responders.size()
			var rx := float((idx_r % 5) - 2) * 1.6
			var rz := -54.0 - float(idx_r / 5) * 1.6
			s.global_position = Vector3(rx, w._ground_y(rx, rz) + 0.35, rz)
			start_x_by_uid[s.unit_state.id] = rx
			responders.append(s)
	var resp_uids: Array[int] = []
	for rs in responders:
		resp_uids.append(rs.unit_state.id)
	w.command_center.dispatch_to_alert(aid_north, Vector3(0, 0, -55), resp_uids, false)

	# Wipe out Front A (North)!
	north_raider.take_damage(99999)
	w._raiders.erase(north_raider)

	# Step 1 tactical tick immediately -> cleared North alert resolves at once, East at 115m gets tracked & dispatched with 0s pause!
	var upos0 := {}
	var ustate0 := {}
	for s in w._soldier_nodes:
		upos0[s.unit_state.id] = s.global_position
		ustate0[s.unit_state.id] = s.unit_state
	w._tactical_tick_timer = 0.25
	w._step_tactical_systems(0.01, upos0, ustate0)

	assert_false(w.alert_system.alerts.has(aid_north), "Cleared North alert resolved immediately instead of lingering 8s")
	assert_eq(w.alert_system.alerts.size(), 1, "East raider group at 115m immediately tracked after North cleared")

	var immediately_retargeted := 0
	for rs in responders:
		var t0 := w.command_center.ensure_unit_task(rs.unit_state.id)
		if int(t0.get("state", 0)) == CommandCenter.AssignState.RESPOND and Vector3(t0.get("alert_pos", Vector3.ZERO)).x > 100.0:
			immediately_retargeted += 1
	assert_gte(immediately_retargeted, 2, "Garrison Commander immediately re-dispatches responders to East (115m) with 0s delay")

	# Step 120 physics frames (~2.0s at 60 Hz) -> verify soldiers move continuously past 6m without rubber-banding!
	var phys_dt := 1.0 / 60.0
	for frame_i in range(120):
		if frame_i % 15 == 0:
			var upos := {}
			var ustate := {}
			for s in w._soldier_nodes:
				upos[s.unit_state.id] = s.global_position
				ustate[s.unit_state.id] = s.unit_state
			w._tactical_tick_timer = 0.25
			w._step_tactical_systems(0.01, upos, ustate)
		var edicts := w._gather_enemy_dicts()
		for rs in responders:
			var t := w.command_center.ensure_unit_task(rs.unit_state.id)
			rs.step_tactical(phys_dt, t, w.CAMP_CENTER, w.CAMP_CENTER, 14.0, 20.0, 0.01, edicts)

	var moved_east_count := 0
	for rs in responders:
		var t_end := w.command_center.ensure_unit_task(rs.unit_state.id)
		if int(t_end.get("state", 0)) == CommandCenter.AssignState.RESPOND:
			assert_eq(rs.current_target_id, east_raider.unit_state.id, "Responder locks onto East raider continuously")
			assert_gt(rs.velocity.x, 3.0, "Responder keeps positive East velocity without stalling")
			var dx_traveled := rs.global_position.x - float(start_x_by_uid.get(rs.unit_state.id, 0.0))
			if dx_traveled > 7.5:
				moved_east_count += 1
	assert_gte(moved_east_count, 2, "Dispatched soldiers continuously march past 6m rubber-band toward East front within 2.0s")




