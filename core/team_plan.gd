class_name TeamPlan
extends RefCounted

enum ActionType {
	TAN_CONG,
	BO_TRI,
	NHU,
}

enum PlanState {
	CHUA_CO_LENH,
	DANG_DEN,
	SAN_SANG,
	DANG_THI_HANH,
	XONG,
	TAN_RA,
}

const LURE_TRIGGER_DIST := 8.0
const LURE_MAX_DIST := 25.0

var squad_id: int = 1
var state: int = PlanState.CHUA_CO_LENH
var action_type: int = ActionType.BO_TRI

var has_wait_point: bool = false
var wait_point: Vector3 = Vector3.ZERO
var waypoints: Array[Vector3] = []

var target_id: int = -1
var target_pos: Vector3 = Vector3.ZERO

var lure_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var lure_traveled: float = 0.0
var lure_running: bool = false
var current_waypoint_idx: int = 0
var retreat_mode: bool = false


func _init(p_squad_id: int = 1) -> void:
	squad_id = p_squad_id


static func state_label(st: int) -> String:
	match st:
		PlanState.CHUA_CO_LENH: return "Chưa lệnh"
		PlanState.DANG_DEN: return "Đang đến"
		PlanState.SAN_SANG: return "Sẵn sàng"
		PlanState.DANG_THI_HANH: return "Đang thi hành"
		PlanState.XONG: return "Xong"
		PlanState.TAN_RA: return "Tan rã"
	return "?"


static func action_label(act: int) -> String:
	match act:
		ActionType.TAN_CONG: return "Tấn công"
		ActionType.BO_TRI: return "Bố trí"
		ActionType.NHU: return "Nhử"
	return "?"


func set_plan(
	p_action: int,
	p_has_wait: bool,
	p_wait_point: Vector3,
	p_target_pos: Vector3,
	p_target_id: int = -1,
	p_lure_dir: Vector3 = Vector3(0.0, 0.0, 1.0),
	p_waypoints: Array[Vector3] = []
) -> void:
	action_type = p_action
	has_wait_point = p_has_wait
	wait_point = p_wait_point
	target_pos = p_target_pos
	target_id = p_target_id
	var flat_dir := Vector3(p_lure_dir.x, 0.0, p_lure_dir.z)
	lure_dir = flat_dir.normalized() if flat_dir.length_squared() > 0.00001 else Vector3(0.0, 0.0, 1.0)
	waypoints = p_waypoints.duplicate()
	current_waypoint_idx = 0
	retreat_mode = false
	lure_traveled = 0.0
	lure_running = false
	if state == PlanState.DANG_THI_HANH or state == PlanState.XONG:
		state = PlanState.DANG_DEN if has_wait_point else PlanState.SAN_SANG


func start_battle() -> void:
	if state == PlanState.TAN_RA:
		return
	current_waypoint_idx = 0
	retreat_mode = false
	state = PlanState.DANG_DEN if has_wait_point else PlanState.SAN_SANG


func step_waypoint(pos: Vector3, arrive_dist: float = 2.0) -> Vector3:
	while current_waypoint_idx < waypoints.size():
		var wp := waypoints[current_waypoint_idx]
		if Vector2(pos.x - wp.x, pos.z - wp.z).length() <= arrive_dist:
			current_waypoint_idx += 1
		else:
			return wp
	return wait_point if has_wait_point else pos


func can_self_defend() -> bool:
	return state == PlanState.DANG_DEN or state == PlanState.SAN_SANG


func on_arrived_wait_point() -> void:
	if state == PlanState.DANG_DEN:
		state = PlanState.SAN_SANG


func deploy() -> void:
	if state == PlanState.TAN_RA:
		return
	if state == PlanState.DANG_DEN or state == PlanState.SAN_SANG or state == PlanState.CHUA_CO_LENH:
		state = PlanState.DANG_THI_HANH


func complete_action() -> void:
	if state == PlanState.DANG_THI_HANH:
		state = PlanState.XONG


func on_soldiers_changed(alive_count: int) -> void:
	if alive_count <= 0:
		state = PlanState.TAN_RA


func can_auto_attack() -> bool:
	# In DANG_DEN and SAN_SANG, soldiers only self-defend when attacked, never auto-attack.
	return state == PlanState.DANG_THI_HANH or state == PlanState.XONG


func update_lure(nearest_chaser_dist: float, has_chasers: bool, step_dist: float) -> String:
	if state != PlanState.DANG_THI_HANH or action_type != ActionType.NHU:
		return "IDLE"
	if not has_chasers and lure_traveled > 0.0:
		lure_running = false
		state = PlanState.XONG
		return "DONE"
	if lure_traveled >= LURE_MAX_DIST:
		lure_running = false
		state = PlanState.XONG
		return "DONE_FIGHT"
	if nearest_chaser_dist <= LURE_TRIGGER_DIST:
		lure_running = true
		lure_traveled = minf(LURE_MAX_DIST, lure_traveled + maxf(0.0, step_dist))
		return "RUN"
	if lure_running and nearest_chaser_dist > LURE_TRIGGER_DIST:
		lure_running = false
		return "WAIT"
	return "WAIT"
