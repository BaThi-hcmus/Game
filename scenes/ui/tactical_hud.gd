class_name TacticalHUD
extends Control

signal create_squad_requested(count: int, post_id: int)
signal place_guard_post_requested
signal delete_guard_post_requested(post_id: int)
signal appoint_lieutenant_requested(squad_id: int)
signal assign_squad_post_requested(squad_id: int, post_id: int)
signal disband_squad_requested(squad_id: int)
signal dispatch_support_requested(alert_id: int, count: int, reserve: int, include_lt: bool)
signal lead_general_to_alert_requested(alert_pos: Vector3)
signal trigger_test_raid_requested
signal skip_raid_warning_requested
signal repair_all_requested
signal modal_opened
signal appoint_or_upgrade_commander_requested
signal set_expedition_count_requested(unit_type: int, count: int)
signal recall_expedition_requested
signal sos_retreat_to_camp_requested


class MiniMapCanvas extends Control:
	var general_pos: Vector3 = Vector3.ZERO
	var post_points: Array = []
	var squad_points: Array = []
	var raider_points: Array = []
	var alert_points: Array = []
	var world_half_extent: float = 130.0

	func _to_map(p: Vector3) -> Vector2:
		var cx := size.x * 0.5
		var cy := size.y * 0.5
		var scale_f := (minf(size.x, size.y) * 0.46) / maxf(1.0, world_half_extent)
		return Vector2(
			clampf(cx + p.x * scale_f, 4.0, size.x - 4.0),
			clampf(cy + p.z * scale_f, 4.0, size.y - 4.0)
		)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.12, 0.95), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.62, 0.32, 0.95), false, 2.0)

		# Stronghold 40x40m CityZone
		var tl := _to_map(Vector3(-20, 0, -20))
		var br := _to_map(Vector3(20, 0, 20))
		draw_rect(Rect2(tl, br - tl), Color(0.2, 0.75, 0.35, 0.28), true)
		draw_rect(Rect2(tl, br - tl), Color(0.35, 0.92, 0.48, 0.9), false, 1.5)
		draw_circle(_to_map(Vector3.ZERO), 4.0, Color(0.98, 0.86, 0.25))

		# Guard Posts
		for pp in post_points:
			var mp := _to_map(pp)
			draw_rect(Rect2(mp - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.25, 0.88, 1.0))

		# Squad / Allied Soldiers
		for sp in squad_points:
			draw_circle(_to_map(sp), 2.4, Color(0.42, 0.78, 1.0))

		# Raiders
		for rp in raider_points:
			draw_circle(_to_map(rp), 3.0, Color(1.0, 0.28, 0.25))

		# Active Alerts (pulsing ring)
		var pulse := 5.5 + sin(Time.get_ticks_msec() * 0.01) * 2.5
		for ap in alert_points:
			var amp := _to_map(ap)
			draw_arc(amp, pulse, 0.0, TAU, 18, Color(1.0, 0.22, 0.22, 0.98), 2.2)

		# General
		draw_circle(_to_map(general_pos), 4.5, Color(1.0, 1.0, 1.0))


var _minimap: MiniMapCanvas
var _status_label: Label
var _squad_quick_label: Label
var _alert_banner: PanelContainer
var _alert_banner_label: Label
var _edge_arrow_label: Label

var _modal_backdrop: ColorRect
var _command_panel: PanelContainer
var _commander_status_label: Label
var _commander_btn: Button
var _exp_labels: Dictionary = {}
var _exp_counts: Dictionary = {1: 0, 2: 0, 3: 0}
var _lt_status_label: Label
var _post_select_btn: Button
var _squad_list_box: VBoxContainer
var _selected_post_for_new: int = -1

var _sos_banner: PanelContainer
var _sos_label: Label

var _dispatch_panel: PanelContainer
var _dispatch_title: Label
var _dispatch_info: Label
var _dispatch_count_label: Label
var _dispatch_reserve_label: Label
var _dispatch_lt_check: CheckBox
var _active_alert_id: int = -1
var _active_alert_pos: Vector3 = Vector3.ZERO
var _send_count: int = 4
var _reserve_count: int = 3
var _total_free_alive: int = 8

