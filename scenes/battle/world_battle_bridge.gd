class_name WorldBattleBridge
extends Node3D

## Cau noi giua he Dai Quan (BattleSim + ArmyRenderer + ProjectileMultiMesh) va World/General/EnemyCitadel.
## Cho phep Tướng, Boss, Ca sau (Node3D) tuong tac 2 chieu voi hang tram linh trong BattleSim.

const SIM_DT := 1.0 / 30.0
const FACTION_PLAYER := 0
const FACTION_ENEMY := 1
const GARRISON_VISUAL_CAP := 30

var store: UnitStore
var grid: SpatialGrid
var brain: SquadBrain
var sim: BattleSim
var army_renderer: ArmyRenderer
var projectile_mm: ProjectileMultiMesh
var squad_banners: SquadBannerHud

var _tgen: TerrainGen
var _base_grid: BaseGrid
var _accum: float = 0.0
var _sfx_window_t: float = 0.0
var _sfx_plays_in_window: int = 0
var garrison_mobilized: bool = false
var commander_controlled: bool = false
var commander_speed_mul: float = 1.0
var dormant_garrison_count: int = 0
var _last_army: Army = null
var _last_cmd_center: CommandCenter = null
var _last_general_pos: Vector3 = Vector3.ZERO
var _last_camp_center: Vector3 = Vector3.ZERO
var _player_squad_ids: Array[int] = []
var _citadel_squad_ids: Array[int] = []
var _raid_squad_ids: Array[int] = []
var _citadel_ref: EnemyCitadel = null
var _query_buf := PackedInt32Array()
var _slot_uid := PackedInt32Array()
var _node_visit_stamp := PackedInt32Array()
var _node_stamp_counter: int = 1
var _unit_by_uid: Dictionary = {}
var _raid_bldg_atk_timer: float = 0.0
var _had_node_enemies_in_step: bool = false


func _init() -> void:
	name = "WorldBattleBridge"
	store = UnitStore.new(1200)
	grid = SpatialGrid.new(1200)
	brain = SquadBrain.new()
	sim = BattleSim.new(store, grid, brain)
	_query_buf.resize(64)
	_slot_uid.resize(1200)
	_slot_uid.fill(-1)
	_node_visit_stamp.resize(1200)
	_node_visit_stamp.fill(0)

	army_renderer = ArmyRenderer.new()
	add_child(army_renderer)
	projectile_mm = ProjectileMultiMesh.new()
	add_child(projectile_mm)
	squad_banners = SquadBannerHud.new()
	add_child(squad_banners)


func setup_world_refs(p_tgen: TerrainGen, p_base_grid: BaseGrid) -> void:
	_tgen = p_tgen
	_base_grid = p_base_grid
	sim.tgen = p_tgen
	sim.base_grid = p_base_grid


func set_garrison_mobilized(active: bool) -> void:
	if garrison_mobilized == active:
		return
	garrison_mobilized = active
	if _last_army != null:
		sync_player_army(_last_army, _last_cmd_center, _last_general_pos, _last_camp_center)


