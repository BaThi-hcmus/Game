class_name StrategicMap
extends Control

signal assign_post_requested(squad_id: int, post_id: int)
signal assign_point_requested(squad_id: int, pos: Vector3, facing_dir: Vector3)
signal assign_line_requested(squad_id: int, p_start: Vector3, p_end: Vector3, facing_dir: Vector3)
signal deploy_reserve_point_requested(pos: Vector3, facing_dir: Vector3)
signal deploy_reserve_line_requested(p_start: Vector3, p_end: Vector3, facing_dir: Vector3)
signal recall_all_to_camp_requested
signal restore_previous_deployments_requested
signal toggle_delegation_requested
signal swamp_plan_assigned(squad_id: int, plan: TeamPlan)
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
	var _drawing_drag: bool = false
	var _drag_start_world: Vector3 = Vector3.ZERO
	var _drag_cur_world: Vector3 = Vector3.ZERO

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
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if owner_map.selected_squad_id == 0:
						owner_map._set_status("Hãy chọn một Đội ở cột bên trái trước khi vẽ lệnh trên bản đồ!")
						return
					_drawing_drag = true
					_drag_start_world = screen_to_world(mb.position)
					_drag_cur_world = _drag_start_world
					owner_map._update_preview_from_drag(_drag_start_world, _drag_cur_world)
					queue_redraw()
					accept_event()
				elif _drawing_drag:
					_drawing_drag = false
					_drag_cur_world = screen_to_world(mb.position)
					owner_map._update_preview_from_drag(_drag_start_world, _drag_cur_world)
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
				queue_redraw()
				accept_event()
			elif _drawing_drag:
				_drag_cur_world = screen_to_world(mm.position)
				owner_map._update_preview_from_drag(_drag_start_world, _drag_cur_world)
				queue_redraw()
				accept_event()

	func _zoom_at(mouse_pos: Vector2, factor: float) -> void:
		var before_w := screen_to_world(mouse_pos)
		zoom = clampf(zoom * factor, 1.0, 3.4)
		var after_w := screen_to_world(mouse_pos)
		pan_world.x += (before_w.x - after_w.x)
		pan_world.y += (before_w.z - after_w.z)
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
		draw_circle(sw_center, sw_rad, Color(0.20, 0.17, 0.11, 0.35))
		draw_arc(sw_center, sw_rad, 0.0, TAU, 32, Color(0.35, 0.65, 0.35, 0.55), 1.5)
		# Huge Bamboo Forest (West) & Rocky Outcrop (East)
		var bam_tl := world_to_screen(Vector3(105, 0, 25))
		var bam_br := world_to_screen(Vector3(148, 0, 125))
		draw_rect(Rect2(bam_tl, bam_br - bam_tl).abs(), Color(0.14, 0.42, 0.16, 0.28), true)
		var rock_tl := world_to_screen(Vector3(215, 0, 30))
		var rock_br := world_to_screen(Vector3(258, 0, 115))
		draw_rect(Rect2(rock_tl, rock_br - rock_tl).abs(), Color(0.45, 0.45, 0.42, 0.30), true)
		# River Bridge, Dock, Dam on tributary stream, Center Mound
		draw_circle(world_to_screen(SwampTerrain.WORLD_BRIDGE_POS), 5.5, Color(0.75, 0.55, 0.25))
		draw_circle(world_to_screen(SwampTerrain.world_dam_pos()), 4.5, Color(0.65, 0.35, 0.18))
		draw_circle(sw_center, 5.5, Color(0.95, 0.85, 0.25))

		# 1. Buildings (Walls, Gates, Town Hall, Watchtowers)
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

		# 2. Guard Posts + Detection Radius
		for p_info in owner_map._draw_posts:
			var pp: Vector3 = p_info["pos"]
			var det_r: float = float(p_info.get("detect_r", 22.0))
			var sp := world_to_screen(pp)
			draw_arc(sp, det_r * sc, 0.0, TAU, 32, Color(0.28, 0.88, 1.0, 0.30), 1.4)
			draw_rect(Rect2(sp - Vector2(5, 5), Vector2(10, 10)), Color(0.20, 0.88, 1.0), true)
			draw_rect(Rect2(sp - Vector2(5, 5), Vector2(10, 10)), Color(0.05, 0.18, 0.28), false, 1.5)

		# 3. Wild Monster Camps
		for c_info in owner_map._draw_camps:
			var cp: Vector3 = c_info["pos"]
			var sp := world_to_screen(cp)
			draw_circle(sp, 11.0 * sc, Color(0.65, 0.14, 0.16, 0.24))
			draw_arc(sp, 11.0 * sc, 0.0, TAU, 20, Color(0.90, 0.28, 0.28, 0.75), 1.4)
			draw_circle(sp, 4.2, Color(0.92, 0.25, 0.25))

		# 4. Existing Squad Deployments + Soldiers
		for sq_draw in owner_map._draw_squads:
			var is_sel := (int(sq_draw["id"]) == owner_map.selected_squad_id)
			var ot := int(sq_draw["order_type"])
			var col := Color(1.0, 0.88, 0.25) if is_sel else Color(0.38, 0.82, 1.0)
			if ot == Squad.OrderType.LINE_FORMATION:
				var s0 := world_to_screen(sq_draw["line_start"])
				var s1 := world_to_screen(sq_draw["line_end"])
				draw_line(s0, s1, col, 3.0 if is_sel else 2.0)
				var mid := (s0 + s1) * 0.5
				var fd: Vector3 = sq_draw["facing_dir"]
				draw_line(mid, mid + Vector2(fd.x, fd.z) * 16.0, col, 2.0)
			elif ot == Squad.OrderType.POINT_GUARD:
				var ap := world_to_screen(sq_draw["anchor_pos"])
				draw_arc(ap, 9.0, 0.0, TAU, 16, col, 2.0)
			for mp_v in sq_draw["member_positions"]:
				draw_circle(world_to_screen(mp_v), 3.4 if is_sel else 2.6, col)

		# 5. General & Raiders & Alerts
		draw_circle(world_to_screen(owner_map._draw_general_pos), 5.5, Color(1.0, 1.0, 1.0))
		draw_arc(world_to_screen(owner_map._draw_general_pos), 6.5, 0.0, TAU, 16, Color(0.95, 0.82, 0.25), 1.8)
		for rp in owner_map._draw_raiders:
			draw_circle(world_to_screen(rp), 4.0, Color(1.0, 0.24, 0.22))
		for ap in owner_map._draw_alerts:
			draw_arc(world_to_screen(ap), 14.0, 0.0, TAU, 24, Color(1.0, 0.22, 0.22, 0.95), 2.5)

		# 6. Pending Order Preview (Golden Line / Cyan Snap / Formation Dots)
		if owner_map.has_pending_order():
			var pm := owner_map._pending_mode
			if pm == "swamp_lure":
				var p0 := world_to_screen(owner_map._pending_start)
				var p1 := world_to_screen(owner_map._pending_end)
				draw_circle(p0, 6.0, Color(1.0, 0.85, 0.2))
				draw_line(p0, p1, Color(1.0, 0.65, 0.15), 3.5)
				draw_circle(p1, 5.0, Color(1.0, 0.45, 0.15))
			elif pm == "swamp_attack":
				var pa := world_to_screen(owner_map._pending_start)
				draw_arc(pa, 12.0, 0.0, TAU, 20, Color(1.0, 0.25, 0.25), 3.0)
			elif pm == "swamp_hold":
				var ph := world_to_screen(owner_map._pending_start)
				draw_arc(ph, 12.0, 0.0, TAU, 20, Color(0.35, 0.85, 1.0), 3.0)
			elif pm == "post":
				var sp_post := world_to_screen(owner_map._pending_start)
				draw_arc(sp_post, 15.0, 0.0, TAU, 24, Color(0.25, 1.0, 0.85), 3.0)
			else:
				if pm == "line":
					var p0 := world_to_screen(owner_map._pending_start)
					var p1 := world_to_screen(owner_map._pending_end)
					draw_line(p0, p1, Color(1.0, 0.86, 0.22), 3.5)
					var mid_p := (p0 + p1) * 0.5
					var fd: Vector3 = owner_map._pending_facing
					var tip := mid_p + Vector2(fd.x, fd.z) * 24.0
					draw_line(mid_p, tip, Color(1.0, 0.92, 0.35), 3.0)
					draw_circle(tip, 4.0, Color(1.0, 0.92, 0.35))
				else:
					var pc := world_to_screen(owner_map._pending_start)
					draw_arc(pc, 12.0, 0.0, TAU, 20, Color(0.35, 1.0, 0.45), 2.5)
					var fd2: Vector3 = owner_map._pending_facing
					draw_line(pc, pc + Vector2(fd2.x, fd2.z) * 20.0, Color(0.35, 1.0, 0.45), 2.5)
				for pv in owner_map._pending_preview_front:
					draw_circle(world_to_screen(pv), 4.2, Color(0.30, 0.98, 0.45))
				for pv_b in owner_map._pending_preview_back:
					draw_circle(world_to_screen(pv_b), 4.0, Color(0.38, 0.82, 1.0))


