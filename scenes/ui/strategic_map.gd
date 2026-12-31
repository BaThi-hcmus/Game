class_name StrategicMap
extends Control

signal assign_post_requested(squad_id: int, post_id: int)
signal deploy_reserve_post_requested(post_id: int)
signal detach_squad_to_requested(squad_id: int, target_pos: Vector3)
signal reattach_all_squads_requested
signal recall_all_to_camp_requested
signal restore_previous_deployments_requested
signal closed

const RESERVE_CARD_ID := -99
const WORLD_X_MIN := float(TerrainGen.CACHE_X_MIN)
const WORLD_X_MAX := float(TerrainGen.CACHE_X_MAX)
const WORLD_Z_MIN := float(TerrainGen.CACHE_Z_MIN)
const WORLD_Z_MAX := float(TerrainGen.CACHE_Z_MAX)


class MapCanvas extends Control:
	var owner_map: StrategicMap
	var map_texture: ImageTexture
	var zoom: float = 1.0
	var pan_world: Vector2 = Vector2(0.0, -32.0)

	var _panning: bool = false
	var _pan_last_mouse: Vector2 = Vector2.ZERO
	var _hover_screen_pos: Vector2 = Vector2(-9999, -9999)
	var _hover_text: String = ""

	func base_scale() -> float:
		var world_w := WORLD_X_MAX - WORLD_X_MIN
		var world_h := WORLD_Z_MAX - WORLD_Z_MIN
		return minf(maxf(1.0, size.x) / world_w, maxf(1.0, size.y) / world_h) * 0.96

	func world_to_screen(p: Vector3) -> Vector2:
		var sc := base_scale() * zoom
		return size * 0.5 + Vector2(p.x - pan_world.x, p.z - pan_world.y) * sc

	func screen_to_world(sp: Vector2) -> Vector3:
		var sc := maxf(0.0001, base_scale() * zoom)
		var d := (sp - size * 0.5) / sc
		return Vector3(
			clampf(pan_world.x + d.x, WORLD_X_MIN + 2.0, WORLD_X_MAX - 2.0),
			0.0,
			clampf(pan_world.y + d.y, WORLD_Z_MIN + 2.0, WORLD_Z_MAX - 2.0)
		)

	func reset_view() -> void:
		zoom = 1.0
		pan_world = Vector2(0.0, -32.0)
		queue_redraw()

	func update_hover_at(screen_pos: Vector2) -> String:
		_hover_screen_pos = screen_pos
		_hover_text = _find_hover_label(screen_pos)
		queue_redraw()
		return _hover_text

	func _find_hover_label(sp: Vector2) -> String:
		if owner_map == null:
			return ""
		var hit_r := 14.0
		var best_d := hit_r
		var best_lbl := ""

		# 1. General
		var gp_s := world_to_screen(owner_map._draw_general_pos)
		if gp_s.distance_to(sp) < best_d:
			best_d = gp_s.distance_to(sp)
			best_lbl = "👑 Tướng (Vị trí hiện tại)"

		# 2. Guard Posts
		for p_info in owner_map._draw_posts:
			var ps := world_to_screen(p_info["pos"])
			var d := ps.distance_to(sp)
			if d < best_d:
				best_d = d
				best_lbl = "🚩 Trạm gác #%d (Click để cử Đội ra canh)" % int(p_info["id"])

		# 3. Town Hall / Watchtowers / Gates
		for b_info in owner_map._draw_buildings:
			var bt := str(b_info["type"])
			if bt != "town_hall" and bt != "watchtower" and not bt.begins_with("gate_"):
				continue
			var bs := world_to_screen(b_info["pos"])
			var d := bs.distance_to(sp)
			if d < best_d:
				best_d = d
				if bt == "town_hall":
					best_lbl = "🏰 Nhà chính (Thành trì)"
				elif bt == "watchtower":
					best_lbl = "🗼 Tháp canh"
				else:
					best_lbl = "🚪 Cổng thành"

		# 4. Swamp landmarks & Crocodiles
		if owner_map._swamp_blacksmith_pos != Vector3.ZERO:
			var bsp := world_to_screen(owner_map._swamp_blacksmith_pos)
			if bsp.distance_to(sp) < best_d:
				best_d = bsp.distance_to(sp)
				best_lbl = "⚒️ Thợ rèn (Cần hộ tống về Bến thuyền)"

		for t in owner_map._swamp_targets:
			var tp: Vector3 = t.get("pos", Vector3.ZERO)
			var tsp := world_to_screen(tp)
			var d := tsp.distance_to(sp)
			if d < best_d:
				best_d = d
				var kind := str(t.get("kind", ""))
				if kind == "dam":
					best_lbl = "🪵 Đập gỗ mục (Phá để rút cạn bùn sau 10s)"
				elif kind == "carcass":
					best_lbl = "🦴 Đống xác thú (Đứng cạnh 3s để dụ cá sấu)"
				elif kind == "boss":
					best_lbl = "🐊 Cá sấu chúa (800 HP)"
				elif kind == "croc":
					best_lbl = "🐊 Cá sấu đầm lầy"

		var village_center := Vector3(180.0, 0.0, -84.0)
		var village_s := world_to_screen(village_center)
		if village_s.distance_to(sp) < best_d:
			best_d = village_s.distance_to(sp)
			best_lbl = "🏘️ Ngôi làng ven đầm"

		var elder_s := world_to_screen(village_center + Vector3(-4.4, 0.0, 17.8))
		if elder_s.distance_to(sp) < best_d:
			best_d = elder_s.distance_to(sp)
			best_lbl = "👴 Lão làng (Cổng làng)"

		var dock_s := world_to_screen(SwampTerrain.WORLD_DOCK_POS)
		if dock_s.distance_to(sp) < best_d:
			best_d = dock_s.distance_to(sp)
			best_lbl = "⚓ Bến thuyền Đầm Lầy (Điểm an toàn đưa Thợ rèn về)"

		var bridge_s := world_to_screen(SwampTerrain.WORLD_BRIDGE_POS)
		if bridge_s.distance_to(sp) < best_d:
			best_d = bridge_s.distance_to(sp)
			best_lbl = "🌉 Cầu vào Đầm Lầy"

		var citadel_s := world_to_screen(Vector3(CitadelTerrain.CENTER.x, 0.0, CitadelTerrain.CENTER.y))
		if citadel_s.distance_to(sp) < best_d:
			best_d = citadel_s.distance_to(sp)
			best_lbl = "🏰 Hắc Thành Địch (Cao nguyên 19m — Phá Nhà Chính để chiếm chiến lợi phẩm)"

		# 5. Monster Camps & Boss Lair
		for idx_c in range(owner_map._draw_camps.size()):
			var c_info: Dictionary = owner_map._draw_camps[idx_c]
			var cs := world_to_screen(c_info["pos"])
			var d := cs.distance_to(sp)
			if d < best_d:
				best_d = d
				best_lbl = str(c_info.get("label", "💀 Hang ổ Quái vật"))

		if best_lbl != "":
			return best_lbl

		# 6. Zone fallback at cursor world position
		var wp := screen_to_world(sp)
		var wz := SwampTerrain.get_world_zone(wp, owner_map._swamp_dam_broken)
		if wz == SwampTerrain.Zone.ROCKS:
			return "🪨 Bãi đá (Đất khô, trống trải)"
		if SwampTerrain.is_world_in_swamp(wp):
			if wz == SwampTerrain.Zone.MUD or wz == SwampTerrain.Zone.BAMBOO:
				return "🟤 Đầm bùn (Làm chậm quân ta, tăng tốc cá sấu)"
			return "🌫️ Vùng Đầm Lầy Cá Sấu"
		if CityZone.contains(wp):
			return "🛡️ Nội thành"
		if Vector2((wp.x - CitadelTerrain.CENTER.x) / CitadelTerrain.RX, (wp.z - CitadelTerrain.CENTER.y) / CitadelTerrain.RZ).length() <= 1.05:
			return "🏰 Hắc Thành Địch (Cao nguyên 19m — Phá Nhà Chính để chiếm chiến lợi phẩm)"
		return ""

	func _gui_input(event: InputEvent) -> void:
		if owner_map == null:
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				_zoom_at(mb.position, 1.18)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				_zoom_at(mb.position, 1.0 / 1.18)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
				_panning = mb.pressed
				_pan_last_mouse = mb.position
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				if owner_map.selected_squad_id == 0:
					owner_map._set_status("Hãy chọn 1 Đội (hoặc Quân Dự Bị) bên trái rồi Click vào Trạm gác để điều quân!")
					return
				var click_w := screen_to_world(mb.position)
				owner_map._try_select_post_at(click_w)
				queue_redraw()
				accept_event()
		elif event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			if _panning:
				var sc := maxf(0.0001, base_scale() * zoom)
				var delta_m := (mm.position - _pan_last_mouse) / sc
				pan_world.x = clampf(pan_world.x - delta_m.x, WORLD_X_MIN + 40.0, WORLD_X_MAX - 40.0)
				pan_world.y = clampf(pan_world.y - delta_m.y, WORLD_Z_MIN + 40.0, WORLD_Z_MAX - 40.0)
				_pan_last_mouse = mm.position
			update_hover_at(mm.position)

	func _zoom_at(mouse_pos: Vector2, factor: float) -> void:
		var before_w := screen_to_world(mouse_pos)
		zoom = clampf(zoom * factor, 1.0, 3.4)
		var after_w := screen_to_world(mouse_pos)
		pan_world.x += (before_w.x - after_w.x)
		pan_world.y += (before_w.y - after_w.y)
		pan_world.x = clampf(pan_world.x, WORLD_X_MIN + 30.0, WORLD_X_MAX - 30.0)
		pan_world.y = clampf(pan_world.y, WORLD_Z_MIN + 30.0, WORLD_Z_MAX - 30.0)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.12, 1.0), true)
		if map_texture != null:
			var tl := world_to_screen(Vector3(WORLD_X_MIN, 0, WORLD_Z_MIN))
			var br := world_to_screen(Vector3(WORLD_X_MAX + 1.0, 0, WORLD_Z_MAX + 1.0))
			draw_texture_rect(map_texture, Rect2(tl, br - tl), false)
		if owner_map == null:
			return
		var sc := base_scale() * zoom

		# 1. Swamp Region overlay on real world map (Far East across the river)
		var sw_center := world_to_screen(SwampTerrain.WORLD_CENTER)
		var sw_rad := 48.0 * sc
		var mud_col := Color(0.42, 0.36, 0.24, 0.35) if owner_map._swamp_dam_broken else Color(0.24, 0.19, 0.13, 0.45)
		draw_circle(sw_center, sw_rad, mud_col)
		draw_arc(sw_center, sw_rad, 0.0, TAU, 36, Color(0.36, 0.56, 0.36, 0.65), 1.5)
		var bam_tl := world_to_screen(Vector3(105, 0, 25))
		var bam_br := world_to_screen(Vector3(148, 0, 125))
		draw_rect(Rect2(bam_tl, bam_br - bam_tl).abs(), Color(0.18, 0.38, 0.16, 0.34), true)
		var rock_tl := world_to_screen(Vector3(215, 0, 30))
		var rock_br := world_to_screen(Vector3(258, 0, 115))
		draw_rect(Rect2(rock_tl, rock_br - rock_tl).abs(), Color(0.45, 0.45, 0.42, 0.34), true)

		draw_circle(world_to_screen(SwampTerrain.WORLD_BRIDGE_POS), 5.5, Color(0.75, 0.55, 0.25))
		draw_circle(world_to_screen(SwampTerrain.WORLD_DOCK_POS), 6.0, Color(0.32, 0.68, 0.52))
		draw_circle(world_to_screen(Vector3(180.0, 0.0, -84.0)), 6.5, Color(0.82, 0.68, 0.42))
		draw_circle(world_to_screen(Vector3(175.6, 0.0, -66.2)), 4.5, Color(0.95, 0.85, 0.55))
		var dam_sp := world_to_screen(SwampTerrain.world_dam_pos())
		draw_rect(Rect2(dam_sp - Vector2(5, 3), Vector2(10, 6)), Color(0.40, 0.40, 0.40) if owner_map._swamp_dam_broken else Color(0.72, 0.42, 0.18), true)
		if not owner_map._swamp_carcass_used:
			var carp_sp := world_to_screen(SwampTerrain.WORLD_CARCASS_POS)
			draw_circle(carp_sp, 5.0, Color(0.65, 0.32, 0.68))
			draw_arc(carp_sp, 7.0, 0.0, TAU, 14, Color(0.85, 0.55, 0.88, 0.7), 1.4)
		draw_circle(sw_center, 5.5, Color(0.50, 0.44, 0.30))

		if owner_map._swamp_blacksmith_pos != Vector3.ZERO:
			var bsp := world_to_screen(owner_map._swamp_blacksmith_pos)
			draw_circle(bsp, 5.5, Color(0.95, 0.68, 0.22))
			draw_arc(bsp, 8.0, 0.0, TAU, 16, Color(1.0, 0.85, 0.35), 1.6)
		for t in owner_map._swamp_targets:
			var kind := str(t.get("kind", ""))
			if kind != "croc" and kind != "boss":
				continue
			var tp: Vector3 = t.get("pos", Vector3.ZERO)
			var tsp := world_to_screen(tp)
			var rad := 6.5 if kind == "boss" else 4.2
			var col_c := Color(0.95, 0.18, 0.18) if kind == "boss" else Color(0.90, 0.34, 0.22)
			draw_circle(tsp, rad, col_c)
			if kind == "boss":
				draw_arc(tsp, 9.5, 0.0, TAU, 18, Color(1.0, 0.78, 0.25), 1.8)

		# 2. Buildings (Walls, Gates, Town Hall, Watchtowers)
		for b_info in owner_map._draw_buildings:
			var bp: Vector3 = b_info["pos"]
			var bt: String = b_info["type"]
			var sp := world_to_screen(bp)
			if bt == "town_hall":
				draw_rect(Rect2(sp - Vector2(6, 6), Vector2(12, 12)), Color(0.98, 0.84, 0.25), true)
				draw_rect(Rect2(sp - Vector2(6, 6), Vector2(12, 12)), Color(0.2, 0.12, 0.04), false, 1.5)
			elif bt.begins_with("gate_"):
				draw_rect(Rect2(sp - Vector2(4, 4), Vector2(8, 8)), Color(0.95, 0.65, 0.22), true)
			elif bt.begins_with("wall_"):
				var sz := clampf(2.0 * sc, 2.5, 8.0)
				draw_rect(Rect2(sp - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), Color(0.75, 0.78, 0.82), true)
			elif bt == "watchtower":
				draw_circle(sp, clampf(2.4 * sc, 3.0, 7.0), Color(0.50, 0.78, 0.96))

		# 3. Guard Posts + Detection Radius
		for p_info in owner_map._draw_posts:
			var pp: Vector3 = p_info["pos"]
			var det_r: float = float(p_info.get("detect_r", 22.0))
			var sp := world_to_screen(pp)
			draw_arc(sp, det_r * sc, 0.0, TAU, 32, Color(0.28, 0.88, 1.0, 0.30), 1.4)
			draw_rect(Rect2(sp - Vector2(5, 5), Vector2(10, 10)), Color(0.20, 0.88, 1.0), true)
			draw_rect(Rect2(sp - Vector2(5, 5), Vector2(10, 10)), Color(0.05, 0.18, 0.28), false, 1.5)

		# 4. Wild Monster Camps & Enemy Citadel
		var cit_sp := world_to_screen(Vector3(CitadelTerrain.CENTER.x, 0.0, CitadelTerrain.CENTER.y))
		draw_circle(cit_sp, 46.0 * sc, Color(0.55, 0.10, 0.12, 0.22))
		draw_arc(cit_sp, 46.0 * sc, 0.0, TAU, 28, Color(0.95, 0.26, 0.24, 0.88), 2.0)
		draw_rect(Rect2(cit_sp - Vector2(6, 6), Vector2(12, 12)), Color(0.88, 0.18, 0.18), true)
		draw_rect(Rect2(cit_sp - Vector2(6, 6), Vector2(12, 12)), Color(1.0, 0.82, 0.35), false, 1.5)
		for c_info in owner_map._draw_camps:
			var cp: Vector3 = c_info["pos"]
			var sp := world_to_screen(cp)
			draw_circle(sp, 11.0 * sc, Color(0.65, 0.14, 0.16, 0.24))
			draw_arc(sp, 11.0 * sc, 0.0, TAU, 20, Color(0.90, 0.28, 0.28, 0.75), 1.4)
			draw_circle(sp, 4.2, Color(0.92, 0.25, 0.25))

		# 5. Squads & Soldiers (or Mass Battle squad badges)
		for sq_draw in owner_map._draw_squads:
			var is_sel := (int(sq_draw["id"]) == owner_map.selected_squad_id)
			var col := Color(1.0, 0.88, 0.25) if is_sel else Color(0.38, 0.82, 1.0)
			for mp_v in sq_draw["member_positions"]:
				draw_circle(world_to_screen(mp_v), 3.4 if is_sel else 2.6, col)
		var font_sq := ThemeDB.fallback_font
		for msq in owner_map._draw_mass_squads:
			var sp_m := world_to_screen(msq["pos"])
			var fac_m := int(msq["faction"])
			var c_m := Color(0.28, 0.78, 1.0) if fac_m == 0 else Color(0.95, 0.24, 0.22)
			draw_circle(sp_m, 7.5, c_m)
			draw_arc(sp_m, 8.0, 0.0, TAU, 14, Color.WHITE if int(msq["cmd_sid"]) == owner_map.selected_squad_id else Color(0.1, 0.12, 0.16), 1.5)
			draw_string(font_sq, sp_m + Vector2(-7.0, 4.0), str(int(msq["count"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

		# 6. General & Raiders & Alerts
		draw_circle(world_to_screen(owner_map._draw_general_pos), 5.5, Color(1.0, 1.0, 1.0))
		draw_arc(world_to_screen(owner_map._draw_general_pos), 6.5, 0.0, TAU, 16, Color(0.95, 0.82, 0.25), 1.8)
		for rp in owner_map._draw_raiders:
			draw_circle(world_to_screen(rp), 4.0, Color(1.0, 0.24, 0.22))
		for ap in owner_map._draw_alerts:
			draw_arc(world_to_screen(ap), 14.0, 0.0, TAU, 24, Color(1.0, 0.22, 0.22, 0.95), 2.5)

		# 7. Pending Guard Post Highlight
		if owner_map.has_pending_order():
			var sp_post := world_to_screen(owner_map._pending_start)
			draw_arc(sp_post, 15.0, 0.0, TAU, 24, Color(0.25, 1.0, 0.85), 3.0)

		# 8. Hover Tooltip Label right above hovered location
		if _hover_text != "" and _hover_screen_pos.x >= 0.0:
			var font := ThemeDB.fallback_font
			var fsz := 13
			var text_sz := font.get_string_size(_hover_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
			var pad := Vector2(10.0, 6.0)
			var box_sz := text_sz + pad * 2.0
			var box_pos := _hover_screen_pos + Vector2(14.0, -box_sz.y - 10.0)
			box_pos.x = clampf(box_pos.x, 6.0, maxf(6.0, size.x - box_sz.x - 6.0))
			box_pos.y = clampf(box_pos.y, 6.0, maxf(6.0, size.y - box_sz.y - 6.0))
			var rect := Rect2(box_pos, box_sz)
			draw_rect(rect, Color(0.05, 0.08, 0.12, 0.94), true)
			draw_rect(rect, Color(0.84, 0.72, 0.36, 0.95), false, 1.5)
			draw_string(font, box_pos + Vector2(pad.x, pad.y + text_sz.y - 3.0), _hover_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(1.0, 0.96, 0.82))


var selected_squad_id: int = 0
var _backdrop: ColorRect
var _panel: PanelContainer
var _title_lbl: Label
var _left_panel: PanelContainer
var _canvas: MapCanvas
var _squad_list_vb: VBoxContainer
var _status_lbl: Label
var _confirm_btn: Button
var _cancel_btn: Button
var _recall_btn: Button
var _restore_btn: Button

var _baked_dirty: bool = true
var _last_territory_count: int = -1

var _cmd_ref: CommandCenter
var _army_ref: Army
var _gc_ref: GarrisonCommander

var _draw_buildings: Array = []
var _draw_posts: Array = []
var _draw_camps: Array = []
var _draw_squads: Array = []
var _draw_mass_squads: Array[Dictionary] = []
var _draw_general_pos: Vector3 = Vector3.ZERO
var _draw_raiders: Array = []
var _draw_alerts: Array = []
var _swamp_targets: Array = []
var _swamp_blacksmith_pos: Vector3 = Vector3.ZERO
var _swamp_dam_broken: bool = false
var _swamp_carcass_used: bool = false

var _pending_mode: String = "" # "" or "post"
var _pending_post_id: int = -1
var _pending_start: Vector3 = Vector3.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.03, 0.06, 0.72)
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.04
	_panel.anchor_right = 0.96
	_panel.anchor_top = 0.04
	_panel.anchor_bottom = 0.96
	_panel.add_theme_stylebox_override("panel", UITheme.make_modal_style(Color(0.07, 0.10, 0.15, 0.99), Color(0.84, 0.70, 0.34, 0.96), 14, 12))

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	_title_lbl = Label.new()
	_title_lbl.text = "🗺️ BẢN ĐỒ CHIẾN LƯỢC [M]"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 17)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	var reset_cam := Button.new()
	reset_cam.text = "🔍 Toàn cảnh"
	UITheme.style_button(reset_cam, Color(0.18, 0.26, 0.38), Color(0.50, 0.72, 0.94), 14, 34.0)
	reset_cam.pressed.connect(func():
		if _canvas != null:
			_canvas.reset_view()
	)
	var close_b := Button.new()
	close_b.text = "✖ Đóng [Esc]"
	UITheme.style_button(close_b, Color(0.42, 0.16, 0.18), Color(0.88, 0.42, 0.42), 14, 34.0)
	close_b.pressed.connect(close_map)
	hdr.add_child(_title_lbl); hdr.add_child(reset_cam); hdr.add_child(close_b)
	root_vb.add_child(hdr)

	# Body: Left Roster + Right Interactive Canvas
	var body_hb := HBoxContainer.new()
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 10)

	_left_panel = PanelContainer.new()
	_left_panel.custom_minimum_size = Vector2(280, 0)
	_left_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.09, 0.13, 0.19, 0.98), Color(0.32, 0.46, 0.64, 0.90), 10, 8))
	var left_sc := ScrollContainer.new()
	left_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_squad_list_vb = VBoxContainer.new()
	_squad_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_squad_list_vb.add_theme_constant_override("separation", 8)
	left_sc.add_child(_squad_list_vb)
	_left_panel.add_child(left_sc)
	body_hb.add_child(_left_panel)

	var canvas_frame := PanelContainer.new()
	canvas_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_frame.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.04, 0.06, 0.09, 1.0), Color(0.62, 0.54, 0.30, 0.90), 4, 4))
	_canvas = MapCanvas.new()
	_canvas.owner_map = self
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_frame.add_child(_canvas)
	body_hb.add_child(canvas_frame)
	root_vb.add_child(body_hb)

	# Bottom Bar (Clean: status + post confirm OR recall/restore)
	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 8)
	_status_lbl = Label.new()
	_status_lbl.text = "Di chuột lên bản đồ để xem địa điểm. Chọn Đội bên trái rồi Click vào Trạm gác để cử quân ra canh!"
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))

	_cancel_btn = Button.new()
	_cancel_btn.text = "✖ Hủy"
	_cancel_btn.visible = false
	UITheme.style_button(_cancel_btn, Color(0.38, 0.16, 0.18), Color(0.86, 0.42, 0.42), 14, 38.0)
	_cancel_btn.pressed.connect(clear_pending_order)

	_confirm_btn = Button.new()
	_confirm_btn.text = "✔ Áp dụng [Enter]"
	_confirm_btn.visible = false
	UITheme.style_button(_confirm_btn, Color(0.18, 0.44, 0.24), Color(0.54, 0.92, 0.58), 15, 38.0)
	_confirm_btn.pressed.connect(confirm_pending_order)

	_recall_btn = Button.new()
	_recall_btn.text = "🏰 Về Thành"
	UITheme.style_button(_recall_btn, Color(0.20, 0.30, 0.46), Color(0.50, 0.74, 0.96), 14, 38.0)
	_recall_btn.pressed.connect(func():
		clear_pending_order()
		recall_all_to_camp_requested.emit()
	)
	var b_reattach := Button.new()
	b_reattach.text = "🔄 Về Trận Hình Tướng"
	UITheme.style_button(b_reattach, Color(0.18, 0.36, 0.42), Color(0.42, 0.86, 0.95), 13, 38.0)
	b_reattach.pressed.connect(func():
		clear_pending_order()
		reattach_all_squads_requested.emit()
	)
	bot_hb.add_child(b_reattach)

	_restore_btn = Button.new()
	_restore_btn.text = "↩️ Vị trí cũ"
	UITheme.style_button(_restore_btn, Color(0.24, 0.36, 0.28), Color(0.52, 0.86, 0.62), 14, 38.0)
	_restore_btn.pressed.connect(func():
		clear_pending_order()
		restore_previous_deployments_requested.emit()
	)

	bot_hb.add_child(_status_lbl)
	bot_hb.add_child(_cancel_btn)
	bot_hb.add_child(_confirm_btn)
	bot_hb.add_child(_recall_btn)
	bot_hb.add_child(_restore_btn)
	root_vb.add_child(bot_hb)
	_refresh_bottom_context_buttons()

	_panel.add_child(root_vb)
	add_child(_panel)


