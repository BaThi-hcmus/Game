class_name SaveData
extends RefCounted

const SAVE_VERSION := 2
const DEFAULT_PATH := "user://save.json"


static func new_game() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"gold": 100,
		"units": {
			"infantry": {"count": 5, "level": 1, "weapon": 0, "armor": 0},
			"archer": {"count": 3, "level": 1, "weapon": 0, "armor": 0},
			"cavalry": {"count": 0, "level": 1, "weapon": 0, "armor": 0},
		},
		"chests_opened": [],
		"boss_defeated": false,
		"village_met": false,
		"fang_weapon_owned": false,
		"stock": {"wood": 0, "stone": 0, "iron_ore": 0, "plank": 0, "stone_block": 0, "iron_ingot": 0},
		"buildings": [{"id": 1, "type": "town_hall", "cell": [9, 9], "rot": 0, "level": 1, "ruined": false, "build_left": 0.0, "queue": 0, "progress": 0.0}],
		"raid": {"counter": 0, "next_wave": 1, "seed": 12345},
	}


static func write(state: Dictionary, path: String = DEFAULT_PATH) -> Error:
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(state))
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(path))
	return err


static func read(path: String = DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "File does not exist"}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Cannot open file"}
	var text := f.get_as_text()
	f.close()

	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {"ok": false, "error": "Corrupt JSON"}

	var d: Dictionary = json.data
	if int(d.get("version", 0)) == 1 and _validate_v1(d):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".v1.bak"))
		d = _migrate_v1_to_v2(d)
		write(d, path)
		return {"ok": true, "state": d}

	if not _validate_state(d):
		return {"ok": false, "error": "Invalid save schema or values"}

	return {"ok": true, "state": d}


static func _validate_v1(d: Dictionary) -> bool:
	if not d.has("gold") or int(d["gold"]) < 0:
		return false
	if not d.has("units") or not (d["units"] is Dictionary):
		return false
	for k in ["infantry", "archer", "cavalry"]:
		if not d["units"].has(k):
			return false
	return true


static func _migrate_v1_to_v2(d: Dictionary) -> Dictionary:
	var v2 := new_game()
	v2["gold"] = int(d["gold"])
	v2["chests_opened"] = d.get("chests_opened", [])
	v2["boss_defeated"] = d.get("boss_defeated", false)
	for k in ["infantry", "archer", "cavalry"]:
		v2["units"][k]["count"] = int(d["units"][k]["count"])
		v2["units"][k]["level"] = int(d["units"][k]["level"])
	return v2


static func continue_game(path: String = DEFAULT_PATH) -> Dictionary:
	return read(path)


static func _validate_state(d: Dictionary) -> bool:
	if not d.has("version") or int(d["version"]) != SAVE_VERSION:
		return false
	if not d.has("gold") or int(d["gold"]) < 0:
		return false
	if not d.has("units") or not (d["units"] is Dictionary):
		return false
	var units: Dictionary = d["units"]
	for k in ["infantry", "archer", "cavalry"]:
		if not units.has(k) or not (units[k] is Dictionary):
			return false
		var u: Dictionary = units[k]
		if not u.has("count") or not u.has("level"):
			return false
		if int(u["count"]) < 0 or int(u["level"]) < 1 or int(u["level"]) > 3:
			return false
	if not d.has("chests_opened") or not (d["chests_opened"] is Array):
		return false
	if not d.has("boss_defeated") or not (d["boss_defeated"] is bool):
		return false
	return true