var selected_squad_id: int = 0
var _backdrop: ColorRect
var _panel: PanelContainer
var _canvas: MapCanvas
var _squad_list_vb: VBoxContainer
var _status_lbl: Label
var _confirm_btn: Button
var _cancel_btn: Button
var _flip_btn: Button
var _delegate_btn: Button
var _swamp_action_hb: HBoxContainer

var _baked_dirty: bool = true
var _last_territory_count: int = -1

var _cmd_ref: CommandCenter
var _army_ref: Army
var _gc_ref: GarrisonCommander
var _ground_clamp_fn: Callable = Callable()

var _draw_buildings: Array = []
var _draw_posts: Array = []
var _draw_camps: Array = []
var _draw_squads: Array = []
var _draw_general_pos: Vector3 = Vector3.ZERO
var _draw_raiders: Array = []
var _draw_alerts: Array = []
var _swamp_targets: Array = []
var _swamp_plans_draw: Dictionary = {}

var _pending_mode: String = "" # "", "post", "point", "line", "swamp_attack", "swamp_hold", "swamp_lure"
var _pending_post_id: int = -1
var _pending_swamp_target_id: int = -1
var _pending_start: Vector3 = Vector3.ZERO
var _pending_end: Vector3 = Vector3.ZERO
var _pending_facing: Vector3 = Vector3(0, 0, -1)
var _pending_preview_front: Array[Vector3] = []
var _pending_preview_back: Array[Vector3] = []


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
	var ttl := Label.new()
	ttl.text = "🗺️ BẢN ĐỒ CHIẾN LƯỢC TOÀN CỤC [Phím M] — Click chọn Đội → Click Trạm / Chốt hoặc Kéo Vẽ Đường Dàn Hàng"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 17)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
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
	hdr.add_child(ttl); hdr.add_child(reset_cam); hdr.add_child(close_b)
	root_vb.add_child(hdr)

	# Body: Left Roster + Right Interactive Canvas
	var body_hb := HBoxContainer.new()
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 10)

	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(280, 0)
	left_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(Color(0.09, 0.13, 0.19, 0.98), Color(0.32, 0.46, 0.64, 0.90), 10, 8))
	var left_sc := ScrollContainer.new()
	left_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_squad_list_vb = VBoxContainer.new()
	_squad_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_squad_list_vb.add_theme_constant_override("separation", 8)
	left_sc.add_child(_squad_list_vb)
	left_panel.add_child(left_sc)
	body_hb.add_child(left_panel)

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

	# Bottom Tactical Action Bar
	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 8)
	_status_lbl = Label.new()
	_status_lbl.text = "Chọn 1 Đội bên trái, rồi Click Trạm gác / Điểm chốt hoặc Nhấp+Kéo vẽ đường dàn quân (Cuộn để Zoom, Chuột phải để kéo)."
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))

	_flip_btn = Button.new()
	_flip_btn.text = "🔄 Đảo hướng [R]"
	_flip_btn.visible = false
	UITheme.style_button(_flip_btn, Color(0.22, 0.28, 0.42), Color(0.54, 0.76, 0.96), 14, 38.0)
	_flip_btn.pressed.connect(flip_pending_facing)

	_cancel_btn = Button.new()
	_cancel_btn.text = "✖ Hủy vẽ"
	_cancel_btn.visible = false
	UITheme.style_button(_cancel_btn, Color(0.38, 0.16, 0.18), Color(0.86, 0.42, 0.42), 14, 38.0)
	_cancel_btn.pressed.connect(clear_pending_order)

	_confirm_btn = Button.new()
	_confirm_btn.text = "✔ Xong (Áp dụng) [Enter]"
	_confirm_btn.visible = false
	UITheme.style_button(_confirm_btn, Color(0.18, 0.44, 0.24), Color(0.54, 0.92, 0.58), 15, 38.0)
	_confirm_btn.pressed.connect(confirm_pending_order)

	_delegate_btn = Button.new()
	_delegate_btn.text = "🤝 Ủy quyền Đồn Trưởng: TẮT"
	UITheme.style_button(_delegate_btn, Color(0.32, 0.26, 0.16), Color(0.92, 0.72, 0.36), 14, 38.0)
	_delegate_btn.pressed.connect(func(): toggle_delegation_requested.emit())

	var recall_b := Button.new()
	recall_b.text = "🏰 Triệu hồi vào Thành"
	UITheme.style_button(recall_b, Color(0.20, 0.30, 0.46), Color(0.50, 0.74, 0.96), 14, 38.0)
	recall_b.pressed.connect(func():
		clear_pending_order()
		recall_all_to_camp_requested.emit()
	)

	var restore_b := Button.new()
	restore_b.text = "↩️ Trở về vị trí cũ"
	UITheme.style_button(restore_b, Color(0.24, 0.36, 0.28), Color(0.52, 0.86, 0.62), 14, 38.0)
	restore_b.pressed.connect(func():
		clear_pending_order()
		restore_previous_deployments_requested.emit()
	)

	bot_hb.add_child(_status_lbl)
	bot_hb.add_child(_flip_btn)
	bot_hb.add_child(_cancel_btn)
	bot_hb.add_child(_confirm_btn)
	bot_hb.add_child(_delegate_btn)
	bot_hb.add_child(recall_b)
	bot_hb.add_child(restore_b)
	root_vb.add_child(bot_hb)

	_swamp_action_hb = HBoxContainer.new()
	_swamp_action_hb.visible = false
	_swamp_action_hb.add_theme_constant_override("separation", 8)
	var b_atk := Button.new(); b_atk.text = "⚔️ Tấn công (Đầm lầy)"; UITheme.style_button(b_atk, Color(0.42, 0.18, 0.18), Color(0.92, 0.48, 0.42), 13, 34.0)
	b_atk.pressed.connect(func(): set_swamp_action(TeamPlan.ActionType.TAN_CONG); _set_status("🐊 Kế hoạch Đầm Lầy: TẤN CÔNG mục tiêu"))
	var b_hold := Button.new(); b_hold.text = "🛡️ Bố trí (Đầm lầy)"; UITheme.style_button(b_hold, Color(0.20, 0.34, 0.44), Color(0.52, 0.80, 0.96), 13, 34.0)
	b_hold.pressed.connect(func(): set_swamp_action(TeamPlan.ActionType.BO_TRI); _set_status("🐊 Kế hoạch Đầm Lầy: BỐ TRÍ giữ điểm"))
	var b_lure := Button.new(); b_lure.text = "🪝 Nhử (Đầm lầy)"; UITheme.style_button(b_lure, Color(0.36, 0.28, 0.14), Color(0.92, 0.78, 0.36), 13, 34.0)
	b_lure.pressed.connect(func(): set_swamp_action(TeamPlan.ActionType.NHU); _set_status("🐊 Kế hoạch Đầm Lầy: NHỬ (bấm chờ rồi kéo hướng chạy ≤25m)"))
	var clue_lbl := Label.new()
	clue_lbl.text = "💡 “Da đầu chúng chém mẻ cả rìu.” • “Chúng bu quanh đống xác thú phía tây.” • “Con đập kia mục lắm rồi.”"
	clue_lbl.add_theme_font_size_override("font_size", 12)
	clue_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.55))
	_swamp_action_hb.add_child(b_atk); _swamp_action_hb.add_child(b_hold); _swamp_action_hb.add_child(b_lure); _swamp_action_hb.add_child(clue_lbl)
	root_vb.add_child(_swamp_action_hb)

	_panel.add_child(root_vb)
	add_child(_panel)


