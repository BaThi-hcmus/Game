class_name Expedition
extends RefCounted

signal returned
signal defeated
signal victory

const CHEST_GOLD := {
	"chest_1": 100,
	"chest_2": 200,
}
const BOSS_REWARD := 500

var economy: Economy
var army: Army
var chests_opened: Array[String] = []
var boss_defeated: bool = false

var _session_chests: Array[String] = []


func _init(p_economy: Economy, p_army: Army) -> void:
	economy = p_economy
	army = p_army


func open_chest(id: String) -> bool:
	if not CHEST_GOLD.has(id):
		return false
	if id in chests_opened or id in _session_chests:
		return false
	_session_chests.append(id)
	economy.add_pending(CHEST_GOLD[id])
	return true


func return_to_camp() -> void:
	economy.bank_pending()
	for cid in _session_chests:
		if not (cid in chests_opened):
			chests_opened.append(cid)
	_session_chests.clear()
	army.restore_all()
	returned.emit()


func general_down() -> void:
	economy.lose_pending()
	_session_chests.clear()
	army.restore_all()
	defeated.emit()


func boss_killed() -> void:
	if not boss_defeated:
		economy.add_pending(BOSS_REWARD)
		boss_defeated = true
	economy.bank_pending()
	for cid in _session_chests:
		if not (cid in chests_opened):
			chests_opened.append(cid)
	_session_chests.clear()
	victory.emit()
