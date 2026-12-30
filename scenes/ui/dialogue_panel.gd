class_name DialoguePanel
extends PanelContainer

signal quest_accepted
signal quest_declined

const ELDER_MODEL_PATH := "res://public/game_models/assets/models/village_mod/village_models/village_elder.glb"
const CHARS_PER_SEC := 40.0

var _pages: Array[String] = [
	"Đã có rất nhiều người vào đó mà không ai trở về. Bọn ta đắp đập ngăn sông, nước dâng ngập hang ổ, nên lũ cá sấu nổi giận.",
	"Phá đập thì quân đi đỡ lún, nhưng làng sẽ mất nước tưới. Da đầu chúng lại rất dày, vũ khí thường khó mà xuyên qua.",
	"May là ta có thứ đối phó được. Nếu các cậu cứu được ông thợ rèn, ta sẽ trọng thưởng.",
]

var _page_idx: int = 0
var _typing: bool = false
var _char_progress: float = 0.0
var _vp: SubViewport = null
var _cam: Camera3D = null
var _speaker_lbl: Label = null
var _elder_model: Node3D = null
var _loaded_model_path: String = ""
var _talk_anim: String = "sit_talk"
var _idle_anim: String = "sit_idle"
var _mode: String = "elder"
var _rich_lbl: RichTextLabel = null
var _page_lbl: Label = null
var _btn_skip: Button = null
var _btn_accept: Button = null
var _btn_decline: Button = null


func _ready() -> void:
	name = "SwampElderDialoguePanel"
	visible = false
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -380.0
	offset_right = 380.0
	offset_top = -175.0
	offset_bottom = 175.0
	add_theme_stylebox_override("panel", UITheme.make_modal_style(Color(0.06, 0.08, 0.07, 0.98), Color(0.72, 0.60, 0.36, 0.96), 20, 18))

	var root_hb := HBoxContainer.new()
	root_hb.add_theme_constant_override("separation", 18)

	# Left: SubViewport close-up of village_elder
	var vp_wrap := PanelContainer.new()
	vp_wrap.custom_minimum_size = Vector2(210.0, 290.0)
	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.custom_minimum_size = Vector2(204.0, 284.0)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.size = Vector2i(204, 284)
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_vp = vp

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.11, 0.14, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.64, 0.58)
	e.ambient_light_energy = 0.85
	env.environment = e
	vp.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-25.0, 35.0, 0.0)
	sun.light_energy = 1.15
	vp.add_child(sun)

	var cam := Camera3D.new()
	cam.fov = 34.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.18, 1.15, -2.05), Vector3(0.0, 0.85, 0.0), Vector3.UP)
	_cam = cam

	_set_portrait_model(ELDER_MODEL_PATH, "sit_talk", "sit_idle", Vector3(0.18, 1.15, -2.05), Vector3(0.0, 0.85, 0.0))

	vpc.add_child(vp)
	vp_wrap.add_child(vpc)
	root_hb.add_child(vp_wrap)

	# Right: Dialogue text & action buttons
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 10)

	var hdr := HBoxContainer.new()
	var speaker_lbl := Label.new()
	speaker_lbl.text = "👴 Lão Làng"
	speaker_lbl.add_theme_font_size_override("font_size", 18)
	speaker_lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.48))
	speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl = speaker_lbl
	_page_lbl = Label.new()
	_page_lbl.add_theme_font_size_override("font_size", 13)
	_page_lbl.add_theme_color_override("font_color", Color(0.70, 0.74, 0.68))
	hdr.add_child(speaker_lbl)
	hdr.add_child(_page_lbl)

	_rich_lbl = RichTextLabel.new()
	_rich_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rich_lbl.bbcode_enabled = false
	_rich_lbl.add_theme_font_size_override("normal_font_size", 16)
	_rich_lbl.add_theme_color_override("default_color", Color(0.92, 0.94, 0.88))
	_rich_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var hint_lbl := Label.new()
	hint_lbl.text = "[Nhấp chuột hoặc Space để tiếp tục]"
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.60))

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	_btn_skip = Button.new()
	_btn_skip.text = "Bỏ qua thoại"
	UITheme.style_button(_btn_skip, Color(0.24, 0.24, 0.24), Color(0.64, 0.64, 0.64), 13, 36.0)
	_btn_skip.pressed.connect(skip_to_end)

	_btn_accept = Button.new()
	_btn_accept.text = "⚔️ Giải cứu ông thợ rèn"
	_btn_accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_btn_accept, Color(0.18, 0.38, 0.22), Color(0.54, 0.88, 0.56), 14, 38.0)
	_btn_accept.pressed.connect(func():
		visible = false
		quest_accepted.emit()
	)

	_btn_decline = Button.new()
	_btn_decline.text = "Để sau"
	UITheme.style_button(_btn_decline, Color(0.32, 0.20, 0.18), Color(0.84, 0.56, 0.50), 14, 38.0)
	_btn_decline.pressed.connect(func():
		visible = false
		quest_declined.emit()
	)

	btn_row.add_child(_btn_skip)
	btn_row.add_child(_btn_accept)
	btn_row.add_child(_btn_decline)

	right_vb.add_child(hdr)
	right_vb.add_child(_rich_lbl)
	right_vb.add_child(hint_lbl)
	right_vb.add_child(btn_row)
	root_hb.add_child(right_vb)
	add_child(root_hb)


