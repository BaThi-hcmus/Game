class_name SwampRegion
extends Node3D

const SWAMP_MODELS := "res://public/game_models/assets/models/swamp_models/"
const CROC_MODEL := SWAMP_MODELS + "crocodile.glb"
const CROC_KING_MODEL := SWAMP_MODELS + "crocodile_king.glb"
const BLACKSMITH_MODEL := SWAMP_MODELS + "blacksmith.glb"
const DOCK_MODEL := SWAMP_MODELS + "dock_platform.glb"
const BOAT_MODEL := SWAMP_MODELS + "boat.glb"
const DAM_MODEL := SWAMP_MODELS + "dam_wood.glb"
const DAM_BROKEN_MODEL := SWAMP_MODELS + "dam_wood_broken.glb"
const BAMBOO_MODEL := SWAMP_MODELS + "bamboo_cluster.glb"
const ROCK_GROUND_MODEL := SWAMP_MODELS + "rock_ground_tile.glb"
const SMITH_MOUND_MODEL := SWAMP_MODELS + "smith_mound.glb"
const CARCASS_MODEL := SWAMP_MODELS + "carcass_pile.glb"
const REED_MODEL := SWAMP_MODELS + "reed_clump.glb"
const DEAD_TREE_MODEL := SWAMP_MODELS + "dead_tree.glb"

const CROC_ID_BASE := 9001
const DAM_TARGET_ID := 9100
const CARCASS_TARGET_ID := 9101
const BLACKSMITH_ID := -900
const VISION_RANGE_M := 12.0

var state: SwampStageState = SwampStageState.new()
var _tgen: TerrainGen = null
var _general: General = null
var _soldiers_ref: Array = []
var _stockpile: Stockpile = null
var _sfx: SoundFX = null
var _strategic_map: StrategicMap = null

var _crocs: Array[Dictionary] = []
var _blacksmith_node: Node3D = null
var _dam_node: Node3D = null
var _dam_broken_node: Node3D = null
var _hud_banner: PanelContainer = null
var _hud_lbl: Label = null
var plans: Dictionary = {} # squad_id -> TeamPlan
var plan_order: Array[int] = []
var _plan_tick_cache: Dictionary = {} # squad_id -> Dictionary


func assign_plan(squad_id: int, plan: TeamPlan) -> void:
	if squad_id <= 0 or plan == null:
		return
	plans[squad_id] = plan
	if not (squad_id in plan_order):
		if plan_order.size() >= 3:
			var removed := plan_order[0]
			plan_order.remove_at(0)
			plans.erase(removed)
		plan_order.append(squad_id)
	_plan_tick_cache.erase(squad_id)


func deploy_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= plan_order.size():
		return false
	var sid := plan_order[slot_idx]
	if not plans.has(sid):
		return false
	(plans[sid] as TeamPlan).deploy()
	_plan_tick_cache.erase(sid)
	return true


func has_active_plan_for(squad_id: int) -> bool:
	return plans.has(squad_id)


func step_squad_plan(squad_id: int, squad_pos: Vector3, dt: float) -> Dictionary:
	if not plans.has(squad_id):
		return {}
	var plan: TeamPlan = plans[squad_id]
	var anchor := squad_pos
	if plan.state == TeamPlan.PlanState.DANG_DEN:
		anchor = plan.wait_point if plan.has_wait_point else squad_pos
		if Vector2(squad_pos.x - anchor.x, squad_pos.z - anchor.z).length() <= 1.8:
			plan.on_arrived_wait_point()
	elif plan.state == TeamPlan.PlanState.SAN_SANG:
		anchor = plan.wait_point if plan.has_wait_point else squad_pos
	elif plan.state == TeamPlan.PlanState.DANG_THI_HANH:
		if plan.action_type == TeamPlan.ActionType.BO_TRI:
			anchor = plan.target_pos
		elif plan.action_type == TeamPlan.ActionType.TAN_CONG:
			var tpos: Variant = _resolve_target_pos(plan.target_id, plan.target_pos)
			if tpos == null:
				plan.complete_action()
				anchor = squad_pos
			else:
				anchor = tpos as Vector3
		elif plan.action_type == TeamPlan.ActionType.NHU:
			var nearest_d := INF
			var has_chasers := false
			for c in _crocs:
				var ai: CrocodileAI = c["ai"]
				if ai.state == CrocodileAI.State.CHASE:
					has_chasers = true
					nearest_d = minf(nearest_d, Vector2(ai.position.x - squad_pos.x, ai.position.z - squad_pos.z).length())
			var mode := plan.update_lure(nearest_d, has_chasers, 5.5 * dt)
			if mode == "RUN":
				anchor = plan.wait_point + plan.lure_dir * plan.lure_traveled
			else:
				anchor = squad_pos
	elif plan.state == TeamPlan.PlanState.XONG:
		anchor = squad_pos
	return {
		"anchor": anchor,
		"can_attack": plan.can_auto_attack(),
		"state": plan.state,
	}


