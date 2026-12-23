class_name Enemy
extends CharacterBody3D

enum State { GUARD, CHASE, ATTACK, RETURN }

signal attacked(target_id: int, amount: int)
signal building_attacked(building_id: int, amount: int)
signal hit_received(enemy_id: int)
signal downed(enemy_id: int, gold_drop: int, is_boss: bool)

var unit_state: UnitState
var kind_name: String = "MELEE"
var state: int = State.GUARD
var home_pos: Vector3 = Vector3.ZERO
var base_damage: int = 8
var cooldown: float = 1.2
var attack_range: float = 1.5
var move_speed: float = 4.0
var body_radius: float = 0.4
var gold_drop: int = 10
var is_boss: bool = false
var is_perched: bool = false
var is_raider: bool = false
var raid_group_id: int = -1
var gate_pos: Vector3 = Vector3.ZERO
var has_gate: bool = false

var cooldown_remaining: float = 0.0
var _retarget_timer: float = 0.0
var _target_unit: Dictionary = {}
var _avoid_sign: float = 1.0
var _avoid_timer: float = 0.0


func setup(p_id: int, kind: String, p_home: Vector3) -> void:
	kind_name = kind
	home_pos = p_home
	position = p_home
	match kind:
		"MELEE":
			unit_state = UnitState.new(p_id, CombatRules.UnitType.INFANTRY, 1, 80)
			base_damage = 8
			cooldown = 1.2
			attack_range = 1.5
			move_speed = 4.0
			body_radius = 0.4
			gold_drop = 10
			is_boss = false
		"RANGED":
			unit_state = UnitState.new(p_id, CombatRules.UnitType.ARCHER, 1, 50)
			base_damage = 7
			cooldown = 1.6
			attack_range = 9.0
			move_speed = 3.5
			body_radius = 0.4
			gold_drop = 15
			is_boss = false
		"BRUTE":
			unit_state = UnitState.new(p_id, CombatRules.UnitType.INFANTRY, 1, 320)
			base_damage = 18
			cooldown = 1.5
			attack_range = 2.1
			move_speed = 3.2
			body_radius = 0.75
			gold_drop = 35
			is_boss = false
		"BOSS":
			unit_state = UnitState.new(p_id, CombatRules.UnitType.CAVALRY, 1, 1500)
			base_damage = 30
			cooldown = 1.5
			attack_range = 3.0
			move_speed = 3.5
			body_radius = 1.5
			gold_drop = 500
			is_boss = true


func take_damage(amount: int) -> void:
	if state == State.RETURN or unit_state.is_down():
		return
	var was_alive := not unit_state.is_down()
	unit_state.take_damage(amount)
	hit_received.emit(unit_state.id)
	if was_alive and unit_state.is_down():
		downed.emit(unit_state.id, gold_drop, is_boss)


func start_return() -> void:
	if is_perched:
		unit_state.restore()
		state = State.GUARD
		_target_unit = {}
		return
	state = State.RETURN
	_target_unit = {}


func reset_to_home() -> void:
	unit_state.restore()
	if is_inside_tree():
		global_position = home_pos
	else:
		position = home_pos
	state = State.GUARD
	cooldown_remaining = 0.0
	_target_unit = {}


