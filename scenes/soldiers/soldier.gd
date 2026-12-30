class_name Soldier
extends CharacterBody3D

signal attacked(target_id: int, amount: int)

const RADIUS := 0.4
const STUCK_WINDOW := 3.0
const STUCK_MIN_DIST := 0.5
const STUCK_TELEPORT_DIST := 15.0

var unit_state: UnitState
var base_damage: int = 10
var cooldown: float = 1.0
var attack_range: float = 1.5
var move_speed: float = 5.5

var cooldown_remaining: float = 0.0
var current_target_id: int = -1
var aura_dmg_mul: float = 1.0
var aura_speed_mul: float = 1.0
var aura_dr_mul: float = 1.0
var move_speed_mul: float = 1.0
var terrain_ref: TerrainGen = null
var grid_ref: BaseGrid = null
var _disengage_timer: float = 0.0
var _regen_accum: float = 0.0
var _stuck_timer: float = 0.0
var _stuck_anchor: Vector3 = Vector3.ZERO
var _avoid_sign: float = 1.0
var _avoid_timer: float = 0.0
var _steer_timer: float = 0.0
var _cached_steer_dir: Vector3 = Vector3.ZERO
var _wall_path: Array[Vector3] = []
var _wall_path_dest: Vector3 = Vector3(99999, 0, 99999)
var _wall_path_timer: float = 0.0
var _death_tween: Tween = null
var _dying_visual: bool = false
var _kb_dir: Vector3 = Vector3.ZERO
var _kb_dist: float = 0.0
var _kb_timer: float = 0.0
var _kb_duration: float = 0.34
var _kb_hop: float = 1.15


func setup(p_state: UnitState) -> void:
	unit_state = p_state
	match unit_state.type:
		CombatRules.UnitType.INFANTRY:
			base_damage = 10
			cooldown = 1.0
			attack_range = 1.5
			move_speed = 5.5
		CombatRules.UnitType.ARCHER:
			base_damage = 9
			cooldown = 1.4
			attack_range = 15.0
			move_speed = 5.5
		CombatRules.UnitType.CAVALRY:
			base_damage = 14
			cooldown = 1.2
			attack_range = 1.8
			move_speed = 7.0
	_stuck_anchor = global_position if is_inside_tree() else position


func step(delta: float, command: int, general_pos: Vector3, slot_pos: Vector3, enemies: Array, general_down: bool = false) -> void:
	if unit_state == null or unit_state.is_down():
		velocity = Vector3.ZERO
		return

	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)

	if _kb_timer > 0.0:
		_step_knockback(delta)
		return

	if general_down:
		current_target_id = -1
		velocity = Vector3.ZERO
		return

	if command == CombatRules.Command.RETREAT:
		current_target_id = -1
		_move_towards(slot_pos, delta, general_pos)
		return

	if command != CombatRules.Command.ADVANCE and current_target_id == 9100:
		current_target_id = -1

	var target_id := -1
	if command == CombatRules.Command.ADVANCE and current_target_id >= 0:
		for e in enemies:
			if e.get("id", -1) == current_target_id and e.get("hp", 0) > 0 and not e.get("returning", false):
				target_id = current_target_id
				break
	if target_id < 0:
		var s_dict := {
			"position": global_position,
			"range": attack_range,
		}
		target_id = CombatRules.pick_target(s_dict, command, general_pos, enemies)
	current_target_id = target_id

	if target_id < 0:
		_move_towards(slot_pos, delta, general_pos)
		return

	var target_enemy: Dictionary = {}
	for e in enemies:
		if e.get("id", -1) == target_id:
			target_enemy = e
			break

	if target_enemy.is_empty():
		_move_towards(slot_pos, delta, general_pos)
		return

	var epos: Vector3 = target_enemy.get("position", Vector3.ZERO)
	var eradius: float = target_enemy.get("radius", 0.4)
	var etype: int = target_enemy.get("type", CombatRules.UnitType.NONE)

	if CombatRules.in_range(global_position, epos, eradius, attack_range):
		velocity = Vector3.ZERO
		_stuck_timer = 0.0
		if is_inside_tree():
			var look_p := Vector3(epos.x, global_position.y, epos.z)
			if global_position.distance_to(look_p) > 0.08:
				look_at(look_p, Vector3.UP)
		if cooldown_remaining <= 0.0:
			cooldown_remaining = cooldown / maxf(0.5, aura_speed_mul)
			var base_dmg := CombatRules.damage(base_damage, unit_state.level, unit_state.type, etype, unit_state.weapon_level)
			var dmg := int(round(float(base_dmg) * aura_dmg_mul))
			attacked.emit(target_id, dmg)
	else:
		if command == CombatRules.Command.ADVANCE:
			_move_towards(epos, delta, general_pos)
		else:
			_move_towards(slot_pos, delta, general_pos)


