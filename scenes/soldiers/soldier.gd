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
var _stuck_timer: float = 0.0
var _stuck_anchor: Vector3 = Vector3.ZERO
var _avoid_sign: float = 1.0
var _avoid_timer: float = 0.0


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
	_stuck_anchor = global_position


func step(delta: float, command: int, general_pos: Vector3, slot_pos: Vector3, enemies: Array, general_down: bool = false) -> void:
	if unit_state == null or unit_state.is_down():
		velocity = Vector3.ZERO
		return

	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)

	if general_down:
		current_target_id = -1
		velocity = Vector3.ZERO
		return

	if command == CombatRules.Command.RETREAT:
		current_target_id = -1
		_move_towards(slot_pos, delta, general_pos)
		return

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
		if cooldown_remaining <= 0.0:
			cooldown_remaining = cooldown
			var dmg := CombatRules.damage(base_damage, unit_state.level, unit_state.type, etype)
			attacked.emit(target_id, dmg)
	else:
		if command == CombatRules.Command.ADVANCE:
			_move_towards(epos, delta, general_pos)
		else:
			_move_towards(slot_pos, delta, general_pos)


func _move_towards(dest: Vector3, delta: float, general_pos: Vector3) -> void:
	var diff := Vector3(dest.x - global_position.x, 0.0, dest.z - global_position.z)
	if diff.length() <= 0.15:
		velocity = Vector3.ZERO
		_stuck_timer = 0.0
		_stuck_anchor = global_position
		return

	var dir := diff.normalized()
	if _avoid_timer > 0.0:
		_avoid_timer = maxf(0.0, _avoid_timer - delta)
	var steer := _steer_around_obstacles(dir)
	var hvel := steer * move_speed
	velocity.x = hvel.x
	velocity.z = hvel.z
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	elif is_on_wall() and steer == dir:
		velocity.y = 8.5
	if is_inside_tree():
		look_at(global_position + hvel.normalized(), Vector3.UP)
	move_and_slide()

	_stuck_timer += delta
	if _stuck_timer >= STUCK_WINDOW:
		if global_position.distance_to(_stuck_anchor) < STUCK_MIN_DIST and global_position.distance_to(general_pos) > 10.0:
			global_position = general_pos + Vector3(1.0, 0.5, 1.0)
		_stuck_timer = 0.0
		_stuck_anchor = global_position


func _steer_around_obstacles(dir: Vector3) -> Vector3:
	if not is_inside_tree():
		return dir
	# Raise slightly to ignore 0.5m steppable curbs; detect >0.9m tall walls/blocks
	var probe_xf := global_transform
	probe_xf.origin.y += 0.9
	if not test_move(probe_xf, dir * 1.3):
		return dir

	var angles := [40.0, 75.0, 110.0]
	for a in angles:
		for s in [_avoid_sign, -_avoid_sign]:
			var cand := dir.rotated(Vector3.UP, deg_to_rad(a * s))
			if not test_move(probe_xf, cand * 1.3):
				_avoid_sign = s
				_avoid_timer = 0.6
				return cand
	return dir.rotated(Vector3.UP, deg_to_rad(90.0 * _avoid_sign))