func step(delta: float, player_units: Array, camp_center: Vector3 = Vector3.ZERO, camp_radius: float = 8.0) -> void:
	if unit_state == null or unit_state.is_down():
		velocity = Vector3.ZERO
		return

	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	if _avoid_timer > 0.0:
		_avoid_timer = maxf(0.0, _avoid_timer - delta)

	var cur_pos := global_position if is_inside_tree() else position

	if is_perched:
		if is_inside_tree():
			global_position = home_pos
		else:
			position = home_pos
		velocity = Vector3.ZERO
		if state == State.GUARD:
			return
		_retarget_timer += delta
		if _retarget_timer >= 0.5 or _target_unit.is_empty():
			_retarget_timer = 0.0
			_target_unit = _pick_nearest_player_unit(player_units)
		if _target_unit.is_empty():
			state = State.GUARD
			return
		var ptpos: Vector3 = _target_unit.get("position", Vector3.ZERO)
		var ptradius: float = _target_unit.get("radius", 0.4)
		var pttype: int = _target_unit.get("type", CombatRules.UnitType.NONE)
		var ptid: int = _target_unit.get("id", -1)
		if home_pos.distance_to(ptpos) > 30.0:
			state = State.GUARD
			_target_unit = {}
			return
		var flat_look := Vector3(ptpos.x, home_pos.y, ptpos.z)
		if is_inside_tree() and home_pos.distance_squared_to(flat_look) > 0.001:
			look_at(flat_look, Vector3.UP)
		if CombatRules.in_range(home_pos, ptpos, ptradius, attack_range):
			state = State.ATTACK
			if cooldown_remaining <= 0.0:
				cooldown_remaining = cooldown
				var pdmg := CombatRules.damage(base_damage, 1, unit_state.type, pttype)
				attacked.emit(ptid, pdmg)
		else:
			state = State.CHASE
		return

	if state == State.RETURN:
		var dest := home_pos
		if has_gate and cur_pos.z > gate_pos.z + 1.0:
			dest = gate_pos
		var diff := Vector3(dest.x - cur_pos.x, 0.0, dest.z - cur_pos.z)
		if diff.length() <= 0.4 and dest == home_pos:
			if is_inside_tree():
				global_position = home_pos
			else:
				position = home_pos
			unit_state.restore()
			state = State.GUARD
			velocity = Vector3.ZERO
		else:
			_apply_ground_move(diff.normalized(), delta)
		return

	if state == State.GUARD:
		velocity = Vector3.ZERO
		return

	if cur_pos.distance_to(home_pos) > 30.0:
		start_return()
		return

	_retarget_timer += delta
	if _retarget_timer >= 0.5 or _target_unit.is_empty():
		_retarget_timer = 0.0
		_target_unit = _pick_nearest_player_unit(player_units)

	if _target_unit.is_empty():
		velocity = Vector3.ZERO
		return

	var tpos: Vector3 = _target_unit.get("position", Vector3.ZERO)
	var tradius: float = _target_unit.get("radius", 0.4)
	var ttype: int = _target_unit.get("type", CombatRules.UnitType.NONE)
	var tid: int = _target_unit.get("id", -1)

	if CombatRules.in_range(cur_pos, tpos, tradius, attack_range):
		state = State.ATTACK
		velocity = Vector3.ZERO
		if cooldown_remaining <= 0.0:
			cooldown_remaining = cooldown
			var dmg := CombatRules.damage(base_damage, 1, unit_state.type, ttype)
			attacked.emit(tid, dmg)
	else:
		state = State.CHASE
		var chase_dest := tpos
		if has_gate and cur_pos.z < gate_pos.z - 0.5 and tpos.z > gate_pos.z + 1.0:
			chase_dest = gate_pos
		var diff := Vector3(chase_dest.x - cur_pos.x, 0.0, chase_dest.z - cur_pos.z)
		if diff.length_squared() < 0.0001:
			velocity = Vector3.ZERO
			return
		var dir := diff.normalized()
		var next_pos := cur_pos + dir * move_speed * delta
		var in_safe_zone := CityZone.contains(next_pos, camp_radius) if camp_radius >= CityZone.HALF_SIZE else (next_pos.distance_to(camp_center) < camp_radius)
		if in_safe_zone:
			velocity = Vector3.ZERO
		else:
			_apply_ground_move(dir, delta)


