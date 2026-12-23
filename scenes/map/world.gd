class_name World
extends Node3D

const CAMP_CENTER := Vector3.ZERO
const CAMP_RADIUS := 8.0

var economy: Economy = Economy.new()
var army: Army = Army.new()
var expedition: Expedition
var stockpile: Stockpile = Stockpile.new()
var construction: Construction = Construction.new()
var harvest: Harvest = Harvest.new()
var battle_tracker: BattleTracker = BattleTracker.new()
var army_controller: ArmyController = ArmyController.new()
var sfx: SoundFX = SoundFX.new()
var was_in_camp: bool = true

@onready var general: General = get_node_or_null("General")
@onready var hud: HUD = get_node_or_null("HUD")

var _soldier_nodes: Array[Soldier] = []
var _camps: Array[EnemyCamp] = []
var _chests: Dictionary = {}
var _resource_nodes: Array[Dictionary] = []
var _woodcutters: Array[Dictionary] = []
var _miners: Array[Dictionary] = []
var _watchtowers: Array[Dictionary] = []
var _gates: Array[Dictionary] = []
var _has_sawmill: bool = false
var _has_ore_storage: bool = false
var _sawmill_pos: Vector3 = Vector3.ZERO
var _ore_storage_pos: Vector3 = Vector3.ZERO
var _placing_type: String = ""
var _placing_rot: int = 0
var _ghost_node: Node3D = null
var _building_nodes: Dictionary = {}
var _workshops: Dictionary = {
	"plank": Workshop.new("plank", 1),
	"stone_block": Workshop.new("stone_block", 1),
	"iron_ingot": Workshop.new("iron_ingot", 1),
}
var _workshop_workers: Dictionary = {}
var _edit_mode: bool = false
var _selected_bid: int = -1
var _moving_bid: int = -1
var _drag_wall_start: Vector2i = Vector2i(-1, -1)
var _prev_edit_keys: Dictionary = {}
var _tgen: TerrainGen = null
var _day_night: DayNight = DayNight.new()
var _sky_mat: ProceduralSkyMaterial = null
var _sun_light: DirectionalLight3D = null
var _clouds: Array[MeshInstance3D] = []
var _next_enemy_id: int = 100
var _current_user: String = "Khách"
var _save_path: String = ""


func _ready() -> void:
	add_child(army_controller)
	add_child(sfx)
	expedition = Expedition.new(economy, army)
	battle_tracker.battle_ended.connect(_on_battle_ended)
	expedition.returned.connect(_on_returned_to_camp)
	expedition.defeated.connect(_on_defeated)
	expedition.victory.connect(_on_victory)

	if hud != null:
		economy.gold_changed.connect(hud.on_gold_changed)
		army_controller.command_changed.connect(hud.on_command_changed)
		army.army_changed.connect(func(): hud.on_army_changed(army))
		hud.buy_sawmill_pressed.connect(_on_buy_sawmill)
		hud.buy_woodcutter_pressed.connect(_on_buy_woodcutter)
		hud.buy_ore_storage_pressed.connect(_on_buy_ore_storage)
		hud.buy_miner_pressed.connect(_on_buy_miner)
		hud.recruit_pressed.connect(_on_recruit_pressed)
		hud.select_building_pressed.connect(_on_select_building)
		hud.toggle_edit_mode_pressed.connect(_on_toggle_edit_mode)
		hud.edit_rotate_pressed.connect(_on_edit_rotate)
		hud.edit_move_pressed.connect(_on_edit_move)
		hud.edit_upgrade_pressed.connect(_on_edit_upgrade)
		hud.edit_delete_pressed.connect(_on_edit_delete)
		hud.craft_pressed.connect(_on_craft_pressed)

	if general != null:
		general.position = Vector3(0, 0.2, 6.0)
	_spawn_environment_models()
	_spawn_initial_army()
	_spawn_camps()
	_spawn_chests()
	_spawn_resource_nodes()

	if hud != null:
		hud.on_gold_changed(economy.banked, economy.pending)
		hud.on_army_changed(army)
		hud.on_command_changed(army_controller.current_command)

	# Auto-login as account "thi" for quick playtesting with saved progress
	if not AccountManager.login("thi", "huynhbathi2006@")["ok"]:
		AccountManager.register("thi", "huynhbathi2006@")
	_on_authenticated("thi", AccountManager.save_path_for("thi"))


func _spawn_environment_models() -> void:
	if general != null:
		var m := _attach_glb(general, "res://assets/models/general.glb")
		if m != null:
			m.name = "Model"
	_place_glb("res://assets/models/camp_zone_ring.glb", CAMP_CENTER)
	var th := _place_glb("res://assets/models/town_hall_lv1.glb", CAMP_CENTER)
	_building_nodes[1] = th
	_add_box_collider(th, Vector3(6.0, 4.0, 6.0))
	_place_glb("res://assets/models/camp_fire.glb", Vector3(5.5, 0, -3.5))
	_place_glb("res://assets/models/camp_banner.glb", Vector3(0, 0, -7.0))
	_place_glb("res://assets/models/boss_lair.glb", Vector3(0, _ground_y(0, -170), -170.0))
	_build_monster_fortresses()
	_spawn_rich_world_props()
	var ground_node := get_node_or_null("Ground")
	if ground_node != null:
		ground_node.queue_free()
	var wcfg := {}
	if FileAccess.file_exists("res://config/world.json"):
		wcfg = JSON.parse_string(FileAccess.open("res://config/world.json", FileAccess.READ).get_as_text())
	var tgen := TerrainGen.new(wcfg, int(wcfg.get("seed", 20261223)))
	_tgen = tgen
	var tview := TerrainView.new()
	add_child(tview)
	tview.build(tgen)


func _spawn_initial_army() -> void:
	for i in range(5):
		_create_soldier(army.add_unit(CombatRules.UnitType.INFANTRY))
	for i in range(3):
		_create_soldier(army.add_unit(CombatRules.UnitType.ARCHER))


func _create_soldier(u: UnitState) -> void:
	if u == null:
		return
	var s := Soldier.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.4
	col.shape = cap
	col.position = Vector3(0, 0.7, 0)
	s.add_child(col)
	s.collision_layer = 4
	s.collision_mask = 1
	s.setup(u)
	var model_path := "res://assets/models/soldier_infantry.glb"
	if u.type == CombatRules.UnitType.ARCHER:
		model_path = "res://assets/models/soldier_archer.glb"
	elif u.type == CombatRules.UnitType.CAVALRY:
		model_path = "res://assets/models/soldier_cavalry.glb"
	_attach_glb(s, model_path)
	s.attacked.connect(_on_soldier_attacked)
	add_child(s)
	s.global_position = Vector3(randf_range(-2, 2), 0, randf_range(1, 3))
	_soldier_nodes.append(s)


func _spawn_camps() -> void:
	_create_camp(Vector3(0, 0, -55), 8, 0, false)
	_create_camp(Vector3(-85, 0, -100), 10, 6, false)
	_create_camp(Vector3(85, 0, -110), 14, 10, false)
	_create_camp(Vector3(0, 0, -170), 6, 4, true)


func _create_camp(center: Vector3, melee_count: int, ranged_count: int, has_boss: bool) -> void:
	var camp := EnemyCamp.new()
	camp.is_boss_camp = has_boss
	add_child(camp)
	camp.enemy_down.connect(_on_enemy_down)
	if not has_boss:
		_place_glb("res://assets/models/monster_totem.glb", Vector3(center.x, _ground_y(center.x, center.z), center.z))
	if has_boss:
		_add_enemy_to_camp(camp, "BOSS", center)
	for i in range(melee_count):
		var offset := Vector3(cos(i * 0.8) * 3.0, 0, sin(i * 0.8) * 3.0)
		_add_enemy_to_camp(camp, "MELEE", center + offset)
	for i in range(ranged_count):
		var offset := Vector3(cos(i * 1.1) * 4.5, 0, sin(i * 1.1) * 4.5)
		_add_enemy_to_camp(camp, "RANGED", center + offset)
	_camps.append(camp)


