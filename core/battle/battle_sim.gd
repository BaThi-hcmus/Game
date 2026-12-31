class_name BattleSim
extends RefCounted

## Mo phong chien dau cap Dai Quan (30 Hz):
## - Chia pha tim muc tieu (5 Hz) qua SpatialGrid + gioi han <= 3 nguoi vay 1 linh.
## - Bang tra sat thuong tinh san theo CombatRules.damage (O(1)).
## - Hang doi ten ban theo loat (Arrow Queue, toi da 1024 mui ten).
## - Ho tro danh pha Cong trinh / Dai dien Hac Thanh (StructureTarget).

const MAX_ARROWS := 1024
const MAX_ATTACKERS_PER_UNIT := 3

var store: UnitStore
var grid: SpatialGrid
var brain: SquadBrain
var tgen: TerrainGen
var base_grid: BaseGrid

var tick_count: int = 0
var dmg_lut := PackedInt32Array() # [faction * 36 + att_type_0_2 * 12 + (lvl-1)*4 + tgt_type]
var _weapons := [[0, 0, 0, 0], [0, 0, 0, 0]] # [faction][unit_type] -> weapon_lvl

# Arrow ring buffer (SoA)
var arrow_active := PackedByteArray()
var arrow_x0 := PackedFloat32Array()
var arrow_y0 := PackedFloat32Array()
var arrow_z0 := PackedFloat32Array()
var arrow_x1 := PackedFloat32Array()
var arrow_y1 := PackedFloat32Array()
var arrow_z1 := PackedFloat32Array()
var arrow_elapsed := PackedFloat32Array()
var arrow_dur := PackedFloat32Array()
var arrow_target := PackedInt32Array()
var arrow_dmg := PackedInt32Array()
var active_arrow_count: int = 0
var _arrow_cursor: int = 0

# Structure targets (VD: Dai dien Hac Thanh, Thap canh, Cong trinh nguoi choi)
var structs: Array[Dictionary] = []
var struct_dmg_events: Array[Dictionary] = [] # {"id": int, "dmg": int}
var frame_melee_hits: int = 0
var frame_arrow_shots: int = 0

var _scan_buf := PackedInt32Array()


func _init(p_store: UnitStore = null, p_grid: SpatialGrid = null, p_brain: SquadBrain = null) -> void:
	store = p_store if p_store != null else UnitStore.new()
	grid = p_grid if p_grid != null else SpatialGrid.new(store.capacity)
	brain = p_brain if p_brain != null else SquadBrain.new()
	_scan_buf.resize(40)
	_alloc_arrows()
	rebuild_damage_lut()


func _alloc_arrows() -> void:
	arrow_active.resize(MAX_ARROWS)
	arrow_active.fill(0)
	arrow_x0.resize(MAX_ARROWS)
	arrow_y0.resize(MAX_ARROWS)
	arrow_z0.resize(MAX_ARROWS)
	arrow_x1.resize(MAX_ARROWS)
	arrow_y1.resize(MAX_ARROWS)
	arrow_z1.resize(MAX_ARROWS)
	arrow_elapsed.resize(MAX_ARROWS)
	arrow_dur.resize(MAX_ARROWS)
	arrow_target.resize(MAX_ARROWS)
	arrow_dmg.resize(MAX_ARROWS)


func set_weapon_level(p_faction: int, p_type: int, wpn_lvl: int) -> void:
	if p_faction >= 0 and p_faction <= 1 and p_type >= 0 and p_type <= 3:
		_weapons[p_faction][p_type] = clampi(wpn_lvl, 0, 3)
		rebuild_damage_lut()


func rebuild_damage_lut() -> void:
	dmg_lut.resize(72)
	var base_by_type := {
		CombatRules.UnitType.INFANTRY: 10,
		CombatRules.UnitType.ARCHER: 9,
		CombatRules.UnitType.CAVALRY: 14,
	}
	for fac in range(2):
		for att_i in range(3):
			var att_type := att_i + 1
			var base_d: int = base_by_type.get(att_type, 10)
			var wpn: int = _weapons[fac][att_type]
			for lvl in range(1, 4):
				for tgt_t in range(4):
					var idx := fac * 36 + att_i * 12 + (lvl - 1) * 4 + tgt_t
					dmg_lut[idx] = CombatRules.damage(base_d, lvl, att_type, tgt_t, wpn)


