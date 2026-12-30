class_name WorldBattleBridge
extends Node3D

## Cau noi giua he Dai Quan (BattleSim + ArmyRenderer + ProjectileMultiMesh) va World/General/EnemyCitadel.
## Cho phep Tướng, Boss, Ca sau (Node3D) tuong tac 2 chieu voi hang tram linh trong BattleSim.

const SIM_DT := 1.0 / 30.0
const FACTION_PLAYER := 0
const FACTION_ENEMY := 1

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
var _player_squad_ids: Array[int] = []
var _citadel_squad_ids: Array[int] = []
var _citadel_ref: EnemyCitadel = null
var _query_buf := PackedInt32Array()


func _init() -> void:
	name = "WorldBattleBridge"
	store = UnitStore.new(1200)
	grid = SpatialGrid.new(1200)
	brain = SquadBrain.new()
	sim = BattleSim.new(store, grid, brain)
	_query_buf.resize(64)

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


func sync_player_army(army: Army, cmd_center: CommandCenter, general_pos: Vector3, camp_center: Vector3) -> void:
	if army == null:
		return
	# Clear existing player units & squads in BattleSim
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.faction[i] == FACTION_PLAYER:
			store.kill_unit(i)
			store.recycle_dead_unit(i)
	for sid in _player_squad_ids:
		brain.squads.erase(sid)
	_player_squad_ids.clear()

	for ut in [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY]:
		sim.set_weapon_level(FACTION_PLAYER, ut, army.weapon_of(ut))

	# Bucket units by (pool, unit_type) so GARRISON stays at camp and EXPEDITION follows General
	var buckets := {}
	for u in army.get_units():
		if u == null or u.is_down():
			continue
		var pool := CommandCenter.Pool.EXPEDITION
		if cmd_center != null:
			var t := cmd_center.ensure_unit_task(u.id)
			pool = int(t.get("pool", CommandCenter.Pool.EXPEDITION))
		var bkey := "%d_%d" % [pool, u.type]
		if not buckets.has(bkey):
			buckets[bkey] = {"pool": pool, "type": u.type, "units": []}
		buckets[bkey]["units"].append(u)

	for bkey in buckets.keys():
		var b: Dictionary = buckets[bkey]
		var pool := int(b["pool"])
		var utype := int(b["type"])
		var ulist: Array = b["units"]
		var anchor := camp_center if pool == CommandCenter.Pool.GARRISON else general_pos

		var idx := 0
		while idx < ulist.size():
			var sid := brain.create_squad(FACTION_PLAYER, utype, anchor, CombatRules.Command.HOLD, pool)
			_player_squad_ids.append(sid)
			var end_i := mini(idx + SquadBrain.DEFAULT_SQUAD_SIZE, ulist.size())
			for slot_i in range(end_i - idx):
				var u: UnitState = ulist[idx + slot_i]
				var px := anchor.x + float(slot_i % 6) * 1.25 - 3.0
				var pz := anchor.z + float(slot_i / 6) * 1.25 + 3.0
				var py := _tgen.walkable_height_at(px, pz) if _tgen != null else 0.0
				var rng := 15.0 if utype == CombatRules.UnitType.ARCHER else (1.8 if utype == CombatRules.UnitType.CAVALRY else 1.5)
				var spd := 7.0 if utype == CombatRules.UnitType.CAVALRY else 5.5
				var cd := 1.4 if utype == CombatRules.UnitType.ARCHER else (1.2 if utype == CombatRules.UnitType.CAVALRY else 1.0)
				store.spawn_unit(FACTION_PLAYER, utype, sid, slot_i, px, py, pz, 0.0, u.level, u.hp, 10, rng, spd, cd)
			idx = end_i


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
			if store.spawn_unit(FACTION_ENEMY, utype, sid, slot_i, px, py, pz, 0.0, lvl, hp, 10, rng, spd, cd) >= 0:
				total_spawned += 1
	return total_spawned


func step(delta: float, command: int, general_pos: Vector3, camp_center: Vector3, sfx_mgr: Node = null) -> void:
	for sid in _player_squad_ids:
		if not brain.squads.has(sid):
			continue
		var sq: Dictionary = brain.squads[sid]
		sq["command"] = command
		var pool := int(sq.get("pool", CommandCenter.Pool.EXPEDITION))
		var desired := camp_center if (pool == CommandCenter.Pool.GARRISON or command == CombatRules.Command.RETREAT) else general_pos
		var cur_tgt: Vector3 = sq.get("target_pos", desired)
		if cur_tgt.distance_squared_to(desired) > 9.0:
			brain.set_squad_destination(sid, desired, _base_grid)

	_sfx_window_t += delta
	if _sfx_window_t >= 0.18:
		_sfx_window_t = 0.0
		_sfx_plays_in_window = 0

	_accum += delta
	while _accum >= SIM_DT:
		_accum -= SIM_DT
		sim.step(SIM_DT, true)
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
	return hits


func count_alive(p_faction: int) -> int:
	var c := 0
	for i in range(store.high_water):
		if store.alive[i] == 1 and store.faction[i] == p_faction:
			c += 1
	return c
