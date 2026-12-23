class_name UITheme
extends RefCounted


static func make_modal_style(
	bg: Color = Color(0.08, 0.11, 0.16, 0.98),
	border: Color = Color(0.82, 0.67, 0.32, 0.96),
	pad_h: int = 22,
	pad_v: int = 18
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.6)
	sb.shadow_size = 16
	return sb


static func make_card_style(
	bg: Color = Color(0.13, 0.17, 0.24, 0.98),
	border: Color = Color(0.28, 0.38, 0.52, 0.9),
	pad_h: int = 14,
	pad_v: int = 12
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_hud_style(
	bg: Color = Color(0.07, 0.10, 0.15, 0.94),
	border: Color = Color(0.45, 0.55, 0.68, 0.85)
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 8
	return sb


static func style_button(
	btn: Button,
	accent: Color = Color(0.19, 0.29, 0.44, 1.0),
	border: Color = Color(0.45, 0.60, 0.80, 0.95),
	font_sz: int = 15,
	min_h: float = 38.0
) -> void:
	btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, min_h)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.75))

	var normal := StyleBoxFlat.new()
	normal.bg_color = accent
	normal.border_color = border
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(7)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 7
	normal.content_margin_bottom = 7

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = accent.lightened(0.16)
	hover.border_color = Color(0.92, 0.78, 0.38, 1.0)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = accent.darkened(0.18)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)


static func style_tabs(tabs: TabContainer) -> void:
	tabs.add_theme_font_size_override("font_size", 16)
	tabs.add_theme_color_override("font_selected_color", Color(1.0, 0.90, 0.42))
	tabs.add_theme_color_override("font_unselected_color", Color(0.78, 0.84, 0.92))
	tabs.add_theme_color_override("font_hovered_color", Color(1.0, 0.96, 0.75))

	var panel_sb := make_card_style(Color(0.09, 0.13, 0.19, 0.98), Color(0.35, 0.45, 0.60, 0.9), 14, 14)
	tabs.add_theme_stylebox_override("panel", panel_sb)

	var sel_sb := StyleBoxFlat.new()
	sel_sb.bg_color = Color(0.20, 0.30, 0.46, 1.0)
	sel_sb.border_color = Color(0.88, 0.72, 0.32, 1.0)
	sel_sb.border_width_top = 3
	sel_sb.border_width_left = 1
	sel_sb.border_width_right = 1
	sel_sb.corner_radius_top_left = 8
	sel_sb.corner_radius_top_right = 8
	sel_sb.content_margin_left = 18
	sel_sb.content_margin_right = 18
	sel_sb.content_margin_top = 10
	sel_sb.content_margin_bottom = 10
	tabs.add_theme_stylebox_override("tab_selected", sel_sb)

	var unsel_sb := sel_sb.duplicate() as StyleBoxFlat
	unsel_sb.bg_color = Color(0.11, 0.15, 0.22, 0.95)
	unsel_sb.border_color = Color(0.26, 0.34, 0.46, 0.85)
	unsel_sb.border_width_top = 1
	tabs.add_theme_stylebox_override("tab_unselected", unsel_sb)

	var hov_sb := sel_sb.duplicate() as StyleBoxFlat
	hov_sb.bg_color = Color(0.16, 0.23, 0.34, 1.0)
	tabs.add_theme_stylebox_override("tab_hovered", hov_sb)
