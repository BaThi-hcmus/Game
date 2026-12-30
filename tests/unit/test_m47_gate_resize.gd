extends GutTest


func test_gate_resize_cost_and_deduction() -> void:
	var c := Construction.new()
	var sp := Stockpile.new()
	var eco := Economy.new(1000)
	sp.add_stored("stone_block", 200, true)
	sp.add_stored("iron_ingot", 200, true)

	# Place gate_stone (cost: 30 stone_block, 10 iron_ingot)
	var bid: int = c.start("gate_stone", Vector2i(15, 10), 0, sp, eco)
	assert_gt(bid, 0)
	var sb_before := sp.stored("stone_block")
	var ir_before := sp.stored("iron_ingot")

	# Resize from 1.0 -> 2.0 (delta = 1.0 -> 30 stone_block, 10 iron_ingot)
	var res := c.resize_gate(bid, 2.0, sp, eco)
	assert_true(bool(res.get("ok", false)))
	assert_almost_eq(float(res.get("new_scale", 1.0)), 2.0, 0.001)
	assert_eq(sp.stored("stone_block"), sb_before - 30)
	assert_eq(sp.stored("iron_ingot"), ir_before - 10)
	assert_almost_eq(float(c.buildings[bid].get("gate_scale", 1.0)), 2.0, 0.001)


func test_gate_resize_fails_when_insufficient_resources() -> void:
	var c := Construction.new()
	var sp := Stockpile.new()
	var eco := Economy.new(1000)
	sp.add_stored("wood", 40, true)

	var bid: int = c.start("gate_wood", Vector2i(15, 10), 0, sp, eco)
	assert_gt(bid, 0)
	# 0 wood left -> cannot resize
	var res := c.resize_gate(bid, 2.0, sp, eco)
	assert_false(bool(res.get("ok", false)))
	assert_eq(str(res.get("reason", "")), "insufficient_resources")
