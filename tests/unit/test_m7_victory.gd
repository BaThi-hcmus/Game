extends GutTest


func test_ac14_1_boss_killed_banks_pending_and_500_reward() -> void:
	var eco := Economy.new(100, 50)
	var army := Army.new()
	var exp := Expedition.new(eco, army)
	exp.boss_killed()
	assert_eq(eco.banked, 650, "AC14.1: Banked gold becomes 650 (100 + 50 + 500)")
	assert_eq(eco.pending, 0, "AC14.1: Pending gold becomes 0")
	assert_true(exp.boss_defeated, "AC14.1: boss_defeated is true")

	# Killing boss again does not grant 500 reward a second time
	exp.boss_killed()
	assert_eq(eco.banked, 650, "AC14.1: 500 reward only granted once")