var _rules_panel: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 1. Top-Right Mini-map + Opaque Raid/Repair Status Card
	var right_box := VBoxContainer.new()
	right_box.anchor_left = 1.0
	right_box.anchor_right = 1.0
	right_box.offset_left = -280
	right_box.offset_right = -16
	right_box.offset_top = 14
	right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.add_theme_constant_override("separation", 8)

	var map_holder := CenterContainer.new()
	map_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap = MiniMapCanvas.new()
	_minimap.custom_minimum_size = Vector2(172, 172)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_holder.add_child(_minimap)
	right_box.add_child(map_holder)

	var status_card := PanelContainer.new()
	status_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_card.add_theme_stylebox_override("panel", UITheme.make_hud_style())
	var status_vb := VBoxContainer.new()
	status_vb.add_theme_constant_override("separation", 4)
	status_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.text = "🛡️ Thành trì bình yên\n🔧 Tự sửa [G]: BẬT • Thợ xây: 0"
	status_vb.add_child(_status_label)

	_squad_quick_label = Label.new()
	_squad_quick_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_squad_quick_label.add_theme_font_size_override("font_size", 13)
	_squad_quick_label.add_theme_color_override("font_color", Color(0.76, 0.91, 1.0))
	_squad_quick_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_vb.add_child(_squad_quick_label)
	status_card.add_child(status_vb)
	right_box.add_child(status_card)
	add_child(right_box)

	# 2. Top-Center Alert Banner (Opaque Deep Crimson Card)
	_alert_banner = PanelContainer.new()
	_alert_banner.anchor_left = 0.5
	_alert_banner.anchor_right = 0.5
	_alert_banner.offset_left = -310
	_alert_banner.offset_right = 310
	_alert_banner.offset_top = 66
	_alert_banner.visible = false
	_alert_banner.add_theme_stylebox_override("panel", UITheme.make_hud_style(Color(0.22, 0.07, 0.08, 0.96), Color(0.95, 0.35, 0.30, 0.98)))
	var ab_hb := HBoxContainer.new()
	ab_hb.add_theme_constant_override("separation", 12)
	_alert_banner_label = Label.new()
	_alert_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_alert_banner_label.add_theme_font_size_override("font_size", 16)
	_alert_banner_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.82))
	ab_hb.add_child(_alert_banner_label)
	var ab_btn := Button.new()
	ab_btn.text = "⚔️ Điều quân [Tab]"
	UITheme.style_button(ab_btn, Color(0.56, 0.16, 0.16), Color(1.0, 0.65, 0.45), 15, 36.0)
	ab_btn.pressed.connect(toggle_dispatch_dialog)
	ab_hb.add_child(ab_btn)
	_alert_banner.add_child(ab_hb)
	add_child(_alert_banner)

	# Screen-edge direction arrow
	_edge_arrow_label = Label.new()
	_edge_arrow_label.visible = false
	_edge_arrow_label.add_theme_font_size_override("font_size", 20)
	_edge_arrow_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.22))
	_edge_arrow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_edge_arrow_label)

	# 2b. Non-blocking Emergency SOS Call Card from Garrison Commander
	_sos_banner = PanelContainer.new()
	_sos_banner.anchor_left = 0.5
	_sos_banner.anchor_right = 0.5
	_sos_banner.offset_left = -350
	_sos_banner.offset_right = 350
	_sos_banner.offset_top = 120
	_sos_banner.visible = false
	_sos_banner.add_theme_stylebox_override("panel", UITheme.make_modal_style(Color(0.24, 0.06, 0.08, 0.96), Color(1.0, 0.72, 0.25, 0.98), 16, 12))
	var sos_vb := VBoxContainer.new()
	sos_vb.add_theme_constant_override("separation", 8)
	_sos_label = Label.new()
	_sos_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sos_label.add_theme_font_size_override("font_size", 14)
	_sos_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.80))
	sos_vb.add_child(_sos_label)
	var sos_btns := HBoxContainer.new()
	sos_btns.add_theme_constant_override("separation", 10)
	var sos_go := Button.new()
	sos_go.text = "🏇 Ra lệnh Đội Viễn Chinh theo tôi rút về [3]"
	sos_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(sos_go, Color(0.58, 0.20, 0.16), Color(1.0, 0.72, 0.35), 14, 36.0)
	sos_go.pressed.connect(func():
		_sos_banner.visible = false
		sos_retreat_to_camp_requested.emit()
	)
	var sos_ack := Button.new()
	sos_ack.text = "✋ Đã rõ, tự cầm cự thêm!"
	UITheme.style_button(sos_ack, Color(0.22, 0.26, 0.34), Color(0.60, 0.70, 0.82), 14, 36.0)
	sos_ack.pressed.connect(func(): _sos_banner.visible = false)
	sos_btns.add_child(sos_go)
	sos_btns.add_child(sos_ack)
	sos_vb.add_child(sos_btns)
	_sos_banner.add_child(sos_vb)
	add_child(_sos_banner)

	# 3. Shared Dimmed Backdrop behind Tactical Modals
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.02, 0.03, 0.06, 0.56)
	_modal_backdrop.visible = false
	_modal_backdrop.gui_input.connect(func(ev_in: InputEvent):
		if ev_in is InputEventMouseButton and ev_in.pressed and ev_in.button_index == MOUSE_BUTTON_LEFT:
			close_all_modals()
	)
	add_child(_modal_backdrop)

	_build_command_panel()
	_build_dispatch_dialog()
	_build_rules_panel()


func _sync_backdrop() -> void:
	if _modal_backdrop == null:
		return
	var any_open := (
		(_command_panel != null and _command_panel.visible)
		or (_dispatch_panel != null and _dispatch_panel.visible)
		or (_rules_panel != null and _rules_panel.visible)
	)
	_modal_backdrop.visible = any_open


func is_any_modal_open() -> bool:
	return _modal_backdrop != null and _modal_backdrop.visible


func close_all_modals() -> void:
	if _command_panel != null: _command_panel.visible = false
	if _dispatch_panel != null: _dispatch_panel.visible = false
	if _rules_panel != null: _rules_panel.visible = false
	_sync_backdrop()


