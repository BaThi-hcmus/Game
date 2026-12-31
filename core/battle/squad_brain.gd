class_name SquadBrain
extends RefCounted

## Quan ly doi hinh & hanh quan cap Doi (~30 linh/doi).
## Doi tinh duong di qua cau song, duong doc Hac Thanh, cong Nam 12m, va tranh ho trung tam.
## Linh di theo vi tri doi hinh + tach nhau bang SpatialGrid (khong dung move_and_slide).

const DEFAULT_SQUAD_SIZE := 30
const RIVER_Z := -30.0
const BRIDGE_MAIN := Vector3(0.0, 0.0, -30.0)
const BRIDGE_SWAMP := Vector3(170.0, 0.0, -41.1)
const CITADEL_LAKE := Vector2(430.0, -242.0)
const CITADEL_LAKE_R := 14.5
const CITADEL_WALL_RX := 108.0
const CITADEL_WALL_RZ := 92.0
const CITADEL_GATE_HALF_W := 5.6

var squads: Dictionary = {} # squad_id -> Dictionary
var _next_squad_id: int = 1
var _neighbor_buf := PackedInt32Array()
var smoothed_formation_yaw: float = PI
var _yaw_initialized: bool = false


func _init() -> void:
	_neighbor_buf.resize(64)


func create_squad(
	p_faction: int,
	p_unit_type: int,
	anchor_pos: Vector3,
	p_command: int = CombatRules.Command.HOLD,
	p_pool: int = CommandCenter.Pool.EXPEDITION
) -> int:
	var sid := _next_squad_id
	_next_squad_id += 1
	var spd := 7.0 if p_unit_type == CombatRules.UnitType.CAVALRY else 5.5
	squads[sid] = {
		"id": sid,
		"faction": p_faction,
		"unit_type": p_unit_type,
		"anchor": anchor_pos,
		"yaw": 0.0,
		"speed": spd,
		"command": p_command,
		"pool": p_pool,
		"cmd_squad_id": -1,
		"formation_offset": Vector2.ZERO,
		"formation_cols": 6,
		"has_custom_formation": false,
		"detached": false,
		"waypoints": [] as Array[Vector3],
		"wp_idx": 0,
		"target_pos": anchor_pos,
		"alive_count": 0,
		"hp_sum": 0,
		"max_hp_sum": 1,
		"centroid": anchor_pos,
	}
	return sid


func update_expedition_formations(
	dt: float,
	general_pos: Vector3,
	general_yaw: float,
	base_grid: BaseGrid = null,
	is_moving: bool = true
) -> void:
	if not _yaw_initialized:
		smoothed_formation_yaw = general_yaw
		_yaw_initialized = true
	elif is_moving:
		smoothed_formation_yaw = lerp_angle(smoothed_formation_yaw, general_yaw, minf(1.0, dt * 3.2))

	var fwd := Vector2(sin(smoothed_formation_yaw), -cos(smoothed_formation_yaw))
	var right := Vector2(cos(smoothed_formation_yaw), sin(smoothed_formation_yaw))
	var squeeze_x := bottleneck_squeeze_at(general_pos)

	for sid in squads.keys():
		var sq: Dictionary = squads[sid]
		if int(sq.get("pool", CommandCenter.Pool.EXPEDITION)) != CommandCenter.Pool.EXPEDITION:
			continue
		if bool(sq.get("detached", false)):
			continue
		var cmd := int(sq.get("command", CombatRules.Command.HOLD))
		var off: Vector2 = sq.get("formation_offset", Vector2.ZERO)
		var dest := Vector3(
			general_pos.x + right.x * off.x * squeeze_x + fwd.x * off.y,
			0.0,
			general_pos.z + right.y * off.x * squeeze_x + fwd.y * off.y
		)
		var cur_anc: Vector3 = sq["anchor"]
		var cur_tgt: Vector3 = sq.get("target_pos", cur_anc)
		var dist_to_dest := cur_anc.distance_to(dest)
		if dist_to_dest > 22.0 or (absf(cur_anc.z - RIVER_Z) > 12.0 and absf(dest.z - RIVER_Z) > 12.0 and ((cur_anc.z - RIVER_Z) * (dest.z - RIVER_Z) < 0.0)):
			if cur_tgt.distance_squared_to(dest) > 9.0:
				set_squad_destination(int(sid), dest, base_grid)
		else:
			sq["target_pos"] = dest
			var wps: Array[Vector3] = [dest]
			sq["waypoints"] = wps
			sq["wp_idx"] = 0
		# Khi gan dung vi tri hoac giu vi tri, xoay huong Doi theo huong Tuong
		if dist_to_dest < 2.2 or cmd == CombatRules.Command.HOLD:
			sq["yaw"] = smoothed_formation_yaw


