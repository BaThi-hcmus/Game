extends GutTest


func test_ac21_1_and_ac21_2_workshop_queue_and_cancel() -> void:
	var sp := Stockpile.new()
	sp.add_stored("wood", 20)
	var ws := Workshop.new("plank", 1)
	assert_true(ws.enqueue("plank", 5, sp), "AC21.1: Enqueue 5 planks")
	assert_eq(sp.stored("wood"), 10, "AC21.1: Wood is 10 immediately")

	ws.update(8.0, sp)
	assert_eq(sp.stored("plank"), 2, "AC21.1: 2 planks after 8s at level 1")

	ws.update(1.0, sp) # 9s total
	ws.cancel_all(sp)
	assert_eq(sp.stored("plank"), 2, "AC21.2: Keeps 2 finished planks")
	assert_eq(sp.stored("wood"), 16, "AC21.2: Refunds 6 wood for 3 unfinished planks")


func test_ac21_3_workshop_pauses_when_output_full() -> void:
	var sp := Stockpile.new()
	sp.add_stored("wood", 20)
	sp.add_stored("plank", 200)
	var ws := Workshop.new("plank", 1)
	ws.enqueue("plank", 5, sp)
	ws.update(60.0, sp)
	assert_eq(ws.queue, 5, "AC21.3: Queue unchanged when output full")


func test_ac22_1_2_3_equipment_formulas() -> void:
	var dmg := CombatRules.damage(10, 2, CombatRules.UnitType.INFANTRY, CombatRules.UnitType.CAVALRY, 2)
	assert_eq(dmg, 22, "AC22.1: 10 * 1.2 * 1.2 * 1.5 = 21.6 -> 22")
	var hp := CombatRules.max_hp(100, 2, 2)
	assert_eq(hp, 144, "AC22.2: 100 * 1.2 * 1.2 = 144")

	var eq := Equipment.new()
	var sp := Stockpile.new()
	var eco := Economy.new(1000, 0)
	sp.add_stored("iron_ingot", 100)
	sp.add_stored("plank", 100)
	assert_true(eq.upgrade_weapon(CombatRules.UnitType.INFANTRY, 1, sp, eco))
	assert_false(eq.upgrade_weapon(CombatRules.UnitType.INFANTRY, 1, sp, eco), "AC22.3: Cannot upgrade weapon to 2 with forge level 1")


func test_ac23_1_watchtower_damage() -> void:
	var dmg := CombatRules.damage(12, 1, CombatRules.UnitType.NONE, CombatRules.UnitType.CAVALRY)
	assert_eq(dmg, 12, "AC23.1: Watchtower deals 12 damage (no counter), 80 - 12 = 68")


func test_ac24_1_2_3_4_raid_rules() -> void:
	var r1 := Raid.new(999)
	r1.on_return(false, 2)
	assert_eq(r1.counter, 0, "AC24.2: No activity does not increment counter")

	r1.counter = 2
	r1.on_return(true, 2)
	assert_eq(r1.state, Raid.State.WARNING, "AC24.1: Warning triggered at counter 3 & hall lvl 2")

	var r2 := Raid.new(999)
	r2.counter = 2
	r2.on_return(true, 2)
	assert_eq(r1.direction, r2.direction, "AC24.4: Same seed gives same raid direction")

	var sp := Stockpile.new()
	sp.add_stored("wood", 101)
	r1.lose(sp)
	assert_eq(sp.stored("wood"), 81, "AC24.3: Lose 20% rounded down (101 - 20 = 81)")
