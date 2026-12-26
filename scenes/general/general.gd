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
var cam_yaw: float = 0.0
var cam_pitch: float = -0.75
var target_yaw: float = 0.0
var target_pitch: float = -0.75
var cam_dist: float = 18.0
var terrain_ref: TerrainGen = null


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		target_yaw -= event.relative.x * 0.006
		target_pitch = clampf(target_pitch - event.relative.y * 0.006, -1.35, -0.25)
	elif event is InputEventMouseButton and event.pressed:
		var hovered := get_viewport().gui_get_hovered_control()
		if hovered != null:
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = maxf(6.0, cam_dist - 1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = minf(36.0, cam_dist + 1.5)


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
	var rot_input := input.rotated(-cam_yaw)
	step_move(rot_input, delta)
	_update_camera(delta)


func _update_camera(delta: float) -> void:
	var cam := get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		return
	cam_yaw = lerpf(cam_yaw, target_yaw, minf(1.0, delta * 14.0))
	cam_pitch = lerpf(cam_pitch, target_pitch, minf(1.0, delta * 14.0))
	var offset := Vector3(0, 0, cam_dist).rotated(Vector3.RIGHT, cam_pitch).rotated(Vector3.UP, cam_yaw)
	cam.position = Vector3(0, 1.2, 0) + offset
	cam.look_at(global_position + Vector3(0, 1.2, 0), Vector3.UP)


func step_move(input: Vector2, delta: float) -> void:
	var vel := move_vector(input)
	velocity.x = vel.x
	velocity.z = vel.z
	if terrain_ref != null and is_inside_tree():
		var floor_y := terrain_ref.quantized_height_at(global_position.x, global_position.z) + 0.18
		var on_ground := is_on_floor() or (global_position.y <= floor_y + 0.08 and velocity.y <= 0.0)
		if not on_ground:
			velocity.y -= 20.0 * delta
		elif Input.is_key_pressed(KEY_SPACE):
			velocity.y = 8.5
		else:
			velocity.y = 0.0
			global_position.y = floor_y
		move_and_slide()
		var after_floor_y := terrain_ref.quantized_height_at(global_position.x, global_position.z) + 0.18
		if global_position.y < after_floor_y:
			global_position.y = after_floor_y
			if velocity.y < 0.0:
				velocity.y = 0.0
	else:
		if not is_on_floor():
			velocity.y -= 20.0 * delta
		elif Input.is_key_pressed(KEY_SPACE):
			velocity.y = 8.5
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
