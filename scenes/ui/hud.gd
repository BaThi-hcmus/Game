class_name HUD
extends Control

signal buy_sawmill_pressed
signal buy_woodcutter_pressed
signal buy_ore_storage_pressed
signal buy_miner_pressed
signal recruit_pressed(unit_type: int)
signal select_building_pressed(building_type: String)
signal toggle_edit_mode_pressed
signal edit_rotate_pressed
signal edit_move_pressed
signal edit_upgrade_pressed
signal edit_delete_pressed
signal craft_pressed(recipe: String, count: int)
signal upgrade_unit_pressed(unit_type: int)
signal upgrade_weapon_pressed(unit_type: int)
signal upgrade_armor_pressed(unit_type: int)

var banked_gold: int = 100
var pending_gold: int = 0
var general_hp: int = 300
var general_max_hp: int = 300
var command_text: String = "Thủ"
var army_summary: String = "⚔️ 5/5   🏹 3/3   🐴 0/0"
var wood_stored: int = 0
var stone_stored: int = 0
var iron_stored: int = 0
var plank_stored: int = 0
var block_stored: int = 0
var ingot_stored: int = 0
var storage_cap: int = 200

var _info_label: Label
var _hint_label: Label
var _shop_panel: PanelContainer
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _boss_label: Label
var _edit_btn: Button
var _edit_bar: PanelContainer
var _edit_title: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Compact Top-Left Stats Card
	var stats_panel := PanelContainer.new()
	stats_panel.position = Vector2(16, 16)
	stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_label = Label.new()
	_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_label.add_theme_font_size_override("font_size", 16)
	stats_panel.add_child(_info_label)
	add_child(stats_panel)

	# Shop Toggle Button
	var shop_btn := Button.new()
	shop_btn.text = "🛒 Cửa hàng [B]"
	shop_btn.position = Vector2(16, 145)
	shop_btn.pressed.connect(toggle_shop)
	add_child(shop_btn)

	_edit_btn = Button.new()
	_edit_btn.text = "🛠️ Chỉnh sửa"
	_edit_btn.position = Vector2(160, 145)
	_edit_btn.pressed.connect(func(): toggle_edit_mode_pressed.emit())
	add_child(_edit_btn)

	_hint_label = Label.new()
	_hint_label.position = Vector2(16, 185)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_font_size_override("font_size", 16)
	add_child(_hint_label)

	# Tabbed Shop Panel
	_shop_panel = PanelContainer.new()
	_shop_panel.position = Vector2(16, 220)
	_shop_panel.visible = false
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(380, 320)

	# Tab 1: Quân lính
	var tab_army := VBoxContainer.new()
	tab_army.name = "Quân lính"
	_add_btn(tab_army, "Tuyển Bộ binh (50 Vàng)", "soldier_infantry", func(): recruit_pressed.emit(CombatRules.UnitType.INFANTRY))
	_add_btn(tab_army, "Tuyển Cung thủ (70 Vàng)", "soldier_archer", func(): recruit_pressed.emit(CombatRules.UnitType.ARCHER))
	_add_btn(tab_army, "Tuyển Kỵ binh (100 Vàng)", "soldier_cavalry", func(): recruit_pressed.emit(CombatRules.UnitType.CAVALRY))
	tabs.add_child(tab_army)

	# Tab 2: Khai thác
	var tab_eco := VBoxContainer.new()
	tab_eco.name = "Khai thác"
	_add_btn(tab_eco, "Thuê Tiều phu (30 Vàng)", "woodcutter", func(): buy_woodcutter_pressed.emit())
	_add_btn(tab_eco, "Thuê Thợ mỏ (35 Vàng)", "miner", func(): buy_miner_pressed.emit())
	tabs.add_child(tab_eco)

	# Tab 3: Thành trì
	var tab_build_scroll := ScrollContainer.new()
	tab_build_scroll.name = "Thành trì"
	var tab_build := VBoxContainer.new()
	tab_build.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_btn(tab_build, "Tường gỗ (5 Gỗ)", "wall_wood_post", func(): select_building_pressed.emit("wall_wood"))
	_add_btn(tab_build, "Tường đá (4 Đá khối)", "wall_stone_post", func(): select_building_pressed.emit("wall_stone"))
	_add_btn(tab_build, "Cổng gỗ (40 Gỗ)", "gate_wood", func(): select_building_pressed.emit("gate_wood"))
	_add_btn(tab_build, "Cổng đá (30 Đá khối, 10 Sắt)", "gate_stone", func(): select_building_pressed.emit("gate_stone"))
	_add_btn(tab_build, "Tháp canh (40 Gỗ, 30 Đá)", "watchtower_lv1", func(): select_building_pressed.emit("watchtower"))
	_add_btn(tab_build, "Nhà kho (60 Gỗ)", "warehouse", func(): select_building_pressed.emit("warehouse"))
	_add_btn(tab_build, "Xưởng cưa (60 Gỗ, 20 Đá)", "sawmill", func(): select_building_pressed.emit("sawmill"))
	_add_btn(tab_build, "Xưởng đá (60 Gỗ, 40 Đá)", "stoneworks", func(): select_building_pressed.emit("stoneworks"))
	_add_btn(tab_build, "Lò luyện (40 Ván, 40 Đá khối)", "smelter", func(): select_building_pressed.emit("smelter"))
	_add_btn(tab_build, "Lò rèn (40 Ván, 20 K, 20 T)", "forge", func(): select_building_pressed.emit("forge"))
	_add_btn(tab_build, "Xưởng giáp (30 Ván, 30 K, 20 T)", "armory", func(): select_building_pressed.emit("armory"))
	tab_build_scroll.add_child(tab_build)
	tabs.add_child(tab_build_scroll)

	# Tab 4: Chế biến (Xưởng)
	var tab_craft := VBoxContainer.new()
	tab_craft.name = "Chế biến"
	_add_btn(tab_craft, "Chế 1 Ván (2 Gỗ → 1 Ván)", "item_plank", func(): craft_pressed.emit("plank", 1))
	_add_btn(tab_craft, "Chế 5 Ván (10 Gỗ → 5 Ván)", "item_plank", func(): craft_pressed.emit("plank", 5))
	_add_btn(tab_craft, "Chế 1 Đá khối (2 Đá → 1 K)", "item_stone_block", func(): craft_pressed.emit("stone_block", 1))
	_add_btn(tab_craft, "Chế 5 Đá khối (10 Đá → 5 K)", "item_stone_block", func(): craft_pressed.emit("stone_block", 5))
	_add_btn(tab_craft, "Luyện 1 Thỏi sắt (2 Quặng+1 Gỗ)", "item_iron_ingot", func(): craft_pressed.emit("iron_ingot", 1))
	_add_btn(tab_craft, "Luyện 5 Thỏi sắt (10 Quặng+5 Gỗ)", "item_iron_ingot", func(): craft_pressed.emit("iron_ingot", 5))
	tabs.add_child(tab_craft)

	# Tab 5: Rèn & Quân (Nâng cấp lính, vũ khí, giáp)
	var tab_upg_scroll := ScrollContainer.new()
	tab_upg_scroll.name = "Rèn & Quân"
	var tab_upg := VBoxContainer.new()
	tab_upg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_btn(tab_upg, "Nâng cấp Bộ binh (200/500 Vàng)", "soldier_infantry", func(): upgrade_unit_pressed.emit(CombatRules.UnitType.INFANTRY))
	_add_btn(tab_upg, "Nâng cấp Cung thủ (200/500 Vàng)", "soldier_archer", func(): upgrade_unit_pressed.emit(CombatRules.UnitType.ARCHER))
	_add_btn(tab_upg, "Nâng cấp Kỵ binh (200/500 Vàng)", "soldier_cavalry", func(): upgrade_unit_pressed.emit(CombatRules.UnitType.CAVALRY))
	_add_btn(tab_upg, "Rèn Vũ khí Bộ binh (+10% công)", "forge", func(): upgrade_weapon_pressed.emit(CombatRules.UnitType.INFANTRY))
	_add_btn(tab_upg, "Rèn Vũ khí Cung thủ (+10% công)", "forge", func(): upgrade_weapon_pressed.emit(CombatRules.UnitType.ARCHER))
	_add_btn(tab_upg, "Rèn Vũ khí Kỵ binh (+10% công)", "forge", func(): upgrade_weapon_pressed.emit(CombatRules.UnitType.CAVALRY))
	_add_btn(tab_upg, "Rèn Giáp Bộ binh (+10% máu)", "armory", func(): upgrade_armor_pressed.emit(CombatRules.UnitType.INFANTRY))
	_add_btn(tab_upg, "Rèn Giáp Cung thủ (+10% máu)", "armory", func(): upgrade_armor_pressed.emit(CombatRules.UnitType.ARCHER))
	_add_btn(tab_upg, "Rèn Giáp Kỵ binh (+10% máu)", "armory", func(): upgrade_armor_pressed.emit(CombatRules.UnitType.CAVALRY))
	tab_upg_scroll.add_child(tab_upg)
	tabs.add_child(tab_upg_scroll)

	_shop_panel.add_child(tabs)
	add_child(_shop_panel)

	# Boss Health Bar (top-center)
	_boss_box = VBoxContainer.new()
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	_boss_box.offset_left = -200
	_boss_box.offset_right = 200
	_boss_box.offset_top = 16
	_boss_box.visible = false
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_label = Label.new()
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_label.text = "💀 TRÙM: 1500 / 1500"
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(400, 24)
	_boss_bar.max_value = 1500
	_boss_bar.value = 1500
	_boss_bar.show_percentage = false
	_boss_box.add_child(_boss_label)
	_boss_box.add_child(_boss_bar)
	add_child(_boss_box)

	# Edit Mode Action Bar (bottom-center)
	_edit_bar = PanelContainer.new()
	_edit_bar.anchor_left = 0.5
	_edit_bar.anchor_right = 0.5
	_edit_bar.anchor_top = 1.0
	_edit_bar.anchor_bottom = 1.0
	_edit_bar.offset_left = -260
	_edit_bar.offset_right = 260
	_edit_bar.offset_top = -90
	_edit_bar.offset_bottom = -20
	_edit_bar.visible = false
	var ev := VBoxContainer.new()
	_edit_title = Label.new()
	_edit_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_edit_title)
	var eh := HBoxContainer.new()
	eh.alignment = BoxContainer.ALIGNMENT_CENTER
	eh.add_theme_constant_override("separation", 8)
	var br := Button.new(); br.text = "🔄 Xoay [R]"; br.pressed.connect(func(): edit_rotate_pressed.emit())
	var bm := Button.new(); bm.text = "✋ Di chuyển [M]"; bm.pressed.connect(func(): edit_move_pressed.emit())
	var bu := Button.new(); bu.text = "⬆️ Nâng cấp [U]"; bu.pressed.connect(func(): edit_upgrade_pressed.emit())
	var bd := Button.new(); bd.text = "🗑️ Xóa [X]"; bd.pressed.connect(func(): edit_delete_pressed.emit())
	eh.add_child(br); eh.add_child(bm); eh.add_child(bu); eh.add_child(bd)
	ev.add_child(eh)
	_edit_bar.add_child(ev)
	add_child(_edit_bar)

	_refresh()