func register_structure(sid: int, p_faction: int, pos: Vector3, radius: float, hp: int, is_main_hall: bool = false) -> void:
	structs.append({
		"id": sid,
		"faction": p_faction,
		"x": pos.x,
		"y": pos.y,
		"z": pos.z,
		"radius": radius,
		"hp": hp,
		"max_hp": hp,
		"alive": hp > 0,
		"is_main_hall": is_main_hall,
		"pending_dmg": 0,
	})


func clear_structures() -> void:
	structs.clear()
	struct_dmg_events.clear()


func step(dt: float, enforce_citadel_bounds: bool = true) -> void:
	tick_count += 1
	frame_melee_hits = 0
	frame_arrow_shots = 0
	struct_dmg_events.clear()

	store.save_prev_positions()
	grid.rebuild(store)
	brain.step_movement(dt, store, grid, tgen, base_grid, enforce_citadel_bounds)
	_step_combat(dt, enforce_citadel_bounds)
	_step_arrows(dt)
	_flush_struct_damage()


func _step_combat(dt: float, enforce_citadel_bounds: bool) -> void:
	var n := store.high_water
	var al := store.alive
	var fac_arr := store.faction
	var ut_arr := store.unit_type
	var lvl_arr := store.unit_level
	var px_arr := store.pos_x
	var py_arr := store.pos_y
	var pz_arr := store.pos_z
	var yaw_arr := store.yaw
	var rng_arr := store.atk_range
	var spd_arr := store.move_speed
	var cd_arr := store.cooldown
	var cd_rem := store.cd_rem
	var hp_arr := store.hp
	var hf_arr := store.hit_flash
	var anim_arr := store.anim_state
	var ph_arr := store.anim_phase
	var tgt_u := store.target_unit
	var tgt_s := store.target_struct
	var att_cnt := store.attacker_count
	var sid_arr := store.squad_id
	var sq_map := brain.squads

	var has_qcache := (tgen != null and tgen._cache_ready)
	var qcache := tgen._quant_cache if has_qcache else PackedFloat32Array()
	var cache_x_min := TerrainGen.CACHE_X_MIN
	var cache_z_min := TerrainGen.CACHE_Z_MIN
	var cache_w_max := TerrainGen.CACHE_W - 1
	var cache_h_max := TerrainGen.CACHE_H - 1
	var cache_w := TerrainGen.CACHE_W

	var phase_slot := tick_count % 6
	var has_structs := not structs.is_empty()
	var check_elev := (tgen != null)

	var last_sid := -999
	var sq_cmd := CombatRules.Command.ADVANCE
	var sq_is_exp := false
	var sq_ax := 0.0
	var sq_az := 0.0
	var sq_has_anc := false
	var sq_det_r := 0.0
	var sq_leash_r := 0.0

	for i in range(n):
		if al[i] == 0:
			continue

		if cd_rem[i] > 0.0:
			cd_rem[i] = maxf(0.0, cd_rem[i] - dt)

		var sid := sid_arr[i]
		if sid != last_sid:
			last_sid = sid
			var sq_d: Dictionary = sq_map.get(sid, {})
			if sq_d.is_empty():
				sq_cmd = CombatRules.Command.ADVANCE
				sq_is_exp = false
				sq_has_anc = false
				sq_det_r = 0.0
				sq_leash_r = 0.0
			else:
				sq_cmd = int(sq_d.get("command", CombatRules.Command.ADVANCE))
				sq_is_exp = (int(sq_d.get("pool", CommandCenter.Pool.EXPEDITION)) == CommandCenter.Pool.EXPEDITION) and (int(sq_d.get("faction", 0)) == 0)
				var anc_v: Vector3 = sq_d.get("anchor", Vector3.ZERO)
				sq_ax = anc_v.x
				sq_az = anc_v.z
				sq_has_anc = true
				sq_det_r = float(sq_d.get("guard_detect_r", 0.0))
				sq_leash_r = float(sq_d.get("guard_leash_r", 0.0))

		# Lenh RUT LUI [3]: lap tuc bo moi muc tieu (linh & cong trinh) de rut theo Doi hinh / Tuong!
		if sq_cmd == CombatRules.Command.RETREAT:
			var old_t := tgt_u[i]
			if old_t >= 0:
				att_cnt[old_t] = maxi(0, att_cnt[old_t] - 1)
				tgt_u[i] = -1
			tgt_s[i] = -1
			continue

		var my_fac := fac_arr[i]
		var my_type := ut_arr[i]
		var px := px_arr[i]
		var py := py_arr[i]
		var pz := pz_arr[i]
		var exp_hold := sq_is_exp and sq_cmd == CombatRules.Command.HOLD
		if exp_hold:
			tgt_s[i] = -1

		# Neu linh Vien Chinh bi tut qua xa (>32m) so voi Doi hinh cua Tuong, bo muc tieu de tap hop lai
		if sq_is_exp and sq_has_anc:
			var adx := px - sq_ax
			var adz := pz - sq_az
			if adx * adx + adz * adz > 1024.0:
				var far_t := tgt_u[i]
				if far_t >= 0:
					att_cnt[far_t] = maxi(0, att_cnt[far_t] - 1)
					tgt_u[i] = -1
				tgt_s[i] = -1
				continue

		# 1. Chia pha tim muc tieu (5 Hz)
		var cur_t := tgt_u[i]
		if cur_t >= 0 and al[cur_t] == 0:
			tgt_u[i] = -1
			cur_t = -1

		if (i % 6) == phase_slot:
			var need_retarget := (cur_t < 0)
			if not need_retarget:
				var dx_c := px_arr[cur_t] - px
				var dz_c := pz_arr[cur_t] - pz
				var dy_c := absf(py_arr[cur_t] - py) if check_elev else 0.0
				var leash := (rng_arr[i] + 1.0) if exp_hold else (maxf(sq_leash_r, 28.0 if my_type == CombatRules.UnitType.ARCHER else 20.0))
				if dx_c * dx_c + dz_c * dz_c > leash * leash or dy_c > 6.5:
					att_cnt[cur_t] = maxi(0, att_cnt[cur_t] - 1)
					tgt_u[i] = -1
					cur_t = -1
					need_retarget = true
				elif sq_leash_r > 0.0 and sq_has_anc:
					var pdx := px - sq_ax
					var pdz := pz - sq_az
					if pdx * pdx + pdz * pdz > sq_leash_r * sq_leash_r:
						att_cnt[cur_t] = maxi(0, att_cnt[cur_t] - 1)
						tgt_u[i] = -1
						cur_t = -1
						need_retarget = false

			if need_retarget:
				var base_sr := 18.0 if my_type == CombatRules.UnitType.ARCHER else 12.0
				var search_r := (rng_arr[i] + 0.8) if exp_hold else maxf(base_sr, sq_det_r)
				var my_in_cit_wall := false
				var check_cit_barrier := enforce_citadel_bounds and px > 290.0 and px < 570.0 and pz > -380.0 and pz < -130.0
				var near_south_gate := false
				if check_cit_barrier:
					my_in_cit_wall = SquadBrain._citadel_wall_norm(px, pz) < 1.0
					near_south_gate = (absf(px - 430.0) <= 9.0 and pz > -182.0 and pz < -154.0)
				var cnt := grid.query_enemy_into(px, pz, search_r, my_fac, fac_arr, al, _scan_buf, 16)
				var best_j := -1
				var best_d2 := INF
				var fallback_j := -1
				var fallback_d2 := INF
				for k in range(cnt):
					var j := _scan_buf[k]
					if check_elev and absf(py_arr[j] - py) > 5.8:
						continue
					var ddx := px_arr[j] - px
					var ddz := pz_arr[j] - pz
					var d2 := ddx * ddx + ddz * ddz
					if d2 > search_r * search_r:
						continue
					if check_cit_barrier and not near_south_gate and my_type != CombatRules.UnitType.ARCHER:
						if (SquadBrain._citadel_wall_norm(px_arr[j], pz_arr[j]) < 1.0) != my_in_cit_wall:
							continue
					if att_cnt[j] < MAX_ATTACKERS_PER_UNIT:
						if d2 < best_d2:
							best_d2 = d2
							best_j = j
					elif d2 < fallback_d2:
						fallback_d2 = d2
						fallback_j = j
				var chosen := best_j if best_j >= 0 else fallback_j
				if chosen >= 0:
					tgt_u[i] = chosen
					tgt_s[i] = -1
					att_cnt[chosen] += 1
					cur_t = chosen
				elif has_structs and not exp_hold:
					var best_s := -1
					var best_sd := INF
					for si in range(structs.size()):
						var st: Dictionary = structs[si]
						if not bool(st["alive"]) or int(st["faction"]) == my_fac:
							continue
						if check_elev and absf(float(st.get("y", py)) - py) > 6.5:
							continue
						var st_x := float(st["x"])
						var st_z := float(st["z"])
						if check_cit_barrier and not near_south_gate and my_type != CombatRules.UnitType.ARCHER:
							if (SquadBrain._citadel_wall_norm(st_x, st_z) < 1.0) != my_in_cit_wall:
								continue
						var sdx := st_x - px
						var sdz := st_z - pz
						var sd := sqrt(sdx * sdx + sdz * sdz) - float(st["radius"])
						if sd <= 22.0 and sd < best_sd:
							best_sd = sd
							best_s = si
					tgt_s[i] = best_s

		# 2. Xu ly giao chien voi linh dich
		if cur_t >= 0:
			var tx := px_arr[cur_t]
			var tz := pz_arr[cur_t]
			var dx := tx - px
			var dz := tz - pz
			var d2 := dx * dx + dz * dz
			var eff_r := rng_arr[i] + 0.45
			if d2 <= eff_r * eff_r:
				if cd_rem[i] <= 0.0:
					yaw_arr[i] = atan2(dx, -dz)
					cd_rem[i] = cd_arr[i]
					anim_arr[i] = UnitStore.AnimState.ATTACK
					ph_arr[i] = 0.0
					var lut_i := my_fac * 36 + clampi(my_type - 1, 0, 2) * 12 + (lvl_arr[i] - 1) * 4 + ut_arr[cur_t]
					var dmg := dmg_lut[lut_i]
					if my_type == CombatRules.UnitType.ARCHER:
						_spawn_arrow(px, py_arr[i] + 1.25, pz, tx, py_arr[cur_t] + 0.9, tz, cur_t, dmg, sqrt(d2))
						frame_arrow_shots += 1
					else:
						hp_arr[cur_t] -= dmg
						hf_arr[cur_t] = 1.0
						frame_melee_hits += 1
						if hp_arr[cur_t] <= 0:
							att_cnt[cur_t] = maxi(0, att_cnt[cur_t] - 1)
							store.kill_unit(cur_t)
							tgt_u[i] = -1
				else:
					if anim_arr[i] == UnitStore.AnimState.ATTACK:
						ph_arr[i] = minf(1.0, ph_arr[i] + dt * 3.2)
						if ph_arr[i] >= 0.98:
							anim_arr[i] = UnitStore.AnimState.IDLE
			else:
				if exp_hold:
					att_cnt[cur_t] = maxi(0, att_cnt[cur_t] - 1)
					tgt_u[i] = -1
					continue
				var d := sqrt(d2)
				var spd := spd_arr[i]
				var nx := px + (dx / d) * spd * dt
				var nz := pz + (dz / d) * spd * dt
				if enforce_citadel_bounds and nx > 255.0 and nx < 610.0 and nz > -360.0 and nz < -105.0:
					var cl := SquadBrain._enforce_static_bounds(nx, nz, px, pz)
					nx = cl.x
					nz = cl.y
				px_arr[i] = nx
				pz_arr[i] = nz
				if has_qcache and (nx < -3.0 or nx > 197.0 or nz < -49.0 or nz > -17.0):
					var t_ix := int(nx + 0.5) - cache_x_min
					var t_iz := int(nz + 0.5) - cache_z_min
					if t_ix >= 0 and t_ix <= cache_w_max and t_iz >= 0 and t_iz <= cache_h_max:
						py_arr[i] = qcache[t_iz * cache_w + t_ix]
				elif tgen != null:
					py_arr[i] = tgen.walkable_height_at(nx, nz)
				yaw_arr[i] = atan2(dx, -dz)
				anim_arr[i] = UnitStore.AnimState.RUN
			continue

		# 3. Xu ly danh cong trinh (VD: Dai dien Hac Thanh)
		var si := tgt_s[i]
		if si >= 0 and si < structs.size():
			var st: Dictionary = structs[si]
			if not bool(st["alive"]):
				tgt_s[i] = -1
				continue
			var sx := float(st["x"])
			var sz := float(st["z"])
			var sr := float(st["radius"])
			var dx := sx - px
			var dz := sz - pz
			var d := sqrt(dx * dx + dz * dz)
			var dist_edge := maxf(0.0, d - sr)
			if dist_edge <= rng_arr[i] + 0.4:
				yaw_arr[i] = atan2(dx, -dz)
				if cd_rem[i] <= 0.0:
					cd_rem[i] = cd_arr[i]
					anim_arr[i] = UnitStore.AnimState.ATTACK
					ph_arr[i] = 0.0
					var lut_s := my_fac * 36 + clampi(my_type - 1, 0, 2) * 12 + (lvl_arr[i] - 1) * 4
					var sdmg := dmg_lut[lut_s]
					st["pending_dmg"] = int(st["pending_dmg"]) + sdmg
					frame_melee_hits += 1
				elif anim_arr[i] == UnitStore.AnimState.ATTACK:
					ph_arr[i] = minf(1.0, ph_arr[i] + dt * 3.2)
					if ph_arr[i] >= 0.98:
						anim_arr[i] = UnitStore.AnimState.IDLE
			elif d > 0.01:
				var spd := spd_arr[i]
				var nx := px + (dx / d) * spd * dt
				var nz := pz + (dz / d) * spd * dt
				if enforce_citadel_bounds and nx > 255.0 and nx < 610.0 and nz > -360.0 and nz < -105.0:
					var cl_s := SquadBrain._enforce_static_bounds(nx, nz, px, pz)
					nx = cl_s.x
					nz = cl_s.y
				px_arr[i] = nx
				pz_arr[i] = nz
				if has_qcache and (nx < -3.0 or nx > 197.0 or nz < -49.0 or nz > -17.0):
					var t_ix := int(nx + 0.5) - cache_x_min
					var t_iz := int(nz + 0.5) - cache_z_min
					if t_ix >= 0 and t_ix <= cache_w_max and t_iz >= 0 and t_iz <= cache_h_max:
						py_arr[i] = qcache[t_iz * cache_w + t_ix]
				elif tgen != null:
					py_arr[i] = tgen.walkable_height_at(nx, nz)
				yaw_arr[i] = atan2(dx, -dz)
				anim_arr[i] = UnitStore.AnimState.RUN