func sync_player_army(army: Army, cmd_center: CommandCenter, general_pos: Vector3, camp_center: Vector3, snap_to_posts: bool = false) -> void:
	if army == null:
		return
	_last_army = army
	_last_cmd_center = cmd_center
	_last_general_pos = general_pos
	_last_camp_center = camp_center

	# Capture live positions & HP of currently spawned player units so re-syncing never teleports active troops
	var prev_pos := {}
	var prev_yaw := {}
	var prev_hp := {}
	var prev_sq_anchor := {}
	for sid_old in _player_squad_ids:
		if brain.squads.has(sid_old):
			var sq_old: Dictionary = brain.squads[sid_old]
			var old_bkey := str(sq_old.get("bkey", ""))
			if old_bkey != "" and not prev_sq_anchor.has(old_bkey):
				prev_sq_anchor[old_bkey] = sq_old.get("anchor", camp_center)
	# Flush live HP / death back to UnitState BEFORE clearing slots so dead units NEVER resurrect on re-sync!
	_sync_player_unit_hp_to_army()
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.faction[i] == FACTION_PLAYER:
			var uid_old := _slot_uid[i]
			if uid_old > 0:
				prev_pos[uid_old] = Vector3(store.pos_x[i], store.pos_y[i], store.pos_z[i])
				prev_yaw[uid_old] = store.yaw[i]
				prev_hp[uid_old] = store.hp[i]
			_slot_uid[i] = -1
			store.kill_unit(i)
			store.recycle_dead_unit(i)
		elif _slot_uid[i] > 0:
			_slot_uid[i] = -1
	_unit_by_uid.clear()
	for sid in _player_squad_ids:
		brain.squads.erase(sid)
	_player_squad_ids.clear()
	dormant_garrison_count = 0

	for ut in [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY]:
		sim.set_weapon_level(FACTION_PLAYER, ut, army.weapon_of(ut))

	# If any member of a named Garrison squad is dispatched to a single alert front, rally the whole squad together
	var squad_rally := {}
	if cmd_center != null:
		for csid_k in cmd_center.squads.keys():
			var csq_chk: Squad = cmd_center.squads[csid_k]
			if csq_chk == null or csq_chk.role == Squad.Role.EXPEDITION:
				continue
			var distinct_aids := {}
			var first_aid := -1
			var first_apos := camp_center
			for m_uid in csq_chk.member_ids:
				var mt := cmd_center.ensure_unit_task(m_uid)
				if int(mt.get("state", 0)) == CommandCenter.AssignState.RESPOND:
					var maid := maxi(0, int(mt.get("alert_id", 0)))
					distinct_aids[maid] = true
					if first_aid < 0:
						first_aid = maid
						first_apos = mt.get("alert_pos", camp_center)
			if distinct_aids.size() == 1 and first_aid >= 0:
				squad_rally[int(csid_k)] = {"aid": first_aid, "pos": first_apos}

	# Bucket units by (cmd_squad_id, pool, unit_type, resp_alert_id)
	var buckets := {}
	var garrison_total := 0
	var default_slot_by_type := {1: 0, 2: 0, 3: 0}
	for u in army.get_units():
		if u == null or u.is_down():
			continue
		var pool := CommandCenter.Pool.EXPEDITION
		var c_sid := -1
		var resp_aid := -1
		var resp_pos := camp_center
		if cmd_center != null:
			var t := cmd_center.ensure_unit_task(u.id)
			pool = int(t.get("pool", CommandCenter.Pool.EXPEDITION))
			c_sid = int(t.get("squad_id", -1))
			if pool != CommandCenter.Pool.EXPEDITION:
				if int(t.get("state", 0)) == CommandCenter.AssignState.RESPOND:
					resp_aid = maxi(0, int(t.get("alert_id", 0)))
					resp_pos = t.get("alert_pos", camp_center)
				elif c_sid > 0 and squad_rally.has(c_sid):
					resp_aid = int(squad_rally[c_sid]["aid"])
					resp_pos = squad_rally[c_sid]["pos"]
		if pool != CommandCenter.Pool.EXPEDITION:
			garrison_total += 1
		var bkey := "%d_%d_%d_%d" % [c_sid, pool, u.type, resp_aid]
		if not buckets.has(bkey):
			buckets[bkey] = {
				"cmd_sid": c_sid,
				"pool": pool,
				"type": u.type,
				"resp_aid": resp_aid,
				"resp_pos": resp_pos,
				"units": [],
			}
		buckets[bkey]["units"].append(u)

	var garrison_spawned := 0
	var shown_inner_camp_sid := -1
	var inner_camp_units_shown := 0
	var camp_ring_idx := 0
	for bkey in buckets.keys():
		var b: Dictionary = buckets[bkey]
		var c_sid := int(b["cmd_sid"])
		var pool := int(b["pool"])
		var utype := int(b["type"])
		var resp_aid := int(b["resp_aid"])
		var resp_pos: Vector3 = b["resp_pos"]
		var ulist: Array = b["units"]
		var is_exp := (pool == CommandCenter.Pool.EXPEDITION)
		var cmd_sq: Squad = cmd_center.squads.get(c_sid) if (cmd_center != null and c_sid > 0 and cmd_center.squads.has(c_sid)) else null

		var home_anchor: Vector3 = general_pos if is_exp else (camp_center + Vector3(0.0, 0.0, 5.0))
		var is_post_squad := false
		var post_det_r := 0.0
		var post_leash_r := 0.0
		if not is_exp and cmd_sq != null:
			if cmd_sq.order_type == Squad.OrderType.GUARD_POST and cmd_sq.post_id > 0 and cmd_center != null and cmd_center.posts.has(cmd_sq.post_id):
				home_anchor = cmd_center.posts[cmd_sq.post_id]["pos"]
				is_post_squad = true
				post_det_r = cmd_center.post_detect_radius(cmd_sq.post_id)
				post_leash_r = cmd_center.post_leash_radius(cmd_sq.post_id)
			elif cmd_sq.order_type == Squad.OrderType.LINE_FORMATION or cmd_sq.order_type == Squad.OrderType.POINT_GUARD:
				home_anchor = cmd_sq.anchor_pos
				is_post_squad = true
				post_det_r = 22.0
				post_leash_r = 28.0

		# Quy tac hien thi quan phong thu (Pool.GARRISON + Pool.GUARD_SQUAD):
		# - Doi o Tram gac (is_post_squad): LUON HIEN THI & di chuyen ra Tram gac
		# - Quan duoc Don Truong / Nguoi choi dieu dong (resp_aid >= 0): LUON HIEN THI & chay ra diem giao tranh
		# - Doi noi thanh: Binh thoi (hoac khi Don Truong nam quyen) chi hien toi da 1 Doi (<= 30 linh)
		# - Quan Du Bi chua lap Doi (c_sid <= 0): AN HOAN TOAN trong doanh trai cho den khi duoc dieu dong
		var spawn_limit := ulist.size()
		if not is_exp and resp_aid < 0 and not is_post_squad:
			var allow_full_mobilize: bool = garrison_mobilized and not commander_controlled
			if not allow_full_mobilize:
				if c_sid <= 0:
					continue
				if shown_inner_camp_sid < 0:
					shown_inner_camp_sid = c_sid
				if c_sid != shown_inner_camp_sid or inner_camp_units_shown >= GARRISON_VISUAL_CAP:
					continue
				spawn_limit = mini(ulist.size(), GARRISON_VISUAL_CAP - inner_camp_units_shown)
				inner_camp_units_shown += spawn_limit
			else:
				var r_ang := float(camp_ring_idx) * 1.15
				var r_dist := 5.5 + float(camp_ring_idx / 6) * 4.5
				home_anchor = camp_center + Vector3(cos(r_ang) * r_dist, 0.0, sin(r_ang) * r_dist)
				camp_ring_idx += 1

		var f_off := Vector2.ZERO
		var f_cols := 6
		var f_custom := false
		if cmd_sq != null:
			f_cols = cmd_sq.formation_cols
			f_custom = cmd_sq.has_custom_formation
			f_off = cmd_sq.formation_offset
		if not f_custom and is_exp:
			var d_idx: int = int(default_slot_by_type.get(utype, 0))
			default_slot_by_type[utype] = d_idx + 1
			f_off = _default_offset_for(utype, d_idx)

		var dest_anchor: Vector3 = resp_pos if resp_aid >= 0 else home_anchor
		var spawn_anchor: Vector3 = home_anchor
		if not snap_to_posts:
			if prev_sq_anchor.has(bkey):
				spawn_anchor = prev_sq_anchor[bkey]
			else:
				var live_sum := Vector3.ZERO
				var live_cnt := 0
				for u_chk in ulist:
					if prev_pos.has(u_chk.id):
						live_sum += prev_pos[u_chk.id] as Vector3
						live_cnt += 1
				if live_cnt > 0:
					spawn_anchor = live_sum / float(live_cnt)
				elif is_post_squad or resp_aid >= 0:
					# Quan vua duoc dieu tu trong thanh / doanh trai ra Tram gac hoac ra mat tran -> xuat phat tu Thanh!
					spawn_anchor = camp_center + Vector3(0.0, 0.0, 5.0)

		var idx := 0
		while idx < spawn_limit:
			var init_cmd := CombatRules.Command.ADVANCE if resp_aid >= 0 else CombatRules.Command.HOLD
			var sid := brain.create_squad(FACTION_PLAYER, utype, spawn_anchor, init_cmd, pool)
			var sq_dict: Dictionary = brain.squads[sid]
			sq_dict["bkey"] = bkey
			sq_dict["cmd_squad_id"] = c_sid
			sq_dict["is_post_squad"] = is_post_squad
			sq_dict["guard_detect_r"] = post_det_r if resp_aid < 0 else 0.0
			sq_dict["guard_leash_r"] = post_leash_r if resp_aid < 0 else 0.0
			sq_dict["home_anchor"] = home_anchor
			sq_dict["resp_alert_id"] = resp_aid
			sq_dict["resp_pos"] = resp_pos
			sq_dict["base_speed"] = float(sq_dict.get("speed", 5.5))
			sq_dict["formation_offset"] = f_off
			sq_dict["formation_cols"] = f_cols
			sq_dict["has_custom_formation"] = f_custom
			_player_squad_ids.append(sid)
			var end_i := mini(idx + SquadBrain.DEFAULT_SQUAD_SIZE, spawn_limit)
			for slot_i in range(end_i - idx):
				var u: UnitState = ulist[idx + slot_i]
				var px := spawn_anchor.x + float(slot_i % 6) * 1.25 - 3.0
				var pz := spawn_anchor.z + float(slot_i / 6) * 1.25 + 3.0
				var py := _tgen.walkable_height_at(px, pz) if _tgen != null else 0.0
				var uyaw := 0.0
				var uhp := u.hp
				if not snap_to_posts and prev_pos.has(u.id):
					var pp: Vector3 = prev_pos[u.id]
					px = pp.x
					py = pp.y
					pz = pp.z
					uyaw = float(prev_yaw.get(u.id, 0.0))
					var old_hp := int(prev_hp.get(u.id, u.hp))
					if old_hp > 0:
						uhp = mini(u.hp, old_hp)
				var rng := 15.0 if utype == CombatRules.UnitType.ARCHER else (1.8 if utype == CombatRules.UnitType.CAVALRY else 1.5)
				var spd := 7.0 if utype == CombatRules.UnitType.CAVALRY else 5.5
				var cd := 1.4 if utype == CombatRules.UnitType.ARCHER else (1.2 if utype == CombatRules.UnitType.CAVALRY else 1.0)
				var slot_id := store.spawn_unit(FACTION_PLAYER, utype, sid, slot_i, px, py, pz, uyaw, u.level, uhp, 10, rng, spd, cd)
				if slot_id >= 0 and slot_id < _slot_uid.size():
					_slot_uid[slot_id] = u.id
					_unit_by_uid[u.id] = u
				if not is_exp:
					garrison_spawned += 1
			if not is_exp and spawn_anchor.distance_squared_to(dest_anchor) > 2.25:
				brain.set_squad_destination(sid, dest_anchor, _base_grid)
			idx = end_i

	dormant_garrison_count = maxi(0, garrison_total - garrison_spawned)