var swamp_mode: bool = false
var swamp_action_type: int = TeamPlan.ActionType.BO_TRI


func set_swamp_mode(enabled: bool) -> void:
	swamp_mode = enabled
	if _swamp_action_hb != null:
		_swamp_action_hb.visible = enabled


func set_swamp_action(action: int) -> void:
	swamp_action_type = action


func sync_swamp_state(targets: Array, plans: Dictionary) -> void:
	_swamp_targets = targets
	_swamp_plans_draw = plans
	if _canvas != null:
		_canvas.queue_redraw()


func create_swamp_plan(
	squad_id: int,
	has_wait: bool,
	wait_pos: Vector3,
	target_pos: Vector3,
	target_id: int = -1,
	lure_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
) -> TeamPlan:
	var plan := TeamPlan.new(squad_id)
	plan.set_plan(swamp_action_type, has_wait, wait_pos, target_pos, target_id, lure_dir)
	return plan


func open_map() -> void:
	visible = true
	if swamp_mode:
		Engine.time_scale = 0.2
	if _canvas != null:
		_canvas.queue_redraw()


func close_map() -> void:
	visible = false
	if swamp_mode:
		Engine.time_scale = 1.0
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

			# Topographic contour lines every 2.0m height
			if ix > 0 and iz > 0:
				var lvl_c := int(floor(elev * 0.5))
				var lvl_l := int(floor(float(tgen._height_cache[idx - 1]) * 0.5))
				var lvl_u := int(floor(float(tgen._height_cache[idx - w]) * 0.5))
				if lvl_c != lvl_l or lvl_c != lvl_u:
					col = col.darkened(0.22)

			# Political Territory Overlay + Crisp Golden Border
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
	ground_clamp_fn: Callable = Callable()
) -> void:
	_cmd_ref = cmd
	_army_ref = army
	_gc_ref = gc
	_ground_clamp_fn = ground_clamp_fn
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
			_draw_camps.append({"pos": camp.camp_center})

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
				"order_type": sq.order_type,
				"anchor_pos": sq.anchor_pos,
				"line_start": sq.line_start,
				"line_end": sq.line_end,
				"facing_dir": sq.facing_dir,
				"member_positions": mpts,
			})

	if _delegate_btn != null:
		if gc == null or not gc.is_appointed():
			_delegate_btn.text = "🤝 Ủy quyền: Chưa có Đồn Trưởng"
		elif cmd != null and cmd.commander_delegated:
			_delegate_btn.text = "🤝 Ủy quyền Đồn Trưởng: BẬT"
			UITheme.style_button(_delegate_btn, Color(0.18, 0.38, 0.24), Color(0.50, 0.88, 0.56), 14, 38.0)
		else:
			_delegate_btn.text = "🤝 Ủy quyền Đồn Trưởng: TẮT"
			UITheme.style_button(_delegate_btn, Color(0.32, 0.26, 0.16), Color(0.92, 0.72, 0.36), 14, 38.0)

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
		r_btn.text = "⚡ Quân Dự Bị (%d lính)\nClick/Kéo bản đồ để gom & xuất quân ngay!" % res_total
		r_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UITheme.style_button(r_btn, Color(0.36, 0.26, 0.14) if is_res_sel else Color(0.20, 0.22, 0.28), Color(1.0, 0.85, 0.32) if is_res_sel else Color(0.55, 0.62, 0.74), 13, 52.0)
		r_btn.pressed.connect(func(): _select_squad(RESERVE_CARD_ID))
		_squad_list_vb.add_child(r_btn)
	elif selected_squad_id == RESERVE_CARD_ID:
		selected_squad_id = 0

	var gar_header := Label.new()
	gar_header.text = "🏰 ĐỘI TRỰC THÀNH (Chọn để dàn trận)"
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
		var st_txt := ("Trạm #%d" % sq.post_id) if sq.order_type == Squad.OrderType.GUARD_POST and sq.post_id > 0 else ("Dàn hàng" if sq.order_type == Squad.OrderType.LINE_FORMATION else ("Chốt chặn" if sq.order_type == Squad.OrderType.POINT_GUARD else "Trong thành"))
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
		none_lbl.text = "Chưa có Đội Trực Thành.\nHãy dùng thẻ Quân Dự Bị phía trên hoặc vào Bảng Chỉ Huy [T] để tạo Đội."
		none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_lbl.add_theme_font_size_override("font_size", 12)
		none_lbl.add_theme_color_override("font_color", Color(0.70, 0.78, 0.88))
		_squad_list_vb.add_child(none_lbl)


