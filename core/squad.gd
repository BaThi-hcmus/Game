class_name Squad
extends RefCounted

enum Stance { HOLD_POST, AGGRESSIVE }
enum Role { GARRISON = 0, EXPEDITION = 1 }
enum OrderType { IN_CAMP = 0, GUARD_POST = 1, POINT_GUARD = 2, LINE_FORMATION = 3 }

var id: int = 1
var name: String = "Đội 1"
var member_ids: Array[int] = []
var post_id: int = -1
var leader_id: int = -1
var stance: int = Stance.HOLD_POST

var role: int = Role.GARRISON
var order_type: int = OrderType.IN_CAMP
var anchor_pos: Vector3 = Vector3.ZERO
var line_start: Vector3 = Vector3.ZERO
var line_end: Vector3 = Vector3.ZERO
var facing_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var slot_map: Dictionary = {} # uid (int) -> Vector3
var saved_deployment: Dictionary = {}
var player_pinned: bool = false
var formation_offset: Vector2 = Vector2.ZERO
var formation_cols: int = 6
var has_custom_formation: bool = false


func _init(p_id: int = 1, p_name: String = "Đội 1") -> void:
	id = p_id
	name = p_name


func add_member(uid: int) -> void:
	if not (uid in member_ids):
		member_ids.append(uid)


func remove_member(uid: int) -> void:
	member_ids.erase(uid)
	slot_map.erase(uid)
	if leader_id == uid:
		leader_id = -1


func has_member(uid: int) -> bool:
	return uid in member_ids


func size() -> int:
	return member_ids.size()


func capture_deployment_snapshot() -> void:
	if role != Role.GARRISON or order_type == OrderType.IN_CAMP:
		return
	saved_deployment = {
		"order_type": order_type,
		"post_id": post_id,
		"anchor_pos": [anchor_pos.x, anchor_pos.y, anchor_pos.z],
		"line_start": [line_start.x, line_start.y, line_start.z],
		"line_end": [line_end.x, line_end.y, line_end.z],
		"facing_dir": [facing_dir.x, facing_dir.y, facing_dir.z],
	}


func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"members": member_ids.duplicate(),
		"post_id": post_id,
		"leader": leader_id,
		"stance": "AGGRESSIVE" if stance == Stance.AGGRESSIVE else "HOLD_POST",
		"role": "EXPEDITION" if role == Role.EXPEDITION else "GARRISON",
		"order_type": order_type,
		"anchor_pos": [anchor_pos.x, anchor_pos.y, anchor_pos.z],
		"line_start": [line_start.x, line_start.y, line_start.z],
		"line_end": [line_end.x, line_end.y, line_end.z],
		"facing_dir": [facing_dir.x, facing_dir.y, facing_dir.z],
		"saved_deployment": saved_deployment.duplicate(true),
		"player_pinned": player_pinned,
		"formation_offset": [formation_offset.x, formation_offset.y],
		"formation_cols": formation_cols,
		"has_custom_formation": has_custom_formation,
	}


static func _vec3_from_arr(v: Variant, fallback: Vector3) -> Vector3:
	if v is Array and (v as Array).size() >= 3:
		var a := v as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


static func from_dict(d: Dictionary) -> Squad:
	var s := Squad.new(int(d.get("id", 1)), str(d.get("name", "Đội 1")))
	s.post_id = int(d.get("post_id", -1))
	s.leader_id = int(d.get("leader", -1))
	s.stance = Stance.AGGRESSIVE if str(d.get("stance", "HOLD_POST")) == "AGGRESSIVE" else Stance.HOLD_POST
	s.role = Role.EXPEDITION if str(d.get("role", "GARRISON")) == "EXPEDITION" else Role.GARRISON
	if d.has("order_type"):
		s.order_type = int(d.get("order_type", OrderType.IN_CAMP))
	else:
		s.order_type = OrderType.GUARD_POST if s.post_id > 0 else OrderType.IN_CAMP
	s.anchor_pos = _vec3_from_arr(d.get("anchor_pos", null), Vector3.ZERO)
	s.line_start = _vec3_from_arr(d.get("line_start", null), Vector3.ZERO)
	s.line_end = _vec3_from_arr(d.get("line_end", null), Vector3.ZERO)
	var fdir := _vec3_from_arr(d.get("facing_dir", null), Vector3(0.0, 0.0, -1.0))
	s.facing_dir = fdir.normalized() if fdir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	var sd: Variant = d.get("saved_deployment", {})
	if sd is Dictionary:
		s.saved_deployment = (sd as Dictionary).duplicate(true)
	s.player_pinned = bool(d.get("player_pinned", false))
	var f_off: Variant = d.get("formation_offset", null)
	if f_off is Array and (f_off as Array).size() >= 2:
		s.formation_offset = Vector2(float(f_off[0]), float(f_off[1]))
	s.formation_cols = clampi(int(d.get("formation_cols", 6)), 3, 12)
	s.has_custom_formation = bool(d.get("has_custom_formation", false))
	for mv in d.get("members", []):
		s.add_member(int(mv))
	return s
