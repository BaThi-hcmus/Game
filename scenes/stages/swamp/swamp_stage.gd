extends Node3D

const SWAMP_MAP_SCENE := preload("res://scenes/stages/swamp/swamp_map.tscn")
const GENERAL_SCENE := preload("res://scenes/general/general.tscn")
const CROC_MODEL := "res://public/game_models/assets/models/swamp_models/crocodile.glb"
const CROC_KING_MODEL := "res://public/game_models/assets/models/swamp_models/crocodile_king.glb"

var _state := SwampStageState.new()
var _map_node: Node3D = null
var _strategic_map: StrategicMap = null

var _general: General = null
var _blacksmith_node: Node3D = null
var _crocs: Array[Dictionary] = []
var _squads: Array[Dictionary] = []

var _hud_label: Label = null
var _end_panel: PanelContainer = null
var _end_label: Label = null


func _ready() -> void:
	_setup_environment()
	_map_node = SWAMP_MAP_SCENE.instantiate()
	add_child(_map_node)
	_spawn_entities()
	_setup_ui()


func _setup_environment() -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48.0, 28.0, 0.0)
	light.shadow_enabled = true
	light.light_energy = 1.05
	light.light_color = Color(1.0, 0.95, 0.85)
	add_child(light)

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.44, 0.52)
	sky_mat.sky_horizon_color = Color(0.55, 0.66, 0.60)
	sky_mat.ground_bottom_color = Color(0.14, 0.18, 0.13)
	sky_mat.ground_horizon_color = Color(0.32, 0.40, 0.32)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.45, 0.56, 0.48)
	env.fog_density = 0.004
	world_env.environment = env
	add_child(world_env)


func _instantiate_glb_or_capsule(glb_path: String, fallback_color: Color, scale_f: float = 1.0) -> Node3D:
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				inst.scale = Vector3.ONE * scale_f
				return inst
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.45 * scale_f
	cap.height = 1.4 * scale_f
	var mat := StandardMaterial3D.new()
	mat.albedo_color = fallback_color
	cap.material = mat
	mi.mesh = cap
	return mi


func _spawn_entities() -> void:
	# Spawn real General with 3rd-person orbit Camera3D & general.glb
	_general = GENERAL_SCENE.instantiate() as General
	_general.position = Vector3(0.0, 0.0, 35.0)
	add_child(_general)
	var gen_model := _instantiate_glb_or_capsule("res://assets/models/general.glb", Color(0.2, 0.6, 1.0), 1.0)
	_general.add_child(gen_model)

	# Blacksmith at mound
	_blacksmith_node = _instantiate_glb_or_capsule("res://assets/models/smelter_worker.glb", Color(0.95, 0.75, 0.2), 1.05)
	_blacksmith_node.position = SwampTerrain.MOUND_CENTER + Vector3(0.0, 0.4, 0.0)
	add_child(_blacksmith_node)

	# 3 default squads at Dock
	var squad_defs := [
		{"id": 1, "pos": Vector3(-4.0, 0.0, 33.5), "glb": "res://assets/models/soldier_infantry.glb", "type": CombatRules.UnitType.INFANTRY},
		{"id": 2, "pos": Vector3(0.0, 0.0, 32.5), "glb": "res://assets/models/soldier_archer.glb", "type": CombatRules.UnitType.ARCHER},
		{"id": 3, "pos": Vector3(4.0, 0.0, 33.5), "glb": "res://assets/models/soldier_cavalry.glb", "type": CombatRules.UnitType.CAVALRY},
	]
	for sd in squad_defs:
		var plan := TeamPlan.new(int(sd["id"]))
		plan.set_plan(TeamPlan.ActionType.BO_TRI, false, Vector3.ZERO, sd["pos"])
		plan.start_battle()
		var sq_node := Node3D.new()
		sq_node.position = sd["pos"]
		add_child(sq_node)
		# Visual cluster of 3 soldiers per squad
		for ox in [-0.9, 0.0, 0.9]:
			var sm := _instantiate_glb_or_capsule(sd["glb"], Color(0.2, 0.85, 0.3), 1.0)
			sm.position = Vector3(ox, 0.0, 0.0)
			sq_node.add_child(sm)
		_squads.append({"plan": plan, "pos": sd["pos"], "node": sq_node, "unit_type": sd["type"], "hp": 200})

	# Group A (4 crocs) & Group B (4 crocs) & Boss
	var cid := 1
	for offset in [Vector3(-2.5, 0, -2.5), Vector3(2.5, 0, -2.5), Vector3(-2.5, 0, 2.5), Vector3(2.5, 0, 2.5)]:
		var p: Vector3 = Vector3(-16.0, 0.0, 0.0) + (offset as Vector3)
		_spawn_croc(cid, 0, p, false)
		cid += 1
		var p2: Vector3 = Vector3(4.0, 0.0, 4.0) + (offset as Vector3)
		_spawn_croc(cid, 1, p2, false)
		cid += 1
	_spawn_croc(cid, 2, Vector3(6.0, 0.0, -27.0), true)