func _select_squad(sid: int) -> void:
	selected_squad_id = sid
	clear_pending_order()
	_rebuild_left_squad_list()
	if sid == RESERVE_CARD_ID:
		_set_status("Đã chọn Quân Dự Bị: Click hoặc Kéo vạch trên bản đồ để gom tối đa 10 lính xuất trận ngay!")
	else:
		_set_status("Đã chọn Đội #%d: Click Trạm gác (≤6m), Click đất trống hoặc Kéo vạch để dàn hàng!" % sid)
	if _canvas != null:
		_canvas.queue_redraw()


func has_pending_order() -> bool:
	return _pending_mode != ""


func clear_pending_order() -> void:
	_pending_mode = ""
	_pending_post_id = -1
	_pending_preview_front.clear()
	_pending_preview_back.clear()
	if _confirm_btn != null: _confirm_btn.visible = false
	if _cancel_btn != null: _cancel_btn.visible = false
	if _flip_btn != null: _flip_btn.visible = false
	if _canvas != null: _canvas.queue_redraw()


func flip_pending_facing() -> void:
	if not has_pending_order() or _pending_mode == "post":
		return
	_pending_facing = -_pending_facing
	_recompute_preview_dots()
	if _canvas != null:
		_canvas.queue_redraw()


func _update_preview_from_drag(p_start: Vector3, p_end: Vector3) -> void:
	var L := Vector2(p_end.x - p_start.x, p_end.z - p_start.z).length()
	_pending_start = p_start
	_pending_end = p_end
	_pending_swamp_target_id = -1

	if swamp_mode or SwampTerrain.is_world_in_swamp(p_start):
		if not swamp_mode:
			set_swamp_mode(true)
		if swamp_action_type == TeamPlan.ActionType.NHU:
			_pending_mode = "swamp_lure"
			var dir_v := Vector3(p_end.x - p_start.x, 0.0, p_end.z - p_start.z)
			if dir_v.length() > TeamPlan.LURE_MAX_DIST:
				_pending_end = p_start + dir_v.normalized() * TeamPlan.LURE_MAX_DIST
			elif dir_v.length() < 2.0:
				_pending_end = p_start + Vector3(0.0, 0.0, -15.0)
			_set_status("🪝 NHỬ tại (%.0f, %.0f) → chạy %.0fm. Bấm [✔ Xong] rồi nhấn [1/2/3] để Triển khai!" % [
				p_start.x, p_start.z, minf(TeamPlan.LURE_MAX_DIST, maxf(15.0, L))
			])
		elif swamp_action_type == TeamPlan.ActionType.TAN_CONG:
			_pending_mode = "swamp_attack"
			var best_tid := -1
			var best_td := 14.0
			for t in _swamp_targets:
				var tp: Vector3 = t["pos"]
				var d := Vector2(tp.x - p_start.x, tp.z - p_start.z).length()
				if d < best_td:
					best_td = d
					best_tid = int(t["id"])
					_pending_start = tp
			_pending_swamp_target_id = best_tid
			_set_status("⚔️ TẤN CÔNG %s tại (%.0f, %.0f). Bấm [✔ Xong] rồi nhấn [1/2/3] để Triển khai!" % [
				("mục tiêu #%d" % best_tid) if best_tid > 0 else "điểm", _pending_start.x, _pending_start.z
			])
		else:
			_pending_mode = "swamp_hold"
			_set_status("🛡️ BỐ TRÍ giữ điểm (%.0f, %.0f). Bấm [✔ Xong] rồi nhấn [1/2/3] để Triển khai!" % [p_start.x, p_start.z])
		if _confirm_btn != null: _confirm_btn.visible = true
		if _cancel_btn != null: _cancel_btn.visible = true
		if _flip_btn != null: _flip_btn.visible = false
		return

	if L < 4.0:
		var snap_pid := -1
		var best_d := 6.01
		if _cmd_ref != null and selected_squad_id > 0:
			for pid in _cmd_ref.posts.keys():
				var pp: Vector3 = _cmd_ref.posts[pid]["pos"]
				var d := Vector2(pp.x - p_start.x, pp.z - p_start.z).length()
				if d < best_d:
					best_d = d
					snap_pid = int(pid)
		if snap_pid > 0:
			_pending_mode = "post"
			_pending_post_id = snap_pid
			_pending_start = _cmd_ref.posts[snap_pid]["pos"]
			_set_status("Snap vào Trạm gác #%d! Bấm [✔ Xong] để cử Đội ra đồn trú & canh gác." % snap_pid)
		else:
			_pending_mode = "point"
			_pending_post_id = -1
			var out_v := Vector3(p_start.x, 0.0, p_start.z)
			_pending_facing = out_v.normalized() if out_v.length_squared() > 0.01 else Vector3(0, 0, -1)
			_set_status("Chốt chặn tại (%.0f, %.0f). Bấm [✔ Xong] để xác nhận hoặc Kéo vạch để dàn hàng!" % [p_start.x, p_start.z])
	else:
		_pending_mode = "line"
		_pending_post_id = -1
		var u := Vector3(p_end.x - p_start.x, 0.0, p_end.z - p_start.z).normalized()
		var n1 := Vector3(-u.z, 0.0, u.x)
		var mid := (p_start + p_end) * 0.5
		var outward := Vector3(mid.x, 0.0, mid.z)
		_pending_facing = n1 if n1.dot(outward) >= 0.0 else -n1
		_set_status("Đường dàn hàng dài %.0fm (Xanh lá: Bộ/Kỵ • Xanh dương: Cung lùi 3m). Bấm [R] đảo mặt hoặc [✔ Xong]!" % L)

	_recompute_preview_dots()
	if _confirm_btn != null: _confirm_btn.visible = true
	if _cancel_btn != null: _cancel_btn.visible = true
	if _flip_btn != null: _flip_btn.visible = (_pending_mode != "post")