func spawn_citadel_garrison(citadel: EnemyCitadel) -> int:
	_citadel_ref = citadel
	if citadel == null:
		return 0
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.faction[i] == FACTION_ENEMY:
			store.kill_unit(i)
			store.recycle_dead_unit(i)
	for sid in _citadel_squad_ids:
		brain.squads.erase(sid)
	_citadel_squad_ids.clear()
	sim.clear_structures()

	for st in citadel.structures:
		if bool(st.get("alive", true)):
			var p: Vector3 = st["pos"]
			sim.register_structure(
				int(st["id"]),
				FACTION_ENEMY,
				p,
				float(st.get("radius", 3.0)),
				int(st.get("hp", 500)),
				str(st.get("kind", "")) == "main_hall"
			)

	# 13 doi phong thu phan tang tai Hac Thanh (13 x 30 = 390 quan)
	var posts := [
		# Chan doc & giua doc 24m
		{"type": CombatRules.UnitType.INFANTRY, "pos": Vector3(545.0, 0.0, -116.0), "lvl": 1},
		{"type": CombatRules.UnitType.INFANTRY, "pos": Vector3(465.0, 0.0, -126.0), "lvl": 1},
		# Cung thu sau cong Nam
		{"type": CombatRules.UnitType.ARCHER, "pos": Vector3(418.0, 0.0, -178.0), "lvl": 2},
		{"type": CombatRules.UnitType.ARCHER, "pos": Vector3(442.0, 0.0, -178.0), "lvl": 2},
		# 4 doi Bo binh tuan tra khu pho & quanh ho
		{"type": CombatRules.UnitType.INFANTRY, "pos": Vector3(382.0, 0.0, -236.0), "lvl": 2},
		{"type": CombatRules.UnitType.INFANTRY, "pos": Vector3(478.0, 0.0, -236.0), "lvl": 2},
		{"type": CombatRules.UnitType.INFANTRY, "pos": Vector3(396.0, 0.0, -268.0), "lvl": 2},
		{"type": CombatRules.UnitType.INFANTRY, "pos": Vector3(464.0, 0.0, -268.0), "lvl": 2},
		# 2 doi Ky binh hai ben san tien dinh
		{"type": CombatRules.UnitType.CAVALRY, "pos": Vector3(375.0, 0.0, -206.0), "lvl": 2},
		{"type": CombatRules.UnitType.CAVALRY, "pos": Vector3(485.0, 0.0, -206.0), "lvl": 2},
		# 3 doi Can ve tinh nhue bao ve Dai dien
		{"type": CombatRules.UnitType.INFANTRY, "pos": Vector3(430.0, 0.0, -288.0), "lvl": 3},
		{"type": CombatRules.UnitType.ARCHER, "pos": Vector3(412.0, 0.0, -304.0), "lvl": 3},
		{"type": CombatRules.UnitType.ARCHER, "pos": Vector3(448.0, 0.0, -304.0), "lvl": 3},
	]
	var total_spawned := 0
	for pd in posts:
		var utype := int(pd["type"])
		var apos: Vector3 = pd["pos"]
		var lvl := int(pd["lvl"])
		var sid := brain.create_squad(FACTION_ENEMY, utype, apos, CombatRules.Command.HOLD, CommandCenter.Pool.GARRISON)
		_citadel_squad_ids.append(sid)
		var hp := 60 if utype == CombatRules.UnitType.ARCHER else (130 if utype == CombatRules.UnitType.CAVALRY else 100)
		hp = int(round(float(hp) * CombatRules.level_multiplier(lvl)))
		var rng := 15.0 if utype == CombatRules.UnitType.ARCHER else (1.8 if utype == CombatRules.UnitType.CAVALRY else 1.5)
		var spd := 7.0 if utype == CombatRules.UnitType.CAVALRY else 5.5
		var cd := 1.4 if utype == CombatRules.UnitType.ARCHER else (1.2 if utype == CombatRules.UnitType.CAVALRY else 1.0)
		for slot_i in range(SquadBrain.DEFAULT_SQUAD_SIZE):
			var px := apos.x + float(slot_i % 6) * 1.25 - 3.0
			var pz := apos.z + float(slot_i / 6) * 1.25
			var py := _tgen.walkable_height_at(px, pz) if _tgen != null else CitadelTerrain.PLATEAU_H
			if store.spawn_unit(FACTION_ENEMY, utype, sid, slot_i, px, py, pz, PI, lvl, hp, 10, rng, spd, cd) >= 0:
				total_spawned += 1
	return total_spawned


