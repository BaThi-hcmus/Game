class_name SwampStoryState
extends RefCounted

enum State {
	NOT_MET,
	GUIDING,
	AT_ELDER,
	DECLINED,
	ARMED,
}

const INTERACT_DIST := 4.0
const GUIDE_MAX_GAP := 12.0
const WAIT_TIMEOUT_S := 10.0

var state: int = State.NOT_MET
var village_met: bool = false
var fang_weapon_owned: bool = false
var wait_timer: float = 0.0
var is_waiting_for_general: bool = false


func can_ask_farmer(dist_to_farmer: float) -> bool:
	return state == State.NOT_MET and dist_to_farmer <= INTERACT_DIST


func start_guiding() -> bool:
	if state != State.NOT_MET:
		return false
	state = State.GUIDING
	wait_timer = 0.0
	is_waiting_for_general = false
	return true


func step_guiding(dt: float, dist_to_general: float) -> String:
	if state != State.GUIDING:
		return ""
	if dist_to_general > GUIDE_MAX_GAP:
		is_waiting_for_general = true
		wait_timer += dt
		if wait_timer >= WAIT_TIMEOUT_S:
			state = State.NOT_MET
			wait_timer = 0.0
			is_waiting_for_general = false
			return "return_home"
		return "wait"
	is_waiting_for_general = false
	wait_timer = 0.0
	return "walk"


func arrive_at_elder() -> void:
	if state == State.GUIDING or state == State.DECLINED:
		state = State.AT_ELDER
		village_met = true


func can_ask_elder_again(dist_to_elder: float) -> bool:
	return state == State.DECLINED and dist_to_elder <= INTERACT_DIST


func accept_quest() -> void:
	state = State.ARMED
	village_met = true
	fang_weapon_owned = true


func decline_quest() -> void:
	state = State.DECLINED
	village_met = true


func to_save_dict() -> Dictionary:
	# If exiting while GUIDING, reload as NOT_MET per UC48 spec
	var saved_state := state if state != State.GUIDING else State.NOT_MET
	return {
		"state": saved_state,
		"village_met": village_met,
		"fang_weapon_owned": fang_weapon_owned,
	}


func load_save_dict(d: Dictionary) -> void:
	village_met = bool(d.get("village_met", false))
	fang_weapon_owned = bool(d.get("fang_weapon_owned", false))
	if fang_weapon_owned:
		state = State.ARMED
	elif village_met:
		var st := int(d.get("state", State.DECLINED))
		state = State.DECLINED if st == State.GUIDING or st == State.AT_ELDER else st
	else:
		state = State.NOT_MET
	wait_timer = 0.0
	is_waiting_for_general = false