func _recompute_preview_dots() -> void:
	_pending_preview_front.clear()
	_pending_preview_back.clear()
	if _cmd_ref == null or _army_ref == null or _pending_mode == "post":
		return
	var u_map := {}
	for u in _army_ref.get_units():
		u_map[u.id] = u
	var member_ids: Array[int] = []
	var lid := -1
	if selected_squad_id == RESERVE_CARD_ID:
		for ut in [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.CAVALRY, CombatRules.UnitType.ARCHER]:
			for uid in _cmd_ref.reserve_unit_ids_by_type(ut, _army_ref):
				if member_ids.size() < 10:
					member_ids.append(uid)
	elif _cmd_ref.squads.has(selected_squad_id):
		var sq: Squad = _cmd_ref.squads[selected_squad_id]
		member_ids = sq.member_ids.duplicate()
		lid = sq.leader_id
	if member_ids.is_empty():
		return
	var slots := {}
	if _pending_mode == "line":
		slots = CommandCenter.compute_line_slots(member_ids, _pending_start, _pending_end, _pending_facing, u_map, lid, _ground_clamp_fn)
	else:
		slots = CommandCenter.compute_point_slots(member_ids, _pending_start, _pending_facing, u_map, lid, _ground_clamp_fn)
	for uid in member_ids:
		if not slots.has(uid):
			continue
		var ust: UnitState = u_map.get(uid)
		if ust != null and ust.type == CombatRules.UnitType.ARCHER:
			_pending_preview_back.append(slots[uid])
		else:
			_pending_preview_front.append(slots[uid])