func step_tactical(
	delta: float,
	task: Dictionary,
	post_center: Vector3,
	slot_pos: Vector3,
	detect_r: float,
	leash_r: float,
	regen_rate: float,
	enemies: Array,
	facing_dir: Vector3 = Vector3.ZERO
) -> void:
	if unit_state == null or unit_state.is_down():
		velocity = Vector3.ZERO
		return
	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	if _kb_timer > 0.0:
		_step_knockback(delta)
		return

	var st := int(task.get("state", CommandCenter.AssignState.GUARD))
	var cur_pos := global_position if is_inside_tree() else position

	if st == CommandCenter.AssignState.MESSENGER:
		current_target_id = -1
		_move_towards(slot_pos, delta, slot_pos, false)
		return

	if st == CommandCenter.AssignState.RESPOND:
		var apos: Vector3 = task.get("alert_pos", slot_pos)
		var resp_enemy := _pick_tactical_enemy(cur_pos, apos, maxf(28.0, attack_range + 8.0), enemies)
		if resp_enemy.is_empty():
			# Check if any living enemy still exists near apos; if this front is clear (or we arrived near apos),
			# immediately pivot to the nearest living raider anywhere on the map and advance alert_pos with it (no 6m rubber-band!).
			var any_near_apos := false
			for e in enemies:
				if int(e.get("hp", 0)) <= 0 or bool(e.get("returning", false)):
					continue
				var ep_chk: Vector3 = e.get("position", Vector3.ZERO)
				if Vector2(ep_chk.x - apos.x, ep_chk.z - apos.z).length() <= 30.0:
					any_near_apos = true
					break
			if not any_near_apos or Vector2(cur_pos.x - apos.x, cur_pos.z - apos.z).length() <= 8.0:
				var raiders_only := []
				for e in enemies:
					if bool(e.get("is_raider", false)) and int(e.get("hp", 0)) > 0:
						raiders_only.append(e)
				resp_enemy = _pick_tactical_enemy(cur_pos, cur_pos, 350.0, raiders_only)
				if not resp_enemy.is_empty():
					apos = resp_enemy.get("position", apos)
					task["alert_pos"] = apos
		if not resp_enemy.is_empty():
			_engage_enemy_dict(resp_enemy, delta, apos)
		else:
			current_target_id = -1
			_move_towards(apos, delta, apos, false)
		return

	# Check leash when ENGAGE at a guard post
	if st == CommandCenter.AssignState.ENGAGE and cur_pos.distance_to(post_center) > leash_r:
		current_target_id = -1
		task["state"] = CommandCenter.AssignState.MOVING_TO_POST
		_move_towards(slot_pos, delta, slot_pos, false)
		return

	var near_enemy := _pick_tactical_enemy(cur_pos, post_center, detect_r if st != CommandCenter.AssignState.ENGAGE else leash_r, enemies)
	if not near_enemy.is_empty():
		task["state"] = CommandCenter.AssignState.ENGAGE
		_disengage_timer = 0.0
		_engage_enemy_dict(near_enemy, delta, slot_pos)
		return

	if st == CommandCenter.AssignState.ENGAGE:
		_disengage_timer += delta
		if _disengage_timer >= 5.0:
			_disengage_timer = 0.0
			current_target_id = -1
			task["state"] = CommandCenter.AssignState.MOVING_TO_POST
		else:
			_move_towards(slot_pos, delta, slot_pos, false)
		return

	current_target_id = -1
	var dist_slot := Vector2(slot_pos.x - cur_pos.x, slot_pos.z - cur_pos.z).length()
	if dist_slot <= 1.2:
		velocity = Vector3.ZERO
		task["state"] = CommandCenter.AssignState.GUARD
		if is_inside_tree() and Vector2(facing_dir.x, facing_dir.z).length_squared() > 0.001:
			var flat_f := Vector3(facing_dir.x, 0.0, facing_dir.z).normalized()
			look_at(global_position + flat_f, Vector3.UP)
		if unit_state.hp < unit_state.max_hp and regen_rate > 0.0 and not SwampTerrain.is_world_in_swamp(cur_pos):
			_regen_accum += float(unit_state.max_hp) * regen_rate * delta
			if _regen_accum >= 1.0:
				var heal := int(floor(_regen_accum))
				_regen_accum -= float(heal)
				unit_state.hp = mini(unit_state.max_hp, unit_state.hp + heal)
	else:
		task["state"] = CommandCenter.AssignState.MOVING_TO_POST
		_move_towards(slot_pos, delta, slot_pos, false)


