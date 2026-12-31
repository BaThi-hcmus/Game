class_name HUD
extends Control

signal buy_sawmill_pressed
signal buy_woodcutter_pressed
signal buy_ore_storage_pressed
signal buy_miner_pressed
signal buy_builder_pressed
signal recruit_pressed(unit_type: int)
signal recruit_batch_pressed(unit_type: int, count: int)
signal squad_ghost_requested(squad_id: int)
signal reset_formations_requested
signal select_building_pressed(building_type: String)
signal upgrade_town_hall_pressed
signal toggle_edit_mode_pressed
signal toggle_territory_mode_pressed
signal toggle_inventory_pressed
signal place_inventory_item_pressed(building_type: String, level: int)
signal edit_select_all_same_pressed
signal edit_rotate_pressed
signal edit_move_pressed
signal edit_upgrade_pressed
signal edit_store_pressed
signal edit_repair_pressed
signal edit_quick_repair_pressed
signal edit_delete_pressed
signal edit_resize_gate_pressed
signal craft_pressed(recipe: String, count: int)
signal upgrade_unit_pressed(unit_type: int)
signal upgrade_weapon_pressed(unit_type: int)
signal upgrade_armor_pressed(unit_type: int)
signal toggle_command_pressed
signal open_strategic_map_pressed
signal toggle_auto_repair_pressed
signal toggle_shelter_alarm_pressed
signal toggle_rules_pressed
signal commander_action_pressed
signal audio_volume_changed(bgm_vol: float, sfx_vol: float)
signal graphics_preset_changed(preset: String)
signal shop_opened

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
var _hint_panel: PanelContainer
var _hint_label: Label
var _shop_backdrop: ColorRect
var _shop_panel: PanelContainer
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _boss_label: Label
var _menu_btn: Button
var _menu_dropdown: PanelContainer
var _edit_btn: Button
var _territory_btn: Button
var _bag_btn: Button
var _auto_repair_btn: Button
var _alarm_btn: Button
var _bgm_vol_lbl: Label
var _sfx_vol_lbl: Label
var _gfx_btn: Button
var _gfx_preset: String = "medium"
var _bgm_vol_val: float = 0.85
var _sfx_vol_val: float = 0.90
var _edit_bar: PanelContainer
var _edit_title: Label
var _edit_desc: Label
var _select_all_btn: Button
var _resize_gate_btn: Button
var _repair_btn: Button
var _quick_repair_btn: Button
var _bag_backdrop: ColorRect
var _bag_panel: PanelContainer
var _bag_list_vbox: VBoxContainer
var _bag_empty_label: Label
var _gc_recruit_btn: Button
var _gc_recruit_desc: Label
var _gc_upgrade_btn: Button
var _gc_upgrade_desc: Label
var _exp_tray_panel: PanelContainer
var _exp_tray_hbox: HBoxContainer
var _exp_tray_sig: String = ""
var _siege_panel: PanelContainer
var _siege_hp_bar: ProgressBar
var _siege_lbl: Label
var _preview_viewports: Array[SubViewport] = []
var _bag_preview_viewports: Array[SubViewport] = []
static var _thumb_cache: Dictionary = {}
var _thumb_waiters: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 1. Top-Left Stats Card (Opaque High-Contrast Dark Slate)
	var stats_panel := PanelContainer.new()
	stats_panel.position = Vector2(16, 14)
	stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_panel.add_theme_stylebox_override("panel", UITheme.make_hud_style())
	_info_label = Label.new()
	_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_label.add_theme_font_size_override("font_size", 16)
	_info_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	stats_panel.add_child(_info_label)
	add_child(stats_panel)

	# 1b. Bottom Expedition Formation Tray (Chon Doi -> dat bong mo bay tran quanh Tuong)
	_exp_tray_panel = PanelContainer.new()
	_exp_tray_panel.visible = false
	_exp_tray_panel.anchor_left = 0.5
	_exp_tray_panel.anchor_right = 0.5
	_exp_tray_panel.anchor_top = 1.0
	_exp_tray_panel.anchor_bottom = 1.0
	_exp_tray_panel.offset_left = -380
	_exp_tray_panel.offset_right = 380
	_exp_tray_panel.offset_top = -104
	_exp_tray_panel.offset_bottom = -64
	_exp_tray_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.08, 0.12, 0.18, 0.90), Color(0.35, 0.72, 0.95, 0.85), 8, 5))
	var sc_tray := ScrollContainer.new()
	sc_tray.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_exp_tray_hbox = HBoxContainer.new()
	_exp_tray_hbox.add_theme_constant_override("separation", 6)
	sc_tray.add_child(_exp_tray_hbox)
	_exp_tray_panel.add_child(sc_tray)
	add_child(_exp_tray_panel)

	# 1c. Citadel Siege Bar (Top-Center khi tien gan Hac Thanh < 230m)
	_siege_panel = PanelContainer.new()
	_siege_panel.visible = false
	_siege_panel.anchor_left = 0.5
	_siege_panel.anchor_right = 0.5
	_siege_panel.offset_left = -240
	_siege_panel.offset_right = 240
	_siege_panel.offset_top = 12
	_siege_panel.offset_bottom = 70
	_siege_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.14, 0.06, 0.07, 0.94), Color(0.88, 0.28, 0.24, 0.95), 10, 8))
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 4)
	_siege_lbl = Label.new()
	_siege_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_siege_lbl.add_theme_font_size_override("font_size", 13)
	_siege_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.78))
	_siege_hp_bar = ProgressBar.new()
	_siege_hp_bar.custom_minimum_size = Vector2(440, 14)
	_siege_hp_bar.show_percentage = false
	svb.add_child(_siege_lbl)
	svb.add_child(_siege_hp_bar)
	_siege_panel.add_child(svb)
	add_child(_siege_panel)

	# 2. Clean 1-Row Quick Action Bar + Compact Settings Dropdown
	var quick_hb := HBoxContainer.new()
	quick_hb.position = Vector2(16, 126)
	quick_hb.add_theme_constant_override("separation", 6)

	var shop_btn := Button.new()
	shop_btn.text = "Xây [B]"
	UITheme.style_button(shop_btn, Color(0.22, 0.34, 0.22), Color(0.55, 0.80, 0.45), 14, 34.0)
	shop_btn.pressed.connect(func():
		close_feature_menu()
		toggle_shop()
	)
	quick_hb.add_child(shop_btn)

	_edit_btn = Button.new()
	_edit_btn.text = "Sửa"
	UITheme.style_button(_edit_btn, Color(0.28, 0.26, 0.18), Color(0.80, 0.70, 0.38), 14, 34.0)
	_edit_btn.pressed.connect(func():
		close_feature_menu()
		toggle_edit_mode_pressed.emit()
	)
	quick_hb.add_child(_edit_btn)

	var cmd_btn := Button.new()
	cmd_btn.text = "Quân [T]"
	UITheme.style_button(cmd_btn, Color(0.20, 0.28, 0.44), Color(0.50, 0.72, 0.95), 14, 34.0)
	cmd_btn.pressed.connect(func():
		close_feature_menu()
		close_shop()
		close_bag()
		toggle_command_pressed.emit()
	)
	quick_hb.add_child(cmd_btn)

	var map_btn := Button.new()
	map_btn.text = "Bản đồ [M]"
	UITheme.style_button(map_btn, Color(0.18, 0.34, 0.42), Color(0.45, 0.85, 0.95), 14, 34.0)
	map_btn.pressed.connect(func():
		close_feature_menu()
		close_shop()
		close_bag()
		open_strategic_map_pressed.emit()
	)
	quick_hb.add_child(map_btn)

	_alarm_btn = Button.new()
	_alarm_btn.text = "Trú ẩn [V]"
	UITheme.style_button(_alarm_btn, Color(0.32, 0.24, 0.14), Color(0.90, 0.72, 0.36), 14, 34.0)
	_alarm_btn.pressed.connect(func():
		close_feature_menu()
		toggle_shelter_alarm_pressed.emit()
	)
	quick_hb.add_child(_alarm_btn)

	_menu_btn = Button.new()
	_menu_btn.text = "Khác ▾"
	_menu_btn.tooltip_text = "Túi đồ [I], Mở rộng đất [L], Tự sửa, Cài đặt âm thanh & đồ họa"
	UITheme.style_button(_menu_btn, Color(0.16, 0.24, 0.36, 0.96), Color(0.62, 0.78, 0.98, 0.95), 14, 34.0)
	_menu_btn.pressed.connect(toggle_feature_menu)
	quick_hb.add_child(_menu_btn)
	add_child(quick_hb)

	_menu_dropdown = PanelContainer.new()
	_menu_dropdown.position = Vector2(16, 166)
	_menu_dropdown.custom_minimum_size = Vector2(248, 0)
	_menu_dropdown.visible = false
	_menu_dropdown.add_theme_stylebox_override("panel", UITheme.make_modal_style(Color(0.08, 0.11, 0.17, 0.98), Color(0.55, 0.72, 0.95, 0.95), 10, 8))

	var menu_vb := VBoxContainer.new()
	menu_vb.add_theme_constant_override("separation", 6)

	_territory_btn = Button.new()
	_territory_btn.text = "🗺️ Mở rộng đất [L]"
	_territory_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_territory_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_territory_btn, Color(0.18, 0.32, 0.24), Color(0.45, 0.85, 0.58), 14, 34.0)
	_territory_btn.pressed.connect(func():
		close_feature_menu()
		close_shop()
		close_bag()
		toggle_territory_mode_pressed.emit()
	)
	menu_vb.add_child(_territory_btn)

	_bag_btn = Button.new()
	_bag_btn.text = "🎒 Túi đồ (0) [I]"
	_bag_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bag_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_bag_btn, Color(0.28, 0.20, 0.38), Color(0.74, 0.56, 0.96), 14, 34.0)
	_bag_btn.pressed.connect(func():
		close_feature_menu()
		toggle_inventory_pressed.emit()
	)
	menu_vb.add_child(_bag_btn)

	_auto_repair_btn = Button.new()
	_auto_repair_btn.text = "🔧 Tự sửa: BẬT"
	_auto_repair_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_auto_repair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_auto_repair_btn, Color(0.18, 0.30, 0.34), Color(0.45, 0.78, 0.82), 14, 34.0)
	_auto_repair_btn.pressed.connect(func():
		close_feature_menu()
		toggle_auto_repair_pressed.emit()
	)
	menu_vb.add_child(_auto_repair_btn)

	var rules_btn := Button.new()
	rules_btn.text = "📖 Luật chơi [H]"
	rules_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	rules_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(rules_btn, Color(0.30, 0.22, 0.36), Color(0.75, 0.58, 0.88), 14, 34.0)
	rules_btn.pressed.connect(func():
		close_feature_menu()
		close_shop()
		close_bag()
		toggle_rules_pressed.emit()
	)
	menu_vb.add_child(rules_btn)

	# Compact Audio Volume Controls inside dropdown
	var vol_sep := HSeparator.new()
	menu_vb.add_child(vol_sep)

	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 6)
	_bgm_vol_lbl = Label.new()
	_bgm_vol_lbl.text = "🎵 Nhạc: 85%"
	_bgm_vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bgm_vol_lbl.add_theme_font_size_override("font_size", 13)
	bgm_row.add_child(_bgm_vol_lbl)
	var bm_btn := Button.new(); bm_btn.text = "-"; UITheme.style_button(bm_btn, Color(0.2, 0.24, 0.32), Color(0.5, 0.6, 0.75), 14, 28.0)
	bm_btn.pressed.connect(func(): _nudge_volume(-0.15, 0.0))
	var bp_btn := Button.new(); bp_btn.text = "+"; UITheme.style_button(bp_btn, Color(0.2, 0.24, 0.32), Color(0.5, 0.6, 0.75), 14, 28.0)
	bp_btn.pressed.connect(func(): _nudge_volume(0.15, 0.0))
	bgm_row.add_child(bm_btn); bgm_row.add_child(bp_btn)
	menu_vb.add_child(bgm_row)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 6)
	_sfx_vol_lbl = Label.new()
	_sfx_vol_lbl.text = "🔊 Âm: 90%"
	_sfx_vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx_vol_lbl.add_theme_font_size_override("font_size", 13)
	sfx_row.add_child(_sfx_vol_lbl)
	var sm_btn := Button.new(); sm_btn.text = "-"; UITheme.style_button(sm_btn, Color(0.2, 0.24, 0.32), Color(0.5, 0.6, 0.75), 14, 28.0)
	sm_btn.pressed.connect(func(): _nudge_volume(0.0, -0.15))
	var sp_btn := Button.new(); sp_btn.text = "+"; UITheme.style_button(sp_btn, Color(0.2, 0.24, 0.32), Color(0.5, 0.6, 0.75), 14, 28.0)
	sp_btn.pressed.connect(func(): _nudge_volume(0.0, 0.15))
	sfx_row.add_child(sm_btn); sfx_row.add_child(sp_btn)
	menu_vb.add_child(sfx_row)

	_gfx_btn = Button.new()
	_gfx_btn.text = "⚡ Đồ họa: Vừa"
	_gfx_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_gfx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gfx_btn.tooltip_text = "Chuyển đổi mức đồ họa (Cao / Vừa / Mượt) để tối ưu FPS."
	UITheme.style_button(_gfx_btn, Color(0.18, 0.28, 0.38), Color(0.55, 0.78, 0.96), 14, 34.0)
	_gfx_btn.pressed.connect(_cycle_graphics_preset)
	menu_vb.add_child(_gfx_btn)

	_menu_dropdown.add_child(menu_vb)
	add_child(_menu_dropdown)

	# 3. Hint Toast Pill (next to the single menu icon so it never covers the dropdown)
	_hint_panel = PanelContainer.new()
	_hint_panel.position = Vector2(16, 168)
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_theme_stylebox_override("panel", UITheme.make_hud_style(Color(0.08, 0.12, 0.18, 0.92), Color(0.78, 0.65, 0.32, 0.85)))
	_hint_panel.visible = false
	_hint_label = Label.new()
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_font_size_override("font_size", 15)
	_hint_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.65))
	_hint_panel.add_child(_hint_label)
	add_child(_hint_panel)

	# 4. Boss Health Bar (top-center)
	_boss_box = VBoxContainer.new()
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	_boss_box.offset_left = -210
	_boss_box.offset_right = 210
	_boss_box.offset_top = 14
	_boss_box.visible = false
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_label = Label.new()
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_label.add_theme_font_size_override("font_size", 16)
	_boss_label.text = "💀 TRÙM: 1500 / 1500"
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(420, 26)
	_boss_bar.max_value = 1500
	_boss_bar.value = 1500
	_boss_bar.show_percentage = false
	_boss_box.add_child(_boss_label)
	_boss_box.add_child(_boss_bar)
	add_child(_boss_box)

	# 5. Edit Mode Action Bar (bottom-center, large & opaque, supports batch multi-select & store-to-bag)
	_edit_bar = PanelContainer.new()
	_edit_bar.anchor_left = 0.5
	_edit_bar.anchor_right = 0.5
	_edit_bar.anchor_top = 1.0
	_edit_bar.anchor_bottom = 1.0
	_edit_bar.offset_left = -545
	_edit_bar.offset_right = 545
	_edit_bar.offset_top = -158
	_edit_bar.offset_bottom = -14
	_edit_bar.visible = false
	_edit_bar.add_theme_stylebox_override("panel", UITheme.make_modal_style(Color(0.08, 0.11, 0.17, 0.98), Color(0.85, 0.70, 0.34, 0.98), 18, 12))
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 7)
	_edit_title = Label.new()
	_edit_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit_title.add_theme_font_size_override("font_size", 17)
	_edit_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	ev.add_child(_edit_title)
	_edit_desc = Label.new()
	_edit_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_edit_desc.add_theme_font_size_override("font_size", 13)
	_edit_desc.add_theme_color_override("font_color", Color(0.85, 0.93, 1.0))
	ev.add_child(_edit_desc)
	var eh := HBoxContainer.new()
	eh.alignment = BoxContainer.ALIGNMENT_CENTER
	eh.add_theme_constant_override("separation", 8)
	_select_all_btn = Button.new()
	_select_all_btn.text = "☑️ Chọn cùng loại [A]"
	UITheme.style_button(_select_all_btn, Color(0.24, 0.30, 0.46), Color(0.62, 0.78, 1.0))
	_select_all_btn.pressed.connect(func(): edit_select_all_same_pressed.emit())
	var br := Button.new(); br.text = "🔄 Xoay [R]"; UITheme.style_button(br); br.pressed.connect(func(): edit_rotate_pressed.emit())
	var bm := Button.new(); bm.text = "✋ Di chuyển [M]"; UITheme.style_button(bm); bm.pressed.connect(func(): edit_move_pressed.emit())
	var bu := Button.new(); bu.text = "⬆️ Nâng cấp [U]"; UITheme.style_button(bu, Color(0.20, 0.35, 0.24), Color(0.48, 0.82, 0.52)); bu.pressed.connect(func(): edit_upgrade_pressed.emit())
	var bst := Button.new(); bst.text = "🎒 Cất vào túi [K]"; UITheme.style_button(bst, Color(0.30, 0.20, 0.42), Color(0.78, 0.58, 0.98)); bst.pressed.connect(func(): edit_store_pressed.emit())
	_repair_btn = Button.new(); _repair_btn.text = "🔧 Ưu tiên sửa"; UITheme.style_button(_repair_btn); _repair_btn.pressed.connect(func(): edit_repair_pressed.emit())
	_quick_repair_btn = Button.new(); _quick_repair_btn.text = "⚡ Sửa gấp"; UITheme.style_button(_quick_repair_btn, Color(0.36, 0.28, 0.14), Color(0.90, 0.72, 0.32)); _quick_repair_btn.pressed.connect(func(): edit_quick_repair_pressed.emit())
	var bd := Button.new(); bd.text = "🗑️ Xóa [X]"; UITheme.style_button(bd, Color(0.42, 0.16, 0.16), Color(0.88, 0.42, 0.42)); bd.pressed.connect(func(): edit_delete_pressed.emit())
	_resize_gate_btn = Button.new(); _resize_gate_btn.text = "↔️ Kéo cổng [G]"; UITheme.style_button(_resize_gate_btn, Color(0.18, 0.34, 0.42), Color(0.48, 0.84, 0.96)); _resize_gate_btn.pressed.connect(func(): edit_resize_gate_pressed.emit()); _resize_gate_btn.visible = false
	eh.add_child(_select_all_btn); eh.add_child(_resize_gate_btn); eh.add_child(br); eh.add_child(bm); eh.add_child(bu); eh.add_child(bst); eh.add_child(_repair_btn); eh.add_child(_quick_repair_btn); eh.add_child(bd)
	ev.add_child(eh)
	_edit_bar.add_child(ev)
	add_child(_edit_bar)

	# 6. Dimmed Backdrop + Large Centered Shop Modal (840 x 560)
	_shop_backdrop = ColorRect.new()
	_shop_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_backdrop.color = Color(0.02, 0.03, 0.06, 0.56)
	_shop_backdrop.visible = false
	_shop_backdrop.gui_input.connect(func(ev_in: InputEvent):
		if ev_in is InputEventMouseButton and ev_in.pressed and ev_in.button_index == MOUSE_BUTTON_LEFT:
			close_shop()
	)
	add_child(_shop_backdrop)

	_shop_panel = PanelContainer.new()
	_shop_panel.anchor_left = 0.5
	_shop_panel.anchor_right = 0.5
	_shop_panel.anchor_top = 0.5
	_shop_panel.anchor_bottom = 0.5
	_shop_panel.offset_left = -420
	_shop_panel.offset_right = 420
	_shop_panel.offset_top = -280
	_shop_panel.offset_bottom = 280
	_shop_panel.visible = false
	_shop_panel.add_theme_stylebox_override("panel", UITheme.make_modal_style())

	var shop_vb := VBoxContainer.new()
	shop_vb.add_theme_constant_override("separation", 12)

	var shop_header := HBoxContainer.new()
	var shop_title := Label.new()
	shop_title.text = "🛒 CỬA HÀNG, XÂY DỰNG & NÂNG CẤP QUÂN ĐỘI [Phím B]"
	shop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_title.add_theme_font_size_override("font_size", 19)
	shop_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	shop_header.add_child(shop_title)

	var shop_close := Button.new()
	shop_close.text = "✖ Đóng [Esc]"
	UITheme.style_button(shop_close, Color(0.42, 0.16, 0.18), Color(0.88, 0.42, 0.42), 15, 36.0)
	shop_close.pressed.connect(close_shop)
	shop_header.add_child(shop_close)
	shop_vb.add_child(shop_header)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.custom_minimum_size = Vector2(790, 465)
	UITheme.style_tabs(tabs)

	# Tab 1: Quân lính (Ho tro tuyen le +1, +10, +30 (-10%), Toi da)
	var tab_army_sc := _make_tab_scroll("Quân lính")
	var tab_army := tab_army_sc.get_child(0) as VBoxContainer
	_add_recruit_batch_row(tab_army, "Bộ binh", CombatRules.UnitType.INFANTRY, 15, GameCatalog.SHOP_DESCRIPTIONS["recruit_infantry"])
	_add_recruit_batch_row(tab_army, "Cung thủ", CombatRules.UnitType.ARCHER, 20, GameCatalog.SHOP_DESCRIPTIONS["recruit_archer"])
	_add_recruit_batch_row(tab_army, "Kỵ binh", CombatRules.UnitType.CAVALRY, 30, GameCatalog.SHOP_DESCRIPTIONS["recruit_cavalry"])
	var gc_rec_refs := _add_btn(tab_army, "🎖️ Chiêu mộ Đồn Trưởng — 300 Vàng, 30 Ván, 20 Đá khối", "garrison_commander", func(): commander_action_pressed.emit(), "Nhân vật chỉ huy phòng thủ nội thành (tối đa 1 người). Có thể nhận Ủy quyền tự điều quân và phát hào quang thủ thành ở C2–C3.")
	_gc_recruit_btn = gc_rec_refs["button"]
	_gc_recruit_desc = gc_rec_refs["desc"]
	tabs.add_child(tab_army_sc)

	# Tab 2: Khai thác & Thợ
	var tab_eco_sc := _make_tab_scroll("Khai thác")
	var tab_eco := tab_eco_sc.get_child(0) as VBoxContainer
	_add_btn(tab_eco, "Thuê / Nâng Tinh Thông Tiều phu — 30 Vàng (Tối đa 4 người, Tinh Thông tới x3.0)", "woodcutter", func(): buy_woodcutter_pressed.emit(), GameCatalog.SHOP_DESCRIPTIONS["buy_woodcutter"])
	_add_btn(tab_eco, "Thuê / Nâng Tinh Thông Thợ mỏ — 35 Vàng (Tối đa 5 người, Tinh Thông tới x3.0)", "miner", func(): buy_miner_pressed.emit(), GameCatalog.SHOP_DESCRIPTIONS["buy_miner"])
	_add_btn(tab_eco, "Thuê / Nâng Tinh Thông Thợ xây — 40 Vàng (Tối đa 4 người, Tinh Thông tới x3.0)", "builder", func(): buy_builder_pressed.emit(), GameCatalog.SHOP_DESCRIPTIONS["buy_builder"])
	tabs.add_child(tab_eco_sc)

	# Tab 3: Thành trì
	var tab_build_sc := _make_tab_scroll("Thành trì")
	var tab_build := tab_build_sc.get_child(0) as VBoxContainer
	_add_btn(tab_build, "Nâng cấp Nhà chính (C2: 40 Ván + 20 Đá khối + 200 Vàng)", "town_hall_lv2", func(): upgrade_town_hall_pressed.emit(), GameCatalog.building_desc("town_hall"))
	_add_btn(tab_build, "Trại công binh (2×2) — 50 Gỗ, 30 Đá (Trạm nghỉ & +15–45% tốc sửa)", "builder_hut", func(): select_building_pressed.emit("builder_hut"), GameCatalog.building_desc("builder_hut"))
	_add_btn(tab_build, "Hầm trú ẩn lớn (4×4) — 80 Gỗ, 60 Đá (Chứa 12–40 thợ lánh nạn)", "shelter", func(): select_building_pressed.emit("shelter"), GameCatalog.building_desc("shelter"))
	_add_btn(tab_build, "Trạm gác — 30 Gỗ, 20 Đá (Đặt được ngoài thành 90m)", "camp_banner", func(): select_building_pressed.emit("guard_post"), GameCatalog.building_desc("guard_post"))
	_add_btn(tab_build, "Tháp canh — 40 Gỗ, 30 Đá", "watchtower_lv1", func(): select_building_pressed.emit("watchtower"), GameCatalog.building_desc("watchtower"))
	_add_btn(tab_build, "Tường gỗ — 5 Gỗ (Giữ & kéo chuột đặt hàng loạt)", "wall_wood_post", func(): select_building_pressed.emit("wall_wood"), GameCatalog.building_desc("wall_wood"))
	_add_btn(tab_build, "Tường đá — 4 Đá khối (Giữ & kéo chuột đặt hàng loạt)", "wall_stone_post", func(): select_building_pressed.emit("wall_stone"), GameCatalog.building_desc("wall_stone"))
	_add_btn(tab_build, "Cổng gỗ — 40 Gỗ", "gate_wood", func(): select_building_pressed.emit("gate_wood"), GameCatalog.building_desc("gate_wood"))
	_add_btn(tab_build, "Cổng đá — 30 Đá khối, 10 Thỏi sắt", "gate_stone", func(): select_building_pressed.emit("gate_stone"), GameCatalog.building_desc("gate_stone"))
	_add_btn(tab_build, "Nhà kho — 60 Gỗ (+300 sức chứa mọi tài nguyên)", "warehouse", func(): select_building_pressed.emit("warehouse"), GameCatalog.building_desc("warehouse"))
	_add_btn(tab_build, "Xưởng cưa — 60 Gỗ, 20 Đá (Có Thợ mộc tự xẻ Ván)", "sawmill", func(): select_building_pressed.emit("sawmill"), GameCatalog.building_desc("sawmill"))
	_add_btn(tab_build, "Xưởng đá — 60 Gỗ, 40 Đá (Có Thợ đá tự đẽo Đá khối)", "stoneworks", func(): select_building_pressed.emit("stoneworks"), GameCatalog.building_desc("stoneworks"))
	_add_btn(tab_build, "Lò luyện — 40 Ván, 40 Đá khối (Tự nung Thỏi sắt)", "smelter", func(): select_building_pressed.emit("smelter"), GameCatalog.building_desc("smelter"))
	_add_btn(tab_build, "Lò rèn — 40 Ván, 20 Đá khối, 20 Thỏi sắt", "forge", func(): select_building_pressed.emit("forge"), GameCatalog.building_desc("forge"))
	_add_btn(tab_build, "Xưởng giáp — 30 Ván, 30 Đá khối, 20 Thỏi sắt", "armory", func(): select_building_pressed.emit("armory"), GameCatalog.building_desc("armory"))
	tabs.add_child(tab_build_sc)

	# Tab 4: Chế biến (Xưởng)
	var tab_craft_sc := _make_tab_scroll("Chế biến")
	var tab_craft := tab_craft_sc.get_child(0) as VBoxContainer
	_add_btn(tab_craft, "Chế 1 Ván gỗ (2 Gỗ → 1 Ván)", "item_plank", func(): craft_pressed.emit("plank", 1), "Chế biến tăng cường thủ công tại Xưởng cưa (bên cạnh Thợ mộc tự động).")
	_add_btn(tab_craft, "Chế 5 Ván gỗ (10 Gỗ → 5 Ván)", "item_plank", func(): craft_pressed.emit("plank", 5), "Đặt hàng loạt 5 Ván gỗ để xây dựng & rèn vũ khí nhanh hơn.")
	_add_btn(tab_craft, "Chế 1 Đá khối (2 Đá → 1 Đá khối)", "item_stone_block", func(): craft_pressed.emit("stone_block", 1), "Chế biến tăng cường tại Xưởng đá (bên cạnh Thợ đá tự động).")
	_add_btn(tab_craft, "Chế 5 Đá khối (10 Đá → 5 Đá khối)", "item_stone_block", func(): craft_pressed.emit("stone_block", 5), "Đặt hàng loạt 5 Đá khối để xây Tường đá, Lò luyện, Lò rèn.")
	_add_btn(tab_craft, "Luyện 1 Thỏi sắt (2 Quặng sắt + 1 Gỗ)", "item_iron_ingot", func(): craft_pressed.emit("iron_ingot", 1), "Nung tăng cường tại Lò luyện (bên cạnh Thợ luyện kim tự động).")
	_add_btn(tab_craft, "Luyện 5 Thỏi sắt (10 Quặng sắt + 5 Gỗ)", "item_iron_ingot", func(): craft_pressed.emit("iron_ingot", 5), "Đặt hàng loạt 5 Thỏi sắt để rèn Vũ khí, Giáp & Cổng đá.")
	tabs.add_child(tab_craft_sc)

	# Tab 5: Rèn & Quân (Nâng cấp lính, vũ khí, giáp & Đồn Trưởng)
	var tab_upg_sc := _make_tab_scroll("Rèn & Quân")
	var tab_upg := tab_upg_sc.get_child(0) as VBoxContainer
	var gc_upg_refs := _add_btn(tab_upg, "🎖️ Thăng cấp Đồn Trưởng (Cần chiêu mộ trước)", "garrison_commander", func(): commander_action_pressed.emit(), "Thăng cấp Đồn Trưởng tại đây để tăng Máu, Hào quang thủ thành và giảm độ trễ phản ứng khi Ủy quyền.")
	_gc_upgrade_btn = gc_upg_refs["button"]
	_gc_upgrade_desc = gc_upg_refs["desc"]
	_add_btn(tab_upg, "⬆️ Nâng cấp Bộ binh (Lên C2: 200 Vàng | C3: 500 Vàng)", "soldier_infantry", func(): upgrade_unit_pressed.emit(CombatRules.UnitType.INFANTRY), GameCatalog.SHOP_DESCRIPTIONS["upgrade_unit"])
	_add_btn(tab_upg, "⬆️ Nâng cấp Cung thủ (Lên C2: 200 Vàng | C3: 500 Vàng)", "soldier_archer", func(): upgrade_unit_pressed.emit(CombatRules.UnitType.ARCHER), GameCatalog.SHOP_DESCRIPTIONS["upgrade_unit"])
	_add_btn(tab_upg, "⬆️ Nâng cấp Kỵ binh (Lên C2: 200 Vàng | C3: 500 Vàng)", "soldier_cavalry", func(): upgrade_unit_pressed.emit(CombatRules.UnitType.CAVALRY), GameCatalog.SHOP_DESCRIPTIONS["upgrade_unit"])
	_add_btn(tab_upg, "⚔️ Rèn Vũ khí Bộ binh (+10% Sát thương / cấp)", "forge", func(): upgrade_weapon_pressed.emit(CombatRules.UnitType.INFANTRY), GameCatalog.SHOP_DESCRIPTIONS["upgrade_weapon"])
	_add_btn(tab_upg, "⚔️ Rèn Vũ khí Cung thủ (+10% Sát thương / cấp)", "forge", func(): upgrade_weapon_pressed.emit(CombatRules.UnitType.ARCHER), GameCatalog.SHOP_DESCRIPTIONS["upgrade_weapon"])
	_add_btn(tab_upg, "⚔️ Rèn Vũ khí Kỵ binh (+10% Sát thương / cấp)", "forge", func(): upgrade_weapon_pressed.emit(CombatRules.UnitType.CAVALRY), GameCatalog.SHOP_DESCRIPTIONS["upgrade_weapon"])
	_add_btn(tab_upg, "🛡️ Rèn Giáp Bộ binh (+10% Máu tối đa / cấp)", "armory", func(): upgrade_armor_pressed.emit(CombatRules.UnitType.INFANTRY), GameCatalog.SHOP_DESCRIPTIONS["upgrade_armor"])
	_add_btn(tab_upg, "🛡️ Rèn Giáp Cung thủ (+10% Máu tối đa / cấp)", "armory", func(): upgrade_armor_pressed.emit(CombatRules.UnitType.ARCHER), GameCatalog.SHOP_DESCRIPTIONS["upgrade_armor"])
	_add_btn(tab_upg, "🛡️ Rèn Giáp Kỵ binh (+10% Máu tối đa / cấp)", "armory", func(): upgrade_armor_pressed.emit(CombatRules.UnitType.CAVALRY), GameCatalog.SHOP_DESCRIPTIONS["upgrade_armor"])
	tabs.add_child(tab_upg_sc)

	shop_vb.add_child(tabs)
	_shop_panel.add_child(shop_vb)
	add_child(_shop_panel)

	_build_bag_modal()

	_refresh()