func _build_command_panel() -> void:
	_command_panel = PanelContainer.new()
	_command_panel.anchor_left = 0.5
	_command_panel.anchor_right = 0.5
	_command_panel.anchor_top = 0.5
	_command_panel.anchor_bottom = 0.5
	_command_panel.offset_left = -420
	_command_panel.offset_right = 420
	_command_panel.offset_top = -285
	_command_panel.offset_bottom = 285
	_command_panel.visible = false
	_command_panel.add_theme_stylebox_override("panel", UITheme.make_modal_style())

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 12)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "🎖️ BẢNG CHỈ HUY, ĐỘI CANH GÁC & PHÒNG THỦ [Phím T]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	header.add_child(title)
	var close_b := Button.new()
	close_b.text = "✖ Đóng [Esc]"
	UITheme.style_button(close_b, Color(0.42, 0.16, 0.18), Color(0.88, 0.42, 0.42), 15, 36.0)
	close_b.pressed.connect(close_all_modals)
	header.add_child(close_b)
	outer_vb.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(790, 480)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 14)

	# Card 0A: Đồn Trưởng (Phó Doanh Trại)
	var gc_card := PanelContainer.new()
	gc_card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.18, 0.12, 0.12, 0.99), Color(0.90, 0.56, 0.30, 0.95), 16, 14))
	var gc_vb := VBoxContainer.new()
	gc_vb.add_theme_constant_override("separation", 10)
	var gc_info := Label.new()
	gc_info.text = GameCatalog.GARRISON_COMMANDER_INFO
	gc_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gc_info.add_theme_font_size_override("font_size", 13)
	gc_info.add_theme_color_override("font_color", Color(1.0, 0.92, 0.82))
	gc_vb.add_child(gc_info)

	var gc_row := HBoxContainer.new()
	gc_row.add_theme_constant_override("separation", 12)
	_commander_status_label = Label.new()
	_commander_status_label.text = "Chưa bổ nhiệm Đồn Trưởng (Đồn trú phản ứng thủ công)"
	_commander_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_commander_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_commander_status_label.add_theme_font_size_override("font_size", 14)
	_commander_status_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	gc_row.add_child(_commander_status_label)
	_commander_btn = Button.new()
	_commander_btn.text = "🛡️ Bổ nhiệm Đồn Trưởng C1"
	UITheme.style_button(_commander_btn, Color(0.48, 0.24, 0.14), Color(0.98, 0.72, 0.34), 15, 42.0)
	_commander_btn.pressed.connect(func(): appoint_or_upgrade_commander_requested.emit())
	gc_row.add_child(_commander_btn)
	gc_vb.add_child(gc_row)
	gc_card.add_child(gc_vb)
	vb.add_child(gc_card)

	# Card 0B: Chia quân Đồn Trú <-> Đội Viễn Chinh theo Tướng
	var exp_card := PanelContainer.new()
	exp_card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.10, 0.16, 0.22, 0.99), Color(0.36, 0.72, 0.88, 0.92), 16, 14))
	var exp_vb := VBoxContainer.new()
	exp_vb.add_theme_constant_override("separation", 8)
	var exp_info := Label.new()
	exp_info.text = GameCatalog.EXPEDITION_SPLIT_INFO
	exp_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exp_info.add_theme_font_size_override("font_size", 13)
	exp_info.add_theme_color_override("font_color", Color(0.84, 0.95, 1.0))
	exp_vb.add_child(exp_info)

	for pair in [
		[CombatRules.UnitType.INFANTRY, "⚔️ Bộ binh"],
		[CombatRules.UnitType.ARCHER, "🏹 Cung thủ"],
		[CombatRules.UnitType.CAVALRY, "🐴 Kỵ binh"],
	]:
		var utype: int = int(pair[0])
		var uname: String = str(pair[1])
		var erow := HBoxContainer.new()
		erow.add_theme_constant_override("separation", 8)
		var elbl := Label.new()
		elbl.text = "%s: Đồn trú 0 | Theo Tướng: 0" % uname
		elbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elbl.add_theme_font_size_override("font_size", 14)
		erow.add_child(elbl)
		_exp_labels[utype] = elbl
		var em := Button.new(); em.text = " − "; UITheme.style_button(em, Color(0.24, 0.28, 0.36), Color(0.55, 0.65, 0.80), 15, 34.0)
		em.pressed.connect(func(): set_expedition_count_requested.emit(utype, maxi(0, int(_exp_counts.get(utype, 0)) - 1)))
		var ep := Button.new(); ep.text = " + "; UITheme.style_button(ep, Color(0.18, 0.36, 0.28), Color(0.48, 0.82, 0.62), 15, 34.0)
		ep.pressed.connect(func(): set_expedition_count_requested.emit(utype, int(_exp_counts.get(utype, 0)) + 1))
		erow.add_child(em)
		erow.add_child(ep)
		exp_vb.add_child(erow)

	var exp_quick := HBoxContainer.new()
	exp_quick.add_theme_constant_override("separation", 10)
	var b_leave := Button.new()
	b_leave.text = "🏰 Để lại tất cả giữ thành"
	b_leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(b_leave, Color(0.20, 0.30, 0.42), Color(0.50, 0.72, 0.92), 14, 36.0)
	b_leave.pressed.connect(func(): recall_expedition_requested.emit())
	exp_quick.add_child(b_leave)
	exp_vb.add_child(exp_quick)
	exp_card.add_child(exp_vb)
	vb.add_child(exp_card)

	# Card A: Phó chỉ huy (Warm Gold Accent Card)
	var lt_card := PanelContainer.new()
	lt_card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.16, 0.15, 0.10, 0.99), Color(0.82, 0.68, 0.30, 0.92), 16, 14))
	var lt_vb := VBoxContainer.new()
	lt_vb.add_theme_constant_override("separation", 10)
	var lt_info := Label.new()
	lt_info.text = GameCatalog.LIEUTENANT_INFO
	lt_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lt_info.add_theme_font_size_override("font_size", 14)
	lt_info.add_theme_color_override("font_color", Color(0.98, 0.94, 0.78))
	lt_vb.add_child(lt_info)

	var lt_row := HBoxContainer.new()
	lt_row.add_theme_constant_override("separation", 12)
	_lt_status_label = Label.new()
	_lt_status_label.text = "Phó chỉ huy hiện có: 0 / 1"
	_lt_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lt_status_label.add_theme_font_size_override("font_size", 15)
	_lt_status_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45))
	lt_row.add_child(_lt_status_label)
	var lt_btn := Button.new()
	lt_btn.text = "⭐ Bổ nhiệm Phó chỉ huy (150 Vàng)"
	UITheme.style_button(lt_btn, Color(0.42, 0.32, 0.12), Color(0.95, 0.78, 0.32), 15, 40.0)
	lt_btn.pressed.connect(func(): appoint_lieutenant_requested.emit(-1))
	lt_row.add_child(lt_btn)
	lt_vb.add_child(lt_row)
	lt_card.add_child(lt_vb)
	vb.add_child(lt_card)

	# Card B: Đội canh gác & Trạm gác (Tactical Blue-Slate Card)
	var sq_card := PanelContainer.new()
	sq_card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.11, 0.17, 0.25, 0.99), Color(0.38, 0.65, 0.88, 0.92), 16, 14))
	var sq_vb := VBoxContainer.new()
	sq_vb.add_theme_constant_override("separation", 10)
	var sq_info := Label.new()
	sq_info.text = GameCatalog.SQUAD_AND_POST_INFO
	sq_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sq_info.add_theme_font_size_override("font_size", 14)
	sq_info.add_theme_color_override("font_color", Color(0.86, 0.95, 1.0))
	sq_vb.add_child(sq_info)

	var post_row := HBoxContainer.new()
	post_row.add_theme_constant_override("separation", 10)
	var place_post_btn := Button.new()
	place_post_btn.text = "🚩 Đặt Trạm gác mới (30 Gỗ, 20 Đá)"
	place_post_btn.tooltip_text = "Đặt được cả ngoài thành (bán kính 90m) để lập chốt chặn quái từ xa!"
	UITheme.style_button(place_post_btn, Color(0.18, 0.36, 0.44), Color(0.45, 0.85, 0.95), 15, 40.0)
	place_post_btn.pressed.connect(func():
		close_all_modals()
		place_guard_post_requested.emit()
	)
	post_row.add_child(place_post_btn)

	_post_select_btn = Button.new()
	_post_select_btn.text = "Trạm gán: Tự chọn gần nhất"
	_post_select_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_post_select_btn, Color(0.16, 0.25, 0.38), Color(0.45, 0.64, 0.86), 15, 40.0)
	post_row.add_child(_post_select_btn)

	var del_post_btn := Button.new()
	del_post_btn.text = "🗑️ Xóa Trạm"
	del_post_btn.tooltip_text = "Xóa Trạm gác đang chọn (hoàn 50% Gỗ & Đá)"
	UITheme.style_button(del_post_btn, Color(0.42, 0.16, 0.18), Color(0.88, 0.42, 0.42), 15, 40.0)
	del_post_btn.pressed.connect(func():
		if _selected_post_for_new > 0:
			delete_guard_post_requested.emit(_selected_post_for_new)
	)
	post_row.add_child(del_post_btn)
	sq_vb.add_child(post_row)

	var create_row := HBoxContainer.new()
	create_row.add_theme_constant_override("separation", 10)
	var b3 := Button.new()
	b3.text = "➕ Cử Đội 3 lính đi canh gác"
	b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(b3, Color(0.20, 0.35, 0.26), Color(0.50, 0.84, 0.58), 15, 40.0)
	b3.pressed.connect(func(): create_squad_requested.emit(3, _selected_post_for_new))
	var b5 := Button.new()
	b5.text = "➕ Cử Đội 5 lính đi canh gác"
	b5.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(b5, Color(0.20, 0.35, 0.26), Color(0.50, 0.84, 0.58), 15, 40.0)
	b5.pressed.connect(func(): create_squad_requested.emit(5, _selected_post_for_new))
	create_row.add_child(b3)
	create_row.add_child(b5)
	sq_vb.add_child(create_row)

	_squad_list_box = VBoxContainer.new()
	_squad_list_box.add_theme_constant_override("separation", 8)
	sq_vb.add_child(_squad_list_box)
	sq_card.add_child(sq_vb)
	vb.add_child(sq_card)

	# Card C: Auto-Repair & Raid Test Controls (Emerald / Crimson Action Card)
	var rep_card := PanelContainer.new()
	rep_card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.11, 0.18, 0.15, 0.99), Color(0.40, 0.72, 0.52, 0.9), 16, 14))
	var rep_vb := VBoxContainer.new()
	rep_vb.add_theme_constant_override("separation", 10)
	var rep_info := Label.new()
	rep_info.text = GameCatalog.REPAIR_INFO
	rep_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rep_info.add_theme_font_size_override("font_size", 14)
	rep_info.add_theme_color_override("font_color", Color(0.86, 0.98, 0.88))
	rep_vb.add_child(rep_info)

	var raid_row := HBoxContainer.new()
	raid_row.add_theme_constant_override("separation", 10)
	var rep_all_b := Button.new()
	rep_all_b.text = "🔧 Sửa tất cả công trình hư"
	rep_all_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(rep_all_b, Color(0.18, 0.34, 0.28), Color(0.48, 0.84, 0.68), 15, 40.0)
	rep_all_b.pressed.connect(func(): repair_all_requested.emit())
	var test_raid_b := Button.new()
	test_raid_b.text = "🔥 Gọi Đợt Tập Kích Ngay"
	test_raid_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test_raid_b.tooltip_text = "Kích hoạt cảnh báo đợt tập kích phù hợp với sức mạnh quân đội hiện tại của bạn"
	UITheme.style_button(test_raid_b, Color(0.48, 0.18, 0.16), Color(0.95, 0.52, 0.42), 15, 40.0)
	test_raid_b.pressed.connect(func(): trigger_test_raid_requested.emit())
	var skip_warn_b := Button.new()
	skip_warn_b.text = "⏩ Vào trận ngay"
	UITheme.style_button(skip_warn_b, Color(0.40, 0.26, 0.14), Color(0.92, 0.70, 0.36), 15, 40.0)
	skip_warn_b.pressed.connect(func(): skip_raid_warning_requested.emit())
	raid_row.add_child(rep_all_b)
	raid_row.add_child(test_raid_b)
	raid_row.add_child(skip_warn_b)
	rep_vb.add_child(raid_row)
	rep_card.add_child(rep_vb)
	vb.add_child(rep_card)

	scroll.add_child(vb)
	outer_vb.add_child(scroll)
	_command_panel.add_child(outer_vb)
	add_child(_command_panel)