func _refresh_bottom_context_buttons() -> void:
	var drawing := has_pending_order()
	if _recall_btn != null: _recall_btn.visible = not drawing
	if _restore_btn != null: _restore_btn.visible = not drawing


func sync_swamp_landmarks(
	targets: Array,
	blacksmith_pos: Vector3 = Vector3.ZERO,
	dam_broken: bool = false,
	carcass_used: bool = false
) -> void:
	_swamp_targets = targets
	_swamp_blacksmith_pos = blacksmith_pos
	_swamp_dam_broken = dam_broken
	_swamp_carcass_used = carcass_used
	if _canvas != null:
		_canvas.queue_redraw()


func open_map() -> void:
	visible = true
	if _canvas != null:
		_canvas.queue_redraw()


func close_map() -> void:
	visible = false
	clear_pending_order()
	closed.emit()


func mark_terrain_dirty() -> void:
	_baked_dirty = true


func bake_terrain_texture(tgen: TerrainGen, territory: TerritorySystem) -> void:
	if tgen == null or _canvas == null:
		return
	var cur_terr_cnt := territory.owned_plots.size() if territory != null else 0
	if not _baked_dirty and cur_terr_cnt == _last_territory_count and _canvas.map_texture != null:
		return
	_baked_dirty = false
	_last_territory_count = cur_terr_cnt

	if not tgen._cache_ready:
		tgen.build_cache()
	var w := TerrainGen.CACHE_W
	var h := TerrainGen.CACHE_H
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	for iz in range(h):
		var wz := float(TerrainGen.CACHE_Z_MIN + iz)
		var row_off := iz * w
		for ix in range(w):
			var wx := float(TerrainGen.CACHE_X_MIN + ix)
			var idx := row_off + ix
			var surf := int(tgen._surf_cache[idx])
			var elev := float(tgen._height_cache[idx])
			var col := Color(0.26, 0.40, 0.25)
			match surf:
				TerrainGen.Surface.WATER:
					col = Color(0.11, 0.27, 0.44)
				TerrainGen.Surface.SAND:
					col = Color(0.74, 0.67, 0.48)
				TerrainGen.Surface.ROCK:
					var rf := clampf((elev - 2.0) / 10.0, 0.0, 1.0)
					col = Color(0.42, 0.41, 0.39).lerp(Color(0.62, 0.60, 0.57), rf)
				TerrainGen.Surface.DIRT:
					col = Color(0.40, 0.34, 0.26)
				_:
					var gf := clampf(elev / 6.0, 0.0, 1.0)
					col = Color(0.22, 0.37, 0.22).lerp(Color(0.36, 0.50, 0.28), gf)

			if ix > 0 and iz > 0:
				var lvl_c := int(floor(elev * 0.5))
				var lvl_l := int(floor(float(tgen._height_cache[idx - 1]) * 0.5))
				var lvl_u := int(floor(float(tgen._height_cache[idx - w]) * 0.5))
				if lvl_c != lvl_l or lvl_c != lvl_u:
					col = col.darkened(0.22)

			if territory != null:
				var ppos := Vector3(wx, 0.0, wz)
				if territory.is_world_owned(ppos, 0.0):
					col = col.lerp(Color(0.24, 0.72, 0.42), 0.24)
					var edge := (
						not territory.is_world_owned(Vector3(wx - 1.5, 0, wz), 0.0)
						or not territory.is_world_owned(Vector3(wx + 1.5, 0, wz), 0.0)
						or not territory.is_world_owned(Vector3(wx, 0, wz - 1.5), 0.0)
						or not territory.is_world_owned(Vector3(wx, 0, wz + 1.5), 0.0)
					)
					if edge:
						col = Color(0.95, 0.80, 0.28)
			img.set_pixel(ix, iz, col)

	_canvas.map_texture = ImageTexture.create_from_image(img)
	_canvas.queue_redraw()