static func bottleneck_squeeze_at(pos: Vector3) -> float:
	if absf(pos.z - RIVER_Z) < 10.0 and pos.x < 235.0:
		return 0.24
	if absf(pos.x - 430.0) < 16.0 and absf(pos.z - (-168.0)) < 18.0:
		return 0.18
	if CitadelTerrain.ramp_closest(Vector2(pos.x, pos.z)).x <= CitadelTerrain.RAMP_HALF_W + 4.0:
		return 0.58
	return 1.0


func set_squad_destination(sid: int, dest: Vector3, base_grid: BaseGrid = null) -> void:
	if not squads.has(sid):
		return
	var sq: Dictionary = squads[sid]
	var from_pos: Vector3 = sq["anchor"]
	sq["target_pos"] = dest
	sq["waypoints"] = compute_route(from_pos, dest, base_grid)
	sq["wp_idx"] = 0


static func compute_route(from_pos: Vector3, to_pos: Vector3, base_grid: BaseGrid = null) -> Array[Vector3]:
	var wps: Array[Vector3] = []
	var cur := from_pos

	# 1. Vuot song ngang z = -30 (bo qua neu da nam o phia Dong quanh thanh dich x > 235)
	if cur.x < 235.0 and to_pos.x < 235.0:
		var cross_river := (cur.z > RIVER_Z + 4.0 and to_pos.z < RIVER_Z - 4.0) or (cur.z < RIVER_Z - 4.0 and to_pos.z > RIVER_Z + 4.0)
		if cross_river:
			var bridge := BRIDGE_MAIN if absf(cur.x - BRIDGE_MAIN.x) <= absf(cur.x - BRIDGE_SWAMP.x) else BRIDGE_SWAMP
			var side_in := 6.5 if cur.z > RIVER_Z else -6.5
			var side_out := -6.5 if cur.z > RIVER_Z else 6.5
			wps.append(Vector3(bridge.x, 0.0, bridge.z + side_in))
			wps.append(Vector3(bridge.x, 0.0, bridge.z + side_out))
			cur = wps[wps.size() - 1]

	# 2. Tu ngoai dong bang leo doc Hac Thanh -> Cong Nam -> Bo ho -> Dai dien
	var from_cit := _citadel_norm(cur.x, cur.z)
	var to_cit := _citadel_norm(to_pos.x, to_pos.z)
	if from_cit > 1.02 and to_cit <= 1.02:
		# Di toi chan doc phia Dong (615, -118) roi leo nguoc theo RAMP_POINTS vao cong Nam
		for ri in range(CitadelTerrain.RAMP_POINTS.size() - 1, -1, -1):
			var rp: Vector2 = CitadelTerrain.RAMP_POINTS[ri]
			wps.append(Vector3(rp.x, 0.0, rp.y))
		wps.append(Vector3(430.0, 0.0, -178.0))
		cur = Vector3(430.0, 0.0, -178.0)

	# 3. Neu ben trong thanh dich can di qua ho trung tam (430, -242)
	if _citadel_norm(cur.x, cur.z) <= 1.02 and to_cit <= 1.02:
		if _segment_hits_circle(Vector2(cur.x, cur.z), Vector2(to_pos.x, to_pos.z), CITADEL_LAKE, CITADEL_LAKE_R + 3.0):
			var side_x := 404.0 if cur.x <= CITADEL_LAKE.x else 456.0
			wps.append(Vector3(side_x, 0.0, CITADEL_LAKE.y))
			cur = Vector3(side_x, 0.0, CITADEL_LAKE.y)

	# 4. Tranh tuong thanh nguoi choi (neu co BaseGrid)
	if base_grid != null and cur.x < 120.0 and to_pos.x < 120.0:
		var wall_wps := base_grid.find_wall_path(cur, to_pos)
		for wp in wall_wps:
			wps.append(wp)
	else:
		wps.append(to_pos)

	return wps


