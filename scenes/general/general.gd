class_name General
extends CharacterBody3D

signal moved(position: Vector3, direction: Vector3)
signal attacked(target_id: int, amount: int)

const MOVE_SPEED := 6.0
const ATTACK_COOLDOWN := 0.8
const BASE_DAMAGE := 25
const BASE_HP := 300

var unit_state: UnitState = UnitState.new(0, CombatRules.UnitType.NONE, 1, BASE_HP)
var facing: Vector3 = Vector3.FORWARD
var move_heading: Vector3 = Vector3.FORWARD
var cooldown_remaining: float = 0.0
var is_defeated: bool = false


static func move_vector(input: Vector2) -> Vector3:
	if input.length_squared() < 0.0001:
		return Vector3.ZERO
	var n: Vector2 = input.normalized()
	return Vector3(n.x, 0.0, n.y) * MOVE_SPEED


func _physics_process(delta: float) -> void:
	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)

	if is_defeated or unit_state.is_down():
		velocity = Vector3.ZERO
		return

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	step_move(input, delta)


func step_move(input: Vector2, _delta: float) -> void:
	var vel := move_vector(input)
	velocity = vel
	move_and_slide()
	if vel.length_squared() > 0.0001:
		move_heading = vel.normalized()
		facing = move_heading
		var model := get_node_or_null("Model")
		if model != null:
			model.look_at(model.global_position + move_heading, Vector3.UP)
		moved.emit(global_position, move_heading)


func try_attack(aim_dir: Vector3, candidates: Array) -> int:
	if is_defeated or unit_state.is_down():
		return -1
	if cooldown_remaining > 0.0:
		return -1
	cooldown_remaining = ATTACK_COOLDOWN
	if aim_dir.length_squared() > 0.0001:
		facing = Vector3(aim_dir.x, 0.0, aim_dir.z).normalized()

	var target_id := CombatRules.pick_melee_target(global_position, facing, candidates)
	if target_id >= 0:
		var target_type := CombatRules.UnitType.NONE
		for c in candidates:
			if c.get("id", -1) == target_id:
				target_type = c.get("type", CombatRules.UnitType.NONE)
				break
		var dmg := CombatRules.damage(BASE_DAMAGE, 1, CombatRules.UnitType.NONE, target_type)
		attacked.emit(target_id, dmg)
	return target_id