func sync_world_state(
	cmd: CommandCenter,
	army: Army,
	gc: GarrisonCommander,
	buildings: Dictionary,
	building_pos_fn: Callable,
	camps: Array,
	general_pos: Vector3,
	unit_pos_map: Dictionary,
	raider_pts: Array,
	alert_pts: Array,
	_ground_clamp_fn: Callable = Callable()
) -> void:
	_cmd_ref = cmd
	_army_ref = army
	_gc_ref = gc
	_draw_general_pos = general_pos
	_draw_raiders = raider_pts.duplicate()
	_draw_alerts = alert_pts.duplicate()

	_draw_buildings.clear()
	for bid in buildings.keys():
		var b: Dictionary = buildings[bid]
		if bool(b.get("ruined", false)):
			continue
		var bt := str(b.get("type", ""))
		if bt == "town_hall" or bt.begins_with("wall_") or bt.begins_with("gate_") or bt == "watchtower":
			_draw_buildings.append({"type": bt, "pos": building_pos_fn.call(int(bid))})

	_draw_posts.clear()
	if cmd != null:
		for pid in cmd.posts.keys():
			_draw_posts.append({
				"id": int(pid),
				"pos": cmd.posts[pid]["pos"],
				"detect_r": cmd.post_detect_radius(int(pid)),
			})

	_draw_camps.clear()
	for camp in camps:
		if camp != null:
			var cname := "👑 Hang ổ Chúa Quỷ" if camp.is_boss_camp else "💀 Bãi Quái vật"
			_draw_camps.append({"pos": camp.camp_center, "label": cname})

	_draw_squads.clear()
	if cmd != null:
		for sid in cmd.squads.keys():
			var sq: Squad = cmd.squads[sid]
			var mpts: Array = []
			for uid in sq.member_ids:
				if unit_pos_map.has(uid):
					mpts.append(unit_pos_map[uid])
			_draw_squads.append({
				"id": sq.id,
				"member_positions": mpts,
			})

	_rebuild_left_squad_list()
	if _canvas != null:
		_canvas.queue_redraw()