func _make_tab_scroll(tab_title: String) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = tab_title
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)
	return sc


func _add_btn(parent: Control, label_text: String, model_name: String, cb: Callable, desc_text: String = "") -> Dictionary:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.14, 0.19, 0.27, 0.99), Color(0.32, 0.44, 0.60, 0.9), 12, 10))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)

	var thumb_frame := PanelContainer.new()
	thumb_frame.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.08, 0.11, 0.16, 1.0), Color(0.45, 0.56, 0.72, 0.8), 4, 4))
	_attach_model_thumbnail(thumb_frame, model_name)
	row.add_child(thumb_frame)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)

	var b := Button.new()
	b.text = label_text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(b, Color(0.20, 0.32, 0.48, 1.0), Color(0.50, 0.68, 0.90, 0.95), 16, 40.0)
	if desc_text != "":
		b.tooltip_text = desc_text
	b.pressed.connect(cb)
	col.add_child(b)

	var dl: Label = null
	if desc_text != "":
		dl = Label.new()
		dl.text = desc_text
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_font_size_override("font_size", 14)
		dl.add_theme_color_override("font_color", Color(0.88, 0.93, 0.98))
		col.add_child(dl)

	row.add_child(col)
	card.add_child(row)
	parent.add_child(card)
	return {"button": b, "desc": dl}