func _add_enemy_to_camp(camp: EnemyCamp, kind: String, pos: Vector3) -> void:
	pos.y = _ground_y(pos.x, pos.z)
	var e := Enemy.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.5 if kind == "BOSS" else 0.4
	cap.height = 2.4 if kind == "BOSS" else 1.4
	col.shape = cap
	col.position = Vector3(0, cap.height * 0.5, 0)
	e.add_child(col)
	e.collision_layer = 8
	e.collision_mask = 1
	e.setup(_next_enemy_id, kind, pos)
	_next_enemy_id += 1
	var model_path := "res://assets/models/enemy_melee.glb"
	if kind == "RANGED":
		model_path = "res://assets/models/enemy_ranged.glb"
	elif kind == "BOSS":
		model_path = "res://assets/models/enemy_boss.glb"
	_attach_glb(e, model_path)
	e.attacked.connect(_on_enemy_attacked)
	camp.add_enemy(e)


func _ground_y(x: float, z: float) -> float:
	if _tgen == null:
		return 0.0
	return roundf(_tgen.height_at(x, z))


func _spawn_chests() -> void:
	var p1 := Vector3(-45, _ground_y(-45, -50), -50)
	var p2 := Vector3(95, _ground_y(95, -70), -70)
	_chests["chest_1"] = {"pos": p1, "node": _place_glb("res://assets/models/treasure_chest.glb", p1)}
	_add_box_collider(_chests["chest_1"]["node"], Vector3(1.0, 1.0, 1.0))
	_chests["chest_2"] = {"pos": p2, "node": _place_glb("res://assets/models/treasure_chest.glb", p2)}
	_add_box_collider(_chests["chest_2"]["node"], Vector3(1.0, 1.0, 1.0))


func _spawn_resource_nodes() -> void:
	var layout := ResourceLayout.generate(20261223, _tgen, {})
	for item in layout:
		var pos: Vector3 = item["pos"]
		pos.y = _ground_y(pos.x, pos.z)
		var model_path := "res://assets/models/resource_tree.glb"
		if item["type"] == "stone":
			model_path = "res://assets/models/resource_rock.glb"
		elif item["type"] == "iron_ore":
			model_path = "res://assets/models/resource_iron.glb"
		var n := _place_glb(model_path, pos)
		_add_box_collider(n, Vector3(1.2, 2.5, 1.2))
		_resource_nodes.append({"type": item["type"], "pos": pos, "remaining": item["remaining"], "node": n})


func _physics_process(delta: float) -> void:
	if general == null:
		return

	if Input.is_action_just_pressed("cmd_advance"):
		army_controller.set_command(CombatRules.Command.ADVANCE)
		sfx.play("advance")
	elif Input.is_action_just_pressed("cmd_hold"):
		army_controller.set_command(CombatRules.Command.HOLD)
		sfx.play("hold")
	elif Input.is_action_just_pressed("cmd_retreat"):
		army_controller.set_command(CombatRules.Command.RETREAT)
		sfx.play("retreat")
	elif Input.is_action_just_pressed("barracks"):
		if hud != null:
			hud.toggle_shop()
	elif Input.is_action_just_pressed("interact"):
		_try_open_nearby_chest()
	elif Input.is_action_just_pressed("attack") and get_viewport().gui_get_hovered_control() == null:
		if _placing_type != "":
			if _placing_type.begins_with("wall_"):
				_drag_wall_start = _hovered_grid_cell()
			else:
				_confirm_place_building()
		elif _edit_mode:
			if _moving_bid > 0:
				_confirm_move_building()
			else:
				_select_building_at_cursor()
		else:
			sfx.play("sword")
			CombatFX.play_anim(general, "attack", true)
			var hit_id := general.try_attack(general.facing, _gather_enemy_dicts())
			if hit_id >= 0:
				for camp in _camps:
					for e in camp.enemies:
						if e.unit_state.id == hit_id:
							e.take_damage(General.BASE_DAMAGE)
							_play_hit_fx(e, general.global_position)
							CombatFX.spawn_damage_number(self, e.global_position, General.BASE_DAMAGE, Color(1.0, 0.85, 0.2))
							CombatFX.spawn_hit_sparks(self, e.global_position, Color(1.0, 0.85, 0.3))
							CombatFX.update_overhead_hp(e, e.unit_state.hp, e.unit_state.max_hp)
							if e.unit_state.is_down():
								e.visible = false
							break
	elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _drag_wall_start.x >= 0 and _placing_type.begins_with("wall_"):
		_confirm_drag_walls(_drag_wall_start, _hovered_grid_cell())
		_drag_wall_start = Vector2i(-1, -1)
	elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or _just_pressed_key(KEY_ESCAPE):
		if _placing_type != "":
			_cancel_place_building()
		elif _moving_bid > 0:
			_cancel_move_building()
		elif _edit_mode:
			_on_toggle_edit_mode()
	elif _just_pressed_key(KEY_R):
		if _placing_type != "":
			_placing_rot = 90 if _placing_rot == 0 else 0
			if _ghost_node != null: _ghost_node.rotation_degrees.y = float(_placing_rot)
		elif _edit_mode and _selected_bid > 0:
			_on_edit_rotate()
	elif _edit_mode and _selected_bid > 0:
		if _just_pressed_key(KEY_M): _on_edit_move()
		elif _just_pressed_key(KEY_U): _on_edit_upgrade()
		elif _just_pressed_key(KEY_X) or _just_pressed_key(KEY_DELETE): _on_edit_delete()

	_update_building_ghost()

	var enemy_dicts := _gather_enemy_dicts()
	var enemy_near := false
	for ed in enemy_dicts:
		if ed["hp"] > 0 and general.global_position.distance_to(ed["position"]) <= 20.0:
			enemy_near = true
			break
	battle_tracker.update(delta, enemy_near)

	var player_dicts := _gather_player_dicts()
	var boss_hp := 0
	var boss_max := 1500
	var show_boss := false
	for camp in _camps:
		camp.step(delta, player_dicts, CAMP_CENTER, CAMP_RADIUS)
		for e in camp.enemies:
			if e.is_boss and not e.unit_state.is_down() and general.global_position.distance_to(e.global_position) <= 35.0:
				boss_hp = e.unit_state.hp
				boss_max = e.unit_state.max_hp
				show_boss = true
	if hud != null:
		hud.set_boss_hp(boss_hp, boss_max, show_boss)

	var idx_by_type := {0: 0, 1: 0, 2: 0, 3: 0}
	for s in _soldier_nodes:
		var t := s.unit_state.type
		var idx: int = idx_by_type.get(t, 0)
		idx_by_type[t] = idx + 1
		var slot := ArmyController.formation_slot(t, idx, general.global_position, general.move_heading)
		s.step(delta, army_controller.current_command, general.global_position, slot, enemy_dicts, general.unit_state.is_down())

	check_camp_entry(general.global_position)
	_step_woodcutters(delta)
	_step_miners(delta)
	_step_watchtowers(delta)
	_step_workshops(delta)
	_step_gates()
	_step_sky_and_clouds(delta)

	sfx.step_march(delta, general.velocity.length_squared() > 0.1)
	var gen_moving := Vector2(general.velocity.x, general.velocity.z).length_squared() > 0.1
	CombatFX.play_anim(general, "walk-loop" if gen_moving else "idle-loop")
	for s in _soldier_nodes:
		if s.visible:
			var smov := Vector2(s.velocity.x, s.velocity.z).length_squared() > 0.1
			CombatFX.play_anim(s, "walk-loop" if smov else "idle-loop")
	for camp in _camps:
		for e in camp.enemies:
			if e.visible:
				var emov := Vector2(e.velocity.x, e.velocity.z).length_squared() > 0.1
				CombatFX.play_anim(e, "walk-loop" if emov else "idle-loop")
	_step_resource_respawns(delta)


func _gather_enemy_dicts() -> Array:
	var arr: Array = []
	for camp in _camps:
		for e in camp.enemies:
			arr.append({
				"id": e.unit_state.id,
				"position": e.global_position,
				"radius": e.body_radius,
				"hp": e.unit_state.hp,
				"type": e.unit_state.type,
				"returning": e.state == Enemy.State.RETURN,
			})
	return arr


