extends GutTest


func test_register_login_and_per_account_save() -> void:
	var db := "user://test_accounts_db.json"
	if FileAccess.file_exists(db):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(db))

	var bad_u := AccountManager.register("ab", "1234", db)
	assert_false(bad_u["ok"], "Rejects username < 3 chars")

	var bad_p := AccountManager.register("player1", "123", db)
	assert_false(bad_p["ok"], "Rejects password < 4 chars")

	var ok_reg := AccountManager.register("player1", "secret123", db)
	assert_true(ok_reg["ok"], "Registers valid user")

	var dup := AccountManager.register("player1", "other123", db)
	assert_false(dup["ok"], "Rejects duplicate username")

	var wrong_pw := AccountManager.login("player1", "wrong", db)
	assert_false(wrong_pw["ok"], "Rejects wrong password")

	var ok_login := AccountManager.login("player1", "secret123", db)
	assert_true(ok_login["ok"], "Logs in with correct password")
	assert_eq(ok_login["save_path"], "user://save_player1.json", "Returns per-account save path")

	var state := SaveData.new_game()
	state["gold"] = 777
	SaveData.write(state, ok_login["save_path"])
	var loaded := SaveData.read(ok_login["save_path"])
	assert_true(loaded["ok"], "Loads account save")
	assert_eq(int(loaded["state"]["gold"]), 777, "Persisted gold matches 777")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(db))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ok_login["save_path"]))