func _resolve_target_pos(tid: int, fallback: Vector3) -> Variant:
	if tid == DAM_TARGET_ID:
		return null if state.dam_broken else SwampTerrain.world_dam_pos()
	if tid == CARCASS_TARGET_ID:
		return null if state.carcass_used else SwampTerrain.WORLD_CARCASS_POS
	if tid > 0:
		for c in _crocs:
			var ai: CrocodileAI = c["ai"]
			if ai.id == tid:
				return null if ai.state == CrocodileAI.State.DEAD else ai.position
	return fallback


func gather_map_targets() -> Array:
	var out: Array = []
	if not state.dam_broken:
		out.append({"id": DAM_TARGET_ID, "pos": SwampTerrain.world_dam_pos(), "kind": "dam"})
	if not state.carcass_used:
		out.append({"id": CARCASS_TARGET_ID, "pos": SwampTerrain.WORLD_CARCASS_POS, "kind": "carcass"})
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		if ai.state != CrocodileAI.State.DEAD:
			out.append({"id": ai.id, "pos": ai.position, "kind": "boss" if ai.is_boss else "croc"})
	return out


func setup(p_tgen: TerrainGen, p_general: General, p_soldiers: Array, p_stockpile: Stockpile, p_sfx: SoundFX, p_map: StrategicMap, p_hud: Control) -> void:
	_tgen = p_tgen
	_general = p_general
	_soldiers_ref = p_soldiers
	_stockpile = p_stockpile
	_sfx = p_sfx
	_strategic_map = p_map

	_build_region_props()
	_spawn_blacksmith()
	_spawn_crocodiles()
	_build_hud_banner(p_hud)


func _ground_y(wx: float, wz: float) -> float:
	if _tgen != null:
		return _tgen.cached_height_at(wx, wz)
	return 0.0