func _build_dispatch_dialog() -> void:
	_dispatch_panel = PanelContainer.new()
	_dispatch_panel.anchor_left = 0.5
	_dispatch_panel.anchor_right = 0.5
	_dispatch_panel.anchor_top = 0.5
	_dispatch_panel.anchor_bottom = 0.5
	_dispatch_panel.offset_left = -340
	_dispatch_panel.offset_right = 340
	_dispatch_panel.offset_top = -220
	_dispatch_panel.offset_bottom = 220
	_dispatch_panel.visible = false
	_dispatch_panel.add_theme_stylebox_override("panel", UITheme.make_modal_style(Color(0.11, 0.08, 0.11, 0.98), Color(0.95, 0.38, 0.32, 0.98), 24, 20))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)

	var top := HBoxContainer.new()
	_dispatch_title = Label.new()
	_dispatch_title.text = "⚠️ BÁO ĐỘNG QUÁI TẤN CÔNG"
	_dispatch_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dispatch_title.add_theme_font_size_override("font_size", 19)
	_dispatch_title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	top.add_child(_dispatch_title)
	var close_x := Button.new()
	close_x.text = "✖ Đóng"
	UITheme.style_button(close_x, Color(0.36, 0.16, 0.18), Color(0.82, 0.42, 0.42), 14, 34.0)
	close_x.pressed.connect(close_all_modals)
	top.add_child(close_x)
	vb.add_child(top)

	var info_card := PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.16, 0.13, 0.18, 0.98), Color(0.55, 0.36, 0.42, 0.9), 14, 12))
	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 6)
	_dispatch_info = Label.new()
	_dispatch_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dispatch_info.add_theme_font_size_override("font_size", 15)
	_dispatch_info.add_theme_color_override("font_color", Color(1.0, 0.95, 0.88))
	info_vb.add_child(_dispatch_info)

	var explain := Label.new()
	explain.text = "💡 Lính gần nhất sẽ được chọn ưu tiên (cân bằng Bộ binh + Cung thủ). Sau khi tiêu diệt hết quái tại điểm báo động, lính tự động quay về trạm gác / đội hình cũ."
	explain.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explain.add_theme_font_size_override("font_size", 14)
	explain.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0))
	info_vb.add_child(explain)
	info_card.add_child(info_vb)
	vb.add_child(info_card)

	var count_row := HBoxContainer.new()
	count_row.add_theme_constant_override("separation", 10)
	var bm := Button.new(); bm.text = " − "; UITheme.style_button(bm); bm.pressed.connect(func(): _set_send_count(_send_count - 1))
	_dispatch_count_label = Label.new()
	_dispatch_count_label.text = "Gửi đi: 4 lính"
	_dispatch_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dispatch_count_label.add_theme_font_size_override("font_size", 16)
	_dispatch_count_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.50))
	var bp := Button.new(); bp.text = " + "; UITheme.style_button(bp); bp.pressed.connect(func(): _set_send_count(_send_count + 1))
	var b25 := Button.new(); b25.text = "25%"; UITheme.style_button(b25); b25.pressed.connect(func(): _set_send_count(maxi(1, int(round(float(_total_free_alive) * 0.25)))))
	var b50 := Button.new(); b50.text = "50%"; UITheme.style_button(b50); b50.pressed.connect(func(): _set_send_count(maxi(1, int(round(float(_total_free_alive) * 0.50)))))
	var ball := Button.new(); ball.text = "Tất cả"; UITheme.style_button(ball, Color(0.42, 0.24, 0.14), Color(0.92, 0.65, 0.34)); ball.pressed.connect(func(): _set_send_count(maxi(1, _total_free_alive - _reserve_count)))
	count_row.add_child(bm); count_row.add_child(_dispatch_count_label); count_row.add_child(bp)
	count_row.add_child(b25); count_row.add_child(b50); count_row.add_child(ball)
	vb.add_child(count_row)

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 10)
	var rm := Button.new(); rm.text = " − "; UITheme.style_button(rm); rm.pressed.connect(func(): _set_reserve_count(_reserve_count - 1))
	_dispatch_reserve_label = Label.new()
	_dispatch_reserve_label.text = "Giữ lại bảo vệ thành tối thiểu: 3 lính"
	_dispatch_reserve_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dispatch_reserve_label.add_theme_font_size_override("font_size", 15)
	var rp := Button.new(); rp.text = " + "; UITheme.style_button(rp); rp.pressed.connect(func(): _set_reserve_count(_reserve_count + 1))
	res_row.add_child(rm); res_row.add_child(_dispatch_reserve_label); res_row.add_child(rp)
	vb.add_child(res_row)

	_dispatch_lt_check = CheckBox.new()
	_dispatch_lt_check.text = "Cho phép điều động cả Phó chỉ huy đang giữ trạm khác"
	_dispatch_lt_check.add_theme_font_size_override("font_size", 14)
	vb.add_child(_dispatch_lt_check)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 12)
	var send_b := Button.new()
	send_b.text = "⚔️ Gửi quân chi viện [Enter]"
	send_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(send_b, Color(0.54, 0.18, 0.16), Color(1.0, 0.62, 0.42), 16, 44.0)
	send_b.pressed.connect(_confirm_dispatch)
	var lead_b := Button.new()
	lead_b.text = "🧭 Nhắc vị trí cho Tướng"
	UITheme.style_button(lead_b, Color(0.20, 0.30, 0.46), Color(0.50, 0.72, 0.94), 15, 44.0)
	lead_b.pressed.connect(func():
		close_all_modals()
		lead_general_to_alert_requested.emit(_active_alert_pos)
	)
	act_row.add_child(send_b); act_row.add_child(lead_b)
	vb.add_child(act_row)

	_dispatch_panel.add_child(vb)
	add_child(_dispatch_panel)


