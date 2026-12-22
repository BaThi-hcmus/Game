extends GutTest


func test_ac17_1_5_workers_10s_gathers_25() -> void:
	var sp := Stockpile.new()
	sp.pending_capacity = 200
	var h := Harvest.new()
	var node := {"type": "wood", "remaining": 40}
	var gathered := h.update(10.0, node, 5, sp)
	assert_eq(gathered, 25, "AC17.1: 5 workers * 10s / 2s = 25")
	assert_eq(sp.pending("wood"), 25, "AC17.1: Pending wood is 25")
	assert_eq(node["remaining"], 15, "AC17.1: Tree remaining is 15")


func test_ac17_2_8_workers_20s_depletes_40() -> void:
	var sp := Stockpile.new()
	sp.pending_capacity = 200
	var h := Harvest.new()
	var node := {"type": "wood", "remaining": 40}
	var gathered := h.update(20.0, node, 8, sp)
	assert_eq(gathered, 40, "AC17.2: Gathers 40")
	assert_eq(node["remaining"], 0, "AC17.2: Tree depleted")


func test_ac17_3_carry_capacity_stops_at_40() -> void:
	var sp := Stockpile.new()
	sp.pending_capacity = 40 # 2 living soldiers * 20
	sp.add_pending("wood", 40)
	var h := Harvest.new()
	var node := {"type": "wood", "remaining": 40}
	var gathered := h.update(10.0, node, 2, sp)
	assert_eq(gathered, 0, "AC17.3: Cannot gather when at carry capacity 40")
	assert_eq(sp.pending("wood"), 40, "AC17.3: Pending stays 40")


func test_ac18_1_bank_pending_overflow_reports_lost() -> void:
	var sp := Stockpile.new()
	sp.add_stored("wood", 190)
	sp.add_pending("wood", 40)
	var lost := sp.bank_pending()
	assert_eq(sp.stored("wood"), 200, "AC18.1: Stored capped at 200")
	assert_eq(sp.pending("wood"), 0, "AC18.1: Pending cleared")
	assert_eq(lost.get("wood", 0), 30, "AC18.1: Reports 30 lost")


func test_ac18_2_general_down_loses_pending_keeps_stored() -> void:
	var sp := Stockpile.new()
	sp.add_stored("wood", 100)
	sp.add_pending("wood", 50)
	sp.lose_pending()
	assert_eq(sp.pending("wood"), 0, "AC18.2: Pending wood lost")
	assert_eq(sp.stored("wood"), 100, "AC18.2: Stored wood unchanged")
