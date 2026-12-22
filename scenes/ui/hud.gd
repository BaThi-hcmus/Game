class_name HUD
extends Control

var banked_gold: int = 100
var pending_gold: int = 0
var general_hp: int = 300
var general_max_hp: int = 300
var command_text: String = "Thủ"
var army_summary: String = ""
var wood_stored: int = 0
var stone_stored: int = 0
var iron_stored: int = 0

signal buy_sawmill_pressed
signal buy_woodcutter_pressed
signal buy_ore_storage_pressed
signal buy_miner_pressed

var _shop_panel: PanelContainer

var _info_label: Label
var _hint_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_label = Label.new()
	_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_label.position = Vector2(20, 20)
	_info_label.add_theme_font_size_override("font_size", 20)
	add_child(_info_label)

	_hint_label = Label.new()
	_hint_label.position = Vector2(20, 120)
	_hint_label.add_theme_font_size_override("font_size", 18)
	add_child(_hint_label)

	_shop_panel = PanelContainer.new()
	_shop_panel.position = Vector2(20, 160)
	_shop_panel.visible = false
	var vbox := VBoxContainer.new()
	var btn_mill := Button.new()
	btn_mill.text = "Mua Nhà máy gỗ (60 Vàng)"
	btn_mill.pressed.connect(func(): buy_sawmill_pressed.emit())
	var btn_wc := Button.new()
	btn_wc.text = "Mua Tiều phu (30 Vàng)"
	btn_wc.pressed.connect(func(): buy_woodcutter_pressed.emit())
	var btn_ore := Button.new()
	btn_ore.text = "Mua Kho quặng & đá (60 Vàng)"
	btn_ore.pressed.connect(func(): buy_ore_storage_pressed.emit())
	var btn_miner := Button.new()
	btn_miner.text = "Mua Thợ mỏ (35 Vàng)"
	btn_miner.pressed.connect(func(): buy_miner_pressed.emit())
	vbox.add_child(btn_mill)
	vbox.add_child(btn_wc)
	vbox.add_child(btn_ore)
	vbox.add_child(btn_miner)
	_shop_panel.add_child(vbox)
	add_child(_shop_panel)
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
		CombatRules.Command.HARVEST:
			command_text = "Thu thập"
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


func toggle_shop() -> void:
	if _shop_panel != null:
		_shop_panel.visible = not _shop_panel.visible
func set_hint(text: String) -> void:
	if _hint_label != null:
		_hint_label.text = text


func _refresh() -> void:
	if _info_label == null:
		return
	_info_label.text = "Máu Tướng: %d/%d\nVàng giữ: %d | Vàng tạm: %d | Gỗ: %d | Đá: %d | Sắt: %d\nLệnh [1-Tiến, 2-Thủ, 3-Rút] | [B] Cửa hàng: %s\n%s" % [
		general_hp, general_max_hp, banked_gold, pending_gold, wood_stored, stone_stored, iron_stored, command_text, army_summary
	]