func _spawn_arrow(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, tgt_idx: int, dmg: int, dist: float) -> void:
	var slot := _arrow_cursor
	_arrow_cursor = (_arrow_cursor + 1) % MAX_ARROWS
	if arrow_active[slot] == 0:
		active_arrow_count += 1
	arrow_active[slot] = 1
	arrow_x0[slot] = x0
	arrow_y0[slot] = y0
	arrow_z0[slot] = z0
	arrow_x1[slot] = x1
	arrow_y1[slot] = y1
	arrow_z1[slot] = z1
	arrow_elapsed[slot] = 0.0
	arrow_dur[slot] = clampf(dist / 26.0, 0.14, 0.85)
	arrow_target[slot] = tgt_idx
	arrow_dmg[slot] = dmg


func _step_arrows(dt: float) -> void:
	if active_arrow_count <= 0:
		return
	var cnt := 0
	var al := store.alive
	var hp_arr := store.hp
	var hf_arr := store.hit_flash
	var el_arr := arrow_elapsed
	var dur_arr := arrow_dur
	var act_arr := arrow_active
	for a in range(MAX_ARROWS):
		if act_arr[a] == 0:
			continue
		el_arr[a] += dt
		if el_arr[a] >= dur_arr[a]:
			act_arr[a] = 0
			var t := arrow_target[a]
			if t >= 0 and t < store.high_water and al[t] == 1:
				hp_arr[t] -= arrow_dmg[a]
				hf_arr[t] = 1.0
				if hp_arr[t] <= 0:
					store.kill_unit(t)
		else:
			cnt += 1
	active_arrow_count = cnt


func _flush_struct_damage() -> void:
	for st in structs:
		var pd := int(st["pending_dmg"])
		if pd <= 0:
			continue
		st["pending_dmg"] = 0
		if not bool(st["alive"]):
			continue
		st["hp"] = maxi(0, int(st["hp"]) - pd)
		struct_dmg_events.append({"id": int(st["id"]), "dmg": pd})
		if int(st["hp"]) <= 0:
			st["alive"] = false