func refresh_commander_shop_ui(gc: GarrisonCommander) -> void:
	if gc == null:
		return
	if _gc_recruit_btn != null:
		if not gc.is_appointed():
			var c1: Dictionary = gc.level_cfg(1).get("cost", {})
			_gc_recruit_btn.text = "🎖️ Chiêu mộ Đồn Trưởng — %d Vàng, %d Ván, %d Đá khối" % [int(c1.get("gold", 300)), int(c1.get("plank", 30)), int(c1.get("stone_block", 20))]
			_gc_recruit_btn.disabled = false
			if _gc_recruit_desc != null:
				_gc_recruit_desc.text = "Nhân vật chỉ huy phòng thủ nội thành (tối đa 1 người). Khi bật Ủy quyền sẽ tự điều Đội trực thành & Quân Dự Bị đánh chặn."
		else:
			var cname := str(gc.level_cfg(gc.level).get("name", "Đồn Trưởng"))
			_gc_recruit_btn.text = "✅ Đã chiêu mộ: %s (Cấp %d)" % [cname, gc.level]
			_gc_recruit_btn.disabled = true
			if _gc_recruit_desc != null:
				_gc_recruit_desc.text = "Đồn Trưởng đang túc trực tại Bàn Sa Bàn. Hãy sang tab [Rèn & Quân] để thăng cấp!"
	if _gc_upgrade_btn != null:
		if not gc.is_appointed():
			_gc_upgrade_btn.text = "🔒 Thăng cấp Đồn Trưởng (Cần chiêu mộ ở tab Quân lính trước)"
			_gc_upgrade_btn.disabled = true
			if _gc_upgrade_desc != null:
				_gc_upgrade_desc.text = "Hãy chiêu mộ Đồn Trưởng ở tab Quân lính trước khi thăng cấp."
		else:
			var nxt := gc.next_upgrade_info()
			if nxt.is_empty():
				_gc_upgrade_btn.text = "👑 Đồn Trưởng đã đạt Cấp tối đa (Đại Đô Đốc Cấp 3)"
				_gc_upgrade_btn.disabled = true
				if _gc_upgrade_desc != null:
					_gc_upgrade_desc.text = "❤️ %d HP • Hào quang +15%% Công & -15%% Sát thương nhận (45m) • Chỉ huy 3 mặt trận." % gc.max_hp
			else:
				var nc: Dictionary = nxt.get("cost", {})
				var req_b := str(nxt.get("require_building", ""))
				var req_txt := "Nhà chính C%d + %s" % [int(nxt.get("min_hall_level", 2)), GameCatalog.building_name(req_b)]
				_gc_upgrade_btn.text = "Thăng cấp %s (C%d) — %dV, %d Ván, %d Đá khối, %d Thỏi" % [
					str(nxt.get("name", "")), gc.level + 1, int(nc.get("gold", 600)), int(nc.get("plank", 60)), int(nc.get("stone_block", 50)), int(nc.get("iron_ingot", 30))
				]
				_gc_upgrade_btn.disabled = false
				if _gc_upgrade_desc != null:
					_gc_upgrade_desc.text = "Yêu cầu: %s • Máu %d→%d • Phản ứng %.1fs→%.1fs • Chỉ huy %d mặt trận." % [
						req_txt, gc.max_hp, int(nxt.get("hp", 750)), gc.reaction_delay(), float(nxt.get("reaction_delay_sec", 5.5)), int(nxt.get("max_fronts", 2))
					]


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