func step_movement(
	dt: float,
	store: UnitStore,
	grid: SpatialGrid,
	tgen: TerrainGen,
	_base_grid: BaseGrid = null,
	enforce_citadel_bounds: bool = true
) -> void:
	# 1. Cap nhat vi tri Doi truong ao & tinh san tham so doi hinh 1 lan/Doi
	for sid in squads.keys():
		var sq: Dictionary = squads[sid]
		sq["alive_count"] = 0
		sq["hp_sum"] = 0
		sq["max_hp_sum"] = 0
		sq["centroid"] = Vector3.ZERO

		var wps: Array = sq["waypoints"]
		var wp_idx: int = int(sq["wp_idx"])
		if wp_idx < wps.size():
			var anc: Vector3 = sq["anchor"]
			var tgt: Vector3 = wps[wp_idx]
			var dx := tgt.x - anc.x
			var dz := tgt.z - anc.z
			var dist := sqrt(dx * dx + dz * dz)
			var step_d := float(sq["speed"]) * dt
			if dist <= maxf(1.2, step_d):
				sq["anchor"] = tgt
				sq["wp_idx"] = wp_idx + 1
			else:
				var inv := 1.0 / dist
				sq["anchor"] = Vector3(anc.x + dx * inv * step_d, 0.0, anc.z + dz * inv * step_d)
				sq["yaw"] = atan2(dx, -dz)

		var a_now: Vector3 = sq["anchor"]
		var sq_yaw: float = float(sq["yaw"])
		var in_bottleneck := (
			(absf(a_now.z - RIVER_Z) < 10.0)
			or (CitadelTerrain.ramp_closest(Vector2(a_now.x, a_now.z)).x <= CitadelTerrain.RAMP_HALF_W + 4.0)
			or (absf(a_now.x - 430.0) < 10.0 and absf(a_now.z - (-170.0)) < 12.0)
		)
		sq["cols"] = 3 if in_bottleneck else clampi(int(sq.get("formation_cols", 6)), 3, 12)
		sq["spacing"] = 1.75 if int(sq["unit_type"]) == CombatRules.UnitType.CAVALRY else 1.25
		sq["cy"] = cos(sq_yaw)
		sq["sy"] = sin(sq_yaw)

	# 2. Cap nhat tung linh theo vi tri doi hinh + luc tach hang xom (truy cap mang cuc bo)
	var n := store.high_water
	var al := store.alive
	var px_arr := store.pos_x
	var py_arr := store.pos_y
	var pz_arr := store.pos_z
	var yaw_arr := store.yaw
	var spd_arr := store.move_speed
	var sid_arr := store.squad_id
	var slot_arr := store.slot_idx
	var anim_arr := store.anim_state
	var tgt_u := store.target_unit
	var tgt_s := store.target_struct
	var hp_arr := store.hp
	var mhp_arr := store.max_hp
	var hf_arr := store.hit_flash
	var dt_arr := store.death_timer
	var ph_arr := store.anim_phase

	var cell_head := grid.cell_head
	var unit_next := grid.unit_next
	var gw := SpatialGrid.GRID_W
	var gh := SpatialGrid.GRID_H
	var x_min := SpatialGrid.X_MIN
	var z_min := SpatialGrid.Z_MIN
	var inv_cell := SpatialGrid.INV_CELL

	var has_qcache := (tgen != null and tgen._cache_ready)
	var qcache := tgen._quant_cache if has_qcache else PackedFloat32Array()
	var cache_x_min := TerrainGen.CACHE_X_MIN
	var cache_z_min := TerrainGen.CACHE_Z_MIN
	var cache_w_max := TerrainGen.CACHE_W - 1
	var cache_h_max := TerrainGen.CACHE_H - 1
	var cache_w := TerrainGen.CACHE_W

	var last_sid := -999
	var last_sq: Dictionary = {}
	var sq_ax := 0.0
	var sq_az := 0.0
	var sq_cols := 6
	var sq_half_cols := 2.5
	var sq_spacing := 1.25
	var sq_cy := 1.0
	var sq_sy := 0.0
	var acc_alive := 0
	var acc_hp := 0
	var acc_max_hp := 0
	var acc_cx := 0.0
	var acc_cy := 0.0
	var acc_cz := 0.0

	for i in range(n):
		if al[i] == 0:
			if dt_arr[i] > 0.0:
				dt_arr[i] = maxf(0.0, dt_arr[i] - dt)
				ph_arr[i] = minf(1.0, ph_arr[i] + dt * 2.5)
				if dt_arr[i] <= 0.0:
					store.recycle_dead_unit(i)
			continue

		if hf_arr[i] > 0.0:
			hf_arr[i] = maxf(0.0, hf_arr[i] - dt * 6.5)

		var sid := sid_arr[i]
		if sid != last_sid:
			if not last_sq.is_empty():
				last_sq["alive_count"] = int(last_sq["alive_count"]) + acc_alive
				last_sq["hp_sum"] = int(last_sq["hp_sum"]) + acc_hp
				last_sq["max_hp_sum"] = int(last_sq["max_hp_sum"]) + acc_max_hp
				var prev_c: Vector3 = last_sq["centroid"]
				last_sq["centroid"] = Vector3(prev_c.x + acc_cx, prev_c.y + acc_cy, prev_c.z + acc_cz)
			last_sid = sid
			last_sq = squads.get(sid, {})
			acc_alive = 0
			acc_hp = 0
			acc_max_hp = 0
			acc_cx = 0.0
			acc_cy = 0.0
			acc_cz = 0.0
			if not last_sq.is_empty():
				var anc_v: Vector3 = last_sq["anchor"]
				sq_ax = anc_v.x
				sq_az = anc_v.z
				sq_cols = int(last_sq["cols"])
				sq_half_cols = float(sq_cols - 1) * 0.5
				sq_spacing = float(last_sq["spacing"])
				sq_cy = float(last_sq["cy"])
				sq_sy = float(last_sq["sy"])

		if last_sq.is_empty():
			continue
		acc_alive += 1
		acc_hp += hp_arr[i]
		acc_max_hp += mhp_arr[i]
		var px := px_arr[i]
		var py := py_arr[i]
		var pz := pz_arr[i]
		acc_cx += px
		acc_cy += py
		acc_cz += pz

		if tgt_u[i] >= 0 or tgt_s[i] >= 0:
			continue

		var s_idx := slot_arr[i]
		var local_x := (float(s_idx % sq_cols) - sq_half_cols) * sq_spacing
		var local_z := -float(s_idx / sq_cols) * sq_spacing
		var slot_x := sq_ax + local_x * sq_cy + local_z * sq_sy
		var slot_z := sq_az + local_x * sq_sy - local_z * sq_cy

		var dx := slot_x - px
		var dz := slot_z - pz
		var dist_sq := dx * dx + dz * dz

		var vx := 0.0
		var vz := 0.0
		if dist_sq > 0.20:
			var dist := sqrt(dist_sq)
			var spd := spd_arr[i]
			var move_f := minf(1.0, dist / maxf(0.1, spd * dt))
			vx = (dx / dist) * spd * move_f
			vz = (dz / dist) * spd * move_f
			yaw_arr[i] = atan2(dx, -dz)
			anim_arr[i] = UnitStore.AnimState.RUN
		else:
			anim_arr[i] = UnitStore.AnimState.IDLE

		# Tach mem noi tiep trong o SpatialGrid hien tai (toi da 6 hang xom, 0 function call)
		var cx := clampi(int((px - x_min) * inv_cell), 0, gw - 1)
		var cz := clampi(int((pz - z_min) * inv_cell), 0, gh - 1)
		var j := cell_head[cz * gw + cx]
		var sep_x := 0.0
		var sep_z := 0.0
		var checked := 0
		while j >= 0 and checked < 6:
			if j != i:
				var sdx := px - px_arr[j]
				var sdz := pz - pz_arr[j]
				var sd2 := sdx * sdx + sdz * sdz
				if sd2 > 0.0001 and sd2 < 1.15:
					var sd := sqrt(sd2)
					var push := (1.07 - sd) * 3.2
					sep_x += (sdx / sd) * push
					sep_z += (sdz / sd) * push
				checked += 1
			j = unit_next[j]

		var nx := px + (vx + sep_x) * dt
		var nz := pz + (vz + sep_z) * dt

		if enforce_citadel_bounds and nx > 255.0 and nx < 610.0 and nz > -360.0 and nz < -105.0:
			var clamped := _enforce_static_bounds(nx, nz, px, pz)
			nx = clamped.x
			nz = clamped.y

		px_arr[i] = nx
		pz_arr[i] = nz
		if has_qcache and (nx < -3.0 or nx > 197.0 or nz < -49.0 or nz > -17.0):
			var t_ix := int(nx + 0.5) - cache_x_min
			var t_iz := int(nz + 0.5) - cache_z_min
			if t_ix >= 0 and t_ix <= cache_w_max and t_iz >= 0 and t_iz <= cache_h_max:
				py_arr[i] = qcache[t_iz * cache_w + t_ix]
		elif tgen != null:
			py_arr[i] = tgen.walkable_height_at(nx, nz)

	if not last_sq.is_empty():
		last_sq["alive_count"] = int(last_sq["alive_count"]) + acc_alive
		last_sq["hp_sum"] = int(last_sq["hp_sum"]) + acc_hp
		last_sq["max_hp_sum"] = int(last_sq["max_hp_sum"]) + acc_max_hp
		var prev_c2: Vector3 = last_sq["centroid"]
		last_sq["centroid"] = Vector3(prev_c2.x + acc_cx, prev_c2.y + acc_cy, prev_c2.z + acc_cz)

	for sid in squads.keys():
		var sq: Dictionary = squads[sid]
		var ac := int(sq["alive_count"])
		if ac > 0:
			sq["centroid"] = (sq["centroid"] as Vector3) / float(ac)
		else:
			sq["centroid"] = sq["anchor"]