func confirm_pending_order() -> void:
	if not has_pending_order():
		return
	if selected_squad_id == RESERVE_CARD_ID:
		if _pending_mode == "line":
			deploy_reserve_line_requested.emit(_pending_start, _pending_end, _pending_facing)
		else:
			deploy_reserve_point_requested.emit(_pending_start, _pending_facing)
	elif selected_squad_id > 0:
		if _pending_mode == "swamp_lure":
			var ldir := Vector3(_pending_end.x - _pending_start.x, 0.0, _pending_end.z - _pending_start.z)
			set_swamp_action(TeamPlan.ActionType.NHU)
			var p_lure := create_swamp_plan(selected_squad_id, true, _pending_start, _pending_start, -1, ldir)
			p_lure.start_battle()
			swamp_plan_assigned.emit(selected_squad_id, p_lure)
		elif _pending_mode == "swamp_attack":
			set_swamp_action(TeamPlan.ActionType.TAN_CONG)
			var p_atk := create_swamp_plan(selected_squad_id, true, _pending_start, _pending_start, _pending_swamp_target_id)
			p_atk.start_battle()
			swamp_plan_assigned.emit(selected_squad_id, p_atk)
		elif _pending_mode == "swamp_hold":
			set_swamp_action(TeamPlan.ActionType.BO_TRI)
			var p_hold := create_swamp_plan(selected_squad_id, true, _pending_start, _pending_start)
			p_hold.start_battle()
			swamp_plan_assigned.emit(selected_squad_id, p_hold)
		elif _pending_mode == "post" and _pending_post_id > 0:
			assign_post_requested.emit(selected_squad_id, _pending_post_id)
		elif _pending_mode == "line":
			assign_line_requested.emit(selected_squad_id, _pending_start, _pending_end, _pending_facing)
		else:
			assign_point_requested.emit(selected_squad_id, _pending_start, _pending_facing)
	clear_pending_order()


func _set_status(txt: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = txt
