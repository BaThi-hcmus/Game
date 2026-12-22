extends GutTest


func test_ac19_1_cannot_place_overlapping_wall() -> void:
	var g := BaseGrid.new()
	assert_eq(g.can_place("wall_wood", Vector2i(0, 0), 0), OK)
	g.place(2, "wall_wood", Vector2i(0, 0), 0)
	assert_ne(g.can_place("wall_wood", Vector2i(0, 0), 0), OK, "AC19.1: Cannot overlap wall")


func test_ac19_2_and_ac19_3_enclosure_and_gate() -> void:
	var g := BaseGrid.new()
	# Surround town hall at (8..12, 8..12) except (10, 8)
	for x in range(8, 13):
		if x != 10:
			g.place(100 + x, "wall_wood", Vector2i(x, 8), 0)
		g.place(200 + x, "wall_wood", Vector2i(x, 12), 0)
	for y in range(9, 12):
		g.place(300 + y, "wall_wood", Vector2i(8, y), 0)
		g.place(400 + y, "wall_wood", Vector2i(12, y), 0)

	assert_ne(g.can_place("wall_wood", Vector2i(10, 8), 0), OK, "AC19.2: Closing last gap without gate is rejected")
	assert_eq(g.can_place("gate_wood", Vector2i(9, 8), 0), ERR_ALREADY_EXISTS) # (10,8) is free, (9,8) has wall
	g.remove(109)
	assert_eq(g.can_place("gate_wood", Vector2i(9, 8), 0), OK, "AC19.3: Gate can be placed")
	g.place(500, "gate_wood", Vector2i(9, 8), 0)
	assert_true(g.has_exit(), "AC19.3: has_exit() is true with gate")


func test_ac20_1_2_3_and_ac25_1_construction_lifecycle() -> void:
	var c := Construction.new()
	var sp := Stockpile.new()
	var eco := Economy.new(100, 0)
	sp.add_stored("wood", 60)
	sp.add_stored("stone", 20)

	var id := c.start("sawmill", Vector2i(2, 2), 0, sp, eco)
	assert_gt(id, 0, "AC20.1: Sawmill started")
	assert_eq(sp.stored("wood"), 0, "AC20.1: Wood spent")
	assert_eq(sp.stored("stone"), 0, "AC20.1: Stone spent")

	c.update(30.0, sp)
	assert_eq(c.buildings[id]["build_left"], 0.0, "AC20.1: Sawmill completed after 30s")

	assert_false(c.upgrade(id, sp, eco), "AC20.3: Cannot upgrade sawmill past town_hall level 1")

	assert_true(c.demolish(id, sp, eco), "AC20.2: Demolish succeeds")
	assert_eq(sp.stored("wood"), 30, "AC20.2: 50% wood refunded")
	assert_eq(sp.stored("stone"), 10, "AC20.2: 50% stone refunded")

	# AC25.1: Repair wood wall (5G -> 50% rounded up = 3G)
	sp.add_stored("wood", 8)
	var wid := c.start("wall_wood", Vector2i(1, 1), 0, sp, eco)
	c.buildings[wid]["ruined"] = true
	c.buildings[wid]["hp"] = 0
	assert_true(c.repair(wid, sp, eco), "AC25.1: Repair wood wall")
	assert_eq(sp.stored("wood"), 30, "AC25.1: 3G spent (30 + 8 - 5 - 3 = 30)")
	assert_eq(c.buildings[wid]["hp"], 300, "AC25.1: Wall full HP")