func _apply_ground_move(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		velocity = Vector3.ZERO
		return
	var jump_step := _is_jumpable_step(dir)
	var steer := dir if jump_step else _steer_around_obstacles(dir)
	var hvel := steer * move_speed
	velocity.x = hvel.x
	velocity.z = hvel.z
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	elif jump_step or (is_on_wall() and steer == dir):
		velocity.y = 9.0
	var flat_vel := Vector3(hvel.x, 0.0, hvel.z)
	if is_inside_tree() and flat_vel.length_squared() > 0.0001:
		look_at(global_position + flat_vel.normalized(), Vector3.UP)
	move_and_slide()


func _is_jumpable_step(dir: Vector3) -> bool:
	if not is_inside_tree() or dir.length_squared() < 0.0001:
		return false
	var low_xf := global_transform
	low_xf.origin.y += 0.35
	if not test_move(low_xf, dir * 0.95):
		return false
	var high_xf := global_transform
	high_xf.origin.y += 1.55
	return not test_move(high_xf, dir * 1.5)


func _steer_around_obstacles(dir: Vector3) -> Vector3:
	if not is_inside_tree() or dir.length_squared() < 0.0001:
		return dir
	var high_xf := global_transform
	high_xf.origin.y += 1.55
	if not test_move(high_xf, dir * 1.6):
		return dir
	for a in [30.0, 60.0, 90.0, 120.0, 150.0]:
		for s in [_avoid_sign, -_avoid_sign]:
			var cand := dir.rotated(Vector3.UP, deg_to_rad(a * s))
			if not test_move(high_xf, cand * 2.0):
				_avoid_sign = s
				_avoid_timer = 1.0
				return cand
	return dir.rotated(Vector3.UP, deg_to_rad(90.0 * _avoid_sign))


func _pick_nearest_player_unit(player_units: Array) -> Dictionary:
	var cur_pos := global_position if is_inside_tree() else position
	var best: Dictionary = {}
	var best_dist: float = INF
	for u in player_units:
		if u.get("hp", 0) <= 0:
			continue
		var d: float = cur_pos.distance_to(u.get("position", Vector3.ZERO))
		if d < best_dist:
			best_dist = d
			best = u
	return best


func step_raid(delta: float, player_units: Array, target_buildings: Array, exposed_civilians: Array = []) -> void:
	if unit_state == null or unit_state.is_down():
		velocity = Vector3.ZERO
		return
	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	if _avoid_timer > 0.0:
		_avoid_timer = maxf(0.0, _avoid_timer - delta)

	var cur_pos := global_position if is_inside_tree() else position

	# 1. Find nearest alive soldier/general by edge distance
	var best_u: Dictionary = {}
	var best_u_edge := INF
	for u in player_units:
		if int(u.get("hp", 0)) <= 0:
			continue
		var upos: Vector3 = u.get("position", Vector3.ZERO)
		var urad: float = float(u.get("radius", 0.4))
		var u_edge := maxf(0.0, cur_pos.distance_to(upos) - urad)
		if u_edge < best_u_edge:
			best_u_edge = u_edge
			best_u = u

	# 2. Find nearest intact building/wall/gate by edge distance
	var best_b: Dictionary = {}
	var best_b_edge := INF
	for b in target_buildings:
		if bool(b.get("ruined", false)) or int(b.get("hp", 0)) <= 0:
			continue
		var bpos: Vector3 = b.get("pos", Vector3.ZERO)
		var brad: float = float(b.get("radius", 1.8))
		var b_edge := maxf(0.0, cur_pos.distance_to(bpos) - brad)
		if b_edge < best_b_edge:
			best_b_edge = b_edge
			best_b = b

	# 3. Check exposed civilians within 6.5m if closer than soldiers and not behind an closer wall
	var best_civ: Dictionary = {}
	var best_civ_edge := INF
	for civ in exposed_civilians:
		if int(civ.get("hp", 0)) <= 0:
			continue
		var cpos: Vector3 = civ.get("position", Vector3.ZERO)
		var crad: float = float(civ.get("radius", 0.4))
		var c_edge := maxf(0.0, cur_pos.distance_to(cpos) - crad)
		if c_edge <= 6.5 and c_edge < best_civ_edge:
			best_civ_edge = c_edge
			best_civ = civ

	if not best_civ.is_empty() and best_civ_edge < best_u_edge and (best_b.is_empty() or best_civ_edge <= best_b_edge + 1.0):
		best_u = best_civ
		best_u_edge = best_civ_edge

	# Attack whichever is strictly closer (unit/civilian or building/wall)!
	var target_is_unit := (not best_u.is_empty()) and (best_b.is_empty() or best_u_edge <= best_b_edge)
	if target_is_unit:
		var tpos: Vector3 = best_u.get("position", Vector3.ZERO)
		var tradius: float = float(best_u.get("radius", 0.4))
		var ttype: int = int(best_u.get("type", CombatRules.UnitType.NONE))
		var tid: int = int(best_u.get("id", -1))
		if CombatRules.in_range(cur_pos, tpos, tradius, attack_range):
			state = State.ATTACK
			velocity = Vector3.ZERO
			if cooldown_remaining <= 0.0:
				cooldown_remaining = cooldown
				var dmg := CombatRules.damage(base_damage, 1, unit_state.type, ttype)
				attacked.emit(tid, dmg)
		else:
			state = State.CHASE
			var move_dest := _route_across_bridge_if_needed(cur_pos, tpos)
			var diff := Vector3(move_dest.x - cur_pos.x, 0.0, move_dest.z - cur_pos.z)
			_apply_ground_move(diff.normalized(), delta)
		return

	if best_b.is_empty():
		var fallback_dest := _route_across_bridge_if_needed(cur_pos, Vector3.ZERO)
		var to_center := Vector3(fallback_dest.x - cur_pos.x, 0.0, fallback_dest.z - cur_pos.z)
		if to_center.length() > 2.0:
			state = State.CHASE
			_apply_ground_move(to_center.normalized(), delta)
		else:
			velocity = Vector3.ZERO
		return

	var b_pos: Vector3 = best_b.get("pos", Vector3.ZERO)
	var b_rad: float = float(best_b.get("radius", 1.8))
	var b_id: int = int(best_b.get("id", -1))
	if CombatRules.in_range(cur_pos, b_pos, b_rad, attack_range):
		state = State.ATTACK
		velocity = Vector3.ZERO
		if cooldown_remaining <= 0.0:
			cooldown_remaining = cooldown
			building_attacked.emit(b_id, base_damage)
	else:
		state = State.CHASE
		var b_dest := _route_across_bridge_if_needed(cur_pos, b_pos)
		var bdiff := Vector3(b_dest.x - cur_pos.x, 0.0, b_dest.z - cur_pos.z)
		_apply_ground_move(bdiff.normalized(), delta)


func _route_across_bridge_if_needed(cur_pos: Vector3, dest: Vector3) -> Vector3:
	# Route northern raiders across the Stone Bridge at (0, 0, -30) instead of falling into the river trench
	if cur_pos.z < -27.5 and dest.z > -25.0 and absf(cur_pos.x) > 3.2:
		return Vector3(0.0, cur_pos.y, -30.0)
	return dest