func _pick_tactical_enemy(my_pos: Vector3, anchor_pos: Vector3, radius: float, enemies: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_score := INF
	for e in enemies:
		if int(e.get("hp", 0)) <= 0 or bool(e.get("returning", false)):
			continue
		var epos: Vector3 = e.get("position", Vector3.ZERO)
		var d_anchor := anchor_pos.distance_to(epos)
		var d_me := my_pos.distance_to(epos)
		if d_anchor <= radius or d_me <= maxf(10.0, attack_range):
			# Prioritize raiders attacking buildings
			var score := d_me - (4.0 if bool(e.get("is_raider", false)) else 0.0)
			if score < best_score:
				best_score = score
				best = e
	return best


func _engage_enemy_dict(target_enemy: Dictionary, delta: float, fallback_anchor: Vector3) -> void:
	var tid: int = int(target_enemy.get("id", -1))
	var epos: Vector3 = target_enemy.get("position", Vector3.ZERO)
	var eradius: float = float(target_enemy.get("radius", 0.4))
	var etype: int = int(target_enemy.get("type", CombatRules.UnitType.NONE))
	current_target_id = tid
	var cur_pos := global_position if is_inside_tree() else position
	if CombatRules.in_range(cur_pos, epos, eradius, attack_range):
		velocity = Vector3.ZERO
		_stuck_timer = 0.0
		if cooldown_remaining <= 0.0:
			cooldown_remaining = cooldown / maxf(0.5, aura_speed_mul)
			var base_dmg := CombatRules.damage(base_damage, unit_state.level, unit_state.type, etype, unit_state.weapon_level)
			var dmg := int(round(float(base_dmg) * aura_dmg_mul))
			attacked.emit(tid, dmg)
	else:
		_move_towards(epos, delta, fallback_anchor, false)


func _move_towards(dest: Vector3, delta: float, general_pos: Vector3, allow_teleport_general: bool = true) -> void:
	var cur_pos := global_position if is_inside_tree() else position
	# Route across nearest river bridge / around city walls using cached Grid A*
	var bridge_dest := _route_via_river_bridge(cur_pos, dest)
	var effective_dest := bridge_dest
	if grid_ref != null:
		_wall_path_timer = maxf(0.0, _wall_path_timer - delta)
		var dest_changed := Vector2(bridge_dest.x - _wall_path_dest.x, bridge_dest.z - _wall_path_dest.z).length() > 3.5
		var cur_wp_blocked := (not _wall_path.is_empty()) and _wall_path_timer <= 0.0 and grid_ref.has_wall_on_segment(cur_pos, _wall_path[0])
		if _wall_path.is_empty() or dest_changed or cur_wp_blocked:
			if grid_ref.has_wall_on_segment(cur_pos, bridge_dest):
				_wall_path = grid_ref.find_wall_path(cur_pos, bridge_dest)
			else:
				_wall_path = [bridge_dest]
			_wall_path_dest = bridge_dest
			_wall_path_timer = 0.75
		while _wall_path.size() > 1:
			var wp0 := _wall_path[0]
			if Vector2(wp0.x - cur_pos.x, wp0.z - cur_pos.z).length() <= 1.4 or not grid_ref.has_wall_on_segment(cur_pos, _wall_path[1]):
				_wall_path.remove_at(0)
			else:
				break
		if not _wall_path.is_empty():
			effective_dest = _wall_path[0]
	var diff := Vector3(effective_dest.x - cur_pos.x, 0.0, effective_dest.z - cur_pos.z)
	if diff.length() <= 0.15:
		velocity = Vector3.ZERO
		_stuck_timer = 0.0
		_stuck_anchor = cur_pos
		return

	var dir := diff.normalized()
	if _avoid_timer > 0.0:
		_avoid_timer = maxf(0.0, _avoid_timer - delta)
	var jump_step := _ram_is_jumpable_step(cur_pos, dir)
	var steer := dir if jump_step else _ram_steer_around_obstacles(cur_pos, dir, delta)
	var hvel := steer * (move_speed * move_speed_mul)
	velocity.x = hvel.x
	velocity.z = hvel.z
	if is_inside_tree():
		var flat_vel := Vector3(hvel.x, 0.0, hvel.z)
		if flat_vel.length_squared() > 0.0001:
			look_at(global_position + flat_vel.normalized(), Vector3.UP)
		if terrain_ref != null and cur_pos.z > -90.0:
			velocity.y = 0.0
			var nxt := Vector3(cur_pos.x + hvel.x * delta, 0.0, cur_pos.z + hvel.z * delta)
			nxt.y = terrain_ref.walkable_height_at(nxt.x, nxt.z) + 0.18
			global_position = nxt
		else:
			if not is_on_floor():
				velocity.y -= 20.0 * delta
			elif jump_step or (is_on_wall() and steer == dir):
				velocity.y = 9.0
			move_and_slide()
	else:
		position += Vector3(velocity.x, 0.0, velocity.z) * delta

	var after_pos := global_position if is_inside_tree() else position
	_stuck_timer += delta
	if _stuck_timer >= STUCK_WINDOW:
		if is_inside_tree() and allow_teleport_general and after_pos.distance_to(_stuck_anchor) < STUCK_MIN_DIST and after_pos.distance_to(general_pos) > 22.0:
			global_position = general_pos + Vector3(1.0, 0.5, 1.0)
		elif is_inside_tree() and not allow_teleport_general and after_pos.distance_to(_stuck_anchor) < STUCK_MIN_DIST and after_pos.distance_to(effective_dest) > 4.0:
			var step_nudge := (effective_dest - after_pos).normalized() * minf(2.5, after_pos.distance_to(effective_dest) * 0.5)
			global_position += Vector3(step_nudge.x, 0.5, step_nudge.z)
		_stuck_timer = 0.0
		_stuck_anchor = after_pos


static func _on_bridge_surface(px: float, pz: float) -> bool:
	if absf(px) <= 3.2 and pz >= -36.0 and pz <= -24.0:
		return true
	if absf(px - 170.0) <= 3.4 and pz >= -47.0 and pz <= -35.6:
		return true
	if px >= 182.0 and px <= 196.0 and absf(pz - (-20.0)) <= 2.6:
		return true
	return false


static func _stream_center_x(z: float) -> float:
	return 180.0 + 10.0 * sin((clampf(z, -42.0, 12.0) + 39.0) * 0.06)


func _route_via_river_bridge(cur_pos: Vector3, dest: Vector3) -> Vector3:
	# 1. Main East-West River crossing (bridges at (0, -30) and (170, -41.1))
	var rz_cur := -30.0 + 12.0 * sin(cur_pos.x * 0.03)
	var rz_dst := -30.0 + 12.0 * sin(dest.x * 0.03)
	var side_cur := cur_pos.z - rz_cur
	var side_dst := dest.z - rz_dst
	var br_main := Vector3(0.0, 0.0, -30.0)
	var br_swamp := SwampTerrain.WORLD_BRIDGE_POS
	var br := br_main if cur_pos.distance_to(br_main) <= cur_pos.distance_to(br_swamp) else br_swamp
	var over_main_river := absf(side_cur) < 5.3 and (absf(cur_pos.x) <= 3.5 or absf(cur_pos.x - br_swamp.x) <= 3.6)

	if side_cur * side_dst < 0.0 or over_main_river:
		var going_north := side_dst < 0.0
		var exit_z := br.z + (-6.8 if going_north else 6.8)
		var entry_z := br.z + (6.8 if going_north else -6.8)
		if over_main_river:
			return Vector3(br.x, 0.0, exit_z)
		if absf(cur_pos.x - br.x) <= 2.6 and absf(cur_pos.z - br.z) <= 9.0:
			return Vector3(br.x, 0.0, exit_z)
		return Vector3(br.x, 0.0, entry_z)

	# 2. North-South Tributary Stream crossing (footbridge at (189, -20), stream runs z in [-41.5, 12.0])
	if side_cur >= 0.0 and side_dst >= 0.0:
		var sx_cur := _stream_center_x(cur_pos.z)
		var sx_dst := _stream_center_x(dest.z)
		var st_cur := cur_pos.x - sx_cur
		var st_dst := dest.x - sx_dst
		var over_stream := cur_pos.z >= -22.8 and cur_pos.z <= -17.2 and absf(st_cur) < 4.8
		var crosses_stream := (st_cur * st_dst < 0.0) and (minf(cur_pos.z, dest.z) < 12.5)
		if crosses_stream or over_stream:
			var going_east := st_dst >= 0.0
			var entry_x := 181.5 if going_east else 196.5
			var exit_x := 196.5 if going_east else 181.5
			if over_stream or (absf(cur_pos.z - (-20.0)) <= 3.2 and absf(cur_pos.x - entry_x) <= 5.5):
				return Vector3(exit_x, 0.0, -20.0)
			return Vector3(entry_x, 0.0, -20.0)

	return dest


func _is_dir_blocked_ram(cur_pos: Vector3, cur_h: float, cand_dir: Vector3, dist: float) -> bool:
	var p := cur_pos + cand_dir * dist
	if grid_ref != null and grid_ref.is_wall_blocked_at(p):
		return true
	if terrain_ref == null:
		return false
	var in_shallow_swamp := SwampTerrain.is_world_in_swamp(p) and p.z >= 12.0
	if terrain_ref.cached_surface_at(p.x, p.z) == TerrainGen.Surface.WATER:
		if not in_shallow_swamp and not _on_bridge_surface(p.x, p.z):
			return true
	var dh := terrain_ref.walkable_height_at(p.x, p.z) - cur_h
	var max_step := 2.6 if (in_shallow_swamp or (SwampTerrain.is_world_in_swamp(cur_pos) and cur_pos.z >= 12.0)) else 1.25
	return dh > max_step


func play_death_and_hide() -> void:
	if _dying_visual:
		return
	_dying_visual = true
	velocity = Vector3.ZERO
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	if not is_inside_tree():
		visible = false
		_dying_visual = false
		return
	CombatFX.play_anim(self, "down", true)
	var hp_bar := get_node_or_null("OverheadHP") as Node3D
	if hp_bar != null:
		hp_bar.visible = false
	_death_tween = create_tween()
	_death_tween.tween_interval(0.85)
	_death_tween.tween_callback(func():
		_dying_visual = false
		if unit_state != null and unit_state.is_down():
			visible = false
	)


func apply_knockback(push_dir: Vector3, distance: float = 9.5, duration: float = 0.38, hop_height: float = 1.35) -> void:
	var flat := Vector3(push_dir.x, 0.0, push_dir.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3(0.0, 0.0, -1.0)
	_kb_dir = flat.normalized()
	_kb_dist = maxf(0.5, distance)
	_kb_duration = maxf(0.1, duration)
	_kb_timer = _kb_duration
	_kb_hop = hop_height


func _step_knockback(delta: float) -> void:
	var dt := minf(delta, _kb_timer)
	var spd := (_kb_dist / _kb_duration) * 2.0 * (_kb_timer / _kb_duration)
	_kb_timer = maxf(0.0, _kb_timer - delta)
	var cur_pos := global_position if is_inside_tree() else position
	var cand := cur_pos + _kb_dir * spd * dt
	var blocked := false
	if grid_ref != null and grid_ref.is_wall_blocked_at(cand):
		blocked = true
	elif terrain_ref != null and terrain_ref.cached_surface_at(cand.x, cand.z) == TerrainGen.Surface.WATER:
		var in_swamp := SwampTerrain.is_world_in_swamp(cand) and cand.z >= 12.0
		if not in_swamp and not _on_bridge_surface(cand.x, cand.z):
			blocked = true
	var nx := cur_pos.x if blocked else cand.x
	var nz := cur_pos.z if blocked else cand.z
	var prog := clampf(1.0 - (_kb_timer / _kb_duration), 0.0, 1.0)
	var arc_y := sin(prog * PI) * _kb_hop
	var base_y := (terrain_ref.walkable_height_at(nx, nz) + 0.18) if terrain_ref != null else 0.0
	velocity = _kb_dir * spd
	if is_inside_tree():
		global_position = Vector3(nx, base_y + arc_y, nz)
	else:
		position = Vector3(nx, base_y + arc_y, nz)


func reset_death_visual() -> void:
	_kb_timer = 0.0
	_dying_visual = false
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	_death_tween = null
	var body_node := find_child("body", true, false) as Node3D
	if body_node != null:
		body_node.rotation = Vector3.ZERO
		body_node.position = Vector3.ZERO
	visible = true
	if is_inside_tree():
		CombatFX.play_anim(self, "idle-loop", true)


func _ram_is_jumpable_step(cur_pos: Vector3, dir: Vector3) -> bool:
	if terrain_ref == null or dir.length_squared() < 0.0001:
		return false
	var cur_h := terrain_ref.walkable_height_at(cur_pos.x, cur_pos.z)
	var p := cur_pos + dir * 1.1
	var dh := terrain_ref.quantized_height_at(p.x, p.z) - cur_h
	return dh >= 0.45 and dh <= 1.25


func _ram_steer_around_obstacles(cur_pos: Vector3, dir: Vector3, delta: float) -> Vector3:
	if terrain_ref == null or dir.length_squared() < 0.0001:
		return dir
	if _steer_timer > 0.0:
		_steer_timer = maxf(0.0, _steer_timer - delta)
		if _cached_steer_dir.length_squared() > 0.0001:
			return _cached_steer_dir
	var cur_h := terrain_ref.walkable_height_at(cur_pos.x, cur_pos.z)
	if not _is_dir_blocked_ram(cur_pos, cur_h, dir, 1.6):
		_cached_steer_dir = Vector3.ZERO
		return dir
	for a in [35.0, 70.0, 105.0, 140.0]:
		for s in [_avoid_sign, -_avoid_sign]:
			var cand := dir.rotated(Vector3.UP, deg_to_rad(a * s))
			if not _is_dir_blocked_ram(cur_pos, cur_h, cand, 2.0):
				_avoid_sign = s
				_avoid_timer = 1.0
				_steer_timer = 0.20
				_cached_steer_dir = cand
				return cand
	var fallback := dir.rotated(Vector3.UP, deg_to_rad(90.0 * _avoid_sign))
	_steer_timer = 0.20
	_cached_steer_dir = fallback
	return fallback
