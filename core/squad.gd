class_name Squad
extends RefCounted

enum Stance { HOLD_POST, AGGRESSIVE }

var id: int = 1
var name: String = "Đội 1"
var member_ids: Array[int] = []
var post_id: int = -1
var leader_id: int = -1
var stance: int = Stance.HOLD_POST


func _init(p_id: int = 1, p_name: String = "Đội 1") -> void:
	id = p_id
	name = p_name


func add_member(uid: int) -> void:
	if not (uid in member_ids):
		member_ids.append(uid)


func remove_member(uid: int) -> void:
	member_ids.erase(uid)
	if leader_id == uid:
		leader_id = -1


func has_member(uid: int) -> bool:
	return uid in member_ids


func size() -> int:
	return member_ids.size()


func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"members": member_ids.duplicate(),
		"post_id": post_id,
		"leader": leader_id,
		"stance": "AGGRESSIVE" if stance == Stance.AGGRESSIVE else "HOLD_POST",
	}


static func from_dict(d: Dictionary) -> Squad:
	var s := Squad.new(int(d.get("id", 1)), str(d.get("name", "Đội 1")))
	s.post_id = int(d.get("post_id", -1))
	s.leader_id = int(d.get("leader", -1))
	s.stance = Stance.AGGRESSIVE if str(d.get("stance", "HOLD_POST")) == "AGGRESSIVE" else Stance.HOLD_POST
	for mv in d.get("members", []):
		s.add_member(int(mv))
	return s