func _add_recruit_batch_row(parent: VBoxContainer, title: String, utype: int, unit_cost: int, desc: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.11, 0.14, 0.20, 0.96), Color(0.45, 0.58, 0.78, 0.85), 8, 8))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vb.add_child(top)

	var lbl := Label.new()
	lbl.text = "%s — %d Vàng/lính" % [title, unit_cost]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 15)
	top.add_child(lbl)

	for spec in [[1, "+1"], [10, "+10"], [30, "+30 (-10%)"], [999, "Tối đa"]]:
		var cnt: int = int(spec[0])
		var b := Button.new()
		b.text = str(spec[1])
		b.custom_minimum_size = Vector2(76, 30)
		UITheme.style_button(b, Color(0.24, 0.56, 0.88) if cnt >= 30 else Color(0.45, 0.58, 0.78))
		b.pressed.connect(func(): recruit_batch_pressed.emit(utype, cnt))
		top.add_child(b)

	var d_lbl := Label.new()
	d_lbl.text = desc
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
	d_lbl.add_theme_font_size_override("font_size", 12)
	vb.add_child(d_lbl)
	parent.add_child(card)


func on_army_changed(army: Army, cmd_center: CommandCenter = null) -> void:
	if cmd_center != null:
		var exp_c := 0
		var gar_c := 0
		for u in army.get_units():
			if u == null or u.is_down():
				continue
			var t := cmd_center.ensure_unit_task(u.id)
			if int(t.get("pool", CommandCenter.Pool.GARRISON)) == CommandCenter.Pool.EXPEDITION:
				exp_c += 1
			else:
				gar_c += 1
		army_summary = "⚔️ Quân: %d/%d (Viễn chinh: %d · Đồn trú: %d) | Bộ %d (C%d) · Cung %d (C%d) · Kỵ %d (C%d)" % [
			army.total(), Army.MAX_SOLDIERS, exp_c, gar_c,
			army.count(CombatRules.UnitType.INFANTRY), army.level_of(CombatRules.UnitType.INFANTRY),
			army.count(CombatRules.UnitType.ARCHER), army.level_of(CombatRules.UnitType.ARCHER),
			army.count(CombatRules.UnitType.CAVALRY), army.level_of(CombatRules.UnitType.CAVALRY),
		]
	else:
		army_summary = "Quân: %d/%d  |  ⚔️%d (C%d)  🏹%d (C%d)  🐴%d (C%d)" % [
			army.total(), Army.MAX_SOLDIERS,
			army.count(CombatRules.UnitType.INFANTRY), army.level_of(CombatRules.UnitType.INFANTRY),
			army.count(CombatRules.UnitType.ARCHER), army.level_of(CombatRules.UnitType.ARCHER),
			army.count(CombatRules.UnitType.CAVALRY), army.level_of(CombatRules.UnitType.CAVALRY),
		]
	_refresh()



