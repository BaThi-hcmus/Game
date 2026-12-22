class_name HUD
extends Control

var banked_gold: int = 100
var pending_gold: int = 0
var general_hp: int = 300
var general_max_hp: int = 300
var command_text: String = "Thủ"
var army_summary: String = ""

var _info_label: Label
var _hint_label: Label


func _ready() -> void:
	_info_label = Label.new()
	_info_label.position = Vector2(20, 20)
	_info_label.add_theme_font_size_override("font_size", 20)
	add_child(_info_label)

	_hint_label = Label.new()
	_hint_label.position = Vector2(20, 120)
	_hint_label.add_theme_font_size_override("font_size", 18)
	add_child(_hint_label)
	_refresh()


func on_gold_changed(banked: int, pending: int) -> void:
	banked_gold = banked
	pending_gold = pending
	_refresh()


func on_command_changed(cmd: int) -> void:
	match cmd:
		CombatRules.Command.ADVANCE:
			command_text = "Tiến"
		CombatRules.Command.HOLD:
			command_text = "Thủ"
		CombatRules.Command.RETREAT:
			command_text = "Rút"
	_refresh()


func on_general_hp_changed(hp: int, max_hp: int) -> void:
	general_hp = hp
	general_max_hp = max_hp
	_refresh()


func on_army_changed(army: Army) -> void:
	army_summary = "Bộ: %d/%d | Cung: %d/%d | Kỵ: %d/%d" % [
		army.standing_count(CombatRules.UnitType.INFANTRY), army.count(CombatRules.UnitType.INFANTRY),
		army.standing_count(CombatRules.UnitType.ARCHER), army.count(CombatRules.UnitType.ARCHER),
		army.standing_count(CombatRules.UnitType.CAVALRY), army.count(CombatRules.UnitType.CAVALRY),
	]
	_refresh()


func set_hint(text: String) -> void:
	if _hint_label != null:
		_hint_label.text = text


func _refresh() -> void:
	if _info_label == null:
		return
	_info_label.text = "Máu Tướng: %d/%d\nVàng giữ: %d | Vàng tạm: %d\nLệnh [1-Tiến, 2-Thủ, 3-Rút]: %s\n%s" % [
		general_hp, general_max_hp, banked_gold, pending_gold, command_text, army_summary
	]