func _gather_player_dicts() -> Array:
	var arr: Array = []
	if general != null:
		arr.append({
			"id": 0,
			"position": general.global_position,
			"radius": 0.4,
			"hp": general.unit_state.hp,
			"type": CombatRules.UnitType.NONE,
		})
	for s in _soldier_nodes:
		arr.append({
			"id": s.unit_state.id,
			"position": s.global_position,
			"radius": 0.4,
			"hp": s.unit_state.hp,
			"type": s.unit_state.type,
		})
	return arr


func _on_soldier_attacked(target_id: int, amount: int) -> void:
	for camp in _camps:
		for e in camp.enemies:
			if e.unit_state.id == target_id:
				var attacker_pos := general.global_position if general != null else e.global_position
				for s in _soldier_nodes:
					if s.current_target_id == target_id:
						attacker_pos = s.global_position
						CombatFX.play_anim(s, "attack", true)
						if s.unit_state.type == CombatRules.UnitType.ARCHER:
							_spawn_arrow(s.global_position, e.global_position)
							sfx.play("bow")
						else:
							_play_swing_fx(s)
							sfx.play("sword")
						break
				e.take_damage(amount)
				_play_hit_fx(e, attacker_pos)
				CombatFX.spawn_damage_number(self, e.global_position, amount, Color(1.0, 0.85, 0.2))
				CombatFX.spawn_hit_sparks(self, e.global_position, Color(1.0, 0.85, 0.3))
				CombatFX.update_overhead_hp(e, e.unit_state.hp, e.unit_state.max_hp)
				if e.unit_state.is_down():
					e.visible = false
				return


func _on_enemy_attacked(target_id: int, amount: int) -> void:
	var target_pos := general.global_position if (target_id == 0 and general != null) else Vector3.ZERO
	if target_id != 0:
		for s in _soldier_nodes:
			if s.unit_state.id == target_id:
				target_pos = s.global_position
				break
	for camp in _camps:
		for e in camp.enemies:
			if not e.unit_state.is_down() and e.unit_state.type == CombatRules.UnitType.ARCHER and e.state == Enemy.State.ATTACK:
				if e.global_position.distance_to(target_pos) <= e.attack_range + 1.0:
					_spawn_arrow(e.global_position, target_pos)
					break

	if target_id == 0 and general != null:
		general.unit_state.take_damage(amount)
		_play_hit_fx(general, general.global_position - general.facing)
		CombatFX.spawn_damage_number(self, general.global_position, amount, Color(1.0, 0.25, 0.25))
		CombatFX.spawn_hit_sparks(self, general.global_position, Color(1.0, 0.3, 0.2))
		if hud != null:
			hud.on_general_hp_changed(general.unit_state.hp, general.unit_state.max_hp)
		if general.unit_state.is_down():
			expedition.general_down()
		return
	for s in _soldier_nodes:
		if s.unit_state.id == target_id:
			s.unit_state.take_damage(amount)
			_play_hit_fx(s, s.global_position)
			CombatFX.spawn_damage_number(self, s.global_position, amount, Color(1.0, 0.25, 0.25))
			CombatFX.spawn_hit_sparks(self, s.global_position, Color(1.0, 0.3, 0.2))
			CombatFX.update_overhead_hp(s, s.unit_state.hp, s.unit_state.max_hp)
			if s.unit_state.is_down():
				s.visible = false
			if hud != null:
				hud.on_army_changed(army)
			return


func _on_enemy_down(_id: int, gold: int) -> void:
	economy.add_pending(gold)


func _try_open_nearby_chest() -> void:
	for cid in _chests.keys():
		if general.global_position.distance_to(_chests[cid]["pos"]) <= 2.0:
			if expedition.open_chest(cid) and hud != null:
				sfx.play("gold")
				hud.set_hint("Đã mở rương!")
			return


func _on_battle_ended() -> void:
	if general != null:
		general.unit_state.restore()
		if hud != null:
			hud.on_general_hp_changed(general.unit_state.hp, general.unit_state.max_hp)
	for camp in _camps:
		camp.on_battle_ended()


func _on_returned_to_camp() -> void:
	army.restore_all()
	for s in _soldier_nodes:
		if not s.visible:
			s.global_position = CAMP_CENTER + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
		s.visible = true
	for camp in _camps:
		if not camp.is_boss_camp or not expedition.boss_defeated:
			camp.respawn_all()
		for e in camp.enemies:
			e.visible = not e.unit_state.is_down()
	_auto_save()


func _on_defeated() -> void:
	if general != null:
		general.global_position = CAMP_CENTER
		general.unit_state.restore()
		if hud != null:
			hud.on_general_hp_changed(general.unit_state.hp, general.unit_state.max_hp)
	for camp in _camps:
		camp.respawn_all()


func _on_victory() -> void:
	if hud != null:
		hud.set_hint("CHIẾN THẮNG! Đã hạ trùm!")


func check_camp_entry(general_pos: Vector3) -> void:
	var in_camp := general_pos.distance_to(CAMP_CENTER) <= CAMP_RADIUS
	if in_camp and not was_in_camp:
		stockpile.bank_pending()
		army.restore_all()
		for s in _soldier_nodes:
			if not s.visible:
				s.global_position = CAMP_CENTER + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
			s.visible = true
		if not battle_tracker.in_battle():
			expedition.return_to_camp()
	was_in_camp = in_camp


func _on_buy_sawmill() -> void:
	if _has_sawmill:
		if hud != null: hud.set_hint("Đã có Nhà máy gỗ!")
		return
	if economy.banked < 60:
		if hud != null: hud.set_hint("Thiếu vàng (cần 60 Vàng)!")
		return
	_on_select_building("sawmill")


func _on_buy_woodcutter() -> void:
	if economy.spend(30):
		var wc := _place_glb("res://assets/models/woodcutter.glb", _sawmill_pos + Vector3(0, 0, 2))
		_woodcutters.append({"node": wc, "state": "TO_TREE", "timer": 0.0, "carry": 0})
		sfx.play("gold")
		if hud != null: hud.set_hint("Đã thuê thêm 1 Tiều phu!")
		_auto_save()
	elif hud != null:
		hud.set_hint("Thiếu vàng (cần 30 Vàng)!")


func _steer_worker_step(n: Node3D, dir: Vector3, speed: float, delta: float) -> void:
	var cur_y := _ground_y(n.global_position.x, n.global_position.z)
	var chosen := dir
	var probe := n.global_position + dir * 1.5
	if _ground_y(probe.x, probe.z) - cur_y > 1.2:
		for deg in [45.0, -45.0, 90.0, -90.0]:
			var cand := dir.rotated(Vector3.UP, deg_to_rad(deg))
			var cp := n.global_position + cand * 1.5
			if _ground_y(cp.x, cp.z) - cur_y <= 1.2:
				chosen = cand
				break
	n.look_at(n.global_position + chosen, Vector3.UP)
	n.global_position += chosen * speed * delta