func update_expedition_tray(squad_infos: Array[Dictionary], active_ghost_sid: int) -> void:
	if _exp_tray_panel == null or _exp_tray_hbox == null:
		return
	if squad_infos.is_empty():
		_exp_tray_panel.visible = false
		_exp_tray_sig = ""
		return
	_exp_tray_panel.visible = true
	var sig := "%d|" % active_ghost_sid
	for info in squad_infos:
		sig += "%d:%d," % [int(info["cmd_sid"]), int(info["alive_count"])]
	if sig == _exp_tray_sig:
		return
	_exp_tray_sig = sig
	for ch in _exp_tray_hbox.get_children():
		ch.queue_free()

	var lbl := Label.new()
	lbl.text = "Bày trận:"
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.75, 0.90, 1.0))
	_exp_tray_hbox.add_child(lbl)

	for info in squad_infos:
		var csid := int(info["cmd_sid"])
		var ut := int(info["unit_type"])
		var cnt := int(info["alive_count"])
		var icon := "🏹" if ut == CombatRules.UnitType.ARCHER else ("🐴" if ut == CombatRules.UnitType.CAVALRY else "⚔️")
		var btn := Button.new()
		btn.text = "%s #%d (%d)" % [icon, csid, cnt]
		btn.custom_minimum_size = Vector2(96, 28)
		var is_sel := (csid == active_ghost_sid)
		UITheme.style_button(btn, Color(0.18, 0.54, 0.72) if is_sel else Color(0.16, 0.24, 0.34), Color(0.45, 0.92, 1.0) if is_sel else Color(0.40, 0.60, 0.80), 12, 28.0)
		btn.pressed.connect(func(): squad_ghost_requested.emit(csid))
		_exp_tray_hbox.add_child(btn)

	var b_rst := Button.new()
	b_rst.text = "🔄 Mặc định"
	b_rst.custom_minimum_size = Vector2(84, 28)
	UITheme.style_button(b_rst, Color(0.26, 0.26, 0.30), Color(0.65, 0.70, 0.78), 12, 28.0)
	b_rst.pressed.connect(func(): reset_formations_requested.emit())
	_exp_tray_hbox.add_child(b_rst)


