class_name General
extends CharacterBody3D

signal moved(position: Vector3, direction: Vector3)
signal attacked(target_id: int, amount: int)

const MOVE_SPEED := 6.0
const ATTACK_COOLDOWN := 0.8
const BASE_DAMAGE := 25
const BASE_HP := 300

const DEFAULT_ART_THEME_PATH := "res://config/medieval_art_theme.tres"

var unit_state: UnitState = UnitState.new(0, CombatRules.UnitType.NONE, 1, BASE_HP)
var facing: Vector3 = Vector3.FORWARD
var move_heading: Vector3 = Vector3.FORWARD
var cooldown_remaining: float = 0.0
var is_defeated: bool = false
var art_theme: ArtThemeResource = null
var cam_yaw: float = deg_to_rad(36.0)
var cam_pitch: float = deg_to_rad(-44.0)
var target_yaw: float = deg_to_rad(36.0)
var target_pitch: float = deg_to_rad(-44.0)
var cam_dist: float = 58.0
var cam_min_dist: float = 22.0
var cam_max_dist: float = 135.0
var cam_min_pitch: float = deg_to_rad(-70.0)
var cam_max_pitch: float = deg_to_rad(-22.0)
var cam_zoom_step: float = 4.0
var block_left_drag: bool = false
var is_dragging_camera: bool = false
var was_camera_drag: bool = false
var _kb_dir: Vector3 = Vector3.ZERO
var _kb_dist: float = 0.0
var _kb_timer: float = 0.0
var _kb_duration: float = 0.32
var _press_screen_pos: Vector2 = Vector2.ZERO
var _mouse_down_for_cam: bool = false
var terrain_ref: TerrainGen = null


func _ready() -> void:
	if art_theme == null and ResourceLoader.exists(DEFAULT_ART_THEME_PATH):
		art_theme = ResourceLoader.load(DEFAULT_ART_THEME_PATH) as ArtThemeResource
	if art_theme != null:
		apply_art_theme(art_theme)
	_update_camera(1.0)


func apply_art_theme(theme: ArtThemeResource) -> void:
	if theme == null:
		return
	art_theme = theme
	cam_yaw = deg_to_rad(theme.camera_default_yaw_deg)
	target_yaw = cam_yaw
	cam_pitch = deg_to_rad(theme.camera_default_pitch_deg)
	target_pitch = cam_pitch
	cam_min_pitch = deg_to_rad(theme.camera_min_pitch_deg)
	cam_max_pitch = deg_to_rad(theme.camera_max_pitch_deg)
	cam_dist = theme.camera_default_dist
	cam_min_dist = theme.camera_min_dist
	cam_max_dist = theme.camera_max_dist
	cam_zoom_step = theme.camera_zoom_step
	var cam := get_node_or_null("Camera3D") as Camera3D
	if cam != null:
		cam.fov = theme.camera_fov
		cam.near = theme.camera_near
		cam.far = theme.camera_far
	_update_camera(1.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				var hovered := get_viewport().gui_get_hovered_control()
				if hovered == null:
					_mouse_down_for_cam = true
					_press_screen_pos = mb.position
					is_dragging_camera = false
					was_camera_drag = false
			else:
				var any_still_held := (
					Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
					or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
					or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
				)
				if not any_still_held:
					_mouse_down_for_cam = false
					is_dragging_camera = false
		if mb.pressed:
			var hovered_w := get_viewport().gui_get_hovered_control()
			if hovered_w != null:
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				cam_dist = maxf(cam_min_dist, cam_dist - cam_zoom_step)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				cam_dist = minf(cam_max_dist, cam_dist + cam_zoom_step)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var right_or_mid := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
		var left_ok := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not block_left_drag
		if _mouse_down_for_cam and (left_ok or right_or_mid):
			if mm.position.distance_to(_press_screen_pos) > 5.0:
				is_dragging_camera = true
				was_camera_drag = true
			target_yaw -= mm.relative.x * 0.0075
			target_pitch = clampf(target_pitch - mm.relative.y * 0.0060, cam_min_pitch, cam_max_pitch)


static func move_vector(input: Vector2) -> Vector3:
	if input.length_squared() < 0.0001:
		return Vector3.ZERO
	var n: Vector2 = input.normalized()
	return Vector3(n.x, 0.0, n.y) * MOVE_SPEED


func _physics_process(delta: float) -> void:
	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)

	# Keyboard panoramic yaw rotation support (Q / E or Left / Right arrows)
	if is_inside_tree() and get_viewport().gui_get_focus_owner() == null:
		var yaw_key := 0.0
		if Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT):
			yaw_key -= 1.0
		if Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_RIGHT):
			yaw_key += 1.0
		if absf(yaw_key) > 0.01:
			target_yaw += yaw_key * 1.85 * delta

	_update_camera(delta)

	if is_defeated or unit_state.is_down():
		velocity = Vector3.ZERO
		return

	if _kb_timer > 0.0:
		var dt := minf(delta, _kb_timer)
		var spd := (_kb_dist / _kb_duration) * 2.0 * (_kb_timer / _kb_duration)
		_kb_timer = maxf(0.0, _kb_timer - delta)
		velocity.x = _kb_dir.x * spd
		velocity.z = _kb_dir.z * spd
		move_and_slide()
		if terrain_ref != null and is_inside_tree():
			var prog := clampf(1.0 - (_kb_timer / _kb_duration), 0.0, 1.0)
			var fy := terrain_ref.walkable_height_at(global_position.x, global_position.z) + 0.18
			global_position.y = fy + sin(prog * PI) * 0.95
		return

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var rot_input := input.rotated(-cam_yaw)
	step_move(rot_input, delta)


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
		var floor_y := terrain_ref.walkable_height_at(global_position.x, global_position.z) + 0.18
		var on_ground := is_on_floor() or (global_position.y <= floor_y + 0.08 and velocity.y <= 0.0)
		if not on_ground:
			velocity.y -= 20.0 * delta
		elif Input.is_key_pressed(KEY_SPACE):
			velocity.y = 8.5
		else:
			velocity.y = 0.0
			global_position.y = floor_y
		move_and_slide()
		var after_floor_y := terrain_ref.walkable_height_at(global_position.x, global_position.z) + 0.18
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


func apply_knockback(push_dir: Vector3, distance: float = 5.8, duration: float = 0.32) -> void:
	var flat := Vector3(push_dir.x, 0.0, push_dir.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3(0.0, 0.0, -1.0)
	_kb_dir = flat.normalized()
	_kb_dist = maxf(0.5, distance)
	_kb_duration = maxf(0.1, duration)
	_kb_timer = _kb_duration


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
