class_name CrocodileAI
extends RefCounted

enum State {
	IDLE,
	SLEEPING,
	CHASE,
	EATING,
	RETURNING,
	DEAD,
}

const DETECT_RANGE := 10.0
const BAMBOO_DETECT_RANGE := 3.0
const EATING_DETECT_RANGE := 3.0
const BOSS_WAKE_RANGE := 5.0
const TARGET_LOCK_S := 3.0
const LEASH_DIST := 35.0

var id: int = 1
var group_id: int = 0
var is_boss: bool = false
var hp: int = 200
var max_hp: int = 200
var damage: int = 20
var cooldown_s: float = 2.0
var attack_range: float = 1.8
var body_radius: float = 0.8
var speed_mud: float = 4.0
var speed_dry: float = 2.5
var turn_speed_deg: float = 60.0

var home_pos: Vector3 = Vector3.ZERO
var position: Vector3 = Vector3.ZERO
var facing: Vector3 = Vector3(0.0, 0.0, 1.0)

var state: int = State.IDLE
var target_id: int = -1
var target_lock_timer: float = 0.0
var eat_timer: float = 0.0
var bait_pos: Vector3 = Vector3(-10.0, 0.0, 10.0)
var sink_offset_y: float = 0.0
var emerged_just_now: bool = false
var use_world_coords: bool = false
var ever_seen: bool = false
var last_seen_pos: Vector3 = Vector3.ZERO


func _init(p_id: int = 1, p_group_id: int = 0, p_home: Vector3 = Vector3.ZERO, p_is_boss: bool = false, p_world_coords: bool = false) -> void:
	id = p_id
	group_id = p_group_id
	home_pos = p_home
	position = p_home
	last_seen_pos = p_home
	is_boss = p_is_boss
	use_world_coords = p_world_coords
	if is_boss:
		max_hp = 800
		hp = 800
		damage = 40
		cooldown_s = 2.5
		attack_range = 2.5
		body_radius = 1.5
		speed_mud = 3.5
		speed_dry = 2.0
		turn_speed_deg = 45.0
		state = State.SLEEPING
	else:
		state = State.IDLE


func current_speed(mud_drained: bool) -> float:
	var z := SwampTerrain.get_world_zone(position, false) if use_world_coords else SwampTerrain.get_zone(position, false)
	if not mud_drained and z == SwampTerrain.Zone.MUD:
		return speed_mud
	return speed_dry


func update_submersion(dt: float, mud_drained: bool, in_mud_or_water: bool) -> void:
	emerged_just_now = false
	var target_depth := 0.0
	if not mud_drained and in_mud_or_water and (state == State.IDLE or state == State.SLEEPING):
		target_depth = -1.05 if is_boss else -0.55
	var full_depth := 1.05 if is_boss else 0.55
	var prev_offset := sink_offset_y
	if sink_offset_y < target_depth:
		# Emerge in 0.4s
		var emerge_rate := full_depth / 0.4
		sink_offset_y = minf(target_depth, sink_offset_y + emerge_rate * maxf(0.0, dt))
		if prev_offset <= -0.15 and target_depth == 0.0 and sink_offset_y > -0.15:
			emerged_just_now = true
	elif sink_offset_y > target_depth:
		# Sink in 1.0s
		var sink_rate := full_depth / 1.0
		sink_offset_y = maxf(target_depth, sink_offset_y - sink_rate * maxf(0.0, dt))


func turn_towards(target_dir: Vector3, dt: float) -> void:
	var desired := Vector2(target_dir.x, target_dir.z)
	if desired.length_squared() < 0.00001:
		return
	desired = desired.normalized()
	var cur := Vector2(facing.x, facing.z)
	if cur.length_squared() < 0.00001:
		facing = Vector3(desired.x, 0.0, desired.y)
		return
	cur = cur.normalized()
	var cur_ang := atan2(cur.y, cur.x)
	var dst_ang := atan2(desired.y, desired.x)
	var diff := wrapf(dst_ang - cur_ang, -PI, PI)
	var max_step := deg_to_rad(turn_speed_deg) * maxf(0.0, dt)
	var new_ang := cur_ang + clampf(diff, -max_step, max_step)
	facing = Vector3(cos(new_ang), 0.0, sin(new_ang))