func _build_rules_panel() -> void:
	_rules_panel = PanelContainer.new()
	_rules_panel.anchor_left = 0.5
	_rules_panel.anchor_right = 0.5
	_rules_panel.anchor_top = 0.5
	_rules_panel.anchor_bottom = 0.5
	_rules_panel.offset_left = -430
	_rules_panel.offset_right = 430
	_rules_panel.offset_top = -285
	_rules_panel.offset_bottom = 285
	_rules_panel.visible = false
	_rules_panel.add_theme_stylebox_override("panel", UITheme.make_modal_style())

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	var top := HBoxContainer.new()
	var t := Label.new()
	t.text = "📖 CẨM NANG LUẬT CHƠI & HƯỚNG DẪN CHIẾN THUẬT [Phím H]"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 19)
	t.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	top.add_child(t)
	var cb := Button.new()
	cb.text = "✖ Đóng [Esc]"
	UITheme.style_button(cb, Color(0.42, 0.16, 0.18), Color(0.88, 0.42, 0.42), 15, 36.0)
	cb.pressed.connect(close_all_modals)
	top.add_child(cb)
	vb.add_child(top)

	var body_card := PanelContainer.new()
	body_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.11, 0.15, 0.22, 0.99), Color(0.32, 0.44, 0.60, 0.9), 18, 16))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(775, 455)
	var lbl := Label.new()
	lbl.text = GameCatalog.RULES_GUIDE_TEXT
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(750, 0)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0))
	sc.add_child(lbl)
	body_card.add_child(sc)
	vb.add_child(body_card)

	_rules_panel.add_child(vb)
	add_child(_rules_panel)


func _set_send_count(v: int) -> void:
	_send_count = clampi(v, 1, 30)
	if _dispatch_count_label != null:
		_dispatch_count_label.text = "Gửi đi: %d lính" % _send_count


func _set_reserve_count(v: int) -> void:
	_reserve_count = clampi(v, 0, 25)
	if _dispatch_reserve_label != null:
		_dispatch_reserve_label.text = "Giữ lại bảo vệ thành tối thiểu: %d lính" % _reserve_count


func _confirm_dispatch() -> void:
	if _active_alert_id < 0:
		close_all_modals()
		return
	dispatch_support_requested.emit(_active_alert_id, _send_count, _reserve_count, _dispatch_lt_check.button_pressed)
	close_all_modals()


