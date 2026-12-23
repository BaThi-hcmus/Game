extends GutTest


func test_line_cells_drag_wall() -> void:
	var cells := BaseGrid.line_cells(Vector2i(2, 2), Vector2i(7, 3))
	assert_eq(cells.size(), 6, "AC34.3: Dragging (2,2)->(7,3) picks horizontal 6 cells")
	assert_eq(cells[0], Vector2i(2, 2))
	assert_eq(cells[5], Vector2i(7, 2))


func test_move_rotate_and_upgrade_wood_to_stone() -> void:
	var c := Construction.new()
	var sp := Stockpile.new()
	var eco := Economy.new(500, 0)
	sp.add_stored("wood", 10)
	sp.add_stored("stone_block", 40)
	sp.add_stored("iron_ingot", 20)

	var wid := c.start("wall_wood", Vector2i(2, 2), 0, sp, eco)
	assert_gt(wid, 0)
	assert_true(c.rotate_building(wid), "Rotate wall 90 deg")
	assert_eq(c.buildings[wid]["rot"], 90)
	assert_true(c.move_building(wid, Vector2i(4, 4), 0), "Move wall to (4,4)")
	assert_eq(c.buildings[wid]["cell"], Vector2i(4, 4))

	# Cannot upgrade wall_wood -> wall_stone at town_hall level 1
	assert_false(c.upgrade(wid, sp, eco), "Needs town_hall lvl 2")

	# Upgrade town_hall to level 2
	sp.add_stored("plank", 40)
	assert_true(c.upgrade(1, sp, eco), "Town hall upgrades to level 2")
	assert_true(c.upgrade(wid, sp, eco), "wall_wood upgrades directly to wall_stone")
	assert_eq(c.buildings[wid]["type"], "wall_stone")
	assert_eq(c.buildings[wid]["max_hp"], 900)

	# Demolish refunds 50%
	var before_wood := sp.stored("wood")
	var before_stone := sp.stored("stone_block")
	assert_true(c.demolish(wid, sp, eco))
	assert_eq(sp.stored("wood"), before_wood + 2, "50% of 5 wood = 2")
	assert_eq(sp.stored("stone_block"), before_stone + 2, "50% of 4 stone_block = 2")


func test_demolish_restored_building_refunds_50_percent() -> void:
	var c := Construction.new()
	var sp := Stockpile.new()
	var eco := Economy.new(100, 0)
	var bt := "sawmill"
	var paid: Dictionary = Construction.COSTS[bt][1].duplicate()
	c.grid.place(5, bt, Vector2i(3, 3), 0)
	c.buildings[5] = {"id": 5, "type": bt, "cell": Vector2i(3, 3), "rot": 0, "level": 1, "hp": 600, "max_hp": 600, "ruined": false, "build_left": 0.0, "paid": paid}
	assert_true(c.demolish(5, sp, eco))
	assert_eq(sp.stored("wood"), 30, "Restored sawmill refunds 50% wood (30)")
	assert_eq(sp.stored("stone"), 10, "Restored sawmill refunds 50% stone (10)")