func _add_btn(parent: Control, label_text: String, model_name: String, cb: Callable) -> void:
	var row := HBoxContainer.new()
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(64, 64)
	svc.stretch = true
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.size = Vector2i(64, 64)
	var cam := Camera3D.new()
	var is_building := model_name in ["sawmill", "stoneworks", "warehouse", "watchtower_lv1", "gate_wood", "gate_stone", "smelter", "forge", "armory"]
	var cam_pos := Vector3(0.0, 1.8, 7.5) if is_building else Vector3(0.0, 1.0, 3.6)
	var cam_target := Vector3(0, 1.0, 0) if is_building else Vector3(0, 0.75, 0)
	cam.look_at_from_position(cam_pos, cam_target, Vector3.UP)
	sv.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 45, 0)
	sv.add_child(light)
	var path := "res://assets/models/%s.glb" % model_name
	if ResourceLoader.exists(path):
		var sc := load(path) as PackedScene
		if sc != null:
			var inst := sc.instantiate() as Node3D
			inst.rotation_degrees.y = 180.0
			sv.add_child(inst)
	svc.add_child(sv)
	row.add_child(svc)

	var b := Button.new()
	b.text = label_text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	row.add_child(b)
	parent.add_child(row)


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
	army_summary = "⚔️ %d/%d (C%d)   🏹 %d/%d (C%d)   🐴 %d/%d (C%d)" % [
		army.standing_count(CombatRules.UnitType.INFANTRY), army.count(CombatRules.UnitType.INFANTRY), army.level_of(CombatRules.UnitType.INFANTRY),
		army.standing_count(CombatRules.UnitType.ARCHER), army.count(CombatRules.UnitType.ARCHER), army.level_of(CombatRules.UnitType.ARCHER),
		army.standing_count(CombatRules.UnitType.CAVALRY), army.count(CombatRules.UnitType.CAVALRY), army.level_of(CombatRules.UnitType.CAVALRY),
	]
	_refresh()


