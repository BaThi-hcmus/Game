class_name AuthOverlay
extends CanvasLayer

signal authenticated(username: String, save_path: String)

var _username: String = ""
var _password: String = ""
var _active_field: int = 0 # 0 = username, 1 = password

var _user_btn: Button
var _pass_btn: Button
var _msg_label: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_ime_active(false)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.07, 0.12, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(400, 290)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "⚔️ ĐĂNG NHẬP / ĐĂNG KÝ TÀI KHOẢN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(title)

	_user_btn = Button.new()
	_user_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_user_btn.focus_mode = Control.FOCUS_NONE
	_user_btn.pressed.connect(func(): _active_field = 0; _refresh_fields())
	vbox.add_child(_user_btn)

	_pass_btn = Button.new()
	_pass_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_pass_btn.focus_mode = Control.FOCUS_NONE
	_pass_btn.pressed.connect(func(): _active_field = 1; _refresh_fields())
	vbox.add_child(_pass_btn)

	_msg_label = Label.new()
	_msg_label.modulate = Color(1.0, 0.4, 0.4)
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_msg_label)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 10)
	var b_login := Button.new()
	b_login.text = "Đăng nhập"
	b_login.focus_mode = Control.FOCUS_NONE
	b_login.pressed.connect(_on_login)
	var b_reg := Button.new()
	b_reg.text = "Đăng ký"
	b_reg.focus_mode = Control.FOCUS_NONE
	b_reg.pressed.connect(_on_register)
	var b_guest := Button.new()
	b_guest.text = "Chơi Khách"
	b_guest.focus_mode = Control.FOCUS_NONE
	b_guest.pressed.connect(_on_guest)
	btns.add_child(b_login)
	btns.add_child(b_reg)
	btns.add_child(b_guest)
	vbox.add_child(btns)

	_refresh_fields()


func _refresh_fields() -> void:
	var u_cur := " |" if _active_field == 0 else ""
	var p_cur := " |" if _active_field == 1 else ""
	_user_btn.text = "👤 Tên: " + (_username + u_cur if _username != "" or _active_field == 0 else "(nhấn để nhập 3-20 ký tự)")
	var masked := "*".repeat(_password.length())
	_pass_btn.text = "🔒 Mật khẩu: " + (masked + p_cur if masked != "" or _active_field == 1 else "(nhấn để nhập ≥4 ký tự)")


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	var ke := event as InputEventKey
	if ke.keycode == KEY_TAB:
		_active_field = 1 - _active_field
		_refresh_fields()
		get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
		_on_login()
		get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_BACKSPACE:
		if _active_field == 0 and _username.length() > 0:
			_username = _username.substr(0, _username.length() - 1)
		elif _active_field == 1 and _password.length() > 0:
			_password = _password.substr(0, _password.length() - 1)
		_refresh_fields()
		get_viewport().set_input_as_handled()
		return
	if ke.unicode >= 32 and ke.unicode <= 126:
		var ch := char(ke.unicode)
		if _active_field == 0 and _username.length() < 20:
			_username += ch
		elif _active_field == 1 and _password.length() < 32:
			_password += ch
		_refresh_fields()
		get_viewport().set_input_as_handled()


func _on_login() -> void:
	var res := AccountManager.login(_username.strip_edges(), _password)
	if not res["ok"]:
		_msg_label.text = res["error"]
		return
	authenticated.emit(res["username"], res["save_path"])
	queue_free()


func _on_register() -> void:
	var res := AccountManager.register(_username.strip_edges(), _password)
	if not res["ok"]:
		_msg_label.text = res["error"]
		return
	authenticated.emit(res["username"], res["save_path"])
	queue_free()


func _on_guest() -> void:
	authenticated.emit("Khách", "")
	queue_free()
