extends Node3D

## Man do hieu nang cho he Dai Quan (Buoc 0 -> Buoc 5).
## Ho tro ca che do tuong tac (nut bam) va che do CLI:
##   godot --path ... scenes/battle/stress_test.tscn -- --benchmark=baseline
##   godot --path ... scenes/battle/stress_test.tscn -- --benchmark=world_empty

const SOLDIER_MODELS := [
	"res://assets/models/soldier_infantry.glb",
	"res://assets/models/soldier_archer.glb",
	"res://assets/models/soldier_cavalry.glb",
]
const ENEMY_MODELS := [
	"res://assets/models/enemy_melee.glb",
	"res://assets/models/enemy_ranged.glb",
]

var _arena: Node3D
var _units_root: Node3D
var _cam: Camera3D
var _hud_label: Label
var _status_label: Label

var _old_soldiers: Array[Soldier] = []
var _old_enemies: Array[Enemy] = []
var _old_enemy_dicts: Array[Dictionary] = []
var _old_player_dicts: Array[Dictionary] = []
var _tgen: TerrainGen
var _grid: BaseGrid
var _world_instance: Node = null
var _army_renderer: ArmyRenderer = null
var _mm_player_count: int = 0
var _mm_enemy_count: int = 0
var _mm_time: float = 0.0
var _sim_store: UnitStore = null
var _sim_grid: SpatialGrid = null
var _sim_brain: SquadBrain = null
var _battle_sim: BattleSim = null
var _proj_mm: ProjectileMultiMesh = null
var _banners: SquadBannerHud = null
var _sim_active: bool = false
var _sim_combat_mode: bool = false
var _sim_accum: float = 0.0

var _ui_timer: float = 0.0
var _scenario_name: String = "empty_arena"


func _ready() -> void:
	_tgen = TerrainGen.new()
	_tgen.build_cache()
	_grid = BaseGrid.new()

	_setup_environment()
	_setup_arena()
	_setup_hud()

	var bench_mode := _parse_benchmark_arg()
	if bench_mode != "":
		call_deferred("_run_benchmark_suite", bench_mode)


func _parse_benchmark_arg() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--benchmark="):
			return arg.substr("--benchmark=".length())
		if arg == "--benchmark":
			return "baseline"
	return ""


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.56, 0.72, 0.88)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.84)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.far = 450.0
	_cam.position = Vector3(0.0, 42.0, 56.0)
	add_child(_cam)
	_cam.look_at(Vector3.ZERO, Vector3.UP)
	_cam.current = true


func _setup_arena() -> void:
	_arena = Node3D.new()
	_arena.name = "Arena"
	add_child(_arena)

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(160.0, 1.0, 160.0)
	col.shape = box
	body.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(col)
	_arena.add_child(body)

	var mesh := PlaneMesh.new()
	mesh.size = Vector2(160.0, 160.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.42, 0.24)
	mat.roughness = 0.92
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	_arena.add_child(mi)

	_units_root = Node3D.new()
	_units_root.name = "UnitsRoot"
	add_child(_units_root)


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	_hud_label = Label.new()
	_hud_label.text = "Stress Test Ready"
	vbox.add_child(_hud_label)

	_status_label = Label.new()
	_status_label.text = "Scenario: empty_arena"
	vbox.add_child(_status_label)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(hbox)

	_add_btn(hbox, "0 (Trống)", func(): _clear_all())
	_add_btn(hbox, "100 Cũ (50v50)", func(): _spawn_old_battle(50, 50))
	_add_btn(hbox, "300 Cũ (150v150)", func(): _spawn_old_battle(150, 150))
	_add_btn(hbox, "600 MultiMesh (300v300)", func(): _spawn_multimesh_battle(300, 300))
	_add_btn(hbox, "1000 MultiMesh (500v500)", func(): _spawn_multimesh_battle(500, 500))
	_add_btn(hbox, "600 Hành Quân (30Hz)", func(): _spawn_march_600())
	_add_btn(hbox, "600 Giao Chiến (300v300)", func(): _spawn_combat_600())