func set_pages(pages: Array[String]) -> void:
	if not pages.is_empty():
		_pages = pages


func _set_portrait_model(model_path: String, talk_anim: String, idle_anim: String, cam_pos: Vector3, look_tgt: Vector3) -> void:
	_talk_anim = talk_anim
	_idle_anim = idle_anim
	if _cam != null:
		_cam.look_at_from_position(cam_pos, look_tgt, Vector3.UP)
	if _loaded_model_path == model_path and _elder_model != null:
		return
	if _elder_model != null and is_instance_valid(_elder_model):
		_elder_model.queue_free()
		_elder_model = null
	_loaded_model_path = model_path
	if _vp != null and ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed != null:
			_elder_model = packed.instantiate() as Node3D
			if _elder_model != null:
				_vp.add_child(_elder_model)
				CombatFX.play_anim(_elder_model, _talk_anim, true)


func open_custom(
	mode_id: String,
	speaker_title: String,
	model_path: String,
	pages: Array[String],
	accept_text: String,
	decline_text: String,
	talk_anim: String = "talk",
	idle_anim: String = "idle",
	cam_pos: Vector3 = Vector3(0.18, 1.35, -2.15),
	look_tgt: Vector3 = Vector3(0.0, 1.05, 0.0)
) -> void:
	_mode = mode_id
	if _speaker_lbl != null:
		_speaker_lbl.text = speaker_title
	_set_portrait_model(model_path, talk_anim, idle_anim, cam_pos, look_tgt)
	if not pages.is_empty():
		_pages = pages
	_btn_accept.text = accept_text
	_btn_decline.text = decline_text
	visible = true
	_show_page(0)


func open(start_at_last: bool = false) -> void:
	_mode = "elder"
	if _speaker_lbl != null:
		_speaker_lbl.text = "👴 Lão Làng"
	_set_portrait_model(ELDER_MODEL_PATH, "sit_talk", "sit_idle", Vector3(0.18, 1.15, -2.05), Vector3(0.0, 0.85, 0.0))
	_pages = [
		"Đã có rất nhiều người vào đó mà không ai trở về. Bọn ta đắp đập ngăn sông, nước dâng ngập hang ổ, nên lũ cá sấu nổi giận.",
		"Phá đập thì quân đi đỡ lún, nhưng làng sẽ mất nước tưới. Da đầu chúng lại rất dày, vũ khí thường khó mà xuyên qua.",
		"May là ta có thứ đối phó được. Nếu các cậu cứu được ông thợ rèn, ta sẽ trọng thưởng.",
	]
	_btn_accept.text = "⚔️ Giải cứu ông thợ rèn"
	_btn_decline.text = "Để sau"
	visible = true
	_show_page(_pages.size() - 1 if start_at_last else 0)


func current_mode() -> String:
	return _mode


func _show_page(idx: int) -> void:
	_page_idx = clampi(idx, 0, _pages.size() - 1)
	_rich_lbl.text = _pages[_page_idx]
	_rich_lbl.visible_ratio = 0.0
	_char_progress = 0.0
	_typing = true
	_page_lbl.text = "Trang %d/%d" % [_page_idx + 1, _pages.size()]
	var is_last := _page_idx >= _pages.size() - 1
	_btn_skip.visible = not is_last
	_btn_accept.visible = is_last
	_btn_decline.visible = is_last
	if _elder_model != null:
		CombatFX.play_anim(_elder_model, _talk_anim, true)


func skip_to_end() -> void:
	_show_page(_pages.size() - 1)
	_finish_typing()


func _finish_typing() -> void:
	_typing = false
	_rich_lbl.visible_ratio = 1.0
	if _elder_model != null:
		CombatFX.play_anim(_elder_model, _idle_anim, true)


func advance_or_finish() -> void:
	if _typing:
		_finish_typing()
		return
	if _page_idx < _pages.size() - 1:
		_show_page(_page_idx + 1)


func _process(delta: float) -> void:
	if not visible or not _typing:
		return
	var total := maxi(1, _rich_lbl.text.length())
	_char_progress += CHARS_PER_SEC * delta
	if _char_progress >= float(total):
		_finish_typing()
	else:
		_rich_lbl.visible_ratio = clampf(_char_progress / float(total), 0.0, 1.0)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			advance_or_finish()
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_SPACE:
			advance_or_finish()
			get_viewport().set_input_as_handled()