func step(delta: float, command: int, general_pos: Vector3, camp_center: Vector3, sfx_mgr: Node = null, general_yaw: float = PI, general_moving: bool = true, threat_pos: Vector3 = Vector3(99999.0, 0.0, 99999.0), alert_system: AlertSystem = null, enemy_nodes: Array = []) -> void:
	_last_general_pos = general_pos
	_last_camp_center = camp_center
	var has_threat := threat_pos.x < 90000.0
	for sid in _player_squad_ids:
		if not brain.squads.has(sid):
			continue
		var sq: Dictionary = brain.squads[sid]
		var pool := int(sq.get("pool", CommandCenter.Pool.EXPEDITION))
		var is_exp := (pool == CommandCenter.Pool.EXPEDITION)
		if is_exp:
			sq["command"] = command
		else:
			if bool(sq.get("is_post_squad", false)) and _last_cmd_center != null:
				var csid_p := int(sq.get("cmd_squad_id", -1))
				if csid_p > 0 and _last_cmd_center.squads.has(csid_p):
					var csq_p: Squad = _last_cmd_center.squads[csid_p]
					if csq_p.order_type == Squad.OrderType.GUARD_POST and csq_p.post_id > 0 and _last_cmd_center.posts.has(csq_p.post_id):
						sq["home_anchor"] = _last_cmd_center.posts[csq_p.post_id]["pos"]
						sq["guard_detect_r"] = _last_cmd_center.post_detect_radius(csq_p.post_id) if int(sq.get("resp_alert_id", -1)) < 0 else 0.0
						sq["guard_leash_r"] = _last_cmd_center.post_leash_radius(csq_p.post_id) if int(sq.get("resp_alert_id", -1)) < 0 else 0.0
			var resp_aid := int(sq.get("resp_alert_id", -1))
			var home_anc: Vector3 = sq.get("home_anchor", camp_center)
			var desired: Vector3 = home_anc
			var base_spd := float(sq.get("base_speed", 5.5))
			if resp_aid >= 0:
				var live_apos: Vector3 = sq.get("resp_pos", home_anc)
				if alert_system != null and alert_system.alerts.has(resp_aid):
					live_apos = alert_system.alerts[resp_aid].get("pos", live_apos)
					sq["resp_pos"] = live_apos
				desired = live_apos
				sq["command"] = CombatRules.Command.ADVANCE
				sq["speed"] = base_spd * maxf(1.0, commander_speed_mul)
			elif garrison_mobilized and has_threat and not commander_controlled:
				if not bool(sq.get("is_post_squad", false)) or home_anc.distance_to(threat_pos) < 55.0:
					desired = threat_pos
					sq["command"] = CombatRules.Command.ADVANCE
					sq["speed"] = base_spd
				else:
					sq["command"] = CombatRules.Command.HOLD
					sq["speed"] = base_spd
			else:
				sq["command"] = CombatRules.Command.HOLD
				sq["speed"] = base_spd
			var cur_tgt: Vector3 = sq.get("target_pos", Vector3(99999.0, 0.0, 99999.0))
			if cur_tgt.distance_squared_to(desired) > 4.0:
				brain.set_squad_destination(sid, desired, _base_grid)

	brain.update_expedition_formations(delta, general_pos, general_yaw, _base_grid, general_moving)

	_sfx_window_t += delta
	if _sfx_window_t >= 0.18:
		_sfx_window_t = 0.0
		_sfx_plays_in_window = 0

	_accum += delta
	while _accum >= SIM_DT:
		_accum -= SIM_DT
		sim.step(SIM_DT, true)
		if not enemy_nodes.is_empty():
			_had_node_enemies_in_step = true
			step_node_enemies_combat(SIM_DT, enemy_nodes)
		elif _had_node_enemies_in_step:
			_had_node_enemies_in_step = false
			store.engaging_node.fill(0)
		_sync_player_unit_hp_to_army()
		if _citadel_ref != null and is_instance_valid(_citadel_ref):
			for ev in sim.struct_dmg_events:
				_citadel_ref.take_damage(int(ev["id"]), int(ev["dmg"]))
		if sfx_mgr != null and _sfx_plays_in_window < 3:
			if sim.frame_melee_hits > 0:
				_sfx_plays_in_window += 1
				if sfx_mgr.has_method("play_3d"):
					sfx_mgr.play_3d("sword", general_pos, 55)
			elif sim.frame_arrow_shots > 0:
				_sfx_plays_in_window += 1
				if sfx_mgr.has_method("play_3d"):
					sfx_mgr.play_3d("bow", general_pos, 55)

	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	army_renderer.set_camera(cam)
	var alpha := clampf(_accum / SIM_DT, 0.0, 1.0)
	army_renderer.begin_frame()
	for i in range(store.high_water):
		if store.alive[i] == 0 and store.death_timer[i] <= 0.0:
			continue
		var rx := lerpf(store.prev_x[i], store.pos_x[i], alpha)
		var ry := lerpf(store.prev_y[i], store.pos_y[i], alpha)
		var rz := lerpf(store.prev_z[i], store.pos_z[i], alpha)
		army_renderer.push_unit(store.visual_kind[i], rx, ry, rz, store.yaw[i], float(store.anim_state[i]), store.anim_phase[i], store.hit_flash[i], store.seed_var[i])
	army_renderer.commit_frame()
	projectile_mm.sync_from_sim(sim)
	squad_banners.sync_from_brain(brain, cam.global_position if cam != null else Vector3.ZERO, cam != null)