func update_citadel_siege(visible_flag: bool, status: Dictionary) -> void:
	if _siege_panel == null:
		return
	if not visible_flag or bool(status.get("conquered", false)):
		_siege_panel.visible = false
		return
	_siege_panel.visible = true
	var mh_hp := int(status.get("main_hall_hp", 0))
	var mh_max := maxi(1, int(status.get("main_hall_max_hp", 6000)))
	var e_alive := int(status.get("enemy_alive", 0))
	var e_tot := int(status.get("enemy_total", 390))
	var dst := int(status.get("destroyed_structs", 0))
	_siege_hp_bar.max_value = float(mh_max)
	_siege_hp_bar.value = float(mh_hp)
	_siege_lbl.text = "🏰 HẮC THÀNH — Đại Điện: %d/%d HP · Quân địch: %d/%d · Phá: %d" % [mh_hp, mh_max, e_alive, e_tot, dst]


func show_citadel_victory_banner(gold_reward: int) -> void:
	if _siege_panel != null:
		_siege_panel.visible = false
	set_hint("🏆 CHIẾN THẮNG ĐẠI CÔNG THÀNH! Hắc Thành sụp đổ (+%d Vàng, +150 Gỗ/Đá/Quặng)!" % gold_reward)


func _exit_tree() -> void:
	_thumb_waiters.clear()
	for sv in _preview_viewports:
		if is_instance_valid(sv):
			for c in sv.get_children():
				sv.remove_child(c)
				c.free()
			sv.world_3d = null
			sv.queue_free()
	_preview_viewports.clear()
	_clear_bag_previews()


