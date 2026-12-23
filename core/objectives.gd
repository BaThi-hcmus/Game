class_name Objectives
extends RefCounted

var step: int = 1


func on_event(event_name: String) -> void:
	match step:
		1:
			if event_name == "hired_woodcutter":
				step = 2
		2:
			if event_name == "built_sawmill":
				step = 3
		3:
			if event_name == "built_wall_and_gate":
				step = 4
		4:
			if event_name == "built_watchtower":
				step = 5
		5:
			if event_name == "killed_camp1_enemy":
				step = 6
		6:
			if event_name == "recruited_soldier":
				step = 7
		7:
			if event_name == "raid_survived":
				step = 8
		8:
			if event_name == "boss_killed":
				step = 9


func current() -> Dictionary:
	var texts := {
		1: "1. Mở Cửa hàng [B] và thuê 1 Tiều phu",
		2: "2. Có 60 Gỗ và xây Xưởng cưa",
		3: "3. Xây 6 ô tường và 1 cổng",
		4: "4. Xây 1 Tháp canh",
		5: "5. Nhấn 1 và hạ 1 quái ở Bãi 1",
		6: "6. Mang vàng về thành và tuyển thêm lính",
		7: "7. Chuẩn bị đối phó đợt tập kích",
		8: "8. Hạ Trùm để chiến thắng!",
		9: "Hoàn thành mọi mục tiêu!",
	}
	return {"step": step, "text": texts.get(step, "")}