func query_general_melee_hits(origin: Vector3, facing: Vector3, attack_range: float, dmg: int) -> int:
	var flat_f := Vector2(facing.x, facing.z)
	if flat_f.length_squared() < 0.0001:
		flat_f = Vector2(0.0, -1.0)
	else:
		flat_f = flat_f.normalized()

	var cnt := grid.query_into(origin.x, origin.z, attack_range + 1.0, _query_buf, 48)
	var hits := 0
	var r2 := (attack_range + 0.5) * (attack_range + 0.5)
	for k in range(cnt):
		var idx := _query_buf[k]
		if store.alive[idx] == 0 or store.faction[idx] != FACTION_ENEMY:
			continue
		var dx := store.pos_x[idx] - origin.x
		var dz := store.pos_z[idx] - origin.z
		var d2 := dx * dx + dz * dz
		if d2 > r2:
			continue
		if d2 > 0.01:
			var dir := Vector2(dx, dz).normalized()
			if dir.dot(flat_f) < CombatRules.MELEE_CONE_COS:
				continue
		store.hp[idx] -= dmg
		store.hit_flash[idx] = 1.0
		hits += 1
		if store.hp[idx] <= 0:
			store.kill_unit(idx)
	return hits


func apply_external_aoe_damage(center: Vector3, radius: float, dmg: int, target_faction: int) -> int:
	var cnt := grid.query_into(center.x, center.z, radius + 0.5, _query_buf, 64)
	var hits := 0
	var r2 := radius * radius
	for k in range(cnt):
		var idx := _query_buf[k]
		if store.alive[idx] == 0 or store.faction[idx] != target_faction:
			continue
		var dx := store.pos_x[idx] - center.x
		var dz := store.pos_z[idx] - center.z
		if dx * dx + dz * dz <= r2:
			store.hp[idx] -= dmg
			store.hit_flash[idx] = 1.0
			hits += 1
			if store.hp[idx] <= 0:
				store.kill_unit(idx)
	if target_faction == FACTION_PLAYER:
		_sync_player_unit_hp_to_army()
	return hits


func _sync_player_unit_hp_to_army() -> void:
	if _unit_by_uid.is_empty():
		return
	for i in range(store.high_water):
		var uid := _slot_uid[i]
		if uid <= 0:
			continue
		var u: UnitState = _unit_by_uid.get(uid)
		if u == null:
			_slot_uid[i] = -1
			continue
		if store.alive[i] == 0 or store.hp[i] <= 0:
			u.hp = 0
			_slot_uid[i] = -1
		else:
			u.hp = mini(u.max_hp, store.hp[i])


func count_alive(p_faction: int) -> int:
	var c := 0
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.faction[i] == p_faction:
			c += 1
	return c


static func _default_offset_for(utype: int, idx: int) -> Vector2:
	var side := -1.0 if (idx % 2 == 0) else 1.0
	var row := idx / 2
	if utype == CombatRules.UnitType.ARCHER:
		return Vector2(side * (4.5 + float(row) * 7.5), -6.5 - float(row) * 5.0)
	if utype == CombatRules.UnitType.CAVALRY:
		return Vector2(side * (11.5 + float(row) * 7.0), 1.5 - float(row) * 4.5)
	return Vector2(side * (4.5 + float(row) * 7.5), 7.5 + float(row) * 5.0)


func set_squad_formation_world(cmd_squad_id: int, world_pos: Vector3, cols: int, general_pos: Vector3, cmd_center: CommandCenter) -> Vector2:
	var yaw := brain.smoothed_formation_yaw
	var fwd := Vector2(sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), sin(yaw))
	var d := Vector2(world_pos.x - general_pos.x, world_pos.z - general_pos.z)
	if d.length() > 42.0:
		d = d.normalized() * 42.0
	var offset := Vector2(d.dot(right), d.dot(fwd))
	if cmd_center != null and cmd_center.squads.has(cmd_squad_id):
		var csq: Squad = cmd_center.squads[cmd_squad_id]
		csq.formation_offset = offset
		csq.formation_cols = clampi(cols, 3, 12)
		csq.has_custom_formation = true
	for sid in _player_squad_ids:
		if brain.squads.has(sid) and int(brain.squads[sid].get("cmd_squad_id", -1)) == cmd_squad_id:
			brain.squads[sid]["formation_offset"] = offset
			brain.squads[sid]["formation_cols"] = clampi(cols, 3, 12)
			brain.squads[sid]["has_custom_formation"] = true
			brain.squads[sid]["detached"] = false
	return offset


func reset_custom_formations(cmd_center: CommandCenter) -> void:
	if cmd_center != null:
		for sid_c in cmd_center.squads.keys():
			var csq: Squad = cmd_center.squads[sid_c]
			csq.has_custom_formation = false
			csq.formation_offset = Vector2.ZERO
			csq.formation_cols = 6
	if _last_army != null:
		sync_player_army(_last_army, cmd_center, _last_general_pos, _last_camp_center)


func get_expedition_squad_infos() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sid in _player_squad_ids:
		if not brain.squads.has(sid):
			continue
		var sq: Dictionary = brain.squads[sid]
		if int(sq.get("pool", CommandCenter.Pool.EXPEDITION)) != CommandCenter.Pool.EXPEDITION:
			continue
		var c_sid := int(sq.get("cmd_squad_id", -1))
		if c_sid <= 0:
			continue
		out.append({
			"brain_sid": sid,
			"cmd_sid": c_sid,
			"unit_type": int(sq.get("unit_type", CombatRules.UnitType.INFANTRY)),
			"alive_count": int(sq.get("alive_count", 0)),
			"cols": int(sq.get("formation_cols", 6)),
			"anchor": sq.get("anchor", Vector3.ZERO),
		})
	return out