func _attach_model_thumbnail(thumb_frame: Control, model_name: String) -> void:
	var tr := TextureRect.new()
	tr.name = "ThumbTexture"
	tr.custom_minimum_size = Vector2(76, 76)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb_frame.add_child(tr)

	if _thumb_cache.has(model_name):
		tr.texture = _thumb_cache[model_name]
		return

	if DisplayServer.get_name() == "headless":
		var dummy_img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		dummy_img.fill(Color(0.25, 0.35, 0.48, 0.35))
		var dummy_tex := ImageTexture.create_from_image(dummy_img)
		_thumb_cache[model_name] = dummy_tex
		tr.texture = dummy_tex
		return

	var already_baking := _thumb_waiters.has(model_name)
	if not already_baking:
		_thumb_waiters[model_name] = []
	(_thumb_waiters[model_name] as Array).append(tr)
	if not already_baking:
		_bake_model_thumbnail(model_name)


func _bake_model_thumbnail(model_name: String) -> void:
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.size = Vector2i(96, 96)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	var is_building := model_name in ["sawmill", "stoneworks", "warehouse", "watchtower_lv1", "watchtower_lv2", "watchtower_lv3", "gate_wood", "gate_stone", "smelter", "forge", "armory", "town_hall_lv2", "builder_hut", "shelter"]
	var cam_pos := Vector3(0.0, 2.5, 9.8) if model_name == "shelter" else (Vector3(0.0, 1.8, 7.5) if is_building else Vector3(0.0, 1.0, 3.6))
	var cam_target := Vector3(0, 1.4, 0) if model_name == "shelter" else (Vector3(0, 1.0, 0) if is_building else Vector3(0, 0.75, 0))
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
	_preview_viewports.append(sv)
	add_child(sv)

	await RenderingServer.frame_post_draw
	if not is_instance_valid(self) or not is_instance_valid(sv):
		return
	await RenderingServer.frame_post_draw
	if not is_instance_valid(self) or not is_instance_valid(sv):
		return

	var vp_tex := sv.get_texture()
	var tex: ImageTexture = null
	if vp_tex != null:
		var img := vp_tex.get_image()
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_thumb_cache[model_name] = tex
		var waiters: Array = _thumb_waiters.get(model_name, [])
		for w_tr in waiters:
			if is_instance_valid(w_tr):
				(w_tr as TextureRect).texture = tex
	_thumb_waiters.erase(model_name)

	_preview_viewports.erase(sv)
	for c in sv.get_children():
		sv.remove_child(c)
		c.free()
	sv.world_3d = null
	sv.queue_free()


func _clear_bag_previews() -> void:
	for sv in _bag_preview_viewports:
		if is_instance_valid(sv):
			for c in sv.get_children():
				sv.remove_child(c)
				c.free()
			sv.world_3d = null
	_bag_preview_viewports.clear()


func _build_bag_modal() -> void:
	_bag_backdrop = ColorRect.new()
	_bag_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bag_backdrop.color = Color(0.02, 0.03, 0.06, 0.56)
	_bag_backdrop.visible = false
	_bag_backdrop.gui_input.connect(func(ev_in: InputEvent):
		if ev_in is InputEventMouseButton and ev_in.pressed and ev_in.button_index == MOUSE_BUTTON_LEFT:
			close_bag()
	)
	add_child(_bag_backdrop)

	_bag_panel = PanelContainer.new()
	_bag_panel.anchor_left = 0.5
	_bag_panel.anchor_right = 0.5
	_bag_panel.anchor_top = 0.5
	_bag_panel.anchor_bottom = 0.5
	_bag_panel.offset_left = -410
	_bag_panel.offset_right = 410
	_bag_panel.offset_top = -270
	_bag_panel.offset_bottom = 270
	_bag_panel.visible = false
	_bag_panel.add_theme_stylebox_override("panel", UITheme.make_modal_style())

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "🎒 TÚI ĐỒ CÔNG TRÌNH CÁ NHÂN [Phím I]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(0.92, 0.80, 1.0))
	header.add_child(title)
	var close_b := Button.new()
	close_b.text = "✖ Đóng [Esc]"
	UITheme.style_button(close_b, Color(0.42, 0.16, 0.18), Color(0.88, 0.42, 0.42), 15, 36.0)
	close_b.pressed.connect(close_bag)
	header.add_child(close_b)
	vb.add_child(header)

	var sub := Label.new()
	sub.text = "Các công trình bạn đã [Cất vào túi] trong chế độ Chỉnh sửa được giữ nguyên cấp độ tại đây. Lấy ra đặt lại hoàn toàn MIỄN PHÍ (Tường hỗ trợ kéo chuột đặt hàng loạt!)."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.84, 0.91, 0.98))
	vb.add_child(sub)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(770, 415)
	_bag_list_vbox = VBoxContainer.new()
	_bag_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_list_vbox.add_theme_constant_override("separation", 10)

	_bag_empty_label = Label.new()
	_bag_empty_label.text = "Túi đồ hiện đang trống.\nHãy bấm [🛠️ Chỉnh sửa] → chọn công trình (hoặc bấm [☑️ Chọn cùng loại]) → bấm [🎒 Cất vào túi] để thu gọn công trình vào đây!"
	_bag_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bag_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bag_empty_label.add_theme_font_size_override("font_size", 15)
	_bag_empty_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
	_bag_list_vbox.add_child(_bag_empty_label)

	sc.add_child(_bag_list_vbox)
	vb.add_child(sc)
	_bag_panel.add_child(vb)
	add_child(_bag_panel)


func _nudge_volume(d_bgm: float, d_sfx: float) -> void:
	_bgm_vol_val = clampf(_bgm_vol_val + d_bgm, 0.0, 1.0)
	_sfx_vol_val = clampf(_sfx_vol_val + d_sfx, 0.0, 1.0)
	if _bgm_vol_lbl != null:
		_bgm_vol_lbl.text = "🎵 Nhạc: %d%%" % int(round(_bgm_vol_val * 100.0))
	if _sfx_vol_lbl != null:
		_sfx_vol_lbl.text = "🔊 Âm: %d%%" % int(round(_sfx_vol_val * 100.0))
	audio_volume_changed.emit(_bgm_vol_val, _sfx_vol_val)


func _cycle_graphics_preset() -> void:
	var next_p := "low"
	if _gfx_preset == "medium":
		next_p = "low"
	elif _gfx_preset == "low":
		next_p = "high"
	else:
		next_p = "medium"
	set_graphics_preset(next_p)
	graphics_preset_changed.emit(next_p)


func set_graphics_preset(preset: String) -> void:
	_gfx_preset = preset
	if _gfx_btn == null:
		return
	match preset:
		"high":
			_gfx_btn.text = "⚡ Đồ họa: Cao"
		"low":
			_gfx_btn.text = "⚡ Đồ họa: Mượt"
		_:
			_gfx_btn.text = "⚡ Đồ họa: Vừa"


func toggle_feature_menu() -> void:
	if _menu_dropdown != null:
		_menu_dropdown.visible = not _menu_dropdown.visible


func close_feature_menu() -> void:
	if _menu_dropdown != null:
		_menu_dropdown.visible = false


