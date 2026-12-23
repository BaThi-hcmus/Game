class_name AccountManager
extends RefCounted

const DEFAULT_ACCOUNTS_PATH := "user://accounts.json"


static func is_valid_username(u: String) -> bool:
	if u.length() < 3 or u.length() > 20:
		return false
	var rx := RegEx.new()
	rx.compile("^[a-zA-Z0-9_]+$")
	return rx.search(u) != null


static func save_path_for(username: String) -> String:
	return "user://save_%s.json" % username


static func _hash_pw(salt: String, password: String) -> String:
	return ("%s:%s" % [salt, password]).sha256_text()


static func _load_db(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"accounts": {}}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"accounts": {}}
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary and parsed.has("accounts") and parsed["accounts"] is Dictionary:
		return parsed
	return {"accounts": {}}


static func _save_db(db: Dictionary, path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(db))
	f.close()
	return OK


static func register(username: String, password: String, db_path: String = DEFAULT_ACCOUNTS_PATH) -> Dictionary:
	if not is_valid_username(username):
		return {"ok": false, "error": "Tên đăng nhập 3-20 ký tự (chữ, số, _)"}
	if password.length() < 4:
		return {"ok": false, "error": "Mật khẩu phải từ 4 ký tự trở lên"}
	var db := _load_db(db_path)
	if db["accounts"].has(username):
		return {"ok": false, "error": "Tên đăng nhập đã tồn tại"}
	var salt := str(Time.get_ticks_usec()) + "_" + str(randi())
	db["accounts"][username] = {"salt": salt, "hash": _hash_pw(salt, password)}
	_save_db(db, db_path)
	return {"ok": true, "username": username, "save_path": save_path_for(username)}


static func login(username: String, password: String, db_path: String = DEFAULT_ACCOUNTS_PATH) -> Dictionary:
	var db := _load_db(db_path)
	if not db["accounts"].has(username):
		return {"ok": false, "error": "Sai tên đăng nhập hoặc mật khẩu"}
	var rec: Dictionary = db["accounts"][username]
	if rec.get("hash", "") != _hash_pw(rec.get("salt", ""), password):
		return {"ok": false, "error": "Sai tên đăng nhập hoặc mật khẩu"}
	return {"ok": true, "username": username, "save_path": save_path_for(username)}