func _rebuild_left_squad_list() -> void:
	if _squad_list_vb == null or _cmd_ref == null:
		return
	for ch in _squad_list_vb.get_children():
		ch.queue_free()

	var res_counts := _cmd_ref.reserve_counts_by_type(_army_ref)
	var res_total := int(res_counts.get(CombatRules.UnitType.INFANTRY, 0)) + int(res_counts.get(CombatRules.UnitType.ARCHER, 0)) + int(res_counts.get(CombatRules.UnitType.CAVALRY, 0))
	if res_total > 0:
		var is_res_sel := (selected_squad_id == RESERVE_CARD_ID)
		var r_btn := Button.new()
		r_btn.text = "⚡ Quân Dự Bị (%d lính)\nClick Trạm gác để lập Đội & xuất quân!" % res_total
		r_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UITheme.style_button(r_btn, Color(0.36, 0.26, 0.14) if is_res_sel else Color(0.20, 0.22, 0.28), Color(1.0, 0.85, 0.32) if is_res_sel else Color(0.55, 0.62, 0.74), 13, 52.0)
		r_btn.pressed.connect(func(): _select_squad(RESERVE_CARD_ID))
		_squad_list_vb.add_child(r_btn)
	elif selected_squad_id == RESERVE_CARD_ID:
		selected_squad_id = 0

	var gar_header := Label.new()
	gar_header.text = "🏰 ĐỘI TRỰC THÀNH (Cử ra Trạm gác)"
	gar_header.add_theme_font_size_override("font_size", 13)
	gar_header.add_theme_color_override("font_color", Color(0.75, 0.90, 1.0))
	_squad_list_vb.add_child(gar_header)

	var any_gar := false
	for sid in _cmd_ref.squads.keys():
		var sq: Squad = _cmd_ref.squads[sid]
		if sq.role != Squad.Role.GARRISON:
			continue
		any_gar = true
		var is_sel := (selected_squad_id == sq.id)
		var st_txt := ("Trạm #%d" % sq.post_id) if sq.order_type == Squad.OrderType.GUARD_POST and sq.post_id > 0 else "Trong thành"
		var star := " ⭐" if sq.leader_id > 0 else ""
		var btn := Button.new()
		btn.text = "%s%s (%d lính) — %s" % [sq.name, star, sq.size(), st_txt]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UITheme.style_button(btn, Color(0.20, 0.34, 0.48) if is_sel else Color(0.14, 0.20, 0.29), Color(1.0, 0.88, 0.32) if is_sel else Color(0.42, 0.58, 0.76), 13, 40.0)
		var cap_sid := sq.id
		btn.pressed.connect(func(): _select_squad(cap_sid))
		_squad_list_vb.add_child(btn)

	if not any_gar:
		var none_lbl := Label.new()
		none_lbl.text = "Chưa có Đội Trực Thành.\nHãy dùng Quân Dự Bị phía trên hoặc vào Bảng Quân Đội [T] để tạo Đội."
		none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_lbl.add_theme_font_size_override("font_size", 12)
		none_lbl.add_theme_color_override("font_color", Color(0.70, 0.78, 0.88))
		_squad_list_vb.add_child(none_lbl)