func detach_squad_to(cmd_squad_id: int, target_pos: Vector3) -> bool:
	var found := false
	for sid in _player_squad_ids:
		if not brain.squads.has(sid):
			continue
		var sq: Dictionary = brain.squads[sid]
		if int(sq.get("cmd_squad_id", -1)) == cmd_squad_id:
			sq["detached"] = true
			brain.set_squad_destination(sid, target_pos, _base_grid)
			found = true
	return found


func reattach_all_squads() -> int:
	var count := 0
	for sid in _player_squad_ids:
		if brain.squads.has(sid) and bool(brain.squads[sid].get("detached", false)):
			brain.squads[sid]["detached"] = false
			count += 1
	return count


func get_map_squad_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	for sid in brain.squads.keys():
		var sq: Dictionary = brain.squads[sid]
		var cnt := int(sq.get("alive_count", 0))
		if cnt <= 0:
			continue
		markers.append({
			"brain_sid": int(sid),
			"cmd_sid": int(sq.get("cmd_squad_id", sid)),
			"faction": int(sq.get("faction", 0)),
			"unit_type": int(sq.get("unit_type", 1)),
			"count": cnt,
			"pos": sq.get("centroid", sq.get("anchor", Vector3.ZERO)),
			"detached": bool(sq.get("detached", false)),
		})
	return markers


func get_active_raid_clusters() -> Array[Dictionary]:
	var clusters: Array[Dictionary] = []
	for sid in _raid_squad_ids:
		if not brain.squads.has(sid):
			continue
		var sq: Dictionary = brain.squads[sid]
		var cnt := int(sq.get("alive_count", 0))
		if cnt <= 0:
			continue
		var cpos: Vector3 = sq.get("centroid", sq.get("anchor", Vector3.ZERO))
		if cpos == Vector3.ZERO:
			cpos = sq.get("anchor", Vector3.ZERO)
		var ut := int(sq.get("unit_type", CombatRules.UnitType.INFANTRY))
		clusters.append({
			"id": - 2000 - int(sid),
			"brain_sid": int(sid),
			"position": cpos,
			"radius": 1.6,
			"hp": maxi(1, int(sq.get("hp_sum", cnt * 60))),
			"count": cnt,
			"type": ut,
			"returning": false,
			"is_raider": true,
			"power": float(cnt) * (5.5 if ut == CombatRules.UnitType.ARCHER else 6.5),
		})
	return clusters


func fill_player_unit_positions(out_map: Dictionary) -> void:
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.faction[i] == FACTION_PLAYER:
			var uid := _slot_uid[i]
			if uid > 0:
				out_map[uid] = Vector3(store.pos_x[i], store.pos_y[i], store.pos_z[i])


func ally_power_near(pos: Vector3, radius: float = 28.0) -> float:
	var total := 0.0
	var r2 := radius * radius
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.faction[i] == FACTION_PLAYER:
			var dx := store.pos_x[i] - pos.x
			var dz := store.pos_z[i] - pos.z
			if dx * dx + dz * dz <= r2:
				total += Power.unit_power(store.unit_type[i], store.unit_level[i], 0, 0, false)
	return total