func toggle_command_panel() -> void:
	if _command_panel == null:
		return
	var next_vis := not _command_panel.visible
	close_all_modals()
	_command_panel.visible = next_vis
	_sync_backdrop()
	if next_vis:
		modal_opened.emit()


func toggle_rules_panel() -> void:
	if _rules_panel == null:
		return
	var next_vis := not _rules_panel.visible
	close_all_modals()
	_rules_panel.visible = next_vis
	_sync_backdrop()
	if next_vis:
		modal_opened.emit()


func toggle_dispatch_dialog() -> void:
	if _dispatch_panel == null:
		return
	if _dispatch_panel.visible:
		close_all_modals()
	elif _active_alert_id > 0:
		close_all_modals()
		_dispatch_panel.visible = true
		_sync_backdrop()
		modal_opened.emit()


func is_dispatch_open() -> bool:
	return _dispatch_panel != null and _dispatch_panel.visible


func confirm_if_dispatch_open() -> bool:
	if is_dispatch_open():
		_confirm_dispatch()
		return true
	return false


func show_alert_prompt(alert: Dictionary, total_alive_units: int, auto_popup: bool = false) -> void:
	if alert.is_empty():
		_active_alert_id = -1
		if _alert_banner != null:
			_alert_banner.visible = false
		if _edge_arrow_label != null:
			_edge_arrow_label.visible = false
		return
	_active_alert_id = int(alert.get("id", -1))
	_active_alert_pos = alert.get("pos", Vector3.ZERO)
	_total_free_alive = maxi(1, total_alive_units)
	var dir_str := GameCatalog.direction_name(int(alert.get("direction", 0)))
	var lvl_str := AlertSystem.level_label(int(alert.get("level", 0)))
	var ecnt := int(alert.get("enemy_count", 1))
	var summary := "⚠️ QUÁI TẤN CÔNG – %s, ~%d quái (%s)" % [dir_str, ecnt, lvl_str]

	if _alert_banner != null:
		_alert_banner.visible = true
		_alert_banner_label.text = summary
	if _dispatch_title != null:
		_dispatch_title.text = summary
		_dispatch_info.text = "Vị trí báo động: (%.0f, %.0f) • Cách Nhà chính %.0fm • Tổng quân còn sống: %d" % [
			_active_alert_pos.x, _active_alert_pos.z, _active_alert_pos.length(), total_alive_units
		]
	if auto_popup and int(alert.get("level", 0)) >= AlertSystem.Level.DANGER and _dispatch_panel != null:
		_set_send_count(clampi(int(ceil(float(ecnt) * 0.8)), 2, maxi(2, total_alive_units - _reserve_count)))
		close_all_modals()
		_dispatch_panel.visible = true
		_sync_backdrop()
		modal_opened.emit()


func update_edge_indicator(cam: Camera3D) -> void:
	if _edge_arrow_label == null:
		return
	if _active_alert_id < 0 or cam == null:
		_edge_arrow_label.visible = false
		return
	var vp_size := get_viewport_rect().size
	if vp_size.x <= 10.0 or vp_size.y <= 10.0:
		return
	var behind := cam.is_position_behind(_active_alert_pos)
	var sp := cam.unproject_position(_active_alert_pos)
	var margin := 48.0
	if not behind and sp.x >= margin and sp.x <= vp_size.x - margin and sp.y >= margin and sp.y <= vp_size.y - margin:
		_edge_arrow_label.visible = false
		return
	var center := vp_size * 0.5
	var dir2 := (sp - center) if not behind else (center - sp)
	if dir2.length_squared() < 0.001:
		dir2 = Vector2(0, -1)
	dir2 = dir2.normalized()
	var edge_pos := center + dir2 * Vector2(vp_size.x * 0.42, vp_size.y * 0.40)
	_edge_arrow_label.position = Vector2(clampf(edge_pos.x, 24.0, vp_size.x - 160.0), clampf(edge_pos.y, 24.0, vp_size.y - 40.0))
	_edge_arrow_label.text = "🚨⚠️ %s" % GameCatalog.direction_name(AlertSystem.direction_from_pos(_active_alert_pos))
	_edge_arrow_label.visible = true


func show_sos_prompt(alert: Dictionary, commander_lvl: int, enemy_pow: float, garrison_pow: float, dist_m: float, hall_hp: int, hall_max_hp: int) -> void:
	if _sos_banner == null:
		return
	var dir_s := GameCatalog.direction_name(int(alert.get("direction", 0)))
	var ecnt := int(alert.get("enemy_count", 1))
	var eta := int(ceil(dist_m / 6.0))
	_sos_label.text = "📯 CẦU VIỆN KHẨN CẤP TỪ ĐỒN TRƯỞNG (Cấp %d)!\n\"Thưa Chỉ huy! %s có ~%d quái (Sức địch %.0f vs Đồn trú %.0f) — Vượt quá sức cầm cự!\"\n📍 Bạn cách thành %.0fm (~%ds chạy bộ)  |  ❤️ Nhà chính: %d/%d" % [
		commander_lvl, dir_s, ecnt, enemy_pow, garrison_pow, dist_m, eta, hall_hp, hall_max_hp
	]
	_sos_banner.visible = true


func hide_sos_prompt() -> void:
	if _sos_banner != null:
		_sos_banner.visible = false