func can_detect_unit(unit_pos: Vector3, last_attack_age_s: float) -> bool:
	var dist := Vector2(unit_pos.x - position.x, unit_pos.z - position.z).length()
	if state == State.EATING:
		return dist <= EATING_DETECT_RANGE
	var concealed := SwampTerrain.is_concealed_in_bamboo_world(unit_pos, last_attack_age_s) if use_world_coords else SwampTerrain.is_concealed_in_bamboo(unit_pos, last_attack_age_s)
	if concealed:
		return dist < BAMBOO_DETECT_RANGE
	return dist <= DETECT_RANGE


func wake_boss() -> void:
	if is_boss and state == State.SLEEPING:
		state = State.IDLE


func on_damaged(dmg: int, attacker_id: int) -> void:
	if state == State.DEAD:
		return
	hp = maxi(0, hp - dmg)
	if hp == 0:
		state = State.DEAD
		target_id = -1
		return
	if is_boss and state == State.SLEEPING:
		wake_boss()
	if state == State.IDLE or state == State.EATING:
		state = State.CHASE
		if attacker_id >= 0:
			target_id = attacker_id
			target_lock_timer = TARGET_LOCK_S
	elif state == State.RETURNING:
		var dist_home := Vector2(position.x - home_pos.x, position.z - home_pos.z).length()
		if dist_home <= LEASH_DIST:
			state = State.CHASE
			target_id = attacker_id
			target_lock_timer = TARGET_LOCK_S


static func sync_group_alert(crocs: Array) -> void:
	var group_target: Dictionary = {}
	for c in crocs:
		var ai: CrocodileAI = c["ai"] if c is Dictionary else c
		if ai == null or ai.is_boss or ai.state == State.DEAD:
			continue
		if ai.state == State.CHASE and ai.target_id >= 0 and not group_target.has(ai.group_id):
			group_target[ai.group_id] = ai.target_id
	if group_target.is_empty():
		return
	for c in crocs:
		var ai: CrocodileAI = c["ai"] if c is Dictionary else c
		if ai == null or ai.is_boss or ai.state == State.DEAD or ai.state == State.CHASE or ai.state == State.RETURNING:
			continue
		if group_target.has(ai.group_id):
			var dist_home := Vector2(ai.position.x - ai.home_pos.x, ai.position.z - ai.home_pos.z).length()
			if dist_home <= LEASH_DIST:
				ai.state = State.CHASE
				ai.target_id = int(group_target[ai.group_id])
				ai.target_lock_timer = TARGET_LOCK_S


func step_ai(dt: float, candidates: Array) -> void:
	if state == State.DEAD:
		return

	var dist_home := Vector2(position.x - home_pos.x, position.z - home_pos.z).length()
	if state == State.CHASE and dist_home > LEASH_DIST:
		state = State.RETURNING
		target_id = -1
		target_lock_timer = 0.0
		return

	if state == State.SLEEPING:
		for c in candidates:
			if int(c.get("hp", 0)) <= 0:
				continue
			var cpos: Vector3 = c.get("position", Vector3.ZERO)
			if Vector2(cpos.x - position.x, cpos.z - position.z).length() <= BOSS_WAKE_RANGE:
				wake_boss()
				break
		if state == State.SLEEPING:
			return

	target_lock_timer = maxf(0.0, target_lock_timer - dt)

	# Check if current target is still alive
	var current_target_alive := false
	if target_id >= 0:
		for c in candidates:
			if int(c.get("id", -1)) == target_id and int(c.get("hp", 0)) > 0:
				current_target_alive = true
				break
	if not current_target_alive:
		target_id = -1
		target_lock_timer = 0.0

	if target_id >= 0 and target_lock_timer > 0.0:
		return

	# Pick nearest detected candidate
	var best_id := -1
	var best_dist := INF
	for c in candidates:
		var cid := int(c.get("id", -1))
		if cid < 0 or int(c.get("hp", 0)) <= 0:
			continue
		var cpos: Vector3 = c.get("position", Vector3.ZERO)
		var atk_age := float(c.get("last_attack_age_s", 99.0))
		if not can_detect_unit(cpos, atk_age):
			continue
		var d := Vector2(cpos.x - position.x, cpos.z - position.z).length()
		if d < best_dist:
			best_dist = d
			best_id = cid

	if best_id >= 0:
		state = State.CHASE
		if best_id != target_id:
			target_id = best_id
			target_lock_timer = TARGET_LOCK_S
	elif state == State.CHASE:
		state = State.RETURNING