func step_node_enemies_combat(dt: float, enemy_nodes: Array) -> void:
	var prev_eng := store.engaging_node.duplicate()
	store.engaging_node.fill(0)
	if enemy_nodes.is_empty():
		return

	var live_enemies: Array[Enemy] = []
	var live_pos: Array[Vector3] = []
	var live_att_cnt := PackedInt32Array()
	for e_var in enemy_nodes:
		if not is_instance_valid(e_var):
			continue
		var e: Enemy = e_var as Enemy
		if e == null or e.unit_state.is_down():
			continue
		var ep: Vector3 = e.global_position if e.is_inside_tree() else e.position
		live_enemies.append(e)
		live_pos.append(ep)
	var m_cnt := live_enemies.size()
	if m_cnt == 0:
		return
	live_att_cnt.resize(m_cnt)
	live_att_cnt.fill(0)

	_node_stamp_counter += 1
	var stamp := _node_stamp_counter
	var candidate_units := PackedInt32Array()
	for ei in range(m_cnt):
		var ep_q: Vector3 = live_pos[ei]
		var qcnt := grid.query_into(ep_q.x, ep_q.z, 16.5, _query_buf, 40)
		for k in range(qcnt):
			var idx := _query_buf[k]
			if _node_visit_stamp[idx] == stamp:
				continue
			_node_visit_stamp[idx] = stamp
			if store.alive[idx] == 1 and store.faction[idx] == FACTION_PLAYER:
				candidate_units.append(idx)

	if candidate_units.is_empty():
		return

	var cell_head := grid.cell_head
	var unit_next := grid.unit_next
	var gw := SpatialGrid.GRID_W
	var gh := SpatialGrid.GRID_H
	var x_min := SpatialGrid.X_MIN
	var z_min := SpatialGrid.Z_MIN
	var inv_cell := SpatialGrid.INV_CELL

	# Moi linh chi xu ly TOI DA 1 LAN / tick voi toc do chay binh thuong (1x move_speed) + tach hang xom mem -> TUYET DOI KHONG DICH CHUYEN TUC THOI!
	for u_i in range(candidate_units.size()):
		var idx := candidate_units[u_i]
		if store.alive[idx] == 0:
			continue
		var cur_t := store.target_unit[idx]
		if cur_t >= 0 and store.alive[cur_t] == 1:
			continue

		var sq_idx := store.squad_id[idx]
		var sq_d: Dictionary = brain.squads.get(sq_idx, {})
		var sq_cmd := int(sq_d.get("command", CombatRules.Command.ADVANCE))
		if sq_cmd == CombatRules.Command.RETREAT:
			continue
		var is_exp := int(sq_d.get("pool", CommandCenter.Pool.EXPEDITION)) == CommandCenter.Pool.EXPEDITION
		var exp_hold := is_exp and sq_cmd == CombatRules.Command.HOLD
		if is_exp and not sq_d.is_empty():
			var anc_v: Vector3 = sq_d.get("anchor", Vector3.ZERO)
			var adx := store.pos_x[idx] - anc_v.x
			var adz := store.pos_z[idx] - anc_v.z
			if adx * adx + adz * adz > 1024.0:
				continue

		var ut := store.unit_type[idx]
		var px := store.pos_x[idx]
		var pz := store.pos_z[idx]
		var max_r := (store.atk_range[idx] + 1.0) if exp_hold else (16.0 if ut == CombatRules.UnitType.ARCHER else 14.5)
		var max_r2 := max_r * max_r

		var best_ei := -1
		var best_d2 := INF
		var fb_ei := -1
		var fb_d2 := INF
		for ei in range(m_cnt):
			var e_cand: Enemy = live_enemies[ei]
			if e_cand.unit_state.is_down():
				continue
			var ep_c: Vector3 = live_pos[ei]
			var ddx := ep_c.x - px
			var ddz := ep_c.z - pz
			var d2 := ddx * ddx + ddz * ddz
			if d2 > max_r2:
				continue
			if live_att_cnt[ei] < 3:
				if d2 < best_d2:
					best_d2 = d2
					best_ei = ei
			elif d2 < fb_d2:
				fb_d2 = d2
				fb_ei = ei

		var chosen_ei := best_ei if best_ei >= 0 else fb_ei
		if chosen_ei < 0:
			continue
		live_att_cnt[chosen_ei] += 1

		var e_tgt: Enemy = live_enemies[chosen_ei]
		var ep_t: Vector3 = live_pos[chosen_ei]
		var dx := ep_t.x - px
		var dz := ep_t.z - pz
		var dist := sqrt(dx * dx + dz * dz)
		var eff_r := store.atk_range[idx] + e_tgt.body_radius + 0.45

		if dist <= eff_r:
			store.engaging_node[idx] = 1
			store.yaw[idx] = atan2(dx, -dz)
			if store.cd_rem[idx] <= 0.0:
				store.cd_rem[idx] = store.cooldown[idx]
				store.anim_state[idx] = UnitStore.AnimState.ATTACK
				store.anim_phase[idx] = 0.0
				var lut_i := clampi(ut - 1, 0, 2) * 12 + (maxi(1, store.unit_level[idx]) - 1) * 4 + clampi(e_tgt.unit_state.type, 0, 3)
				var dmg := maxi(6, sim.dmg_lut[lut_i])
				if ut == CombatRules.UnitType.ARCHER:
					sim._spawn_arrow(px, store.pos_y[idx] + 1.25, pz, ep_t.x, ep_t.y + 0.9, ep_t.z, -1, 0, dist)
					sim.frame_arrow_shots += 1
				else:
					sim.frame_melee_hits += 1
				e_tgt.take_damage(dmg)
				CombatFX.update_overhead_hp(e_tgt, e_tgt.unit_state.hp, e_tgt.unit_state.max_hp)
				if e_tgt.unit_state.is_down():
					e_tgt.visible = false
			elif store.anim_state[idx] == UnitStore.AnimState.ATTACK:
				store.anim_phase[idx] = minf(1.0, store.anim_phase[idx] + dt * 3.2)
				if store.anim_phase[idx] >= 0.98:
					store.anim_state[idx] = UnitStore.AnimState.IDLE
		elif not exp_hold and ut != CombatRules.UnitType.ARCHER and dist > 0.05:
			store.engaging_node[idx] = 1
			if prev_eng[idx] == 0:
				store.yaw[idx] = atan2(dx, -dz)
				store.anim_state[idx] = UnitStore.AnimState.RUN
				continue
			var spd := store.move_speed[idx]
			var step_d := minf(maxf(0.0, dist - (e_tgt.body_radius + 0.85)), spd * dt)
			var vx := (dx / dist) * (step_d / maxf(0.001, dt))
			var vz := (dz / dist) * (step_d / maxf(0.001, dt))

			# Tach mem voi cac linh xung quanh de vay quanh quai tu nhien, khong chong khit len nhau
			var cx := clampi(int((px - x_min) * inv_cell), 0, gw - 1)
			var cz := clampi(int((pz - z_min) * inv_cell), 0, gh - 1)
			var j := cell_head[cz * gw + cx]
			var sep_x := 0.0
			var sep_z := 0.0
			var checked := 0
			while j >= 0 and checked < 6:
				if j != idx:
					var sdx := px - store.pos_x[j]
					var sdz := pz - store.pos_z[j]
					var sd2 := sdx * sdx + sdz * sdz
					if sd2 > 0.0001 and sd2 < 1.15:
						var sd := sqrt(sd2)
						var push := (1.08 - sd) * 3.2
						sep_x += (sdx / sd) * push
						sep_z += (sdz / sd) * push
					checked += 1
				j = unit_next[j]

			var total_vx := vx + sep_x
			var total_vz := vz + sep_z
			var v_len2 := total_vx * total_vx + total_vz * total_vz
			var max_spd := spd * 1.15
			if v_len2 > max_spd * max_spd:
				var sc_v := max_spd / sqrt(v_len2)
				total_vx *= sc_v
				total_vz *= sc_v
			var nx := px + total_vx * dt
			var nz := pz + total_vz * dt
			store.pos_x[idx] = nx
			store.pos_z[idx] = nz
			if _tgen != null:
				store.pos_y[idx] = _tgen.walkable_height_at(nx, nz)
			store.yaw[idx] = atan2(dx, -dz)
			store.anim_state[idx] = UnitStore.AnimState.RUN