func _place_world_glb(glb_path: String, wp: Vector3, yaw: float = 0.0, scale_f: float = 1.0, custom_name: String = "", y_offset: float = 0.0) -> Node3D:
	if not ResourceLoader.exists(glb_path):
		return null
	var packed := load(glb_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	if custom_name != "":
		inst.name = custom_name
	inst.position = Vector3(wp.x, _ground_y(wp.x, wp.z) + y_offset, wp.z)
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * scale_f
	add_child(inst)
	return inst


func _build_region_props() -> void:
	# 1. Cầu & Bến cảng dùng dock_platform.glb bắt ngang qua sông chính tại (180, -39.3) + boat.glb
	var bp := SwampTerrain.WORLD_BRIDGE_POS
	_place_world_glb(DOCK_MODEL, bp, PI * 0.5, 2.2, "SwampRiverDockBridge", 0.35)
	_place_world_glb(DOCK_MODEL, bp + Vector3(0.0, 0.0, 5.5), PI * 0.5, 1.8, "", 0.25)
	_place_world_glb(BOAT_MODEL, bp + Vector3(-5.5, 0.0, 1.5), 0.3, 1.25, "", 0.1)
	_place_world_glb("res://assets/models/lantern_post.glb", bp + Vector3(-2.5, 0.0, -7.0), 0.0, 1.2)
	_place_world_glb("res://assets/models/lantern_post.glb", bp + Vector3(2.5, 0.0, 8.0), 0.0, 1.2)

	var dp := SwampTerrain.WORLD_DOCK_POS
	_place_world_glb("res://assets/models/camp_banner.glb", dp + Vector3(-5.0, 0.0, 1.5), 0.2, 1.25)
	_place_world_glb("res://assets/models/barrel.glb", dp + Vector3(-3.0, 0.0, 2.0), 0.4, 1.1)
	_place_world_glb("res://assets/models/crate.glb", dp + Vector3(3.2, 0.0, 2.0), -0.3, 1.1)
	_place_world_glb("res://assets/models/signpost.glb", dp + Vector3(4.5, 0.0, 0.5), PI, 1.15)

	# 2. Đập gỗ mục dùng dam_wood.glb (và dam_wood_broken.glb khi vỡ) chắn ngang dòng sông nhỏ
	var dam_wp := SwampTerrain.world_dam_pos()
	_dam_node = _place_world_glb(DAM_MODEL, dam_wp, 0.0, 1.8, "SwampRottenDam", 0.35)
	_dam_broken_node = _place_world_glb(DAM_BROKEN_MODEL, dam_wp, 0.0, 1.8, "SwampRottenDamBroken", 0.35)
	if _dam_broken_node != null:
		_dam_broken_node.visible = false
	if _dam_node != null:
		CombatFX.update_overhead_hp(_dam_node, state.dam_hp, SwampStageState.DAM_MAX_HP)

	# 3. Gò thợ rèn ngay chính giữa đầm lầy (180, 75) dùng smith_mound.glb
	var mc := SwampTerrain.WORLD_MOUND_CENTER
	_place_world_glb(SMITH_MOUND_MODEL, mc, 0.0, 1.6, "SwampSmithMound")
	_place_world_glb("res://assets/models/camp_fire.glb", mc + Vector3(2.4, 0.0, -1.2), 0.0, 1.1)
	_place_world_glb("res://assets/models/torch_post.glb", mc + Vector3(-2.8, 0.0, 1.2), 0.0, 1.1)

	# 4. Đống xác thú dùng carcass_pile.glb
	var cp := SwampTerrain.WORLD_CARCASS_POS
	_place_world_glb(CARCASS_MODEL, cp, 0.3, 1.8, "SwampCarcassPile")
	_place_world_glb("res://assets/models/skull_pole.glb", cp + Vector3(-1.4, 0.0, -1.2), 0.4, 1.3)

	# 5. Rừng tre RỘNG LỚN dùng bamboo_cluster.glb (x 105..148, z 25..125)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	for i in range(95):
		var bx := rng.randf_range(106.0, 147.0)
		var bz := rng.randf_range(26.0, 124.0)
		var m := BAMBOO_MODEL if i % 3 != 0 else REED_MODEL
		if i % 7 == 0:
			m = "res://assets/models/tree.glb"
		_place_world_glb(m, Vector3(bx, 0.0, bz), rng.randf_range(0.0, TAU), rng.randf_range(1.1, 1.75))

	# 6. Bãi đá RỘNG LỚN (x 215..258, z 30..115) trên nền đất/cỏ tự nhiên
	for i in range(48):
		var rx := rng.randf_range(216.0, 256.0)
		var rz := rng.randf_range(32.0, 113.0)
		var m := "res://assets/models/rock_cluster.glb" if i % 3 == 0 else ("res://assets/models/rock_big.glb" if i % 2 == 0 else "res://assets/models/rock.glb")
		if i % 9 == 0:
			m = "res://assets/models/cliff_segment.glb"
		_place_world_glb(m, Vector3(rx, 0.0, rz), rng.randf_range(0.0, TAU), rng.randf_range(1.0, 1.75))

	# 7. Lau sậy, cây chết rải tự nhiên quanh đầm lầy (KHÔNG vẽ hộp vuông)
	for i in range(55):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(13.0, 48.0)
		var mx := mc.x + cos(ang) * rad
		var mz := mc.z + sin(ang) * rad
		var m := REED_MODEL
		if i % 6 == 0:
			m = DEAD_TREE_MODEL
		elif i % 4 == 0:
			m = "res://assets/models/deco_log.glb"
		elif i % 3 == 0:
			m = "res://assets/models/river_rock.glb"
		_place_world_glb(m, Vector3(mx, 0.0, mz), rng.randf_range(0.0, TAU), rng.randf_range(0.95, 1.45))


func _spawn_blacksmith() -> void:
	_blacksmith_node = _place_world_glb(BLACKSMITH_MODEL, SwampTerrain.WORLD_MOUND_CENTER, 0.0, 1.15, "SwampBlacksmith")
	state.blacksmith_pos = SwampTerrain.WORLD_MOUND_CENTER
	if _blacksmith_node != null:
		CombatFX.play_anim(_blacksmith_node, "idle", true)
		CombatFX.update_overhead_hp(_blacksmith_node, state.blacksmith_hp, 60)


func _spawn_crocodiles() -> void:
	var cid := CROC_ID_BASE
	# Tập trung cá sấu bao vây xung quanh Gò thợ rèn (180, 75) trong đầm lầy
	var ga := Vector3(165.0, 0.0, 68.0)
	var gb := Vector3(195.0, 0.0, 82.0)
	for offset in [Vector3(-4.0, 0, -4.0), Vector3(4.0, 0, -4.0), Vector3(-4.0, 0, 4.0), Vector3(4.0, 0, 4.0)]:
		_spawn_one_croc(cid, 0, ga + (offset as Vector3), false)
		cid += 1
		_spawn_one_croc(cid, 1, gb + (offset as Vector3), false)
		cid += 1
	# Cá sấu chúa ngay cạnh Thợ rèn ở chính giữa đầm
	_spawn_one_croc(cid, 2, Vector3(182.0, 0.0, 64.0), true)


func _spawn_one_croc(cid: int, gid: int, world_pos: Vector3, is_boss: bool) -> void:
	var ai := CrocodileAI.new(cid, gid, world_pos, is_boss)
	var path := CROC_KING_MODEL if is_boss else CROC_MODEL
	var node := _place_world_glb(path, world_pos, 0.0, 1.35 if is_boss else 1.05, "SwampCroc_%d" % cid)
	if node != null:
		CombatFX.play_anim(node, "sleep" if is_boss else "idle", true)
		CombatFX.update_overhead_hp(node, ai.hp, ai.max_hp)
	_crocs.append({"ai": ai, "node": node, "atk_cd": 0.0, "die_played": false})


func _build_hud_banner(p_hud: Control) -> void:
	if p_hud == null:
		return
	_hud_banner = PanelContainer.new()
	_hud_banner.visible = false
	_hud_banner.position = Vector2(14, 150)
	_hud_lbl = Label.new()
	_hud_lbl.add_theme_font_size_override("font_size", 14)
	_hud_banner.add_child(_hud_lbl)
	p_hud.add_child(_hud_banner)


func has_target(tid: int) -> bool:
	if tid == DAM_TARGET_ID and not state.dam_broken:
		return true
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		if ai.id == tid and ai.state != CrocodileAI.State.DEAD:
			return true
	return false


func gather_enemy_dicts() -> Array:
	var arr: Array = []
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		if ai.state == CrocodileAI.State.DEAD:
			continue
		var wp := Vector3(ai.position.x, _ground_y(ai.position.x, ai.position.z), ai.position.z)
		arr.append({
			"id": ai.id,
			"position": wp,
			"radius": ai.body_radius,
			"hp": ai.hp,
			"type": CombatRules.UnitType.NONE,
			"returning": ai.state == CrocodileAI.State.RETURNING,
			"is_raider": false,
			"power": 40 if ai.is_boss else 12,
		})
	if not state.dam_broken:
		var dwp := SwampTerrain.world_dam_pos()
		dwp.y = _ground_y(dwp.x, dwp.z)
		arr.append({
			"id": DAM_TARGET_ID,
			"position": dwp,
			"radius": 2.2,
			"hp": state.dam_hp,
			"type": CombatRules.UnitType.NONE,
			"returning": false,
			"is_raider": false,
			"power": 5,
		})
	return arr


func apply_hit(target_id: int, base_dmg: int, attacker_world_pos: Vector3, attacker_id: int = 0) -> void:
	if target_id == DAM_TARGET_ID and not state.dam_broken:
		var broke := state.damage_dam(base_dmg)
		if _dam_node != null:
			CombatFX.spawn_damage_number(self, _dam_node.global_position, base_dmg, Color(1.0, 0.85, 0.2))
			CombatFX.spawn_hit_sparks(self, _dam_node.global_position, Color(0.9, 0.7, 0.3))
			CombatFX.update_overhead_hp(_dam_node, state.dam_hp, SwampStageState.DAM_MAX_HP)
			if broke:
				_dam_node.visible = false
				if _dam_broken_node != null:
					_dam_broken_node.visible = true
				for c in _crocs:
					var ai: CrocodileAI = c["ai"]
					if ai.is_boss:
						ai.wake_boss()
						ai.state = CrocodileAI.State.CHASE
						ai.target_id = attacker_id
		return

	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		if ai.id != target_id or ai.state == CrocodileAI.State.DEAD:
			continue
		var dir_mult := CombatRules.directional_armor_multiplier(attacker_world_pos, ai.position, ai.facing)
		state.record_hit_direction(dir_mult)
		var final_dmg := maxi(1, int(floor(float(base_dmg) * dir_mult + 0.5)))
		ai.on_damaged(final_dmg, attacker_id)
		for other in _crocs:
			var oai: CrocodileAI = other["ai"]
			if oai.group_id == ai.group_id and oai.state != CrocodileAI.State.DEAD and oai.state != CrocodileAI.State.CHASE:
				oai.state = CrocodileAI.State.CHASE
				oai.target_id = attacker_id
				oai.target_lock_timer = CrocodileAI.TARGET_LOCK_S
		var cnode := c["node"] as Node3D
		if cnode != null:
			var col := Color(0.7, 0.7, 0.7) if dir_mult < 0.5 else (Color(1.0, 0.35, 0.2) if dir_mult > 1.1 else Color(1.0, 0.85, 0.2))
			CombatFX.spawn_damage_number(self, cnode.global_position, final_dmg, col)
			CombatFX.spawn_hit_sparks(self, cnode.global_position, col)
			CombatFX.update_overhead_hp(cnode, ai.hp, ai.max_hp)
			if ai.state == CrocodileAI.State.DEAD and not bool(c["die_played"]):
				c["die_played"] = true
				CombatFX.play_anim(cnode, "die", true)
				if ai.is_boss:
					state.boss_killed = true
		return


func _process(delta: float) -> void:
	if _general == null:
		return

	state.step_cooldown(delta)
	var gen_in_swamp := SwampTerrain.is_world_in_swamp(_general.global_position)
	if _strategic_map != null and _strategic_map.swamp_mode != gen_in_swamp:
		_strategic_map.set_swamp_mode(gen_in_swamp)

	# Mud slow-down on General & Soldiers
	if not state.mud_drained and gen_in_swamp:
		var m := SwampTerrain.world_speed_multiplier(CombatRules.UnitType.NONE, _general.global_position, false)
		_general.velocity.x *= m
		_general.velocity.z *= m
	for s in _soldiers_ref:
		if is_instance_valid(s) and s.visible and not state.mud_drained and SwampTerrain.is_world_in_swamp(s.global_position):
			var sm := SwampTerrain.world_speed_multiplier(s.unit_state.type, s.global_position, false)
			s.velocity.x *= sm
			s.velocity.z *= sm

	if state.result != SwampStageState.Result.ONGOING:
		return

	state.step_dam(delta)

	var candidates: Array = []
	var gpos := _general.global_position
	state.general_hp = _general.unit_state.hp
	candidates.append({"id": 0, "hp": state.general_hp, "position": gpos, "last_attack_age_s": 5.0})
	if state.blacksmith_hp > 0:
		candidates.append({"id": BLACKSMITH_ID, "hp": state.blacksmith_hp, "position": state.blacksmith_pos, "last_attack_age_s": 5.0})
	var carcass_wp := SwampTerrain.WORLD_CARCASS_POS
	var nearest_carcass_dist := Vector2(gpos.x - carcass_wp.x, gpos.z - carcass_wp.z).length()
	var escort_allies: Array = [{"id": 0, "alive_count": 1 if state.general_hp > 0 else 0, "position": gpos}]

	for s in _soldiers_ref:
		if not is_instance_valid(s) or not s.visible or s.unit_state.is_down():
			continue
		var spos: Vector3 = s.global_position
		candidates.append({"id": s.unit_state.id, "hp": s.unit_state.hp, "position": spos, "last_attack_age_s": 5.0})
		nearest_carcass_dist = minf(nearest_carcass_dist, Vector2(spos.x - carcass_wp.x, spos.z - carcass_wp.z).length())
		escort_allies.append({"id": s.unit_state.id, "alive_count": 1, "position": spos})

	if state.step_carcass(delta, nearest_carcass_dist):
		for c in _crocs:
			var ai: CrocodileAI = c["ai"]
			if ai.is_boss or ai.state == CrocodileAI.State.DEAD or ai.state == CrocodileAI.State.CHASE:
				continue
			if Vector2(ai.position.x - carcass_wp.x, ai.position.z - carcass_wp.z).length() <= SwampStageState.CARCASS_ATTRACT_RANGE:
				ai.bait_pos = SwampTerrain.WORLD_BAIT_POS
				ai.state = CrocodileAI.State.EATING
				ai.eat_timer = SwampStageState.CARCASS_EAT_DURATION_S

	# Blacksmith escort
	state.update_escort(escort_allies)
	if _blacksmith_node != null:
		if state.escort_squad_id >= 0:
			var leader_wp := gpos
			for ea in escort_allies:
				if int(ea["id"]) == state.escort_squad_id:
					leader_wp = ea["position"]
					break
			var to_leader := leader_wp - state.blacksmith_pos
			to_leader.y = 0.0
			if to_leader.length() > 2.2:
				var b_spd := 3.0 * SwampTerrain.world_speed_multiplier(CombatRules.UnitType.NONE, state.blacksmith_pos, state.mud_drained)
				state.blacksmith_pos += to_leader.normalized() * b_spd * delta
				var bwp := Vector3(state.blacksmith_pos.x, _ground_y(state.blacksmith_pos.x, state.blacksmith_pos.z), state.blacksmith_pos.z)
				_blacksmith_node.global_position = bwp
				var lwp := Vector3(leader_wp.x, bwp.y, leader_wp.z)
				if bwp.distance_to(lwp) > 0.1:
					_blacksmith_node.look_at(lwp, Vector3.UP)
				CombatFX.play_anim(_blacksmith_node, "work")
			else:
				CombatFX.play_anim(_blacksmith_node, "idle")
		else:
			CombatFX.play_anim(_blacksmith_node, "idle")

	# Step crocodiles with real animations
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		var cnode := c["node"] as Node3D
		if ai.state == CrocodileAI.State.DEAD:
			continue
		c["atk_cd"] = maxf(0.0, float(c["atk_cd"]) - delta)
		ai.step_ai(delta, candidates)
		var moving := false
		var move_target := ai.position
		var in_mud := SwampTerrain.get_world_zone(ai.position, state.mud_drained) == SwampTerrain.Zone.MUD
		var c_spd := ai.speed_mud if in_mud else ai.speed_dry
		if ai.state == CrocodileAI.State.CHASE and ai.target_id >= 0:
			for cand in candidates:
				if int(cand["id"]) == ai.target_id:
					move_target = cand["position"]
					break
			var diff := move_target - ai.position
			diff.y = 0.0
			var dist := diff.length()
			if dist > ai.attack_range:
				moving = true
				ai.turn_towards(diff, delta)
				var next_p := ai.position + ai.facing * c_spd * delta
				if SwampTerrain.get_world_zone(next_p, state.mud_drained) != SwampTerrain.Zone.DOCK:
					ai.position = next_p
			elif float(c["atk_cd"]) <= 0.0:
				ai.turn_towards(diff, delta)
				c["atk_cd"] = ai.cooldown_s
				if cnode != null:
					CombatFX.play_anim(cnode, "attack", true)
				_deal_croc_damage(ai.target_id, ai.damage)
		elif ai.state == CrocodileAI.State.RETURNING:
			var to_home := ai.home_pos - ai.position
			to_home.y = 0.0
			if to_home.length() > 0.5:
				moving = true
				ai.turn_towards(to_home, delta)
				ai.position += ai.facing * c_spd * delta
			else:
				ai.state = CrocodileAI.State.IDLE
		elif ai.state == CrocodileAI.State.EATING:
			var to_bait := ai.bait_pos - ai.position
			to_bait.y = 0.0
			if to_bait.length() > 1.5:
				moving = true
				ai.turn_towards(to_bait, delta)
				ai.position += ai.facing * c_spd * delta
			else:
				ai.eat_timer -= delta
				if ai.eat_timer <= 0.0:
					ai.state = CrocodileAI.State.RETURNING

		if cnode != null:
			var cwp := Vector3(ai.position.x, _ground_y(ai.position.x, ai.position.z), ai.position.z)
			cnode.global_position = cwp
			var look_wp := Vector3(ai.position.x + ai.facing.x, cwp.y, ai.position.z + ai.facing.z)
			if cwp.distance_to(look_wp) > 0.05:
				cnode.look_at(look_wp, Vector3.UP)
			# 12m vision fog in swamp
			var in_vision := not gen_in_swamp
			if gen_in_swamp:
				for cand in candidates:
					if int(cand["id"]) == BLACKSMITH_ID:
						continue
					var cp: Vector3 = cand["position"]
					if Vector2(cp.x - ai.position.x, cp.z - ai.position.z).length() <= VISION_RANGE_M:
						in_vision = true
						break
			cnode.visible = in_vision
			if ai.state == CrocodileAI.State.SLEEPING:
				CombatFX.play_anim(cnode, "sleep")
			else:
				CombatFX.play_anim(cnode, "walk" if moving else "idle")

	# Win/Loss evaluation in world coords (Defeat takes precedence on same frame)
	if state.blacksmith_hp <= 0 or state.general_hp <= 0:
		state.result = SwampStageState.Result.DEFEAT
	elif SwampTerrain.get_world_zone(state.blacksmith_pos, state.mud_drained) == SwampTerrain.Zone.DOCK:
		state.result = SwampStageState.Result.VICTORY
		if state.cooldown_remaining_s <= 0.0:
			state.reward_iron_granted = SwampStageState.IRON_REWARD
			state.cooldown_remaining_s = SwampStageState.REPLAY_COOLDOWN_S
			if _stockpile != null:
				_stockpile.add_stored("iron_ingot", state.reward_iron_granted)
		else:
			state.reward_iron_granted = 0

	if _hud_banner != null and _hud_lbl != null:
		_hud_banner.visible = gen_in_swamp or state.result != SwampStageState.Result.ONGOING
		if _hud_banner.visible:
			if state.result == SwampStageState.Result.VICTORY:
				_hud_lbl.text = " 🎉 ĐẦM LẦY: CHIẾN THẮNG! (%d/3 ⭐) +%d Thỏi sắt vào kho " % [state.compute_stars(), state.reward_iron_granted]
			elif state.result == SwampStageState.Result.DEFEAT:
				var r := state.hit_direction_ratios()
				_hud_lbl.text = " 💀 ĐẦM LẦY: THẤT BẠI! Trúng Đầu %.0f%% • Hông %.0f%% • Đuôi %.0f%% " % [r["head_pct"], r["flank_pct"], r["tail_pct"]]
			else:
				_hud_lbl.text = " 🐊 Đầm Lầy Cá Sấu | Thợ rèn (giữa đầm): %d HP | Đập gỗ: %s | Bùn: %s " % [
					state.blacksmith_hp,
					"Đã vỡ" if state.dam_broken else "%d HP" % state.dam_hp,
					"Đã cạn" if state.mud_drained else "Lầy",
				]


func _deal_croc_damage(target_id: int, dmg: int) -> void:
	if target_id == BLACKSMITH_ID:
		state.blacksmith_hp = maxi(0, state.blacksmith_hp - dmg)
		if _blacksmith_node != null:
			CombatFX.spawn_damage_number(self, _blacksmith_node.global_position, dmg, Color(1.0, 0.25, 0.25))
			CombatFX.update_overhead_hp(_blacksmith_node, state.blacksmith_hp, 60)
		return
	if target_id == 0 and _general != null:
		_general.unit_state.take_damage(dmg)
		CombatFX.spawn_damage_number(self, _general.global_position, dmg, Color(1.0, 0.25, 0.25))
		return
	for s in _soldiers_ref:
		if is_instance_valid(s) and s.unit_state.id == target_id and not s.unit_state.is_down():
			s.unit_state.take_damage(dmg)
			CombatFX.spawn_damage_number(self, s.global_position, dmg, Color(1.0, 0.25, 0.25))
			CombatFX.update_overhead_hp(s, s.unit_state.hp, s.unit_state.max_hp)
			return