func _step_woodcutters(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.015
	for wc in _woodcutters:
		var n: Node3D = wc["node"]
		if n == null: continue
		if wc["state"] == "TO_TREE":
			var target_rn: Dictionary = {}
			for rn in _resource_nodes:
				if rn["type"] == "wood" and rn["remaining"] > 0:
					target_rn = rn
					break
			if target_rn.is_empty():
				n.position.y = 0.0
				continue
			var target_pos: Vector3 = target_rn["pos"]
			var diff := target_pos - n.global_position
			diff.y = 0
			if diff.length() <= 1.5:
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				CombatFX.play_anim(n, "chop")
				var tree_node: Node3D = target_rn.get("node")
				if tree_node != null and target_rn["remaining"] > 0:
					tree_node.rotation.z = sin(Time.get_ticks_msec() * 0.035) * 0.08
				wc["timer"] += delta
				if wc["timer"] >= 2.0:
					wc["timer"] = 0.0
					if tree_node != null:
						tree_node.rotation.z = 0.0
					wc["carry"] = mini(5, target_rn["remaining"])
					target_rn["remaining"] -= wc["carry"]
					if target_rn["remaining"] <= 0:
						_deplete_resource_node(target_rn)
					wc["state"] = "TO_MILL"
			else:
				_steer_worker_step(n, diff.normalized(), 4.5, delta)
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				CombatFX.play_anim(n, "walk")
		elif wc["state"] == "TO_MILL":
			var diff := _sawmill_pos - n.global_position
			diff.y = 0
			if diff.length() <= 1.5:
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				stockpile.add_stored("wood", wc["carry"])
				wc["carry"] = 0
				wc["state"] = "TO_TREE"
				if hud != null:
					hud.wood_stored = stockpile.stored("wood")
					hud._refresh()
			else:
				_steer_worker_step(n, diff.normalized(), 4.5, delta)
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				CombatFX.play_anim(n, "carry_walk")


func _on_buy_ore_storage() -> void:
	if _has_ore_storage:
		if hud != null: hud.set_hint("Đã có Kho quặng & đá!")
		return
	if economy.banked < 60:
		if hud != null: hud.set_hint("Thiếu vàng (cần 60 Vàng)!")
		return
	_on_select_building("ore_storage")


func _on_buy_miner() -> void:
	if economy.spend(35):
		var m := _place_glb("res://assets/models/miner.glb", _ore_storage_pos + Vector3(0, 0, 2))
		_miners.append({"node": m, "state": "TO_ORE", "timer": 0.0, "carry": 0, "res": "stone"})
		sfx.play("gold")
		if hud != null: hud.set_hint("Đã thuê thêm 1 Thợ mỏ!")
		_auto_save()
	elif hud != null:
		hud.set_hint("Thiếu vàng (cần 35 Vàng)!")


func _step_miners(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.015
	for m in _miners:
		var n: Node3D = m["node"]
		if n == null: continue
		if m["state"] == "TO_ORE":
			var target_rn: Dictionary = {}
			for rn in _resource_nodes:
				if (rn["type"] == "stone" or rn["type"] == "iron_ore") and rn["remaining"] > 0:
					target_rn = rn
					break
			if target_rn.is_empty():
				n.position.y = 0.0
				continue
			var target_pos: Vector3 = target_rn["pos"]
			var diff := target_pos - n.global_position
			diff.y = 0
			if diff.length() <= 1.5:
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				CombatFX.play_anim(n, "mine")
				m["timer"] += delta
				if m["timer"] >= 2.5:
					m["timer"] = 0.0
					m["carry"] = mini(5, target_rn["remaining"])
					m["res"] = target_rn["type"]
					target_rn["remaining"] -= m["carry"]
					if target_rn["remaining"] <= 0:
						_deplete_resource_node(target_rn)
					m["state"] = "TO_STORAGE"
			else:
				_steer_worker_step(n, diff.normalized(), 4.5, delta)
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				CombatFX.play_anim(n, "walk")
		elif m["state"] == "TO_STORAGE":
			var diff := _ore_storage_pos - n.global_position
			diff.y = 0
			if diff.length() <= 1.5:
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				stockpile.add_stored(m["res"], m["carry"])
				m["carry"] = 0
				m["state"] = "TO_ORE"
				if hud != null:
					hud.stone_stored = stockpile.stored("stone")
					hud.iron_stored = stockpile.stored("iron_ore")
					hud._refresh()
			else:
				_steer_worker_step(n, diff.normalized(), 4.5, delta)
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				CombatFX.play_anim(n, "carry_walk")


func _deplete_resource_node(rn: Dictionary) -> void:
	rn["respawn_timer"] = 15.0
	var node: Node3D = rn.get("node")
	if node == null or not node.is_inside_tree():
		return
	var tw := create_tween()
	if rn["type"] == "wood":
		tw.tween_property(node, "rotation:z", PI * 0.5, 0.45)
	else:
		tw.tween_property(node, "scale", Vector3.ZERO, 0.35)
	tw.tween_callback(func(): node.visible = false)


func _step_resource_respawns(delta: float) -> void:
	for rn in _resource_nodes:
		if rn["remaining"] <= 0 and rn.has("respawn_timer"):
			rn["respawn_timer"] -= delta
			if rn["respawn_timer"] <= 0.0:
				rn.erase("respawn_timer")
				rn["remaining"] = 30 if rn["type"] == "iron_ore" else 40
				var node: Node3D = rn.get("node")
				if node != null:
					node.rotation = Vector3.ZERO
					node.scale = Vector3.ONE
					node.visible = true


func _on_recruit_pressed(unit_type: int) -> void:
	if Barracks.recruit(unit_type, economy, army):
		var units := army.get_units()
		_create_soldier(units[units.size() - 1])
		sfx.play("gold")
		if hud != null: hud.set_hint("Đã tuyển thêm 1 lính!")
		_auto_save()
	elif hud != null:
		hud.set_hint("Không đủ vàng hoặc đã đủ 30 lính!")


func _on_select_building(b_type: String) -> void:
	_cancel_place_building()
	_placing_type = b_type
	if hud != null:
		hud.toggle_shop()
		hud.set_hint("Di chuột chọn vị trí, Chuột trái đặt, Chuột phải hủy")
	var model_name := b_type
	if b_type == "wall_wood":
		_ghost_node = _place_wall_wood_4(Vector3.ZERO)
		return
	elif b_type == "watchtower": model_name = "watchtower_lv1"
	_ghost_node = _place_glb("res://assets/models/%s.glb" % model_name, Vector3.ZERO)


func _cancel_place_building() -> void:
	_placing_type = ""
	if _ghost_node != null:
		_ghost_node.queue_free()
		_ghost_node = null


func _hovered_grid_cell() -> Vector2i:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector2i(0, 0)
	var mpos := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mpos)
	var dir := cam.project_ray_normal(mpos)
	if absf(dir.y) < 0.001:
		return Vector2i(0, 0)
	var t := -from.y / dir.y
	var hit := from + dir * t
	return Vector2i(clampi(int(round((hit.x + 19.0) / 2.0)), 0, 19), clampi(int(round((hit.z + 19.0) / 2.0)), 0, 19))


func _placement_world_pos(b_type: String, cell: Vector2i, rot: int) -> Vector3:
	var p := BaseGrid.cell_to_world(cell)
	if b_type.begins_with("gate_"):
		p += Vector3(1.0, 0.0, 0.0) if rot == 0 else Vector3(0.0, 0.0, 1.0)
	return p


func _update_building_ghost() -> void:
	if _ghost_node == null:
		return
	var btype := _placing_type
	if btype == "" and _moving_bid > 0 and construction.buildings.has(_moving_bid):
		btype = construction.buildings[_moving_bid]["type"]
	if btype == "":
		return
	var cell := _hovered_grid_cell()
	_ghost_node.global_position = _placement_world_pos(btype, cell, _placing_rot)


func _spawn_building_visual(id: int, btype: String, wpos: Vector3, rot: int, lvl: int = 1) -> Node3D:
	var n: Node3D = null
	if btype == "wall_wood":
		n = _place_wall_wood_4(wpos)
	elif btype == "wall_stone":
		n = _place_wall_stone_4(wpos)
	else:
		var mname := btype
		if btype == "watchtower": mname = "watchtower_lv%d" % clampi(lvl, 1, 3)
		elif btype == "town_hall": mname = "town_hall_lv%d" % clampi(lvl, 1, 3)
		n = _place_glb("res://assets/models/%s.glb" % mname, wpos)
	if n != null:
		n.rotation_degrees.y = float(rot)
		_building_nodes[id] = n
	if btype in ["sawmill", "stoneworks", "smelter"] and not _workshop_workers.has(id):
		var w_model := "carpenter" if btype == "sawmill" else ("stonemason" if btype == "stoneworks" else "smelter_worker")
		var recipe := "plank" if btype == "sawmill" else ("stone_block" if btype == "stoneworks" else "iron_ingot")
		var wn := _place_glb("res://assets/models/%s.glb" % w_model, wpos + Vector3(0, 0, 2.2))
		if wn != null:
			_workshop_workers[id] = {"node": wn, "type": btype, "recipe": recipe, "timer": 0.0}
	return n


func _place_wall_stone_4(pos: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	for ox in [-0.75, -0.25, 0.25, 0.75]:
		var p := _attach_glb(holder, "res://assets/models/wall_stone_post.glb")
		if p != null: p.position = Vector3(ox, 0, 0)
	return holder


func _confirm_drag_walls(a: Vector2i, b: Vector2i) -> void:
	var cells := BaseGrid.line_cells(a, b)
	var placed := 0
	for c in cells:
		var id := construction.start(_placing_type, c, _placing_rot, stockpile, economy)
		if id > 0:
			var wpos := _placement_world_pos(_placing_type, c, _placing_rot)
			_spawn_building_visual(id, _placing_type, wpos, _placing_rot, 1)
			placed += 1
		else:
			break
	if placed > 0:
		sfx.play("gold")
		_sync_hud_resources()
		if hud != null: hud.set_hint("Đã đặt %d ô tường!" % placed)
		_auto_save()
	_cancel_place_building()


func _confirm_place_building() -> void:
	var cell := _hovered_grid_cell()
	var id := construction.start(_placing_type, cell, _placing_rot, stockpile, economy)
	if id > 0:
		var wpos := _placement_world_pos(_placing_type, cell, _placing_rot)
		if _placing_type == "sawmill":
			_sawmill_pos = wpos
		elif _placing_type == "stoneworks":
			_ore_storage_pos = wpos
		_spawn_building_visual(id, _placing_type, wpos, _placing_rot, 1)
		if _placing_type == "watchtower":
			_watchtowers.append({"id": id, "pos": BaseGrid.cell_to_world(cell), "cooldown": 0.0, "level": 1})
		sfx.play("gold")
		_sync_hud_resources()
		if hud != null: hud.set_hint("Đã đặt công trình!")
		_cancel_place_building()
		_auto_save()
	elif hud != null:
		hud.set_hint("Không thể đặt ở đây hoặc thiếu tài nguyên!")


func _sync_hud_resources() -> void:
	if hud == null: return
	hud.wood_stored = stockpile.stored("wood")
	hud.stone_stored = stockpile.stored("stone")
	hud.iron_stored = stockpile.stored("iron_ore")
	hud.plank_stored = stockpile.stored("plank")
	hud.block_stored = stockpile.stored("stone_block")
	hud.ingot_stored = stockpile.stored("iron_ingot")
	hud.on_gold_changed(economy.banked, economy.pending)


func _has_building_type(btype: String) -> bool:
	for id in construction.buildings.keys():
		if construction.buildings[id]["type"] == btype:
			return true
	return false


func _on_craft_pressed(recipe: String, count: int) -> void:
	var req_b := "sawmill" if recipe == "plank" else ("stoneworks" if recipe == "stone_block" else "smelter")
	if not _has_building_type(req_b):
		if hud != null: hud.set_hint("Cần xây %s trước!" % req_b)
		return
	var ws: Workshop = _workshops[recipe]
	if ws.enqueue(recipe, count, stockpile):
		sfx.play("gold")
		_sync_hud_resources()
		if hud != null: hud.set_hint("Đang chế biến %d %s (hàng chờ: %d)!" % [count, recipe, ws.queue])
		_auto_save()
	elif hud != null:
		hud.set_hint("Không đủ nguyên liệu hoặc hàng chờ đầy (tối đa 20)!")


func _step_workshops(delta: float) -> void:
	var changed := false
	for r in _workshops.keys():
		var ws: Workshop = _workshops[r]
		if ws.queue > 0:
			var prev_q := ws.queue
			ws.update(delta, stockpile)
			if ws.queue != prev_q:
				changed = true

	# Automatic workshop workers (carpenter, stonemason, smelter_worker)
	for bid in _workshop_workers.keys():
		var ww: Dictionary = _workshop_workers[bid]
		var wn: Node3D = ww.get("node")
		var b: Dictionary = construction.buildings.get(bid, {})
		if b.is_empty() or b.get("ruined", false):
			if wn != null: CombatFX.play_anim(wn, "idle")
			continue
		var rec_id: String = ww["recipe"]
		var rinfo: Dictionary = Workshop.RECIPES[rec_id]
		var out_id: String = rinfo["out"]
		if stockpile.can_afford(rinfo["in"]) and stockpile.stored(out_id) < stockpile.capacity():
			if wn != null: CombatFX.play_anim(wn, "work")
			var interval: float = rinfo["times"].get(int(b.get("level", 1)), 4.0)
			ww["timer"] += delta
			if ww["timer"] >= interval:
				ww["timer"] -= interval
				if stockpile.spend(rinfo["in"]):
					stockpile.add_stored(out_id, 1)
					changed = true
		else:
			ww["timer"] = 0.0
			if wn != null: CombatFX.play_anim(wn, "idle")

	if changed:
		sfx.play("hold")
		_sync_hud_resources()


func _on_toggle_edit_mode() -> void:
	if _placing_type != "":
		_cancel_place_building()
	_edit_mode = not _edit_mode
	_selected_bid = -1
	_cancel_move_building()
	if hud != null:
		hud.set_edit_mode_ui(_edit_mode, "")
		hud.set_hint("🛠️ Click công trình để Xoay/Di chuyển/Nâng cấp/Xóa" if _edit_mode else "")


func _just_pressed_key(k: int) -> bool:
	var now := Input.is_key_pressed(k)
	var prev: bool = _prev_edit_keys.get(k, false)
	_prev_edit_keys[k] = now
	return now and not prev


func _select_building_at_cursor() -> void:
	var cell := _hovered_grid_cell()
	var picked := -1
	if construction.grid._cells.has(cell):
		picked = int(construction.grid._cells[cell]["id"])
	else:
		var world_hit := BaseGrid.cell_to_world(cell)
		var best_d := 3.5
		for bid in _building_nodes.keys():
			var bn: Node3D = _building_nodes[bid]
			if is_instance_valid(bn):
				var d := bn.global_position.distance_to(world_hit)
				if d < best_d:
					best_d = d
					picked = int(bid)
	if picked <= 0 or not construction.buildings.has(picked):
		_selected_bid = -1
		if hud != null: hud.set_edit_mode_ui(true, "")
		return
	_selected_bid = picked
	if _building_nodes.has(_selected_bid) and is_instance_valid(_building_nodes[_selected_bid]):
		_play_hit_fx(_building_nodes[_selected_bid], _building_nodes[_selected_bid].global_position)
	var b: Dictionary = construction.buildings[_selected_bid]
	var title := "%s (Cấp %d)" % [b.get("type", ""), int(b.get("level", 1))]
	if hud != null:
		hud.set_edit_mode_ui(true, title)


func _on_edit_rotate() -> void:
	if _selected_bid <= 1: return
	if construction.rotate_building(_selected_bid):
		var b: Dictionary = construction.buildings[_selected_bid]
		var wpos := _placement_world_pos(b["type"], b["cell"], b["rot"])
		if _building_nodes.has(_selected_bid) and is_instance_valid(_building_nodes[_selected_bid]):
			_building_nodes[_selected_bid].position = wpos
			_building_nodes[_selected_bid].rotation_degrees.y = float(b["rot"])
		sfx.play("hold")
		_auto_save()
	elif hud != null:
		hud.set_hint("Không thể xoay ở vị trí này!")


func _on_edit_move() -> void:
	if _selected_bid <= 1 or not construction.buildings.has(_selected_bid):
		if hud != null: hud.set_hint("Không thể di chuyển Nhà chính!")
		return
	_moving_bid = _selected_bid
	var b: Dictionary = construction.buildings[_moving_bid]
	_placing_rot = int(b["rot"])
	if _building_nodes.has(_moving_bid) and is_instance_valid(_building_nodes[_moving_bid]):
		_ghost_node = _building_nodes[_moving_bid]
	if hud != null: hud.set_hint("Di chuột chọn vị trí mới, Chuột trái đặt, Chuột phải hủy")


func _cancel_move_building() -> void:
	if _moving_bid > 0 and construction.buildings.has(_moving_bid):
		var b: Dictionary = construction.buildings[_moving_bid]
		var wpos := _placement_world_pos(b["type"], b["cell"], b["rot"])
		if _building_nodes.has(_moving_bid) and is_instance_valid(_building_nodes[_moving_bid]):
			_building_nodes[_moving_bid].position = wpos
			_building_nodes[_moving_bid].rotation_degrees.y = float(b["rot"])
	_moving_bid = -1
	_ghost_node = null


func _confirm_move_building() -> void:
	var cell := _hovered_grid_cell()
	var b: Dictionary = construction.buildings.get(_moving_bid, {})
	if construction.move_building(_moving_bid, cell, _placing_rot):
		var wpos := _placement_world_pos(b["type"], cell, _placing_rot)
		if _building_nodes.has(_moving_bid):
			_building_nodes[_moving_bid].position = wpos
			_building_nodes[_moving_bid].rotation_degrees.y = float(_placing_rot)
		if b["type"] == "sawmill": _sawmill_pos = wpos
		elif b["type"] == "stoneworks": _ore_storage_pos = wpos
		for wt in _watchtowers:
			if wt.get("id", -1) == _moving_bid: wt["pos"] = wpos
		if _workshop_workers.has(_moving_bid):
			var wwn: Node3D = _workshop_workers[_moving_bid].get("node")
			if wwn != null: wwn.position = wpos + Vector3(0, 0, 2.2)
		_moving_bid = -1
		_ghost_node = null
		sfx.play("gold")
		if hud != null: hud.set_hint("Đã di chuyển công trình!")
		_auto_save()
	elif hud != null:
		hud.set_hint("Vị trí mới không hợp lệ!")


func _on_edit_upgrade() -> void:
	if _selected_bid <= 0: return
	if construction.upgrade(_selected_bid, stockpile, economy):
		var b: Dictionary = construction.buildings[_selected_bid]
		if _building_nodes.has(_selected_bid) and is_instance_valid(_building_nodes[_selected_bid]):
			_building_nodes[_selected_bid].queue_free()
		var wpos := _placement_world_pos(b["type"], b["cell"], b["rot"])
		_spawn_building_visual(_selected_bid, b["type"], wpos, b["rot"], b["level"])
		sfx.play("advance")
		_sync_hud_resources()
		if hud != null:
			hud.set_edit_mode_ui(true, "%s (Cấp %d)" % [b["type"], int(b["level"])])
			hud.set_hint("Đã nâng cấp thành công!")
		_auto_save()
	elif hud != null:
		hud.set_hint("Chưa đủ tài nguyên hoặc cần Nhà chính cấp cao hơn!")


func _on_edit_delete() -> void:
	if _selected_bid <= 1:
		if hud != null: hud.set_hint("Không thể xóa Nhà chính!")
		return
	if construction.demolish(_selected_bid, stockpile, economy):
		if _building_nodes.has(_selected_bid) and is_instance_valid(_building_nodes[_selected_bid]):
			_building_nodes[_selected_bid].queue_free()
		_building_nodes.erase(_selected_bid)
		if _workshop_workers.has(_selected_bid):
			var wwn: Node3D = _workshop_workers[_selected_bid].get("node")
			if is_instance_valid(wwn): wwn.queue_free()
			_workshop_workers.erase(_selected_bid)
		for i in range(_watchtowers.size() - 1, -1, -1):
			if _watchtowers[i].get("id", -1) == _selected_bid:
				_watchtowers.remove_at(i)
		_selected_bid = -1
		sfx.play("retreat")
		_sync_hud_resources()
		if hud != null:
			hud.set_edit_mode_ui(true, "")
			hud.set_hint("Đã xóa công trình (hoàn 50% tài nguyên)!")
		_auto_save()


func _step_watchtowers(delta: float) -> void:
	for wt in _watchtowers:
		wt["cooldown"] = maxf(0.0, wt["cooldown"] - delta)
		if wt["cooldown"] > 0.0:
			continue
		var best_e: Enemy = null
		var best_dist: float = 14.0
		for camp in _camps:
			for e in camp.enemies:
				if e.unit_state.is_down() or e.state == Enemy.State.RETURN:
					continue
				var d: float = wt["pos"].distance_to(e.global_position)
				if d <= best_dist:
					best_dist = d
					best_e = e
		if best_e != null:
			wt["cooldown"] = 1.5
			_spawn_arrow(wt["pos"] + Vector3(0, 2.5, 0), best_e.global_position)
			sfx.play("bow")
			best_e.take_damage(12)
			_play_hit_fx(best_e, wt["pos"])
			if best_e.unit_state.is_down():
				best_e.visible = false


func _place_wall_wood_4(pos: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	for ox in [-0.75, -0.25, 0.25, 0.75]:
		var p := _attach_glb(holder, "res://assets/models/wall_wood_post.glb")
		if p != null:
			p.position = Vector3(ox, 0, 0)
	return holder


func _build_monster_fortresses() -> void:
	# Camp 1 (0, -55): Open Outpost (no walls, 1 watchtower + archer)
	_place_tower_archer(Vector3(-8, _ground_y(-8, -55), -55), "monster_watchtower_lv1", 0)

	# Camp 2 (-85, -100): Open Outpost (no walls, 2 watchtowers + archers)
	_place_tower_archer(Vector3(-95, _ground_y(-95, -94), -94), "monster_watchtower_lv1", 1)
	_place_tower_archer(Vector3(-75, _ground_y(-75, -94), -94), "monster_watchtower_lv1", 1)
	_place_glb("res://assets/models/monster_barracks.glb", Vector3(-85, _ground_y(-85, -108), -108))

	# Camp 3 (85, -110): Dark Citadel WITH walls & gate
	_build_fort_ring(Vector3(85, 0, -110), 14.0, "monster_wall_dark", "monster_gate_dark", 2)
	_place_tower_archer(Vector3(75, _ground_y(75, -100), -100), "monster_watchtower_lv2", 2)
	_place_tower_archer(Vector3(95, _ground_y(95, -100), -100), "monster_watchtower_lv2", 2)
	_place_glb("res://assets/models/monster_altar.glb", Vector3(85, _ground_y(85, -110), -110))
	_place_glb("res://assets/models/monster_barracks.glb", Vector3(85, _ground_y(85, -118), -118))

	# Boss Lair (0, -170): Grand Citadel WITH walls & gate
	_build_fort_ring(Vector3(0, 0, -170), 15.0, "monster_wall_dark", "monster_gate_boss", 3)
	_place_tower_archer(Vector3(-12, _ground_y(-12, -158), -158), "monster_watchtower_lv2", 3)
	_place_tower_archer(Vector3(12, _ground_y(12, -158), -158), "monster_watchtower_lv2", 3)
	_place_glb("res://assets/models/boss_throne.glb", Vector3(0, _ground_y(0, -176), -176))


func _build_fort_ring(center: Vector3, half: float, wall_model: String, gate_model: String, camp_idx: int) -> void:
	var gpos := Vector3(center.x, _ground_y(center.x, center.z + half), center.z + half)
	var g := _place_glb("res://assets/models/%s.glb" % gate_model, gpos)
	if g != null:
		g.scale = Vector3(1.4, 1.6, 1.4)
		var anim := g.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_gates.append({"node": g, "pos": g.position, "anim": anim, "open": false})
	if camp_idx < _camps.size():
		for e in _camps[camp_idx].enemies:
			e.has_gate = true
			e.gate_pos = gpos
		_add_enemy_to_camp(_camps[camp_idx], "MELEE", Vector3(center.x - 1.5, 0, center.z + half + 2.0))
		_add_enemy_to_camp(_camps[camp_idx], "MELEE", Vector3(center.x + 1.5, 0, center.z + half + 2.0))
	for x in range(int(center.x - half), int(center.x + half + 1), 2):
		if absf(float(x) - center.x) > 2.5:
			var w := _place_glb("res://assets/models/%s.glb" % wall_model, Vector3(x, _ground_y(x, center.z + half), center.z + half))
			if w != null:
				w.scale = Vector3(1.0, 1.5, 1.0)
				_add_wall_collider(w, Vector3(2.0, 3.5, 1.5))
		var wn := _place_glb("res://assets/models/%s.glb" % wall_model, Vector3(x, _ground_y(x, center.z - half), center.z - half))
		if wn != null:
			wn.scale = Vector3(1.0, 1.5, 1.0)
			_add_wall_collider(wn, Vector3(2.0, 3.5, 1.5))
	for z in range(int(center.z - half + 2), int(center.z + half), 2):
		var w1 := _place_glb("res://assets/models/%s.glb" % wall_model, Vector3(center.x - half, _ground_y(center.x - half, z), z))
		if w1 != null:
			w1.rotation_degrees.y = 90.0
			w1.scale = Vector3(1.0, 1.5, 1.0)
			_add_wall_collider(w1, Vector3(2.0, 3.5, 1.5))
		var w2 := _place_glb("res://assets/models/%s.glb" % wall_model, Vector3(center.x + half, _ground_y(center.x + half, z), z))
		if w2 != null:
			w2.rotation_degrees.y = 90.0
			w2.scale = Vector3(1.0, 1.5, 1.0)
			_add_wall_collider(w2, Vector3(2.0, 3.5, 1.5))


func _place_tower_archer(pos: Vector3, tower_model: String, camp_idx: int) -> void:
	var t := _place_glb("res://assets/models/%s.glb" % tower_model, pos)
	if t != null: t.scale = Vector3(1.5, 1.7, 1.5)
	if camp_idx < _camps.size():
		var e := Enemy.new()
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.4
		col.shape = cap
		col.position = Vector3(0, 0.7, 0)
		e.add_child(col)
		e.collision_layer = 8
		e.collision_mask = 1
		e.setup(_next_enemy_id, "RANGED", pos + Vector3(0, 4.5, 0))
		e.attack_range = 15.0
		_next_enemy_id += 1
		_attach_glb(e, "res://assets/models/enemy_ranged.glb")
		e.attacked.connect(_on_enemy_attacked)
		_camps[camp_idx].add_enemy(e)


func _spawn_rich_world_props() -> void:
	# Sky & Fog
	_sun_light = get_node_or_null("DirectionalLight3D")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = _sky_mat
	e.sky = sky
	e.fog_enabled = true
	e.fog_density = 0.0018
	e.fog_sky_affect = 0.2
	e.fog_light_color = Color(0.68, 0.84, 0.98)
	env.environment = e
	add_child(env)
	_step_sky_and_clouds(0.0)

	# Minecraft-style blocky clouds
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.96, 0.98, 1.0, 0.9)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in range(18):
		var c := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(12.0, 26.0), 1.6, randf_range(8.0, 16.0))
		c.mesh = bm
		c.material_override = cmat
		c.position = Vector3(randf_range(-130, 130), randf_range(36, 42), randf_range(-150, 50))
		add_child(c)
		_clouds.append(c)

	# River & Road props
	var br := _place_glb("res://assets/models/bridge_stone.glb", Vector3(0, 0.0, -30))
	if br != null:
		br.rotation_degrees.y = 90.0
		var deck_sb := StaticBody3D.new()
		deck_sb.collision_layer = 1
		var deck_col := CollisionShape3D.new()
		var deck_box := BoxShape3D.new()
		deck_box.size = Vector3(8.0, 0.35, 3.0)
		deck_col.shape = deck_box
		deck_col.position.y = 0.175
		deck_sb.add_child(deck_col)
		var deck_mi := MeshInstance3D.new()
		var deck_mesh := BoxMesh.new()
		deck_mesh.size = Vector3(8.0, 0.35, 3.0)
		deck_mi.mesh = deck_mesh
		deck_mi.position.y = 0.175
		var deck_mat := StandardMaterial3D.new()
		deck_mat.albedo_color = Color(0.52, 0.50, 0.48)
		deck_mi.material_override = deck_mat
		deck_sb.add_child(deck_mi)
		br.add_child(deck_sb)
	_place_glb("res://assets/models/waterfall.glb", Vector3(-130, 0, -22))
	for lz in [-24, -38, -56, -72, -92]:
		_place_glb("res://assets/models/lantern_post.glb", Vector3(2.5, _ground_y(2.5, float(lz)), float(lz)))
		_place_glb("res://assets/models/pebbles.glb", Vector3(-1.5, _ground_y(-1.5, float(lz)), float(lz)))

	# Environment scatter (skip river & lakes)
	var tgen := _tgen if _tgen != null else TerrainGen.new({}, 20261223)
	for i in range(25):
		var p := Vector3(randf_range(-100, 100), 0, randf_range(-110, 35))
		if CityZone.distance_to_edge(p) < 8.0 or tgen.surface_at(p.x, p.z) == TerrainGen.Surface.WATER: continue
		p.y = roundf(tgen.height_at(p.x, p.z))
		_place_glb("res://assets/models/tree_pine.glb", p)
		_place_glb("res://assets/models/deco_grass.glb", p + Vector3(1.5, 0, 1.0))
	for i in range(12):
		var p := Vector3(randf_range(-80, 80), 0, randf_range(-100, 20))
		if CityZone.distance_to_edge(p) < 8.0 or tgen.surface_at(p.x, p.z) == TerrainGen.Surface.WATER: continue
		p.y = roundf(tgen.height_at(p.x, p.z))
		_place_glb("res://assets/models/deco_flowers.glb", p)
		_place_glb("res://assets/models/deco_bush.glb", p + Vector3(2, 0, 0))
	for i in range(8):
		var rp := Vector3(randf_range(-90, 90), 0, randf_range(-120, -25))
		if tgen.surface_at(rp.x, rp.z) != TerrainGen.Surface.WATER:
			_place_glb("res://assets/models/rock_big.glb", Vector3(rp.x, _ground_y(rp.x, rp.z), rp.z))
		var lp := Vector3(randf_range(-70, 70), 0, randf_range(-80, 20))
		if tgen.surface_at(lp.x, lp.z) != TerrainGen.Surface.WATER and CityZone.distance_to_edge(lp) >= 6.0:
			_place_glb("res://assets/models/deco_log.glb", Vector3(lp.x, _ground_y(lp.x, lp.z), lp.z))

	# Border cliffs & distant mountains
	for bx in range(-180, 181, 20):
		_place_glb("res://assets/models/cliff_segment.glb", Vector3(bx, 0, -210))
	_place_glb("res://assets/models/mountain_peak.glb", Vector3(-160, 0, -215))
	_place_glb("res://assets/models/mountain_peak.glb", Vector3(160, 0, -215))

	# Enemy camp & boss lair props
	for cp in [Vector3(0, 0, -55), Vector3(-85, 0, -100), Vector3(85, 0, -110)]:
		var cy := _ground_y(cp.x, cp.z)
		_place_glb("res://assets/models/enemy_tent.glb", Vector3(cp.x + 4, _ground_y(cp.x + 4, cp.z - 3), cp.z - 3))
		_place_glb("res://assets/models/skull_pole.glb", Vector3(cp.x - 4, _ground_y(cp.x - 4, cp.z + 2), cp.z + 2))
		_place_glb("res://assets/models/bone_pile.glb", Vector3(cp.x + 2, _ground_y(cp.x + 2, cp.z + 3), cp.z + 3))
		_place_glb("res://assets/models/spike_fence.glb", Vector3(cp.x, cy, cp.z + 5))
	_place_glb("res://assets/models/crystal_red.glb", Vector3(-6, _ground_y(-6, -170), -170))
	_place_glb("res://assets/models/crystal_red.glb", Vector3(6, _ground_y(6, -170), -170))
	_place_glb("res://assets/models/tree_dead.glb", Vector3(-12, _ground_y(-12, -165), -165))
	_place_glb("res://assets/models/tree_dead.glb", Vector3(12, _ground_y(12, -165), -165))


func _step_sky_and_clouds(delta: float) -> void:
	_day_night.advance(delta)
	var elev := DayNight.sun_elevation_deg(_day_night.t)
	var nf := DayNight.night_factor(_day_night.t)
	if _sun_light != null:
		_sun_light.rotation_degrees.x = -elev
		_sun_light.light_energy = DayNight.light_energy(_day_night.t)
	if _sky_mat != null:
		var day_top := Color(0.32, 0.62, 0.95)
		var night_top := Color(0.04, 0.06, 0.16)
		var day_hor := Color(0.68, 0.84, 0.98)
		var night_hor := Color(0.10, 0.12, 0.25)
		_sky_mat.sky_top_color = day_top.lerp(night_top, nf)
		_sky_mat.sky_horizon_color = day_hor.lerp(night_hor, nf)
	for c in _clouds:
		c.position.x += 2.0 * delta
		if c.position.x > 150.0:
			c.position.x = -150.0


func _step_gates() -> void:
	for g in _gates:
		var near := general != null and general.global_position.distance_to(g["pos"]) <= 4.5
		if not near:
			for camp in _camps:
				for e in camp.enemies:
					if not e.unit_state.is_down() and e.global_position.distance_to(g["pos"]) <= 4.5:
						near = true
						break
				if near:
					break
		if near != g["open"]:
			g["open"] = near
			var anim: AnimationPlayer = g.get("anim")
			if anim != null and anim.has_animation("open" if near else "closed"):
				anim.play("open" if near else "closed")
			else:
				var n: Node3D = g["node"]
				if n != null:
					n.visible = not near


func _add_wall_collider(parent: Node3D, size: Vector3) -> void:
	if parent == null:
		return
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position.y = size.y * 0.5
	sb.add_child(col)
	parent.add_child(sb)


func _add_box_collider(_parent: Node3D, _size: Vector3) -> void:
	pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		_auto_save()


func _on_authenticated(username: String, save_path: String) -> void:
	_current_user = username
	_save_path = save_path
	get_tree().paused = false
	if _save_path != "":
		var res := SaveData.read(_save_path)
		if res["ok"]:
			var st: Dictionary = res["state"]
			economy.banked = int(st.get("gold", 100))
			var stk: Dictionary = st.get("stock", {})
			for id in Stockpile.IDS:
				stockpile.add_stored(id, int(stk.get(id, 0)), true)
			expedition.boss_defeated = bool(st.get("boss_defeated", false))

			# Restore extra soldiers
			var u_map: Dictionary = st.get("units", {})
			var extra_inf := maxi(0, int(u_map.get("infantry", {}).get("count", 5)) - army.count(CombatRules.UnitType.INFANTRY))
			var extra_arc := maxi(0, int(u_map.get("archer", {}).get("count", 3)) - army.count(CombatRules.UnitType.ARCHER))
			var extra_cav := maxi(0, int(u_map.get("cavalry", {}).get("count", 0)) - army.count(CombatRules.UnitType.CAVALRY))
			for i in range(extra_inf): _create_soldier(army.add_unit(CombatRules.UnitType.INFANTRY))
			for i in range(extra_arc): _create_soldier(army.add_unit(CombatRules.UnitType.ARCHER))
			for i in range(extra_cav): _create_soldier(army.add_unit(CombatRules.UnitType.CAVALRY))

			# Restore buildings
			for b in st.get("buildings", []):
				var bt: String = b.get("type", "")
				if bt != "" and bt != "town_hall":
					var cell := Vector2i(int(b["cell"][0]), int(b["cell"][1]))
					var rot := int(b.get("rot", 0))
					var bid := construction.grid.can_place(bt, cell, rot)
					if bid == OK:
						var new_id := int(b.get("id", 100))
						construction._next_id = maxi(construction._next_id, new_id + 1)
						var default_paid: Dictionary = Construction.COSTS.get(bt, {}).get(1, {}).duplicate()
						var saved_paid: Dictionary = b.get("paid", {})
						if saved_paid.is_empty():
							saved_paid = default_paid
						construction.grid.place(new_id, bt, cell, rot)
						construction.buildings[new_id] = {"id": new_id, "type": bt, "cell": cell, "rot": rot, "level": int(b.get("level", 1)), "hp": 500, "max_hp": 500, "ruined": false, "build_left": 0.0, "paid": saved_paid}
						var wpos := _placement_world_pos(bt, cell, rot)
						if bt == "sawmill": _sawmill_pos = wpos
						elif bt == "stoneworks": _ore_storage_pos = wpos
						_spawn_building_visual(new_id, bt, wpos, rot, int(b.get("level", 1)))
						if bt == "watchtower": _watchtowers.append({"id": new_id, "pos": wpos, "cooldown": 0.0, "level": int(b.get("level", 1))})

			# Restore workers
			var wk: Dictionary = st.get("workers", {})
			for i in range(int(wk.get("woodcutter", 0))):
				var wc := _place_glb("res://assets/models/woodcutter.glb", _sawmill_pos + Vector3(0, 0, 2))
				_woodcutters.append({"node": wc, "state": "TO_TREE", "timer": 0.0, "carry": 0})
			for i in range(int(wk.get("miner", 0))):
				var m := _place_glb("res://assets/models/miner.glb", _ore_storage_pos + Vector3(0, 0, 2))
				_miners.append({"node": m, "state": "TO_ORE", "timer": 0.0, "carry": 0, "res": "stone"})

			if hud != null:
				_sync_hud_resources()
				hud.on_army_changed(army)
		else:
			_auto_save()
		stockpile.changed.connect(_auto_save)
		economy.gold_changed.connect(func(_b, _p): _auto_save())
	if hud != null:
		hud.set_hint("👤 Tài khoản: %s" % _current_user)


func _auto_save() -> void:
	if _save_path == "":
		return
	var st := SaveData.new_game()
	st["gold"] = economy.banked
	st["boss_defeated"] = expedition.boss_defeated
	st["chests_opened"] = expedition.chests_opened
	st["units"] = {
		"infantry": {"count": army.count(CombatRules.UnitType.INFANTRY), "level": army.level_of(CombatRules.UnitType.INFANTRY), "weapon": 0, "armor": 0},
		"archer": {"count": army.count(CombatRules.UnitType.ARCHER), "level": army.level_of(CombatRules.UnitType.ARCHER), "weapon": 0, "armor": 0},
		"cavalry": {"count": army.count(CombatRules.UnitType.CAVALRY), "level": army.level_of(CombatRules.UnitType.CAVALRY), "weapon": 0, "armor": 0},
	}
	for id in Stockpile.IDS:
		st["stock"][id] = stockpile.stored(id)
	var blist: Array = []
	for id in construction.buildings.keys():
		var b: Dictionary = construction.buildings[id]
		blist.append({
			"id": id, "type": b["type"], "cell": [b["cell"].x, b["cell"].y],
			"rot": b["rot"], "level": b["level"], "ruined": b["ruined"],
			"build_left": b["build_left"], "paid": b.get("paid", {}), "queue": 0, "progress": 0.0
		})
	st["buildings"] = blist
	st["workers"] = {"woodcutter": _woodcutters.size(), "miner": _miners.size()}
	SaveData.write(st, _save_path)


func _attach_glb(parent: Node3D, path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			var inst := scene.instantiate() as Node3D
			parent.add_child(inst)
			return inst
	return null


func _spawn_arrow(from_pos: Vector3, to_pos: Vector3) -> void:
	var arrow := _place_glb("res://assets/models/arrow.glb", from_pos + Vector3(0, 1.0, 0))
	if arrow == null:
		return
	arrow.look_at(to_pos + Vector3(0, 1.0, 0), Vector3.UP)
	var tw := create_tween()
	tw.tween_property(arrow, "position", to_pos + Vector3(0, 1.0, 0), 0.18)
	tw.tween_callback(arrow.queue_free)


func _play_hit_fx(node: Node3D, from_pos: Vector3 = Vector3.ZERO) -> void:
	if node == null or not node.is_inside_tree():
		return
	var fx_target: Node3D = node
	if node == general:
		var m := node.get_node_or_null("Model") as Node3D
		if m != null:
			fx_target = m
	else:
		var push := Vector3(node.global_position.x - from_pos.x, 0.0, node.global_position.z - from_pos.z)
		if push.length_squared() > 0.001:
			node.global_position += push.normalized() * 1.1
	var tw := create_tween()
	tw.tween_property(fx_target, "scale", Vector3(1.25, 0.8, 1.25), 0.06)
	tw.tween_property(fx_target, "scale", Vector3.ONE, 0.08)


func _play_swing_fx(node: Node3D) -> void:
	if node == null or not node.is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(node, "rotation:x", -0.35, 0.07)
	tw.tween_property(node, "rotation:x", 0.0, 0.09)


func _place_glb(path: String, pos: Vector3) -> Node3D:
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			var inst := scene.instantiate() as Node3D
			inst.position = pos
			add_child(inst)
			return inst
	return null