func step_raid_building_attacks(dt: float, target_bldgs: Array, attack_cb: Callable, camp_center: Vector3) -> void:
	if _raid_squad_ids.is_empty() or target_bldgs.is_empty():
		return
	_raid_bldg_atk_timer += dt
	if _raid_bldg_atk_timer < 0.9:
		return
	_raid_bldg_atk_timer = 0.0
	for sid in _raid_squad_ids:
		if not brain.squads.has(sid):
			continue
		var sq: Dictionary = brain.squads[sid]
		var alive_cnt := int(sq.get("alive_count", 0))
		if alive_cnt <= 0:
			continue
		var cpos: Vector3 = sq.get("centroid", sq.get("anchor", Vector3.ZERO))
		if cpos == Vector3.ZERO:
			cpos = sq.get("anchor", Vector3.ZERO)
		# Neu co quan phong thu o ngay gan (<= 6.5m), uu tien danh linh phong thu truoc
		var def_cnt := grid.query_enemy_into(cpos.x, cpos.z, 6.5, FACTION_ENEMY, store.faction, store.alive, _query_buf, 4)
		if def_cnt > 0:
			continue
		var best_bid := -1
		var best_d := 7.0
		var best_ruined := false
		for b_entry in target_bldgs:
			var bp: Vector3 = b_entry["pos"]
			var brad := float(b_entry.get("radius", 1.5))
			var d := Vector2(bp.x - cpos.x, bp.z - cpos.z).length() - brad
			if d < best_d:
				best_d = d
				best_bid = int(b_entry["id"])
				best_ruined = bool(b_entry.get("ruined", false))
		if best_bid > 0 and not best_ruined and attack_cb.is_valid():
			var b_dmg := clampi(alive_cnt * 3, 8, 75)
			attack_cb.call(best_bid, b_dmg)
		elif int(sq.get("wp_idx", 0)) >= (sq.get("waypoints", []) as Array).size() and cpos.distance_to(camp_center) > 6.0:
			brain.set_squad_destination(sid, camp_center, _base_grid)


func get_citadel_siege_status() -> Dictionary:
	var mh_hp := 6000
	var mh_max := 6000
	var destroyed := 0
	var total_s := 0
	var conquered := false
	if _citadel_ref != null and is_instance_valid(_citadel_ref):
		conquered = _citadel_ref.conquered
		mh_hp = _citadel_ref.main_hall_hp
		total_s = _citadel_ref.structures.size()
		for st in _citadel_ref.structures:
			if str(st.get("kind", "")) == "main_hall":
				mh_max = int(st.get("max_hp", 6000))
				mh_hp = int(st.get("hp", 0))
			if not bool(st.get("alive", true)):
				destroyed += 1
	return {
		"main_hall_hp": mh_hp,
		"main_hall_max_hp": mh_max,
		"enemy_alive": count_alive(FACTION_ENEMY),
		"enemy_total": 390,
		"destroyed_structs": destroyed,
		"total_structs": total_s,
		"conquered": conquered,
	}


func spawn_mass_raid_wave(spawn_pos: Vector3, melee_count: int, ranged_count: int, target_camp: Vector3) -> int:
	var spawned := 0
	var batches := [
		[CombatRules.UnitType.INFANTRY, melee_count],
		[CombatRules.UnitType.ARCHER, ranged_count],
	]
	for b in batches:
		var utype: int = int(b[0])
		var rem: int = int(b[1])
		while rem > 0:
			var take := mini(SquadBrain.DEFAULT_SQUAD_SIZE, rem)
			rem -= take
			var sid := brain.create_squad(FACTION_ENEMY, utype, spawn_pos, CombatRules.Command.ADVANCE, CommandCenter.Pool.EXPEDITION)
			brain.squads[sid]["detached"] = true
			_raid_squad_ids.append(sid)
			var hp := 50 if utype == CombatRules.UnitType.ARCHER else 80
			var rng := 9.0 if utype == CombatRules.UnitType.ARCHER else 1.5
			var spd := 3.8 if utype == CombatRules.UnitType.ARCHER else 4.2
			var cd := 1.6 if utype == CombatRules.UnitType.ARCHER else 1.2
			for slot_i in range(take):
				var px := spawn_pos.x + float(slot_i % 6) * 1.3 - 3.2
				var pz := spawn_pos.z + float(slot_i / 6) * 1.3
				var py := _tgen.walkable_height_at(px, pz) if _tgen != null else 0.0
				if store.spawn_unit(FACTION_ENEMY, utype, sid, slot_i, px, py, pz, 0.0, 1, hp, 8, rng, spd, cd) >= 0:
					spawned += 1
			brain.set_squad_destination(sid, target_camp, _base_grid)
	if spawned > 0:
		set_garrison_mobilized(true)
	return spawned


func count_active_raiders() -> int:
	var cnt := 0
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.faction[i] == FACTION_ENEMY and (store.squad_id[i] in _raid_squad_ids):
			cnt += 1
	return cnt


func has_active_raid_units() -> bool:
	return count_active_raiders() > 0


func try_tower_shot(tower_pos: Vector3, max_range: float, dmg: int) -> Vector3:
	var cnt := grid.query_into(tower_pos.x, tower_pos.z, max_range, _query_buf, 48)
	var best_idx := -1
	var best_d2 := max_range * max_range
	for k in range(cnt):
		var idx := _query_buf[k]
		if store.alive[idx] == 0 or store.faction[idx] != FACTION_ENEMY:
			continue
		var dx := store.pos_x[idx] - tower_pos.x
		var dz := store.pos_z[idx] - tower_pos.z
		var d2 := dx * dx + dz * dz
		if d2 <= best_d2:
			best_d2 = d2
			best_idx = idx
	if best_idx < 0:
		return Vector3(99999.0, 0.0, 99999.0)
	var tx := store.pos_x[best_idx]
	var ty := store.pos_y[best_idx]
	var tz := store.pos_z[best_idx]
	sim._spawn_arrow(tower_pos.x, tower_pos.y + 2.5, tower_pos.z, tx, ty + 0.9, tz, best_idx, dmg, sqrt(best_d2))
	return Vector3(tx, ty, tz)


func clear_raid_enemies() -> void:
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.faction[i] == FACTION_ENEMY and (store.squad_id[i] in _raid_squad_ids):
			store.kill_unit(i)
			store.recycle_dead_unit(i)
	for sid in _raid_squad_ids:
		brain.squads.erase(sid)
	_raid_squad_ids.clear()


func clear_citadel_enemies() -> void:
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.faction[i] == FACTION_ENEMY and (store.squad_id[i] in _citadel_squad_ids):
			store.kill_unit(i)
			store.recycle_dead_unit(i)
	for sid in _citadel_squad_ids:
		brain.squads.erase(sid)
	_citadel_squad_ids.clear()
	sim.clear_structures()