func refresh_tactical_state(
	raid: RaidDirector,
	raider_count: int,
	repair_sys: RepairSystem,
	builder_count: int,
	max_builders: int,
	buildings: Dictionary,
	cmd: CommandCenter,
	army: Army,
	hall_level: int,
	garrison_cmd: GarrisonCommander = null,
	stockpile: Stockpile = null,
	shelter_sys: CivilianShelterSystem = null
) -> void:
	var raid_line := "🛡️ Thành trì bình yên (Đợt kế: #%d)" % raid.next_wave
	if raid.state == RaidDirector.State.WARNING:
		var dnames: Array[String] = []
		for d in raid.planned_directions:
			dnames.append(GameCatalog.direction_name(int(d)))
		var prefix := "🚨 ĐẠI TẬP KÍCH" if raid.current_is_major else "⏳ SẮP TẬP KÍCH"
		raid_line = "%s ĐỢT #%d: %.0fs (%s)" % [prefix, raid.next_wave, raid.countdown, ", ".join(dnames)]
	elif raid.state == RaidDirector.State.ACTIVE:
		var aprefix := "🚨 ĐẠI TẬP KÍCH" if raid.current_is_major else "🔥 ĐANG TẬP KÍCH"
		raid_line = "%s ĐỢT #%d: Còn %d quái!" % [aprefix, raid.next_wave, raider_count]
	elif raid.state == RaidDirector.State.COOLDOWN:
		raid_line = "🛡️ Đã đẩy lùi quái (Đợt #%d sau %.0fs)" % [raid.next_wave, raid.cooldown_left]

	var rep_est := repair_sys.estimate_summary(buildings, builder_count, stockpile)
	var dmg_cnt := int(rep_est["damaged_count"])
	var eta := float(rep_est["eta_sec"])
	var miss_res := str(rep_est.get("missing_res", ""))
	var blk_btype := str(rep_est.get("blocked_btype", ""))
	var rep_mode := "BẬT" if repair_sys.auto_repair else "TẮT"
	var hut_lvl := repair_sys.highest_active_builder_hut_level(buildings)
	var hut_txt := (" (+%d%% tốc)" % int(round((repair_sys.builder_hut_speed_multiplier(buildings) - 1.0) * 100.0))) if hut_lvl > 0 else ""
	var rep_line := "🔧 Tự sửa [G]: %s • Thợ xây: %d/%d%s" % [rep_mode, builder_count, max_builders, hut_txt]
	if dmg_cnt > 0:
		var eta_txt := ""
		if builder_count <= 0:
			eta_txt = " (Chưa có Thợ xây!)"
		elif eta > 0.0:
			eta_txt = " (~%.0fs)" % eta
		rep_line += "\n🏚️ Cần sửa: %d công trình%s" % [dmg_cnt, eta_txt]
		if miss_res != "":
			rep_line += "\n⚠️ Tạm dừng sửa %s: Thiếu %s!" % [GameCatalog.building_name(blk_btype), GameCatalog.resource_name(miss_res)]

	if shelter_sys != null:
		var s_st := shelter_sys.summary_stats()
		var tot_civ := int(s_st["total_alive"])
		var sh_occ := int(s_st["sheltered"])
		var sh_cap := int(s_st["capacity"])
		var sh_exp := int(s_st["exposed"])
		var sh_wnd := int(s_st["wounded"])
		if bool(s_st["evacuation_active"]):
			var exp_warn := (" • ⚠️ %d ngoài hầm!" % sh_exp) if sh_exp > 0 else " • An toàn"
			rep_line += "\n🏠 Trú ẩn [V]: %d/%d chỗ (Tổng %d thợ%s)" % [sh_occ, sh_cap, tot_civ, exp_warn]
		else:
			var wnd_txt := (" • 🩸 %d dưỡng thương" % sh_wnd) if sh_wnd > 0 else ""
			rep_line += "\n🏠 Sức chứa Hầm: %d/%d thợ%s" % [sh_cap, tot_civ, wnd_txt]

	if _status_label != null:
		_status_label.text = raid_line + "\n" + rep_line

	var u_by_id: Dictionary = {}
	var free_cnt := 0
	var gar_cnt := 0
	for u in army.get_units():
		u_by_id[u.id] = u
		if not u.is_down():
			if cmd.is_free_follower(u.id):
				free_cnt += 1
			elif cmd.is_garrison(u.id):
				gar_cnt += 1

	var gc_txt := "Chưa có Đồn Trưởng"
	if garrison_cmd != null and garrison_cmd.is_appointed():
		gc_txt = "Đồn Trưởng C%d (%s)" % [garrison_cmd.level, "NGÃ GỤC" if garrison_cmd.state == GarrisonCommander.State.DOWN else "Túc trực"]
	var quick_lines: Array[String] = [
		"🏰 Đồn trú: %d lính (%s)" % [gar_cnt, gc_txt],
		"🧭 Viễn chinh theo Tướng: %d lính" % free_cnt,
	]

	for utype in [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY]:
		var g_c := cmd.garrison_count_by_type(utype, army)
		var e_c := cmd.expedition_count_by_type(utype, army)
		_exp_counts[utype] = e_c
		if _exp_labels.has(utype):
			var uname := "⚔️ Bộ binh" if utype == CombatRules.UnitType.INFANTRY else ("🏹 Cung thủ" if utype == CombatRules.UnitType.ARCHER else "🐴 Kỵ binh")
			(_exp_labels[utype] as Label).text = "%s: Đồn trú %d  |  Theo Tướng: %d" % [uname, g_c, e_c]

	if garrison_cmd != null and _commander_status_label != null and _commander_btn != null:
		if not garrison_cmd.is_appointed():
			var c1 := garrison_cmd.level_cfg(1)
			var cc1: Dictionary = c1.get("cost", {})
			_commander_status_label.text = "Chưa bổ nhiệm (Quân Đồn Trú đứng gác thụ động).\nCấp 1: Trễ 10s • Điều tối đa 50%% quân • 1 hướng."
			_commander_btn.text = "🛡️ Bổ nhiệm Cấp 1 (%dV, %d Ván, %d ĐáK)" % [int(cc1.get("gold", 300)), int(cc1.get("plank", 30)), int(cc1.get("stone_block", 20))]
			_commander_btn.disabled = false
		else:
			var st_s := "NGÃ GỤC (Chờ hết trận)" if garrison_cmd.state == GarrisonCommander.State.DOWN else ("ĐANG ĐÁNH GIÁ" if garrison_cmd.state == GarrisonCommander.State.ASSESSING else "TÚC TRỰC")
			var nxt := garrison_cmd.next_upgrade_info()
			if nxt.is_empty():
				_commander_status_label.text = "⭐ Cấp %d (%s) • ❤️ %d/%d\nTrễ %.1fs • Điều %.0f%% quân • %d hướng • ĐÃ TỐI ĐA" % [
					garrison_cmd.level, st_s, garrison_cmd.hp, garrison_cmd.max_hp,
					garrison_cmd.reaction_delay(), garrison_cmd.max_commit_ratio() * 100.0, garrison_cmd.max_fronts()
				]
				_commander_btn.text = "✅ Đã đạt Cấp tối đa (C3)"
				_commander_btn.disabled = true
			else:
				var nc: Dictionary = nxt.get("cost", {})
				_commander_status_label.text = "⭐ Cấp %d (%s) • ❤️ %d/%d | Trễ %.1fs • %.0f%% quân • %d hướng\n➡️ Cấp %d: Trễ %.1fs • %.0f%% quân • %d hướng • Hào quang Thủ Thành" % [
					garrison_cmd.level, st_s, garrison_cmd.hp, garrison_cmd.max_hp,
					garrison_cmd.reaction_delay(), garrison_cmd.max_commit_ratio() * 100.0, garrison_cmd.max_fronts(),
					garrison_cmd.level + 1, float(nxt.get("reaction_delay_sec", 5.5)), float(nxt.get("max_commit_ratio", 0.8)) * 100.0, int(nxt.get("max_fronts", 2))
				]
				_commander_btn.text = "⬆️ Nâng Cấp %d (%dV, %d Ván, %d ĐáK, %d Thỏi)" % [
					garrison_cmd.level + 1, int(nc.get("gold", 600)), int(nc.get("plank", 60)), int(nc.get("stone_block", 50)), int(nc.get("iron_ingot", 30))
				]
				_commander_btn.disabled = false
	for sid in cmd.squads.keys():
		var sq: Squad = cmd.squads[sid]
		var alive := 0
		for uid in sq.member_ids:
			var u: UnitState = u_by_id.get(uid)
			if u != null and not u.is_down():
				alive += 1
		var star := " ⭐" if sq.leader_id > 0 else ""
		var p_txt := ("Trạm #%d" % sq.post_id) if sq.post_id > 0 else "Chưa gán trạm"
		quick_lines.append("• %s%s: %d/%d (%s)" % [sq.name, star, alive, sq.size(), p_txt])
	if _squad_quick_label != null:
		_squad_quick_label.text = "\n".join(quick_lines)

	if _lt_status_label != null:
		_lt_status_label.text = "Phó chỉ huy: %d / %d (Nhà chính Cấp %d) • Quân tự do: %d" % [
			cmd.lieutenants.size(), cmd.max_lieutenants(hall_level), hall_level, free_cnt
		]

	if _post_select_btn != null:
		var p_ids := cmd.posts.keys()
		if p_ids.is_empty():
			_selected_post_for_new = -1
			_post_select_btn.text = "Chưa có Trạm gác (Hãy đặt Trạm gác)"
		else:
			if not (_selected_post_for_new in p_ids):
				_selected_post_for_new = int(p_ids[0])
			var ppos: Vector3 = cmd.posts[_selected_post_for_new]["pos"]
			_post_select_btn.text = "Gán vào: Trạm #%d (%.0f, %.0f) [Đổi]" % [_selected_post_for_new, ppos.x, ppos.z]
			if not _post_select_btn.pressed.is_connected(_cycle_selected_post):
				_post_select_btn.pressed.connect(_cycle_selected_post.bind(cmd))

	if _squad_list_box != null and _command_panel != null and _command_panel.visible:
		_rebuild_squad_rows(cmd, u_by_id)