func _add_btn(parent: Control, title: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = title
	b.pressed.connect(cb)
	parent.add_child(b)


func _clear_all() -> void:
	_old_soldiers.clear()
	_old_enemies.clear()
	_old_enemy_dicts.clear()
	_old_player_dicts.clear()
	_mm_player_count = 0
	_mm_enemy_count = 0
	_sim_active = false
	_sim_combat_mode = false
	if _proj_mm != null:
		_proj_mm.sync_from_sim(null)
	if _sim_store != null:
		_sim_store.clear()
	if _army_renderer != null:
		_army_renderer.begin_frame()
		_army_renderer.commit_frame()
	for c in _units_root.get_children():
		c.queue_free()
	if _world_instance != null and is_instance_valid(_world_instance):
		_world_instance.queue_free()
		_world_instance = null
	_arena.visible = true
	_cam.current = true
	_scenario_name = "empty_arena"
	_status_label.text = "Scenario: %s" % _scenario_name


func _spawn_old_battle(player_count: int, enemy_count: int) -> void:
	_clear_all()
	_scenario_name = "old_%d" % (player_count + enemy_count)
	_status_label.text = "Scenario: %s" % _scenario_name

	for i in range(player_count):
		var utype: int = [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY][i % 3]
		var u := UnitState.new(i + 1, utype, 1, 100, 0, 0)
		var s := Soldier.new()
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.4
		col.shape = cap
		col.position = Vector3(0.0, 0.7, 0.0)
		s.add_child(col)
		s.collision_layer = 4
		s.collision_mask = 1
		s.terrain_ref = _tgen
		s.grid_ref = _grid
		s.setup(u)
		var mpath: String = SOLDIER_MODELS[i % 3]
		var mdl: Node = load(mpath).instantiate()
		s.add_child(mdl)
		var row := i / 20
		var col_i := i % 20
		s.position = Vector3(-18.0 + float(col_i) * 1.8, 0.0, 12.0 + float(row) * 1.8)
		_units_root.add_child(s)
		_old_soldiers.append(s)

	for j in range(enemy_count):
		var kind := "RANGED" if (j % 3 == 1) else "MELEE"
		var e := Enemy.new()
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.4
		col.shape = cap
		col.position = Vector3(0.0, 0.7, 0.0)
		e.add_child(col)
		e.collision_layer = 8
		e.collision_mask = 1
		e.terrain_ref = _tgen
		e.grid_ref = _grid
		var row := j / 20
		var col_i := j % 20
		var spawn_pos := Vector3(-18.0 + float(col_i) * 1.8, 0.0, -12.0 - float(row) * 1.8)
		e.setup(10000 + j, kind, spawn_pos)
		var mpath: String = ENEMY_MODELS[1 if kind == "RANGED" else 0]
		var mdl: Node = load(mpath).instantiate()
		e.add_child(mdl)
		e.position = spawn_pos
		_units_root.add_child(e)
		_old_enemies.append(e)


func _physics_process(delta: float) -> void:
	if _old_soldiers.is_empty() and _old_enemies.is_empty():
		return

	_old_enemy_dicts.clear()
	for e in _old_enemies:
		if is_instance_valid(e) and e.unit_state != null and not e.unit_state.is_down():
			_old_enemy_dicts.append({
				"id": e.unit_state.id,
				"position": e.global_position,
				"hp": e.unit_state.hp,
				"radius": 0.4,
				"returning": false,
				"unit_type": CombatRules.UnitType.ARCHER if e.kind_name == "RANGED" else CombatRules.UnitType.INFANTRY,
			})

	_old_player_dicts.clear()
	for s in _old_soldiers:
		if is_instance_valid(s) and s.unit_state != null and not s.unit_state.is_down():
			_old_player_dicts.append({
				"id": s.unit_state.id,
				"position": s.global_position,
				"hp": s.unit_state.hp,
				"radius": 0.4,
				"unit_type": s.unit_state.type,
			})

	for i in range(_old_soldiers.size()):
		var s := _old_soldiers[i]
		if is_instance_valid(s):
			s.step(delta, CombatRules.Command.ADVANCE, Vector3.ZERO, s.position, _old_enemy_dicts, false)

	for e in _old_enemies:
		if is_instance_valid(e) and e.unit_state != null and not e.unit_state.is_down():
			e.step(delta, _old_player_dicts, Vector3(0.0, 0.0, -18.0), 25.0)


func _spawn_multimesh_battle(player_count: int, enemy_count: int) -> void:
	_clear_all()
	_scenario_name = "multimesh_%d" % (player_count + enemy_count)
	_status_label.text = "Scenario: %s" % _scenario_name
	if _army_renderer == null:
		_army_renderer = ArmyRenderer.new()
		add_child(_army_renderer)
	_mm_player_count = player_count
	_mm_enemy_count = enemy_count
	_mm_time = 0.0
	_push_multimesh_demo_frame(0.0)


func _push_multimesh_demo_frame(t: float) -> void:
	if _army_renderer == null or (_mm_player_count == 0 and _mm_enemy_count == 0):
		return
	_army_renderer.begin_frame()
	for i in range(_mm_player_count):
		var col_i := i % 25
		var row := i / 25
		var px := -22.0 + float(col_i) * 1.8
		var pz := 8.0 + float(row) * 2.0
		var st := float(i % 4)
		var ph := fmod(t * 1.6 + float(i) * 0.23, 1.0) if st >= 1.5 else float(i) * 0.4
		var flash := 0.8 if (st == 2.0 and ph < 0.2) else 0.0
		_army_renderer.push_unit(i % 3, px, 0.0, pz, PI, st, ph, flash, float(i % 17) / 17.0)
	for j in range(_mm_enemy_count):
		var col_j := j % 25
		var row_j := j / 25
		var ex := -22.0 + float(col_j) * 1.8
		var ez := -8.0 - float(row_j) * 2.0
		var st_e := float((j + 1) % 4)
		var ph_e := fmod(t * 1.6 + float(j) * 0.29, 1.0) if st_e >= 1.5 else float(j) * 0.4
		_army_renderer.push_unit(3 + (j % 3), ex, 0.0, ez, 0.0, st_e, ph_e, 0.0, float(j % 19) / 19.0)
	_army_renderer.commit_frame()


func _spawn_march_600() -> void:
	_clear_all()
	_scenario_name = "movement_600"
	_status_label.text = "Scenario: %s" % _scenario_name
	if _army_renderer == null:
		_army_renderer = ArmyRenderer.new()
		add_child(_army_renderer)
	if _sim_store == null:
		_sim_store = UnitStore.new(1200)
		_sim_grid = SpatialGrid.new(1200)
		_sim_brain = SquadBrain.new()
	_sim_store.clear()
	_sim_brain.squads.clear()
	for s in range(20):
		var fac := 0 if s < 10 else 1
		var utype: int = [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY][s % 3]
		var ax := -38.0 + float(s % 10) * 8.5
		var az := 28.0 if fac == 0 else -28.0
		var sid := _sim_brain.create_squad(fac, utype, Vector3(ax, 0.0, az))
		for u in range(30):
			_sim_store.spawn_unit(fac, utype, sid, u, ax + float(u % 6) * 1.2, 0.0, az + float(u / 6) * 1.2)
		_sim_brain.set_squad_destination(sid, Vector3(ax, 0.0, -28.0 if fac == 0 else 28.0))
	_sim_active = true
	_sim_combat_mode = false
	_sim_accum = 0.0


func _spawn_combat_600() -> void:
	_clear_all()
	_scenario_name = "combat_600"
	_status_label.text = "Scenario: %s" % _scenario_name
	if _army_renderer == null:
		_army_renderer = ArmyRenderer.new()
		add_child(_army_renderer)
	if _proj_mm == null:
		_proj_mm = ProjectileMultiMesh.new()
		add_child(_proj_mm)
	if _banners == null:
		_banners = SquadBannerHud.new()
		add_child(_banners)
	if _sim_store == null:
		_sim_store = UnitStore.new(1200)
		_sim_grid = SpatialGrid.new(1200)
		_sim_brain = SquadBrain.new()
	if _battle_sim == null:
		_battle_sim = BattleSim.new(_sim_store, _sim_grid, _sim_brain)
	_battle_sim.tgen = _tgen
	_battle_sim.base_grid = _grid
	_sim_store.clear()
	_sim_brain.squads.clear()
	_battle_sim.clear_structures()
	_battle_sim.tick_count = 0

	for s in range(10):
		var utype: int = [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY][s % 3]
		var hp := 60 if utype == CombatRules.UnitType.ARCHER else (130 if utype == CombatRules.UnitType.CAVALRY else 100)
		var rng := 15.0 if utype == CombatRules.UnitType.ARCHER else (1.8 if utype == CombatRules.UnitType.CAVALRY else 1.5)
		var spd := 7.0 if utype == CombatRules.UnitType.CAVALRY else 5.5
		var cd := 1.4 if utype == CombatRules.UnitType.ARCHER else (1.2 if utype == CombatRules.UnitType.CAVALRY else 1.0)
		var ax := -36.0 + float(s) * 8.0
		var sid_p := _sim_brain.create_squad(0, utype, Vector3(ax, 0.0, 10.0), CombatRules.Command.ADVANCE)
		var sid_e := _sim_brain.create_squad(1, utype, Vector3(ax, 0.0, -10.0), CombatRules.Command.ADVANCE)
		for u in range(30):
			_sim_store.spawn_unit(0, utype, sid_p, u, ax + float(u % 6) * 1.2, 0.0, 10.0 + float(u / 6) * 1.2, PI, 1, hp, 10, rng, spd, cd)
			_sim_store.spawn_unit(1, utype, sid_e, u, ax + float(u % 6) * 1.2, 0.0, -10.0 - float(u / 6) * 1.2, 0.0, 1, hp, 10, rng, spd, cd)
		_sim_brain.set_squad_destination(sid_p, Vector3(ax, 0.0, -8.0))
		_sim_brain.set_squad_destination(sid_e, Vector3(ax, 0.0, 8.0))
	_sim_active = true
	_sim_combat_mode = true
	_sim_accum = 0.0


func _process(delta: float) -> void:
	if _sim_active and _sim_store != null:
		var dt_sim := 1.0 / 30.0
		_sim_accum += delta
		while _sim_accum >= dt_sim:
			_sim_accum -= dt_sim
			if _sim_combat_mode and _battle_sim != null:
				_battle_sim.step(dt_sim, false)
			else:
				_sim_store.save_prev_positions()
				_sim_grid.rebuild(_sim_store)
				_sim_brain.step_movement(dt_sim, _sim_store, _sim_grid, _tgen, _grid, false)
		var alpha := clampf(_sim_accum / dt_sim, 0.0, 1.0)
		_army_renderer.begin_frame()
		for i in range(_sim_store.high_water):
			if _sim_store.alive[i] == 0 and _sim_store.death_timer[i] <= 0.0:
				continue
			var rx := lerpf(_sim_store.prev_x[i], _sim_store.pos_x[i], alpha)
			var ry := lerpf(_sim_store.prev_y[i], _sim_store.pos_y[i], alpha)
			var rz := lerpf(_sim_store.prev_z[i], _sim_store.pos_z[i], alpha)
			_army_renderer.push_unit(_sim_store.visual_kind[i], rx, ry, rz, _sim_store.yaw[i], float(_sim_store.anim_state[i]), _sim_store.anim_phase[i], _sim_store.hit_flash[i], _sim_store.seed_var[i])
		_army_renderer.commit_frame()
		if _sim_combat_mode and _proj_mm != null:
			_proj_mm.sync_from_sim(_battle_sim)
		if _banners != null:
			_banners.sync_from_brain(_sim_brain, _cam.global_position, true)
	elif _mm_player_count > 0 or _mm_enemy_count > 0:
		_mm_time += delta
		_push_multimesh_demo_frame(_mm_time)
	_ui_timer += delta
	if _ui_timer >= 0.4:
		_ui_timer = 0.0
		_refresh_hud()


func _refresh_hud() -> void:
	var fps := Engine.get_frames_per_second()
	var frame_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var tris := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	_hud_label.text = (
		"FPS: %d | Frame: %.1f ms | Physics: %.1f ms\n" % [fps, frame_ms, phys_ms]
		+ "Draw Calls: %d | Primitives: %d | Nodes: %d | RAM: %.1f MB" % [dc, tris, nodes, mem_mb]
	)


func _run_benchmark_suite(mode: String) -> void:
	if mode == "baseline":
		await _measure_scenario("empty_arena", func(): _clear_all(), 1.2, 60)
		await _measure_scenario("old_100", func(): _spawn_old_battle(50, 50), 1.5, 60)
		await _measure_scenario("old_300", func(): _spawn_old_battle(150, 150), 1.5, 60)
	elif mode == "multimesh" or mode == "multimesh_600":
		await _measure_scenario("multimesh_600", func(): _spawn_multimesh_battle(300, 300), 1.5, 90)
		await _measure_scenario("multimesh_1000", func(): _spawn_multimesh_battle(500, 500), 1.5, 90)
		await _capture_multimesh_poses()
	elif mode == "movement_600":
		await _measure_scenario("movement_600", func(): _spawn_march_600(), 1.5, 90)
	elif mode == "combat_600":
		await _measure_scenario("combat_600", func(): _spawn_combat_600(), 1.5, 90)
	elif mode == "siege_p99":
		await _measure_scenario("siege_p99", func(): _spawn_combat_600(), 2.0, 240)
	elif mode == "world_empty":
		await _measure_world_empty()
	get_tree().quit(0)


func _measure_scenario(label: String, setup_fn: Callable, warmup_s: float, sample_frames: int) -> void:
	setup_fn.call()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(warmup_s * 1000.0):
		await get_tree().process_frame

	var frame_times_ms: Array[float] = []
	var dc_sum := 0.0
	var tri_sum := 0.0
	var phys_sum := 0.0
	var prev_us := Time.get_ticks_usec()
	for _i in range(sample_frames):
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		frame_times_ms.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us
		dc_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		tri_sum += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		phys_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0

	var avg_ms := 0.0
	for ft in frame_times_ms:
		avg_ms += ft
	avg_ms /= maxf(1.0, float(frame_times_ms.size()))
	var sorted_ms := frame_times_ms.duplicate()
	sorted_ms.sort()
	var p95_idx := clampi(int(floor(float(sorted_ms.size()) * 0.95)), 0, sorted_ms.size() - 1)
	var avg_fps := 1000.0 / maxf(0.01, avg_ms)
	var avg_dc := int(round(dc_sum / float(sample_frames)))
	var avg_tris := int(round(tri_sum / float(sample_frames)))
	var avg_phys := phys_sum / float(sample_frames)
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	print("BENCH_RESULT|%s|%.1f|%.2f|%.2f|%d|%d|%d" % [label, avg_fps, sorted_ms[p95_idx], avg_phys, avg_dc, avg_tris, nodes])


func _measure_world_empty() -> void:
	_clear_all()
	_arena.visible = false
	var world_scene: PackedScene = load("res://scenes/map/world.tscn")
	_world_instance = world_scene.instantiate()
	add_child(_world_instance)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25 * 1000:
		await get_tree().process_frame
	await _measure_scenario("world_empty", func(): pass, 1.0, 60)


func _capture_multimesh_poses() -> void:
	_clear_all()
	if _army_renderer == null:
		_army_renderer = ArmyRenderer.new()
		add_child(_army_renderer)
	_army_renderer.begin_frame()
	for k in range(6):
		for st in range(4):
			var px := -4.5 + float(st) * 3.0
			var pz := -4.0 + float(k) * 2.2
			var ph := 0.55 if st >= 2 else 0.7
			var fl := 0.65 if st == 2 else 0.0
			_army_renderer.push_unit(k, px, 0.0, pz, 0.0, float(st), ph, fl, 0.5)
	_army_renderer.commit_frame()
	_cam.position = Vector3(0.0, 8.5, 13.5)
	_cam.look_at(Vector3(0.0, 0.8, 1.5), Vector3.UP)
	for _f in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/shot")
	get_viewport().get_texture().get_image().save_png("/tmp/shot/mm_poses.png")
	print("SAVED_POSES_SHOT|/tmp/shot/mm_poses.png")