func is_bag_open() -> bool:
	return _bag_panel != null and _bag_panel.visible


func close_bag() -> void:
	if _bag_panel != null:
		_bag_panel.visible = false
	if _bag_backdrop != null:
		_bag_backdrop.visible = false


func toggle_bag() -> void:
	if _bag_panel != null:
		var next_vis := not _bag_panel.visible
		if next_vis:
			if _shop_panel != null:
				_shop_panel.visible = false
			if _shop_backdrop != null:
				_shop_backdrop.visible = false
			close_feature_menu()
			shop_opened.emit()
		_bag_panel.visible = next_vis
		if _bag_backdrop != null:
			_bag_backdrop.visible = next_vis


func refresh_inventory_ui(inv: BuildingInventory) -> void:
	if inv == null:
		return
	var tot := inv.total_items()
	if _bag_btn != null:
		_bag_btn.text = "🎒 Túi đồ (%d) [I]" % tot
	if _menu_btn != null:
		_menu_btn.text = ("⚙️ Khác (🎒%d) ▾" % tot) if tot > 0 else "⚙️ Khác ▾"
	if _bag_list_vbox == null:
		return
	_clear_bag_previews()
	for c in _bag_list_vbox.get_children():
		if c != _bag_empty_label:
			_bag_list_vbox.remove_child(c)
			c.queue_free()
	var items := inv.items_list()
	if _bag_empty_label != null:
		_bag_empty_label.visible = items.is_empty()
	for entry in items:
		var bt := str(entry["type"])
		var lvl := int(entry["level"])
		var cnt := int(entry["count"])
		var mname := bt
		if bt == "wall_wood": mname = "wall_wood_post"
		elif bt == "wall_stone": mname = "wall_stone_post"
		elif bt == "guard_post": mname = "camp_banner"
		elif bt == "watchtower": mname = "watchtower_lv%d" % clampi(lvl, 1, 3)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.15, 0.17, 0.27, 0.99), Color(0.55, 0.44, 0.78, 0.92), 12, 10))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)

		var thumb_frame := PanelContainer.new()
		thumb_frame.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.08, 0.11, 0.16, 1.0), Color(0.45, 0.56, 0.72, 0.8), 4, 4))
		_attach_model_thumbnail(thumb_frame, mname)
		row.add_child(thumb_frame)

		var info_col := VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_col.alignment = BoxContainer.ALIGNMENT_CENTER
		var t_lbl := Label.new()
		t_lbl.text = "📦 %s (Cấp %d)  ×  %d cái" % [GameCatalog.building_name(bt), lvl, cnt]
		t_lbl.add_theme_font_size_override("font_size", 17)
		t_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52))
		info_col.add_child(t_lbl)
		var d_lbl := Label.new()
		d_lbl.text = GameCatalog.building_desc(bt)
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_size_override("font_size", 13)
		d_lbl.add_theme_color_override("font_color", Color(0.84, 0.91, 0.98))
		info_col.add_child(d_lbl)
		row.add_child(info_col)

		var place_b := Button.new()
		place_b.text = "🏗️ Đặt ra bản đồ (Miễn phí)"
		UITheme.style_button(place_b, Color(0.22, 0.38, 0.25), Color(0.52, 0.88, 0.56), 15, 42.0)
		var cap_bt := bt
		var cap_lvl := lvl
		place_b.pressed.connect(func():
			close_bag()
			place_inventory_item_pressed.emit(cap_bt, cap_lvl)
		)
		row.add_child(place_b)
		card.add_child(row)
		_bag_list_vbox.add_child(card)


func set_territory_mode_ui(active: bool) -> void:
	if _territory_btn == null:
		return
	if active:
		_territory_btn.text = "🗺️ Đang chọn đất [Esc]"
		UITheme.style_button(_territory_btn, Color(0.52, 0.38, 0.12), Color(1.0, 0.86, 0.35), 15, 38.0)
	else:
		_territory_btn.text = "🗺️ Mở rộng đất [L]"
		UITheme.style_button(_territory_btn, Color(0.18, 0.32, 0.24), Color(0.45, 0.85, 0.58), 15, 38.0)


func is_shop_open() -> bool:
	return (_shop_panel != null and _shop_panel.visible) or is_bag_open()


func close_shop() -> void:
	if _shop_panel != null:
		_shop_panel.visible = false
	if _shop_backdrop != null:
		_shop_backdrop.visible = false
	close_bag()


func toggle_shop() -> void:
	if _shop_panel != null:
		var next_vis := not _shop_panel.visible
		if next_vis:
			close_bag()
			close_feature_menu()
			shop_opened.emit()
		_shop_panel.visible = next_vis
		if _shop_backdrop != null:
			_shop_backdrop.visible = next_vis


func set_auto_repair_ui(enabled: bool) -> void:
	if _auto_repair_btn != null:
		_auto_repair_btn.text = "🔧 Tự sửa: %s [G]" % ("BẬT" if enabled else "TẮT")


func set_shelter_alarm_ui(active: bool, manual: bool = false) -> void:
	if _alarm_btn == null:
		return
	if active:
		_alarm_btn.text = "Trú ẩn: %s [V]" % ("BẬT (Tay)" if manual else "BÁO ĐỘNG!")
		UITheme.style_button(_alarm_btn, Color(0.55, 0.16, 0.14), Color(1.0, 0.55, 0.42), 15, 38.0)
	else:
		_alarm_btn.text = "Trú ẩn: TẮT [V]"
		UITheme.style_button(_alarm_btn, Color(0.32, 0.24, 0.14), Color(0.90, 0.72, 0.36), 15, 38.0)


func set_edit_mode_ui(active: bool, selected_title: String = "", selected_desc: String = "", same_type_count: int = 0, multi_selected: bool = false, is_gate: bool = false, is_damaged: bool = false) -> void:
	if _edit_btn != null:
		_edit_btn.text = "Đang sửa" if active else "Sửa"
	if _edit_bar != null:
		_edit_bar.visible = active and selected_title != ""
		if _edit_bar.visible:
			if _edit_title != null:
				_edit_title.text = selected_title
			if _edit_desc != null:
				_edit_desc.text = selected_desc
			if _resize_gate_btn != null:
				_resize_gate_btn.visible = is_gate and not multi_selected
			if _repair_btn != null:
				_repair_btn.visible = is_damaged
			if _quick_repair_btn != null:
				_quick_repair_btn.visible = is_damaged and not multi_selected
			if _select_all_btn != null:
				_select_all_btn.visible = same_type_count > 1
				if multi_selected:
					_select_all_btn.text = "☑️ Bỏ chọn nhóm (%d) [A]" % same_type_count
				else:
					_select_all_btn.text = "☑️ Chọn tất cả (%d) [A]" % same_type_count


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
	if _hint_panel != null:
		_hint_panel.visible = text.strip_edges() != ""


func _refresh() -> void:
	if _info_label == null:
		return
	_info_label.text = "HP %d/%d  •  Vàng %d (+%d)  •  Kho %d  •  %s\nGỗ %d   Đá %d   Sắt %d   |   Ván %d   Đá khối %d   Thỏi %d\nLệnh: %s [1:Tiến | 2:Thủ | 3:Rút]" % [
		general_hp, general_max_hp, banked_gold, pending_gold, storage_cap, army_summary,
		wood_stored, stone_stored, iron_stored,
		plank_stored, block_stored, ingot_stored,
		command_text
	]