func _cycle_selected_post(cmd: CommandCenter) -> void:
	var p_ids := cmd.posts.keys()
	if p_ids.is_empty():
		_selected_post_for_new = -1
		return
	var cur_i := p_ids.find(_selected_post_for_new)
	_selected_post_for_new = int(p_ids[(cur_i + 1) % p_ids.size()])


func _rebuild_squad_rows(cmd: CommandCenter, u_by_id: Dictionary) -> void:
	for ch in _squad_list_box.get_children():
		ch.queue_free()
	for sid in cmd.squads.keys():
		var sq: Squad = cmd.squads[sid]
		var alive := 0
		for uid in sq.member_ids:
			var u: UnitState = u_by_id.get(uid)
			if u != null and not u.is_down():
				alive += 1
		var row_card := PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.08, 0.13, 0.20, 0.98), Color(0.28, 0.44, 0.62, 0.85), 12, 8))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var lbl := Label.new()
		var star := "⭐ Có Phó chỉ huy" if sq.leader_id > 0 else "Chưa có Phó"
		var ptxt := ("Trạm #%d" % sq.post_id) if sq.post_id > 0 else "Chưa gán trạm"
		lbl.text = "🛡️ %s (%d/%d sống)  •  %s  •  %s" % [sq.name, alive, sq.size(), ptxt, star]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 14)
		row.add_child(lbl)

		if _selected_post_for_new > 0 and sq.post_id != _selected_post_for_new:
			var btn_post := Button.new()
			btn_post.text = "Chuyển Trạm #%d" % _selected_post_for_new
			UITheme.style_button(btn_post, Color(0.18, 0.30, 0.46), Color(0.45, 0.70, 0.92), 14, 34.0)
			var target_pid := _selected_post_for_new
			var target_sid := sq.id
			btn_post.pressed.connect(func(): assign_squad_post_requested.emit(target_sid, target_pid))
			row.add_child(btn_post)

		if sq.leader_id <= 0:
			var btn_lt := Button.new()
			btn_lt.text = "⭐ Bầu Phó"
			UITheme.style_button(btn_lt, Color(0.40, 0.30, 0.12), Color(0.92, 0.75, 0.32), 14, 34.0)
			var target_sid := sq.id
			btn_lt.pressed.connect(func(): appoint_lieutenant_requested.emit(target_sid))
			row.add_child(btn_lt)

		var btn_dis := Button.new()
		btn_dis.text = "Giải tán"
		UITheme.style_button(btn_dis, Color(0.40, 0.16, 0.18), Color(0.86, 0.42, 0.42), 14, 34.0)
		var target_sid2 := sq.id
		btn_dis.pressed.connect(func(): disband_squad_requested.emit(target_sid2))
		row.add_child(btn_dis)
		row_card.add_child(row)
		_squad_list_box.add_child(row_card)


func update_minimap(
	gen_pos: Vector3,
	posts: Array,
	squad_units: Array,
	raiders: Array,
	alerts: Array
) -> void:
	if _minimap == null:
		return
	_minimap.general_pos = gen_pos
	_minimap.post_points = posts
	_minimap.squad_points = squad_units
	_minimap.raider_points = raiders
	_minimap.alert_points = alerts
	_minimap.queue_redraw()