func _spawn_croc(cid: int, gid: int, pos: Vector3, is_boss: bool) -> void:
	var ai := CrocodileAI.new(cid, gid, pos, is_boss)
	var model_path := CROC_KING_MODEL if is_boss else CROC_MODEL
	var node := _instantiate_glb_or_capsule(model_path, Color(0.55, 0.1, 0.1) if is_boss else Color(0.15, 0.45, 0.15), 1.3 if is_boss else 1.0)
	node.position = pos
	add_child(node)
	_crocs.append({"ai": ai, "node": node})


func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(12, 12)
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 15)
	top_panel.add_child(_hud_label)
	layer.add_child(top_panel)

	_strategic_map = StrategicMap.new()
	_strategic_map.set_swamp_mode(true)
	_strategic_map.visible = false
	layer.add_child(_strategic_map)

	_end_panel = PanelContainer.new()
	_end_panel.visible = false
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	var vb := VBoxContainer.new()
	_end_label = Label.new()
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var back_btn := Button.new()
	back_btn.text = "⬅️ Về Trại"
	back_btn.pressed.connect(func():
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file("res://scenes/map/world.tscn")
	)
	vb.add_child(_end_label)
	vb.add_child(back_btn)
	_end_panel.add_child(vb)
	layer.add_child(_end_panel)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_M:
			if _strategic_map.visible:
				_strategic_map.close_map()
			else:
				_strategic_map.open_map()
		elif kc == KEY_1 and _squads.size() >= 1:
			(_squads[0]["plan"] as TeamPlan).deploy()
		elif kc == KEY_2 and _squads.size() >= 2:
			(_squads[1]["plan"] as TeamPlan).deploy()
		elif kc == KEY_3 and _squads.size() >= 3:
			(_squads[2]["plan"] as TeamPlan).deploy()
		elif kc == KEY_ESCAPE:
			Engine.time_scale = 1.0
			get_tree().change_scene_to_file("res://scenes/map/world.tscn")


func _process(delta: float) -> void:
	if _state.result != SwampStageState.Result.ONGOING or _general == null:
		return

	# Clamp General within swamp map & apply mud slow-down
	var gpos := _general.global_position
	gpos.x = clampf(gpos.x, SwampTerrain.MAP_MIN + 1.0, SwampTerrain.MAP_MAX - 1.0)
	gpos.z = clampf(gpos.z, SwampTerrain.MAP_MIN + 1.0, SwampTerrain.MAP_MAX - 1.0)
	gpos.y = 0.0
	_general.global_position = gpos
	var mult := SwampTerrain.speed_multiplier(CombatRules.UnitType.NONE, gpos, _state.mud_drained)
	_general.velocity.x *= mult
	_general.velocity.z *= mult

	# Escort & Blacksmith follow
	var allies := [{"id": 0, "alive_count": 1, "position": gpos}]
	_state.update_escort(allies)
	if _state.escort_squad_id == 0:
		var to_gen := gpos - _state.blacksmith_pos
		to_gen.y = 0.0
		if to_gen.length() > 2.2:
			var b_spd := SwampTerrain.effective_speed(3.0, CombatRules.UnitType.NONE, _state.blacksmith_pos, _state.mud_drained)
			_state.blacksmith_pos += to_gen.normalized() * b_spd * delta
			_blacksmith_node.position = _state.blacksmith_pos + Vector3(0.0, 0.2, 0.0)
			_blacksmith_node.look_at(gpos + Vector3(0.0, 0.2, 0.0), Vector3.UP)

	# Step Crocodiles
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		ai.step_ai(delta, [{"id": 0, "hp": _state.general_hp, "position": gpos, "last_attack_age_s": 5.0}])
		if ai.state == CrocodileAI.State.CHASE:
			var dir := (gpos - ai.position)
			dir.y = 0.0
			if dir.length() > ai.attack_range:
				ai.position += dir.normalized() * ai.current_speed(_state.mud_drained) * delta
				var cnode := c["node"] as Node3D
				cnode.position = ai.position
				cnode.look_at(gpos, Vector3.UP)

	var res := _state.evaluate_outcome()
	if res != SwampStageState.Result.ONGOING:
		_end_panel.visible = true
		if res == SwampStageState.Result.VICTORY:
			_end_label.text = "🎉 CHIẾN THẮNG! Sao: %d/3 | Thưởng: +%d Thỏi sắt" % [_state.compute_stars(), _state.reward_iron_granted]
		else:
			_end_label.text = "💀 THẤT BẠI! Thợ rèn hoặc Tướng đã gục."

	var zone_names: Array[String] = ["Đất khô", "Bến thuyền", "Đầm bùn", "Rừng tre", "Bãi đá", "Gò thợ rèn"]
	var zone_name: String = zone_names[SwampTerrain.get_zone(gpos, _state.mud_drained)]
	_hud_label.text = " Ải Đầm Lầy Cá Sấu (%s) | Kéo chuột: Xoay camera | Cuộn chuột: Zoom | WASD: Đi | [M]: Bản đồ | [ESC]: Về Trại \n Tướng HP: %d | Thợ rèn HP: %d | Hộ tống: %s " % [
		zone_name,
		_state.general_hp,
		_state.blacksmith_hp,
		"Đang đi theo" if _state.escort_squad_id >= 0 else "Chờ ở gò",
	]