func _select_squad(sid: int) -> void:
	selected_squad_id = sid
	clear_pending_order()
	_rebuild_left_squad_list()
	if sid == RESERVE_CARD_ID:
		_set_status("Đã chọn Quân Dự Bị: Click vào một Trạm gác trên bản đồ (≤8m) để gom tối đa 10 lính ra đóng chốt!")
	else:
		_set_status("Đã chọn Đội #%d: Click vào một Trạm gác trên bản đồ (≤8m) để điều quân ra canh gác!" % sid)
	if _canvas != null:
		_canvas.queue_redraw()


func has_pending_order() -> bool:
	return _pending_mode != ""


func clear_pending_order() -> void:
	_pending_mode = ""
	_pending_post_id = -1
	if _confirm_btn != null: _confirm_btn.visible = false
	if _cancel_btn != null: _cancel_btn.visible = false
	_refresh_bottom_context_buttons()
	if _canvas != null: _canvas.queue_redraw()


func _try_select_post_at(click_world: Vector3) -> void:
	var snap_pid := -1
	var best_d := 8.01
	if _cmd_ref != null:
		for pid in _cmd_ref.posts.keys():
			var pp: Vector3 = _cmd_ref.posts[pid]["pos"]
			var d := Vector2(pp.x - click_world.x, pp.z - click_world.z).length()
			if d < best_d:
				best_d = d
				snap_pid = int(pid)
	if snap_pid > 0:
		_pending_mode = "post"
		_pending_post_id = snap_pid
		_pending_start = _cmd_ref.posts[snap_pid]["pos"]
		_set_status("Đã chọn Trạm gác #%d! Bấm [✔ Áp dụng] để cử quân ra đồn trú & canh gác." % snap_pid)
		if _confirm_btn != null: _confirm_btn.visible = true
		if _cancel_btn != null: _cancel_btn.visible = true
		_refresh_bottom_context_buttons()
	elif selected_squad_id > 0 and _cmd_ref != null and _cmd_ref.squads.has(selected_squad_id) and (_cmd_ref.squads[selected_squad_id] as Squad).role == Squad.Role.EXPEDITION:
		_pending_mode = "flank"
		_pending_post_id = -1
		_pending_start = click_world
		_set_status("Đã chọn điểm tập kết (%.0f, %.0f) cho Đội #%d! Bấm [✔ Áp dụng] để cử Đội tách cánh." % [click_world.x, click_world.z, selected_squad_id])
		if _confirm_btn != null: _confirm_btn.visible = true
		if _cancel_btn != null: _cancel_btn.visible = true
		_refresh_bottom_context_buttons()
	else:
		clear_pending_order()
		_set_status("Vị trí này không có Trạm gác. Chọn Đội Viễn Chinh để cử tách cánh hoặc chọn Trạm gác!")


func confirm_pending_order() -> void:
	if not has_pending_order():
		return
	if _pending_mode == "post" and _pending_post_id > 0:
		if selected_squad_id == RESERVE_CARD_ID:
			deploy_reserve_post_requested.emit(_pending_post_id)
		elif selected_squad_id > 0:
			assign_post_requested.emit(selected_squad_id, _pending_post_id)
	elif _pending_mode == "flank" and selected_squad_id > 0:
		detach_squad_to_requested.emit(selected_squad_id, _pending_start)
	clear_pending_order()


func sync_mass_squads(markers: Array[Dictionary]) -> void:
	_draw_mass_squads = markers
	if _canvas != null and visible:
		_canvas.queue_redraw()


func _set_status(txt: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = txt
