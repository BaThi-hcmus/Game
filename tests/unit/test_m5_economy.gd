extends GutTest


func test_ac08_1_pending_gold_from_enemies() -> void:
	var eco := Economy.new(100, 0)
	eco.add_pending(10)
	eco.add_pending(15)
	assert_eq(eco.pending, 25, "AC08.1: Pending gold is 25 after 1 melee (10) and 1 ranged (15)")


func test_ac08_2_chest_resets_on_general_down() -> void:
	var eco := Economy.new(100, 0)
	var army := Army.new()
	var exp := Expedition.new(eco, army)
	assert_true(exp.open_chest("chest_1"), "Open chest_1")
	assert_eq(eco.pending, 100, "Pending gold 100")
	exp.general_down()
	assert_eq(eco.pending, 0, "AC08.2: Pending gold lost on general down")
	assert_true(exp.open_chest("chest_1"), "AC08.2: chest_1 can be opened again")


func test_ac09_1_return_to_camp_banks_gold() -> void:
	var eco := Economy.new(100, 80)
	var exp := Expedition.new(eco, Army.new())
	exp.return_to_camp()
	assert_eq(eco.banked, 180, "AC09.1: Banked becomes 180")
	assert_eq(eco.pending, 0, "AC09.1: Pending becomes 0")


func test_ac10_1_2_3_recruit_rules() -> void:
	var eco := Economy.new(100, 0)
	var army := Army.new()
	assert_true(Barracks.recruit(CombatRules.UnitType.INFANTRY, eco, army), "AC10.1: Recruit infantry")
	assert_eq(eco.banked, 85, "AC10.1: Banked is 85 (100 - 15)")
	assert_eq(army.total(), 1, "AC10.1: Army has 1 soldier")

	var eco2 := Economy.new(14, 0)
	assert_false(Barracks.recruit(CombatRules.UnitType.INFANTRY, eco2, army), "AC10.2: Cannot recruit with 14 gold")

	var eco3 := Economy.new(2500, 0)
	var full_army := Army.new()
	for i in range(Army.MAX_SOLDIERS):
		full_army.add_unit(CombatRules.UnitType.INFANTRY)
	assert_false(Barracks.recruit(CombatRules.UnitType.INFANTRY, eco3, full_army), "AC10.3: Cannot recruit at MAX_SOLDIERS (40)")


func test_ac11_1_2_upgrade_rules() -> void:
	var eco := Economy.new(200, 0)
	var army := Army.new()
	var u := army.add_unit(CombatRules.UnitType.INFANTRY)
	assert_true(Barracks.upgrade(CombatRules.UnitType.INFANTRY, eco, army), "AC11.1: Upgrade to level 2")
	assert_eq(eco.banked, 0, "AC11.1: Banked is 0")
	assert_eq(army.level_of(CombatRules.UnitType.INFANTRY), 2, "AC11.1: Level is 2")
	assert_eq(u.max_hp, 120, "AC11.1: Max HP is 120")
	assert_eq(CombatRules.damage(10, 2, CombatRules.UnitType.INFANTRY, CombatRules.UnitType.INFANTRY), 12, "AC11.1: Damage is 12")

	eco.banked = 1000
	assert_true(Barracks.upgrade(CombatRules.UnitType.INFANTRY, eco, army), "Upgrade to level 3")
	assert_false(Barracks.upgrade(CombatRules.UnitType.INFANTRY, eco, army), "AC11.2: Cannot upgrade past level 3")


func test_ac12_1_general_down_keeps_banked_and_army() -> void:
	var eco := Economy.new(300, 150)
	var army := Army.new()
	army.add_unit(CombatRules.UnitType.INFANTRY)
	var exp := Expedition.new(eco, army)
	exp.general_down()
	assert_eq(eco.banked, 300, "AC12.1: Banked gold unchanged")
	assert_eq(eco.pending, 0, "AC12.1: Pending gold cleared")
	assert_eq(army.total(), 1, "AC12.1: Army count unchanged")


func test_ac15_1_and_ac15_2_hud_updates() -> void:
	var hud := HUD.new()
	add_child_autofree(hud)
	var eco := Economy.new(100, 0)
	eco.gold_changed.connect(hud.on_gold_changed)
	eco.add_pending(10)
	assert_eq(hud.pending_gold, 10, "AC15.1: HUD shows pending gold 10")

	var ctrl := ArmyController.new()
	add_child_autofree(ctrl)
	ctrl.command_changed.connect(hud.on_command_changed)
	ctrl.set_command(CombatRules.Command.ADVANCE)
	assert_eq(hud.command_text, "Tiến", "AC15.2: HUD shows Tiến")
