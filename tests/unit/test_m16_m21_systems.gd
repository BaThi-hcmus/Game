extends GutTest


func test_ac31_1_to_4_day_night() -> void:
	assert_almost_eq(DayNight.sun_elevation_deg(0.5), 90.0, 0.01, "AC31.1: Noon 90 deg")
	assert_almost_eq(DayNight.sun_elevation_deg(0.25), 0.0, 0.01, "AC31.1: Dawn 0 deg")
	assert_almost_eq(DayNight.sun_elevation_deg(0.0), -90.0, 0.01, "AC31.1: Midnight -90 deg")
	assert_almost_eq(DayNight.night_factor(0.0), 1.0, 0.01, "AC31.3: Midnight night_factor=1")
	assert_almost_eq(DayNight.night_factor(0.5), 0.0, 0.01, "AC31.3: Noon night_factor=0")

	var dn := DayNight.new()
	var t0 := dn.t
	dn.advance(600.0)
	assert_almost_eq(dn.t, t0, 0.0001, "AC31.4: Full 600s cycle wraps back")


func test_ac35_4_gate_should_open() -> void:
	assert_false(Gate.should_open([3.0], [3.0]), "AC35.4: Enemy at 3m keeps gate closed")
	assert_true(Gate.should_open([3.0], []), "AC35.4: Ally at 3m, no enemies -> open")
	assert_false(Gate.should_open([5.0], []), "AC35.4: Ally at 5m -> closed")


func test_ac37_2_to_6_tower_targeting_and_stats() -> void:
	var enemies := [
		{"id": 5, "position": Vector3(10, 0, 0), "hp": 80},
		{"id": 2, "position": Vector3(10, 0, 0), "hp": 80},
	]
	assert_eq(Tower.pick_target(Vector3.ZERO, 14.0, enemies), 2, "AC37.2: Tie-break smaller id")
	assert_eq(Tower.pick_target(Vector3.ZERO, 14.0, [{"id": 1, "position": Vector3(14.01, 0, 0), "hp": 80}]), -1, "AC37.3: 14.01m out of range")
	assert_eq(Tower.stats(3)["damage"], 26, "AC37.4: Level 3 damage 26")
	assert_eq(Tower.stats(3)["range"], 16.0, "AC37.4: Level 3 range 16")


func test_ac43_1_objectives_ignore_future_step() -> void:
	var obj := Objectives.new()
	obj.on_event("built_wall_and_gate")
	assert_eq(obj.step, 1, "AC43.1: Step 3 event does not advance step 1")
	obj.on_event("hired_woodcutter")
	assert_eq(obj.step, 2, "Step 1 advances to 2")
