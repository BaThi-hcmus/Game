class_name Enemy
extends CharacterBody3D

enum State { GUARD, CHASE, ATTACK, RETURN }

signal attacked(target_id: int, amount: int)
signal hit_received(enemy_id: int)
signal downed(enemy_id: int, gold_drop: int, is_boss: bool)

var unit_state: UnitState
var state: int = State.GUARD
var home_pos: Vector3 = Vector3.ZERO
var base_damage: int = 8
var cooldown: float = 1.2
var attack_range: float = 1.5
var move_speed: float = 4.0
var body_radius: float = 0.4
var gold_drop: int = 10
var is_boss: bool = false
var gate_pos: Vector3 = Vector3.ZERO
var has_gate: bool = false

var cooldown_remaining: float = 0.0
var _retarget_timer: float = 0.0
var _target_unit: Dictionary = {}
var _avoid_sign: float = 1.0


func setup(p_id: int, kind: String, p_home: Vector3) -> void:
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
	state = State.RETURN
	_target_unit = {}


func reset_to_home() -> void:
	unit_state.restore()
	global_position = home_pos
	state = State.GUARD
	cooldown_remaining = 0.0
	_target_unit = {}


func step(delta: float, player_units: Array, camp_center: Vector3 = Vector3.ZERO, camp_radius: float = 8.0) -> void:
	if unit_state == null or unit_state.is_down():
		velocity = Vector3.ZERO
		return

	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)

	if state == State.RETURN:
		var dest := home_pos
		if has_gate and global_position.z > gate_pos.z + 1.0:
			dest = gate_pos
		var diff := Vector3(dest.x - global_position.x, 0.0, dest.z - global_position.z)
		if diff.length() <= 0.4 and dest == home_pos:
			global_position = home_pos
			unit_state.restore()
			state = State.GUARD
			velocity = Vector3.ZERO
		else:
			var steer := _steer_around_obstacles(diff.normalized())
			var hvel := steer * move_speed
			velocity.x = hvel.x
			velocity.z = hvel.z
			if not is_on_floor():
				velocity.y -= 20.0 * delta
			elif is_on_wall() and steer == diff.normalized():
				velocity.y = 8.5
			if is_inside_tree():
				look_at(global_position + hvel.normalized(), Vector3.UP)
			move_and_slide()
		return

	if state == State.GUARD:
		velocity = Vector3.ZERO
		return

	if global_position.distance_to(home_pos) > 30.0:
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

	if CombatRules.in_range(global_position, tpos, tradius, attack_range):
		state = State.ATTACK
		velocity = Vector3.ZERO
		if cooldown_remaining <= 0.0:
			cooldown_remaining = cooldown
			var dmg := CombatRules.damage(base_damage, 1, unit_state.type, ttype)
			attacked.emit(tid, dmg)
	else:
		state = State.CHASE
		var chase_dest := tpos
		if has_gate and global_position.z < gate_pos.z - 0.5 and tpos.z > gate_pos.z + 1.0:
			chase_dest = gate_pos
		var diff := Vector3(chase_dest.x - global_position.x, 0.0, chase_dest.z - global_position.z)
		var next_pos := global_position + diff.normalized() * move_speed * delta
		if next_pos.distance_to(camp_center) < camp_radius:
			velocity = Vector3.ZERO
		else:
			var steer := _steer_around_obstacles(diff.normalized())
			var hvel := steer * move_speed
			velocity.x = hvel.x
			velocity.z = hvel.z
			if not is_on_floor():
				velocity.y -= 20.0 * delta
			elif is_on_wall() and steer == diff.normalized():
				velocity.y = 8.5
			if is_inside_tree():
				look_at(global_position + hvel.normalized(), Vector3.UP)
			move_and_slide()


func _steer_around_obstacles(dir: Vector3) -> Vector3:
	if not is_inside_tree() or dir.length_squared() < 0.0001:
		return dir
	var probe_xf := global_transform
	probe_xf.origin.y += 0.9
	if not test_move(probe_xf, dir * 1.3):
		return dir
	for a in [40.0, 75.0, 110.0]:
		for s in [_avoid_sign, -_avoid_sign]:
			var cand := dir.rotated(Vector3.UP, deg_to_rad(a * s))
			if not test_move(probe_xf, cand * 1.3):
				_avoid_sign = s
				return cand
	return dir.rotated(Vector3.UP, deg_to_rad(90.0 * _avoid_sign))


func _pick_nearest_player_unit(player_units: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = INF
	for u in player_units:
		if u.get("hp", 0) <= 0:
			continue
		var d: float = global_position.distance_to(u.get("position", Vector3.ZERO))
		if d < best_dist:
			best_dist = d
			best = u
	return best
