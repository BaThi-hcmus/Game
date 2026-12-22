extends GutTest


func test_ac26_1_v1_migrates_to_v2_with_bak() -> void:
	var path := "user://test_save_v1_ac26_1.json"
	var v1 := {
		"version": 1, "gold": 350,
		"units": {
			"infantry": {"count": 5, "level": 1},
			"archer": {"count": 3, "level": 1},
			"cavalry": {"count": 0, "level": 1},
		},
		"chests_opened": [], "boss_defeated": false
	}
	SaveData.write(v1, path)
	var res := SaveData.read(path)
	assert_true(res["ok"], "AC26.1: v1 migration succeeds")
	assert_eq(int(res["state"]["version"]), 2, "AC26.1: Upgraded to version 2")
	assert_eq(int(res["state"]["gold"]), 350, "AC26.1: Gold preserved")
	assert_true(FileAccess.file_exists(path + ".v1.bak"), "AC26.1: .v1.bak created")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".v1.bak"))


func test_ac26_2_save_v2_and_load_identical() -> void:
	var path := "user://test_save_v2_ac26_2.json"
	var s := SaveData.new_game()
	s["stock"]["wood"] = 123
	SaveData.write(s, path)
	var res := SaveData.read(path)
	assert_true(res["ok"], "AC26.2: Read v2 succeeds")
	assert_eq(int(res["state"]["stock"]["wood"]), 123, "AC26.2: Stock wood matches")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