static func _formation_slot(anchor: Vector3, sq_yaw: float, slot_i: int, u_type: int) -> Vector3:
	# Tu dong thu hep thanh 3 cot khi di qua cau/cong/doc Hac Thanh
	var in_bottleneck := (
		(absf(anchor.z - RIVER_Z) < 10.0)
		or (CitadelTerrain.ramp_closest(Vector2(anchor.x, anchor.z)).x <= CitadelTerrain.RAMP_HALF_W + 4.0)
		or (absf(anchor.x - 430.0) < 10.0 and absf(anchor.z - (-170.0)) < 12.0)
	)
	var cols := 3 if in_bottleneck else 6
	var spacing := 1.75 if u_type == CombatRules.UnitType.CAVALRY else 1.25
	var col := slot_i % cols
	var row := slot_i / cols
	var local_x := (float(col) - float(cols - 1) * 0.5) * spacing
	var local_z := -float(row) * spacing

	var cy := cos(sq_yaw)
	var sy := sin(sq_yaw)
	return Vector3(
		anchor.x + local_x * cy + local_z * sy,
		0.0,
		anchor.z - local_x * sy + local_z * cy
	)


static func _enforce_static_bounds(nx: float, nz: float, prev_px: float, prev_pz: float) -> Vector2:
	# 1. Ho trung tam Hac Thanh (430, -242) ban kinh 14.5m -> day ra ngoai
	var ldx := nx - CITADEL_LAKE.x
	var ldz := nz - CITADEL_LAKE.y
	var ld2 := ldx * ldx + ldz * ldz
	if ld2 < CITADEL_LAKE_R * CITADEL_LAKE_R and ld2 > 0.0001:
		var ld := sqrt(ld2)
		nx = CITADEL_LAKE.x + (ldx / ld) * CITADEL_LAKE_R
		nz = CITADEL_LAKE.y + (ldz / ld) * CITADEL_LAKE_R

	# 2. Vanh tuong 18 canh thanh dich (tru cong Nam rong 12m tai x=430, z~-168)
	var wx_n := (nx - CitadelTerrain.CENTER.x) / CITADEL_WALL_RX
	var wz_n := (nz - CitadelTerrain.CENTER.y) / CITADEL_WALL_RZ
	var w_len := sqrt(wx_n * wx_n + wz_n * wz_n)
	if w_len > 0.97 and w_len < 1.03:
		var in_south_gate := (nz > -182.0 and absf(nx - 430.0) <= CITADEL_GATE_HALF_W)
		if not in_south_gate:
			return Vector2(prev_px, prev_pz)

	# 3. Chan leo vach da cao nguyen (chi duoc di tren duong doc RAMP_POINTS)
	var p_en := _citadel_norm(prev_px, prev_pz)
	var n_en := _citadel_norm(nx, nz)
	var on_cliff := (n_en > 1.0 and n_en < 1.13)
	if on_cliff:
		var rc := CitadelTerrain.ramp_closest(Vector2(nx, nz))
		if rc.x > CitadelTerrain.RAMP_HALF_W - 0.5:
			# Khong cho bang ngang qua vach da neu khong nam trong long duong doc
			if (p_en <= 1.0 and n_en > 1.0) or (p_en >= 1.13 and n_en < 1.13):
				return Vector2(prev_px, prev_pz)

	return Vector2(nx, nz)


static func _citadel_norm(x: float, z: float) -> float:
	var dx := (x - CitadelTerrain.CENTER.x) / CitadelTerrain.RX
	var dz := (z - CitadelTerrain.CENTER.y) / CitadelTerrain.RZ
	return sqrt(dx * dx + dz * dz)


static func _segment_hits_circle(a: Vector2, b: Vector2, c: Vector2, r: float) -> bool:
	var ab := b - a
	var ab2 := ab.length_squared()
	if ab2 < 0.0001:
		return a.distance_squared_to(c) <= r * r
	var t := clampf((c - a).dot(ab) / ab2, 0.0, 1.0)
	return (a + ab * t).distance_squared_to(c) <= r * r
