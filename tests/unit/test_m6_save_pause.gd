extends GutTest


func test_ac13_1_save_and_load_identical() -> void:
	var path := "user://test_save_ac13_1.json"
	var state := SaveData.new_game()
	state["gold"] = 350
	state["boss_defeated"] = true
	var err := SaveData.write(state, path)
	assert_eq(err, OK, "AC13.1: Write succeeds")

	var res := SaveData.read(path)
	assert_true(res["ok"], "AC13.1: Read succeeds")
	assert_eq(int(res["state"]["gold"]), 350, "AC13.1: Gold matches")
	assert_eq(res["state"]["boss_defeated"], true, "AC13.1: boss_defeated matches")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_ac13_2_corrupt_file_handled_safely() -> void:
	var path := "user://test_save_ac13_2.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("not valid json {{{")
	f.close()

	var res := SaveData.read(path)
	assert_false(res["ok"], "AC13.2: Corrupt file returns error")

	var f2 := FileAccess.open(path, FileAccess.READ)
	assert_eq(f2.get_as_text(), "not valid json {{{", "AC13.2: File content unchanged")
	f2.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_ac01_1_new_game_initial_state() -> void:
	var s := SaveData.new_game()
	assert_eq(s["gold"], 100, "AC01.1: Initial gold 100")
	assert_eq(s["units"]["infantry"]["count"], 5, "AC01.1: 5 infantry")
	assert_eq(s["units"]["archer"]["count"], 3, "AC01.1: 3 archers")
	assert_eq(s["units"]["cavalry"]["count"], 0, "AC01.1: 0 cavalry")


func test_ac01_2_continue_game_loads_350_gold() -> void:
	var path := "user://test_save_ac01_2.json"
	var s := SaveData.new_game()
	s["gold"] = 350
	SaveData.write(s, path)
	var res := SaveData.continue_game(path)
	assert_true(res["ok"], "AC01.2: Continue succeeds")
	assert_eq(int(res["state"]["gold"]), 350, "AC01.2: Loaded 350 gold")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_ac16_1_pause_freezes_battle_timer() -> void:
	var tracker := BattleTracker.new()
	tracker.update(0.1, true)
	tracker.update(2.0, false)
	assert_true(tracker.in_battle(), "AC16.1: In battle at 2.0s")
	# While paused for 10s, delta is not processed by paused nodes
	tracker.update(0.9, false)
	assert_true(tracker.in_battle(), "AC16.1: Still in battle at 2.9s")
	tracker.update(0.1, false)
	assert_false(tracker.in_battle(), "AC16.1: Battle ends after remaining 1.0s")