func toggle_shop() -> void:
	if _shop_panel != null:
		_shop_panel.visible = not _shop_panel.visible


func set_edit_mode_ui(active: bool, selected_title: String = "") -> void:
	if _edit_btn != null:
		_edit_btn.text = "🛠️ Đang sửa [Esc]" if active else "🛠️ Chỉnh sửa"
	if _edit_bar != null:
		_edit_bar.visible = active and selected_title != ""
		if _edit_bar.visible and _edit_title != null:
			_edit_title.text = selected_title


func set_boss_hp(hp: int, max_hp: int, show_bar: bool) -> void:
	if _boss_box == null:
		return
	_boss_box.visible = show_bar and hp > 0
	if _boss_box.visible:
		_boss_bar.max_value = max_hp
		_boss_bar.value = hp
		_boss_label.text = "💀 TRÙM: %d / %d" % [hp, max_hp]


func set_hint(text: String) -> void:
	if _hint_label != null:
		_hint_label.text = text


func _refresh() -> void:
	if _info_label == null:
		return
	_info_label.text = "❤️ %d/%d   🪙 %d (+%d)   📦Kho %d\n🪵 %d   🪨 %d   ⛏️ %d  |  🪵Ván %d   🧱ĐáK %d   ⛓️Thỏi %d\n%s\n🚩 %s [1-Tiến | 2-Thủ | 3-Rút]" % [
		general_hp, general_max_hp, banked_gold, pending_gold, storage_cap,
		wood_stored, stone_stored, iron_stored,
		plank_stored, block_stored, ingot_stored,
		army_summary, command_text
	]
