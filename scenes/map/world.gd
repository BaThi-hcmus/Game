class_name World
extends Node3D

const CAMP_CENTER := Vector3.ZERO
const CAMP_RADIUS := 8.0

var economy: Economy = Economy.new()
var army: Army = Army.new()
var expedition: Expedition
var stockpile: Stockpile = Stockpile.new()
var construction: Construction = Construction.new()
var equipment: Equipment = Equipment.new()
var harvest: Harvest = Harvest.new()
var raid_director: RaidDirector = RaidDirector.new(20261223)
var repair_system: RepairSystem = RepairSystem.new()
var alert_system: AlertSystem = AlertSystem.new()
var command_center: CommandCenter = CommandCenter.new()
var garrison_commander: GarrisonCommander = GarrisonCommander.new()
var civilian_shelter: CivilianShelterSystem = CivilianShelterSystem.new()
var territory_system: TerritorySystem = TerritorySystem.new()
var building_inventory: BuildingInventory = BuildingInventory.new()
var battle_tracker: BattleTracker = BattleTracker.new()
var army_controller: ArmyController = ArmyController.new()
var sfx: SoundFX = SoundFX.new()
var tactical_hud: TacticalHUD = null
var strategic_map: StrategicMap = null
var _swamp_region: SwampRegion = null
var was_in_camp: bool = true

@onready var general: General = get_node_or_null("General")
@onready var hud: HUD = get_node_or_null("HUD")

var _soldier_nodes: Array[Soldier] = []
var _camps: Array[EnemyCamp] = []
var _chests: Dictionary = {}
var _resource_nodes: Array[Dictionary] = []
var _woodcutters: Array[Dictionary] = []
var _miners: Array[Dictionary] = []
var _builders: Array[Dictionary] = []
var _raiders: Array[Enemy] = []
var _watchtowers: Array[Dictionary] = []
var _gates: Array[Dictionary] = []
var _outpost_post_nodes: Dictionary = {}
var _rubble_nodes: Dictionary = {}
var _wall_colliders: Dictionary = {}
var _commander_node: Node3D = null
var _war_table_node: Node3D = null
var _sos_flare_node: Node3D = null
var _sos_flare_timer: float = 0.0
var _raid_killed_count: int = 0
var _raid_start_alive: int = 8
var _raid_start_bldg_hp: int = 1500
var _raid_bldg_damage_taken: int = 0
var _tactical_tick_timer: float = 0.0
var _has_sawmill: bool = false
var _has_ore_storage: bool = false
var _sawmill_pos: Vector3 = Vector3.ZERO
var _ore_storage_pos: Vector3 = Vector3.ZERO
var _placing_type: String = ""
var _placing_rot: int = 0
var _placing_from_inventory: bool = false
var _placing_inv_level: int = 1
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
var _selected_bids: Array[int] = []
var _selection_highlights: Dictionary = {}
var _moving_bid: int = -1
var _resizing_gate_bid: int = -1
var _resizing_gate_preview_scale: float = 1.0
var _selected_outpost_pid: int = -1
var _moving_outpost_pid: int = -1
var _drag_wall_start: Vector2i = Vector2i(-9999, -9999)
var _prev_edit_keys: Dictionary = {}
var _tgen: TerrainGen = null
var _tview: TerrainView = null
var _env_props: Array[Node3D] = []
var _territory_mode: bool = false
var _territory_plot_nodes: Dictionary = {}
var _owned_border_holder: Node3D = null
var _hovered_plot: Vector2i = Vector2i(9999, 9999)
var _wcfg: Dictionary = {}
var _worker_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _day_night: DayNight = DayNight.new()
var _sky_mat: ProceduralSkyMaterial = null
var _sun_light: DirectionalLight3D = null
var _world_env: WorldEnvironment = null
var _atmo_ctrl: AtmosphereController = null
var _mat_lib: MedievalMaterialLibrary = null
var _prop_scatter: PropScatterManager = null
var _night_fires: NightFireManager = null
var _enemy_citadel: EnemyCitadel = null
var use_mass_battle: bool = true
var battle_bridge: WorldBattleBridge = null
var _formation_ghost: SquadFormationGhost = null
var _placing_formation_sid: int = -1
var _placing_formation_cols: int = 6
var _garrison_calm_timer: float = 6.0
var _mass_battle_army_dirty: bool = false
var _camp_zone_ring_node: Node3D = null
var art_theme: ArtThemeResource = null
static var _shared_mat_lib: MedievalMaterialLibrary = null
var _clouds: Array[MeshInstance3D] = []
var _small_deco_props: Array[Node3D] = []
var graphics_preset: String = "medium"
const ARROW_POOL_SIZE := 20
const MAX_ACTIVE_RAIDERS := 14
const MAX_WOODCUTTERS := 4
const MAX_MINERS := 5
const MAX_BUILDERS := 4
const MAX_MASTERY_LEVEL := 4
const MASTERY_LEVEL_MULS := {1: 1.0, 2: 1.5, 3: 2.25, 4: 3.0}
const MASTERY_UPGRADE_COSTS := {2: 90, 3: 160, 4: 260}
var worker_mastery_mul: Dictionary = {"woodcutter": 1.0, "miner": 1.0, "builder": 1.0}
var worker_mastery_level: Dictionary = {"woodcutter": 1, "miner": 1, "builder": 1}
var _arrow_pool: Array[Node3D] = []
var _arrow_tweens: Array = []
var _arrow_pool_idx: int = 0
static var _baked_wall_meshes: Dictionary = {}
static var _baked_wall_junction_meshes: Dictionary = {}
static var _baked_wall_lv3_cross_mesh: ArrayMesh = null
static var _wall_lv3_submeshes: Dictionary = {}
static var _canonical_wall_lv3_mats: Dictionary = {}
var _wall_lv3_plot_meshes: Dictionary = {}
var _dirty_wall_lv3_plots: Dictionary = {}
var _bulk_wall_batching: bool = false
var _cached_raid_target_bldgs: Array = []
var _cached_raid_bldg_by_id: Dictionary = {}
var _raid_bldgs_dirty: bool = true
var _pending_capped_groups: Array[Dictionary] = []
var _sky_initialized: bool = false
var _next_enemy_id: int = 100
var _next_civ_uid: int = 1
var _current_user: String = "Khách"
var _save_path: String = ""
var _save_dirty: bool = false
var _save_timer: float = 0.0
var _save_cooldown_sec: float = 8.0
var _save_flush_count: int = 0
var _gate_step_timer: float = 0.0
var _consume_window: Dictionary = {"wood": 0, "stone": 0, "iron_ore": 0}
var _consume_rate_per_sec: Dictionary = {"wood": 0.0, "stone": 0.0, "iron_ore": 0.0}
var _consume_rate_timer: float = 0.0


func _exit_tree() -> void:
	if _save_dirty:
		flush_auto_save_now()
	if sfx != null and is_instance_valid(sfx):
		sfx._exit_tree()
	expedition = null
	raid_director = null
	repair_system = null
	alert_system = null
	command_center = null
	garrison_commander = null
	civilian_shelter = null
	territory_system = null
	building_inventory = null
	battle_tracker = null


func _ready() -> void:
	_worker_rng.seed = 20261223
	add_child(army_controller)
	add_child(sfx)
	if not stockpile.consumed.is_connected(_on_stockpile_consumed):
		stockpile.consumed.connect(_on_stockpile_consumed)
	expedition = Expedition.new(economy, army)
	battle_tracker.battle_ended.connect(_on_battle_ended)
	expedition.returned.connect(_on_returned_to_camp)
	expedition.defeated.connect(_on_defeated)
	expedition.victory.connect(_on_victory)
	raid_director.raid_warning.connect(_on_raid_warning)
	raid_director.raid_started.connect(_on_raid_started)
	raid_director.raid_group_due.connect(_on_raid_group_due)
	raid_director.raid_ended.connect(_on_raid_ended)
	repair_system.building_repaired.connect(_on_building_repaired)
	repair_system.material_shortage.connect(_on_repair_material_shortage)
	alert_system.alert_created.connect(_on_alert_created)
	alert_system.alert_resolved.connect(_on_alert_resolved)
	command_center.changed.connect(_mark_mass_battle_army_dirty)
	garrison_commander.troops_dispatched.connect(_on_commander_dispatched)
	garrison_commander.sos_requested.connect(_on_commander_sos_requested)
	garrison_commander.commander_downed.connect(_on_commander_downed)
	garrison_commander.commander_recovered.connect(_on_commander_recovered)
	civilian_shelter.alarm_changed.connect(_on_shelter_alarm_changed)
	civilian_shelter.worker_killed_permanently.connect(_on_civilian_killed_permanently)
	civilian_shelter.worker_wounded.connect(_on_civilian_wounded)
	civilian_shelter.worker_recovered.connect(_on_civilian_recovered)
	civilian_shelter.shelter_collapsed.connect(_on_shelter_collapsed)

	if hud != null:
		economy.gold_changed.connect(hud.on_gold_changed)
		army_controller.command_changed.connect(hud.on_command_changed)
		army.army_changed.connect(func(): hud.on_army_changed(army, command_center))
		command_center.changed.connect(func(): hud.on_army_changed(army, command_center))
		hud.buy_sawmill_pressed.connect(_on_buy_sawmill)
		hud.buy_woodcutter_pressed.connect(_on_buy_woodcutter)
		hud.buy_ore_storage_pressed.connect(_on_buy_ore_storage)
		hud.buy_miner_pressed.connect(_on_buy_miner)
		hud.buy_builder_pressed.connect(_on_buy_builder)
		hud.recruit_pressed.connect(_on_recruit_pressed)
		hud.recruit_batch_pressed.connect(_on_recruit_batch_pressed)
		hud.squad_ghost_requested.connect(_on_squad_ghost_requested)
		hud.reset_formations_requested.connect(_on_reset_formations_requested)
		hud.select_building_pressed.connect(_on_select_building)
		hud.upgrade_town_hall_pressed.connect(_on_upgrade_town_hall)
		hud.toggle_edit_mode_pressed.connect(_on_toggle_edit_mode)
		hud.toggle_territory_mode_pressed.connect(_on_toggle_territory_mode)
		hud.toggle_inventory_pressed.connect(_on_toggle_inventory_modal)
		hud.place_inventory_item_pressed.connect(_on_place_from_inventory)
		hud.edit_select_all_same_pressed.connect(_on_edit_select_all_same)
		hud.edit_rotate_pressed.connect(_on_edit_rotate)
		hud.edit_move_pressed.connect(_on_edit_move)
		hud.edit_upgrade_pressed.connect(_on_edit_upgrade)
		hud.edit_store_pressed.connect(_on_edit_store_to_inventory)
		hud.edit_repair_pressed.connect(_on_edit_repair_priority)
		hud.edit_quick_repair_pressed.connect(_on_edit_quick_repair)
		hud.edit_delete_pressed.connect(_on_edit_delete)
		hud.edit_resize_gate_pressed.connect(_on_edit_resize_gate)
		hud.craft_pressed.connect(_on_craft_pressed)
		hud.upgrade_unit_pressed.connect(_on_upgrade_unit_pressed)
		hud.upgrade_weapon_pressed.connect(_on_upgrade_weapon_pressed)
		hud.upgrade_armor_pressed.connect(_on_upgrade_armor_pressed)
		tactical_hud = TacticalHUD.new()
		hud.add_child(tactical_hud)
		strategic_map = StrategicMap.new()
		hud.add_child(strategic_map)
		hud.shop_opened.connect(func():
			tactical_hud.close_all_modals()
			strategic_map.close_map()
		)
		tactical_hud.modal_opened.connect(func():
			hud.close_shop()
			strategic_map.close_map()
		)
		hud.toggle_command_pressed.connect(func(): tactical_hud.toggle_command_panel())
		hud.open_strategic_map_pressed.connect(_on_open_strategic_map)
		hud.commander_action_pressed.connect(_on_appoint_or_upgrade_commander)
		hud.toggle_auto_repair_pressed.connect(_on_toggle_auto_repair)
		hud.toggle_shelter_alarm_pressed.connect(_on_toggle_shelter_alarm)
		hud.toggle_rules_pressed.connect(func(): tactical_hud.toggle_rules_panel())
		hud.audio_volume_changed.connect(func(bv: float, sv: float): sfx.set_volumes(bv, sv))
		hud.graphics_preset_changed.connect(apply_graphics_preset)
		tactical_hud.create_squad_by_counts_requested.connect(_on_create_squad_by_counts_requested)
		tactical_hud.edit_squad_counts_requested.connect(_on_edit_squad_counts_requested)
		tactical_hud.create_pure_squad_requested.connect(_on_create_pure_squad_requested)
		tactical_hud.set_all_squads_role_requested.connect(_on_set_all_squads_role_requested)
		tactical_hud.auto_group_reserve_requested.connect(_on_auto_group_reserve_requested)
		tactical_hud.set_squad_role_requested.connect(_on_set_squad_role_requested)
		tactical_hud.toggle_commander_delegation_requested.connect(_on_toggle_commander_delegation)
		tactical_hud.open_strategic_map_requested.connect(_on_open_strategic_map)
		tactical_hud.place_guard_post_requested.connect(func(): _on_select_building("guard_post"))
		tactical_hud.delete_guard_post_requested.connect(_on_delete_guard_post_by_pid)
		tactical_hud.appoint_lieutenant_requested.connect(_on_appoint_lieutenant_requested)
		tactical_hud.disband_squad_requested.connect(_on_disband_squad_requested)
		tactical_hud.dispatch_support_requested.connect(_on_dispatch_support_requested)
		tactical_hud.lead_general_to_alert_requested.connect(_on_lead_general_to_alert)
		tactical_hud.trigger_test_raid_requested.connect(_on_trigger_test_raid)
		tactical_hud.skip_raid_warning_requested.connect(_on_skip_raid_warning)
		tactical_hud.repair_all_requested.connect(_on_repair_all_requested)
		tactical_hud.sos_retreat_to_camp_requested.connect(_on_sos_retreat_to_camp)
		strategic_map.assign_post_requested.connect(_on_assign_squad_post_requested)
		strategic_map.deploy_reserve_post_requested.connect(_on_deploy_reserve_post_requested)
		strategic_map.detach_squad_to_requested.connect(_on_detach_squad_to_requested)
		strategic_map.reattach_all_squads_requested.connect(_on_reattach_all_squads_requested)
		strategic_map.recall_all_to_camp_requested.connect(_on_recall_all_garrison_requested)
		strategic_map.restore_previous_deployments_requested.connect(_on_restore_previous_deployments_requested)
		building_inventory.inventory_changed.connect(func():
			if hud != null:
				hud.refresh_inventory_ui(building_inventory)
		)
		hud.refresh_inventory_ui(building_inventory)
		hud.refresh_commander_shop_ui(garrison_commander)

	_init_terrain()
	if general != null:
		general.position = _configured_general_spawn()
	_swamp_region = SwampRegion.new()
	add_child(_swamp_region)
	_swamp_region.setup(_tgen, general, _soldier_nodes, stockpile, sfx, strategic_map, hud, command_center)
	_swamp_region.replay_requested.connect(_on_swamp_replay_requested)
	_spawn_camps()
	_spawn_environment_models()
	_spawn_initial_army()
	_spawn_chests()
	_spawn_resource_nodes()
	_recalc_warehouse_count()

	if hud != null:
		hud.on_gold_changed(economy.banked, economy.pending)
		hud.on_army_changed(army)
		hud.on_command_changed(army_controller.current_command)

	# Auto-login as account "thi" for quick playtesting with saved progress
	if not AccountManager.login("thi", "huynhbathi2006@")["ok"]:
		AccountManager.register("thi", "huynhbathi2006@")
	_on_authenticated("thi", AccountManager.save_path_for("thi"))


func _configured_general_spawn() -> Vector3:
	var gsp: Array = _wcfg.get("general_spawn", [0.0, 6.0])
	var gx := float(gsp[0]) if gsp.size() >= 2 else 0.0
	var gz := float(gsp[1]) if gsp.size() >= 2 else 6.0
	return Vector3(gx, _ground_y(gx, gz) + 0.25, gz)


func _ensure_art_systems() -> void:
	if art_theme == null and ResourceLoader.exists("res://config/medieval_art_theme.tres"):
		art_theme = ResourceLoader.load("res://config/medieval_art_theme.tres") as ArtThemeResource
	if art_theme == null:
		art_theme = ArtThemeResource.new()
	if _mat_lib == null:
		_mat_lib = MedievalMaterialLibrary.new(art_theme)
	if _shared_mat_lib == null:
		_shared_mat_lib = _mat_lib


func _refresh_grid_border_visibility() -> void:
	var show_guides := (_placing_type != "") or _edit_mode or _territory_mode
	if _owned_border_holder != null and is_instance_valid(_owned_border_holder):
		_owned_border_holder.visible = show_guides
	if _camp_zone_ring_node != null and is_instance_valid(_camp_zone_ring_node):
		_camp_zone_ring_node.visible = false


func _refresh_medieval_ground_and_scatter() -> void:
	if _bulk_wall_batching:
		return
	if _tview != null and _tgen != null:
		_tview.update_splatmap(_tgen, _wcfg, construction.buildings, construction.grid, CAMP_CENTER)
	if _prop_scatter != null:
		_prop_scatter.refresh_occupied_cells(construction.grid)


func _init_terrain() -> void:
	_ensure_art_systems()
	var ground_node := get_node_or_null("Ground")
	if ground_node != null:
		ground_node.queue_free()
	_wcfg = {}
	if FileAccess.file_exists("res://config/world.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.open("res://config/world.json", FileAccess.READ).get_as_text())
		if parsed is Dictionary:
			_wcfg = parsed
	_tgen = TerrainGen.new(_wcfg, int(_wcfg.get("seed", 20261223)))
	_tgen.set_owned_plots(territory_system.owned_plots)
	if general != null:
		general.terrain_ref = _tgen
		general.position = _configured_general_spawn()
	construction.grid.set_owned_plots(territory_system.owned_plots)
	_tview = TerrainView.new()
	_tview.apply_art_theme(art_theme)
	add_child(_tview)
	_tview.build(_tgen, -200, 680, -440, 280)
	_rebuild_owned_territory_borders()


func _spawn_environment_models() -> void:
	_ensure_art_systems()
	var lg_vis := art_theme.large_prop_vis_dist
	if general != null:
		var m := _attach_glb(general, "res://assets/models/general.glb")
		if m != null:
			m.name = "Model"
	_camp_zone_ring_node = _place_glb("res://assets/models/camp_zone_ring.glb", CAMP_CENTER)
	if _camp_zone_ring_node != null:
		_camp_zone_ring_node.visible = false
	var th := _place_glb("res://assets/models/town_hall_lv1.glb", CAMP_CENTER)
	_building_nodes[1] = th
	_attach_raider_wall_collider(1, th, "town_hall")
	_place_glb("res://assets/models/camp_fire.glb", Vector3(5.5, 0, -3.5))
	_place_glb("res://assets/models/camp_banner.glb", Vector3(0, 0, -7.0))
	var bl_lair := _place_glb("res://assets/models/boss_lair.glb", Vector3(0, _ground_y(0, -170), -170.0))
	if bl_lair != null:
		_configure_prop_culling(bl_lair, graphics_preset != "low", lg_vis)
	_build_monster_fortresses()
	_spawn_rich_world_props()


func _spawn_initial_army() -> void:
	if use_mass_battle:
		army.recruit_batch(CombatRules.UnitType.INFANTRY, 5)
		army.recruit_batch(CombatRules.UnitType.ARCHER, 3)
		return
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
	s.terrain_ref = _tgen
	s.grid_ref = construction.grid
	s.setup(u)
	var model_path := "res://assets/models/soldier_infantry.glb"
	if u.type == CombatRules.UnitType.ARCHER:
		model_path = "res://assets/models/soldier_archer.glb"
	elif u.type == CombatRules.UnitType.CAVALRY:
		model_path = "res://assets/models/soldier_cavalry.glb"
	_attach_glb(s, model_path)
	s.attacked.connect(_on_soldier_attacked.bind(s))
	add_child(s)
	if _swamp_region != null and _swamp_region.story_state.fang_weapon_owned:
		_swamp_region.equip_fang_weapon_on_unit(s)
	var init_idx := _soldier_nodes.size()
	var init_slot := command_center.garrison_slot_pos(init_idx, u.type, CAMP_CENTER)
	init_slot.y = _ground_y(init_slot.x, init_slot.z) + 0.2
	s.global_position = init_slot
	_soldier_nodes.append(s)


func _spawn_camps() -> void:
	var c1_arr: Array = _wcfg.get("camps", {}).get("camp_1", {}).get("center", [-18, -96])
	_create_camp(Vector3(float(c1_arr[0]), 0, float(c1_arr[1])), 8, 0, false)
	_create_camp(Vector3(-85, 0, -100), 10, 6, false)
	_create_camp(Vector3(85, 0, -110), 14, 10, false)
	_create_camp(Vector3(0, 0, -170), 6, 4, true)


func _create_camp(center: Vector3, melee_count: int, ranged_count: int, has_boss: bool) -> void:
	var camp := EnemyCamp.new()
	camp.is_boss_camp = has_boss
	camp.camp_center = center
	add_child(camp)
	camp.enemy_down.connect(_on_enemy_down)
	camp.boss_down.connect(_on_boss_down)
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
	e.collision_mask = 1 | 16
	e.terrain_ref = _tgen
	e.grid_ref = construction.grid
	e.territory_ref = territory_system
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
	return _tgen.walkable_height_at(x, z)


func _spawn_chests() -> void:
	var p1 := Vector3(-45, _ground_y(-45, -50), -50)
	var p2 := Vector3(95, _ground_y(95, -70), -70)
	for pair in [["chest_1", p1], ["chest_2", p2]]:
		var cid: String = pair[0]
		var cpos: Vector3 = pair[1]
		var closed_n := _place_glb("res://assets/models/treasure_chest.glb", cpos)
		var open_n := _place_glb("res://assets/models/treasure_chest_open.glb", cpos)
		if open_n != null:
			open_n.visible = false
		_add_box_collider(closed_n, Vector3(1.0, 1.0, 1.0))
		_chests[cid] = {"pos": cpos, "node": closed_n, "closed_node": closed_n, "open_node": open_n}


func _update_chest_visuals() -> void:
	for cid in _chests.keys():
		var info: Dictionary = _chests[cid]
		var is_open: bool = (cid in expedition.chests_opened) or (cid in expedition._session_chests)
		var closed_n: Node3D = info.get("closed_node")
		var open_n: Node3D = info.get("open_node")
		if closed_n != null:
			closed_n.visible = not is_open
		if open_n != null:
			open_n.visible = is_open


func _spawn_resource_nodes() -> void:
	var seed_val := int(_wcfg.get("seed", 20261223))
	var layout := ResourceLayout.generate(seed_val, _tgen, _wcfg)
	for item in layout:
		var pos: Vector3 = item["pos"]
		pos.y = _ground_y(pos.x, pos.z)
		var model_path := "res://assets/models/resource_tree.glb"
		if item["type"] == "stone":
			model_path = "res://assets/models/resource_rock.glb"
		elif item["type"] == "iron_ore":
			model_path = "res://assets/models/resource_iron.glb"
		var n := _place_glb(model_path, pos)
		if n != null:
			_configure_prop_culling(n, graphics_preset == "high", 135.0)
		_add_box_collider(n, Vector3(1.2, 2.5, 1.2))
		_resource_nodes.append({"type": item["type"], "pos": pos, "remaining": item["remaining"], "node": n})


func _physics_process(delta: float) -> void:
	if general == null:
		return
	step_auto_save(delta)
	_step_consumption_rates(delta)

	general.block_left_drag = _placing_type.begins_with("wall_")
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
	elif Input.is_action_just_released("attack") and get_viewport().gui_get_hovered_control() == null and not general.was_camera_drag and _placing_type == "" and not _edit_mode and not _territory_mode and _placing_formation_sid < 0:
		CombatFX.play_anim(general, "attack", true)
		CombatFX.spawn_melee_slash(self, general)
		var allow_dam_gen := army_controller.current_command == CombatRules.Command.ADVANCE
		var hit_id_atk := general.try_attack(general.facing, _gather_enemy_dicts())
		var bridge_hits := battle_bridge.query_general_melee_hits(general.global_position, general.facing, CombatRules.GENERAL_ATTACK_RANGE, General.BASE_DAMAGE) if battle_bridge != null else 0
		sfx.play_3d("sword" if (hit_id_atk >= 0 or bridge_hits > 0) else "sword_swing", general.global_position, 60)
		if hit_id_atk >= 0:
			var hit_e := _find_enemy_by_id(hit_id_atk)
			if hit_e != null:
				hit_e.take_damage(General.BASE_DAMAGE)
				_play_hit_fx(hit_e, general.global_position)
				CombatFX.spawn_damage_number(self, hit_e.global_position, General.BASE_DAMAGE, Color(1.0, 0.85, 0.2))
				CombatFX.spawn_hit_sparks(self, hit_e.global_position, Color(1.0, 0.85, 0.3))
				CombatFX.update_overhead_hp(hit_e, hit_e.unit_state.hp, hit_e.unit_state.max_hp)
				if hit_e.unit_state.is_down():
					hit_e.visible = false
					sfx.play_3d("monster_die", hit_e.global_position, 140)
			elif _swamp_region != null and _swamp_region.has_target(hit_id_atk, allow_dam_gen):
				_swamp_region.apply_hit(hit_id_atk, General.BASE_DAMAGE, general.global_position, 0)
	elif Input.is_action_just_pressed("attack") and get_viewport().gui_get_hovered_control() == null and _placing_formation_sid > 0:
		_confirm_place_formation_ghost()
	elif Input.is_action_just_pressed("attack") and get_viewport().gui_get_hovered_control() == null and (_territory_mode or _placing_type != "" or _edit_mode):
		if _territory_mode:
			_try_purchase_hovered_plot()
		elif _placing_type != "":
			if _placing_type.begins_with("wall_"):
				_drag_wall_start = _hovered_grid_cell()
			else:
				_confirm_place_building()
		elif _edit_mode:
			if _resizing_gate_bid > 0:
				_confirm_resize_gate()
			elif _moving_bid > 0 or _moving_outpost_pid > 0:
				_confirm_move_building()
			else:
				_select_building_at_cursor()
	elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _drag_wall_start.x > -9000 and _placing_type.begins_with("wall_"):
		_confirm_drag_walls(_drag_wall_start, _hovered_grid_cell())
		_drag_wall_start = Vector2i(-9999, -9999)
	elif (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not general.is_dragging_camera and not general.was_camera_drag) or _just_pressed_key(KEY_ESCAPE):
		if strategic_map != null and strategic_map.visible and _just_pressed_key(KEY_ESCAPE):
			strategic_map.close_map()
		elif hud != null and hud.is_shop_open():
			hud.close_shop()
		elif hud != null and hud._menu_dropdown != null and hud._menu_dropdown.visible:
			hud.close_feature_menu()
		elif tactical_hud != null and tactical_hud.is_any_modal_open():
			tactical_hud.close_all_modals()
		elif _territory_mode:
			_set_territory_mode(false)
		elif _placing_type != "":
			_cancel_place_building()
		elif _resizing_gate_bid > 0:
			_cancel_resize_gate()
		elif _moving_bid > 0 or _moving_outpost_pid > 0:
			_cancel_move_building()
		elif _edit_mode:
			_on_toggle_edit_mode()
		elif _placing_formation_sid > 0:
			_cancel_place_formation_ghost()
	elif _edit_mode and (_selected_bid > 0 or _selected_outpost_pid > 0):
		if _just_pressed_key(KEY_A): _on_edit_select_all_same()
		elif _just_pressed_key(KEY_G): _on_edit_resize_gate()
		elif _just_pressed_key(KEY_K): _on_edit_store_to_inventory()
		elif _just_pressed_key(KEY_M): _on_edit_move()
		elif _just_pressed_key(KEY_U): _on_edit_upgrade()
		elif _just_pressed_key(KEY_X) or _just_pressed_key(KEY_DELETE): _on_edit_delete()

	if _just_pressed_key(KEY_R):
		if _placing_formation_sid > 0:
			_placing_formation_cols = 10 if _placing_formation_cols == 6 else (3 if _placing_formation_cols == 10 else 6)
			if hud != null:
				hud.set_hint("Đang bày trận Đội #%d (%d cột) · Click trái để đặt · Chuột phải/ESC hủy" % [_placing_formation_sid, _placing_formation_cols])
		elif _placing_type != "" or _moving_bid > 0 or _moving_outpost_pid > 0:
			var cur_bt := _placing_type
			if cur_bt == "" and _moving_bid > 0 and construction.buildings.has(_moving_bid):
				cur_bt = str(construction.buildings[_moving_bid].get("type", ""))
			if cur_bt.begins_with("wall_"):
				_placing_rot = 90 if (_placing_rot % 180) == 0 else 0
			else:
				_placing_rot = (_placing_rot + 90) % 360
			if _ghost_node != null:
				_ghost_node.rotation_degrees.y = float(_placing_rot)
		elif _edit_mode and (_selected_bid > 0 or _selected_outpost_pid > 0):
			_on_edit_rotate()

	# Tactical, Territory & Bag hotkeys
	if _just_pressed_key(KEY_M) and not _edit_mode and (hud == null or not hud.is_shop_open()):
		_on_toggle_strategic_map()
	elif _just_pressed_key(KEY_L):
		_on_toggle_territory_mode()
	elif _just_pressed_key(KEY_I):
		_on_toggle_inventory_modal()
	elif _just_pressed_key(KEY_T) and tactical_hud != null:
		tactical_hud.toggle_command_panel()
	elif _just_pressed_key(KEY_G):
		_on_toggle_auto_repair()
	elif _just_pressed_key(KEY_V):
		_on_toggle_shelter_alarm()
	elif _just_pressed_key(KEY_H) and tactical_hud != null:
		tactical_hud.toggle_rules_panel()
	elif _just_pressed_key(KEY_TAB) and tactical_hud != null:
		tactical_hud.toggle_dispatch_dialog()
	elif (_just_pressed_key(KEY_ENTER) or _just_pressed_key(KEY_KP_ENTER)):
		if strategic_map != null and strategic_map.visible and strategic_map.has_pending_order():
			strategic_map.confirm_pending_order()
		elif tactical_hud != null:
			tactical_hud.confirm_if_dispatch_open()
	elif _just_pressed_key(KEY_F1):
		_quick_hotkey_dispatch(0.25)
	elif _just_pressed_key(KEY_F2):
		_quick_hotkey_dispatch(0.50)
	elif _just_pressed_key(KEY_F3):
		_quick_hotkey_dispatch(0.75)
	elif _just_pressed_key(KEY_F4):
		_quick_hotkey_dispatch(1.00)
	elif _just_pressed_key(KEY_N) and (hud == null or not hud.is_shop_open()):
		if _day_night.t >= 0.30 and _day_night.t < 0.65:
			_day_night.t = 0.72
		elif _day_night.t >= 0.65 and _day_night.t < 0.80:
			_day_night.t = 0.02
		elif _day_night.t < 0.20 or _day_night.t >= 0.80:
			_day_night.t = 0.24
		else:
			_day_night.t = 0.38
		_step_sky_and_clouds(0.0)

	_update_building_ghost()
	if _territory_mode:
		_update_territory_hover()

	var enemy_dicts := _gather_enemy_dicts()
	var enemy_near := false
	for ed in enemy_dicts:
		if int(ed["hp"]) <= 0:
			continue
		var ep: Vector3 = ed["position"]
		if bool(ed.get("is_raider", false)) or general.global_position.distance_to(ep) <= 20.0:
			enemy_near = true
			break
		for s in _soldier_nodes:
			if not s.unit_state.is_down() and s.global_position.distance_to(ep) <= 18.0:
				enemy_near = true
				break
		if enemy_near:
			break
	battle_tracker.update(delta, enemy_near)

	var player_dicts := _gather_player_dicts()
	var boss_hp := 0
	var boss_max := 1500
	var show_boss := false
	for camp in _camps:
		camp.step(delta, player_dicts, CAMP_CENTER, CityZone.HALF_SIZE)
		for e in camp.enemies:
			if e.is_boss and not e.unit_state.is_down() and general.global_position.distance_to(e.global_position) <= 35.0:
				boss_hp = e.unit_state.hp
				boss_max = e.unit_state.max_hp
				show_boss = true
	if hud != null:
		hud.set_boss_hp(boss_hp, boss_max, show_boss)

	var idx_by_type := {0: 0, 1: 0, 2: 0, 3: 0}
	var unit_pos_map: Dictionary = {}
	var unit_state_map: Dictionary = {}
	for s in _soldier_nodes:
		unit_pos_map[s.unit_state.id] = s.global_position
		unit_state_map[s.unit_state.id] = s.unit_state

	var det_r := command_center.detect_radius()
	var lsh_r := command_center.leash_radius()
	var reg_r := command_center.regen_per_sec()
	var gar_slot_idx := 0

	for s in _soldier_nodes:
		var uid := s.unit_state.id
		var task := command_center.ensure_unit_task(uid)
		var pool_val := int(task.get("pool", CommandCenter.Pool.GARRISON))
		var ast := int(task["state"])
		var pid := int(task["post_id"])

		var aura := command_center.aura_multipliers_for(uid, s.global_position, unit_pos_map, unit_state_map)
		var dmg_m := float(aura["dmg_mul"])
		var dr_m := 1.0
		if pool_val == CommandCenter.Pool.GARRISON:
			var gaura := garrison_commander.aura_multipliers(s.global_position, CAMP_CENTER)
			dmg_m *= float(gaura["dmg_mul"])
			dr_m = float(gaura["dr_mul"])
		elif pid > 0 and command_center.posts.has(pid):
			var pbuff := command_center.post_combat_buffs(pid)
			dmg_m *= float(pbuff["dmg_mul"])
			dr_m *= float(pbuff["dr_mul"])
		s.aura_dmg_mul = dmg_m
		s.aura_speed_mul = float(aura["speed_mul"])
		s.aura_dr_mul = dr_m
		if ast == CommandCenter.AssignState.MESSENGER and pid > 0 and command_center.posts.has(pid):
			s.move_speed_mul = command_center.post_messenger_speed_mul(pid)
		elif pool_val == CommandCenter.Pool.GARRISON and ast == CommandCenter.AssignState.RESPOND:
			s.move_speed_mul = garrison_commander.dispatch_speed_mul()
		else:
			s.move_speed_mul = 1.0

		var sid_s := int(task.get("squad_id", -1))
		var sq_s: Squad = command_center.squads.get(sid_s) if sid_s > 0 else null
		if pool_val == CommandCenter.Pool.EXPEDITION and ast == CommandCenter.AssignState.FOLLOW and pid <= 0:
			var t := s.unit_state.type
			var idx: int = idx_by_type.get(t, 0)
			idx_by_type[t] = idx + 1
			var slot := _sanitize_expedition_slot(ArmyController.formation_slot(t, idx, general.global_position, general.move_heading), general.global_position)
			s.step(delta, army_controller.current_command, general.global_position, slot, enemy_dicts, general.unit_state.is_down())
		elif sq_s != null and sq_s.role == Squad.Role.GARRISON and sq_s.order_type == Squad.OrderType.GUARD_POST and pid > 0 and command_center.posts.has(pid):
			var pcenter: Vector3 = command_center.posts[pid]["pos"]
			var pslot := CAMP_CENTER if ast == CommandCenter.AssignState.MESSENGER else command_center.post_slot_pos(pid, int(task["slot_idx"]), s.unit_state.type)
			var p_det := command_center.post_detect_radius(pid)
			var p_lsh := command_center.post_leash_radius(pid)
			var p_reg := command_center.post_regen_per_sec(pid)
			s.step_tactical(delta, task, pcenter, pslot, p_det, p_lsh, p_reg, enemy_dicts)
		elif sq_s != null and sq_s.role == Squad.Role.GARRISON and (sq_s.order_type == Squad.OrderType.LINE_FORMATION or sq_s.order_type == Squad.OrderType.POINT_GUARD):
			var fslot: Vector3 = sq_s.slot_map.get(uid, sq_s.anchor_pos)
			s.step_tactical(delta, task, fslot, fslot, 22.0, 28.0, reg_r, enemy_dicts, sq_s.facing_dir)
		elif pool_val == CommandCenter.Pool.GARRISON or (sq_s != null and sq_s.role == Squad.Role.GARRISON):
			var gslot := command_center.garrison_slot_pos(gar_slot_idx, s.unit_state.type, CAMP_CENTER)
			gar_slot_idx += 1
			s.step_tactical(delta, task, CAMP_CENTER, gslot, 20.0, 26.0, reg_r, enemy_dicts)
		else:
			s.step_tactical(delta, task, general.global_position, general.global_position, det_r, lsh_r, reg_r, enemy_dicts)

	check_camp_entry(general.global_position)
	construction.update(delta, stockpile)
	_step_civilian_shelters(delta, enemy_dicts)
	_step_woodcutters(delta)
	_step_miners(delta)
	_step_builders(delta, enemy_dicts)
	if battle_bridge != null and use_mass_battle:
		battle_bridge.fill_player_unit_positions(unit_pos_map)
	_step_raiders(delta, player_dicts)
	step_scout_messengers(delta, enemy_dicts)
	_step_commander(delta, enemy_dicts)
	_step_tactical_systems(delta, unit_pos_map, unit_state_map)
	if battle_bridge != null and use_mass_battle:
		battle_bridge.commander_controlled = (garrison_commander != null and garrison_commander.is_active() and command_center != null and command_center.commander_delegated)
		battle_bridge.commander_speed_mul = garrison_commander.dispatch_speed_mul() if battle_bridge.commander_controlled else 1.0
		if _mass_battle_army_dirty:
			_mass_battle_army_dirty = false
			battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER, false)
		var threat_pos := Vector3(99999.0, 0.0, 99999.0)
		var alert_near_camp := false
		if alert_system != null:
			for aid_c in alert_system.alerts.keys():
				var al_p: Vector3 = alert_system.alerts[aid_c].get("pos", Vector3.ZERO)
				if al_p.distance_to(CAMP_CENTER) < 160.0:
					alert_near_camp = true
					threat_pos = al_p
					break
		if threat_pos.x >= 90000.0 and not _raiders.is_empty():
			for re_t in _raiders:
				if is_instance_valid(re_t) and not re_t.unit_state.is_down():
					threat_pos = re_t.global_position
					break
		if threat_pos.x >= 90000.0 and battle_bridge.has_active_raid_units():
			for mk_t in battle_bridge.get_map_squad_markers():
				if int(mk_t["faction"]) == WorldBattleBridge.FACTION_ENEMY and (mk_t["pos"] as Vector3).distance_to(CAMP_CENTER) < 180.0:
					threat_pos = mk_t["pos"]
					break
		var under_threat: bool = (not _raiders.is_empty()) or alert_near_camp or battle_bridge.has_active_raid_units()
		if under_threat:
			_garrison_calm_timer = 0.0
			battle_bridge.set_garrison_mobilized(true)
		else:
			_garrison_calm_timer += delta
			if _garrison_calm_timer >= 6.0:
				battle_bridge.set_garrison_mobilized(false)
		var gen_yaw := atan2(general.move_heading.x, -general.move_heading.z) if general.move_heading.length_squared() > 0.01 else atan2(general.facing.x, -general.facing.z)
		var gen_moving := general.velocity.length_squared() > 0.25
		var active_node_enemies: Array = []
		for re_n in _raiders:
			if is_instance_valid(re_n) and not re_n.unit_state.is_down():
				active_node_enemies.append(re_n)
		for camp_n in _camps:
			if not camp_n.is_dormant:
				for ce_n in camp_n.enemies:
					if is_instance_valid(ce_n) and not ce_n.unit_state.is_down():
						active_node_enemies.append(ce_n)
		battle_bridge.step(delta, army_controller.current_command, general.global_position, CAMP_CENTER, sfx, gen_yaw, gen_moving, threat_pos, alert_system, active_node_enemies)
		if raid_director.state == RaidDirector.State.ACTIVE:
			if _raid_bldgs_dirty:
				_rebuild_cached_raid_target_bldgs()
			battle_bridge.step_raid_building_attacks(delta, _cached_raid_target_bldgs, _on_raider_attacked_building, CAMP_CENTER)
			_check_raid_completion_now()
		if hud != null:
			hud.update_expedition_tray(battle_bridge.get_expedition_squad_infos(), _placing_formation_sid)
			var near_citadel := general.global_position.distance_to(Vector3(CitadelTerrain.CENTER.x, 0.0, CitadelTerrain.CENTER.y)) < 230.0
			hud.update_citadel_siege(near_citadel, battle_bridge.get_citadel_siege_status())
		if strategic_map != null and strategic_map.visible:
			strategic_map.sync_mass_squads(battle_bridge.get_map_squad_markers())
		if _placing_formation_sid > 0 and _formation_ghost != null:
			_update_formation_ghost_preview()
	_step_watchtowers(delta)
	_step_workshops(delta)
	_gate_step_timer += delta
	if _gate_step_timer >= 0.10:
		_gate_step_timer = 0.0
		_step_gates()
	_step_sky_and_clouds(delta)
	_clamp_characters_above_terrain()

	sfx.step_march(delta, general.velocity.length_squared() > 0.1)
	_update_battlefield_audio_mix(delta, show_boss)
	var gen_moving := Vector2(general.velocity.x, general.velocity.z).length_squared() > 0.1
	CombatFX.play_anim(general, "walk-loop" if gen_moving else "idle-loop")
	for s in _soldier_nodes:
		if s.visible and not s.unit_state.is_down():
			var smov := Vector2(s.velocity.x, s.velocity.z).length_squared() > 0.1
			CombatFX.play_anim(s, "walk-loop" if smov else "idle-loop")
	for camp in _camps:
		if camp.is_dormant:
			continue
		for e in camp.enemies:
			if e.visible:
				var emov := Vector2(e.velocity.x, e.velocity.z).length_squared() > 0.1
				CombatFX.play_anim(e, "walk-loop" if emov else "idle-loop")
	for re in _raiders:
		if is_instance_valid(re) and re.visible:
			var rmov := Vector2(re.velocity.x, re.velocity.z).length_squared() > 0.1
			CombatFX.play_anim(re, "walk-loop" if rmov else "idle-loop")
	_step_resource_respawns(delta)


func _find_enemy_by_id(eid: int) -> Enemy:
	for re in _raiders:
		if is_instance_valid(re) and re.unit_state.id == eid:
			return re
	for camp in _camps:
		for e in camp.enemies:
			if e.unit_state.id == eid:
				return e
	return null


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
				"is_raider": false,
				"power": Power.enemy_power(e.kind_name),
			})
	for re in _raiders:
		if is_instance_valid(re) and not re.unit_state.is_down():
			arr.append({
				"id": re.unit_state.id,
				"position": re.global_position,
				"radius": re.body_radius,
				"hp": re.unit_state.hp,
				"type": re.unit_state.type,
				"returning": false,
				"is_raider": true,
				"power": Power.enemy_power(re.kind_name) * re.elite_mul,
			})
	if use_mass_battle and battle_bridge != null:
		arr.append_array(battle_bridge.get_active_raid_clusters())
	if _resizing_gate_bid > 0:
		_update_resize_gate_preview()
	if _swamp_region != null:
		arr.append_array(_swamp_region.gather_enemy_dicts(army_controller.current_command == CombatRules.Command.ADVANCE))
	return arr


func _sanitize_expedition_slot(slot: Vector3, gpos: Vector3) -> Vector3:
	var out := slot
	# Keep formation slots on the same side of the East-West main river as General (prevent slots landing in water/bridge)
	var rz_g := -30.0 + 12.0 * sin(gpos.x * 0.03)
	var rz_s := -30.0 + 12.0 * sin(out.x * 0.03)
	if absf(gpos.z - rz_g) >= 5.2:
		if gpos.z > rz_g and out.z < rz_s + 5.8:
			out.z = rz_s + 5.8
		elif gpos.z < rz_g and out.z > rz_s - 5.8:
			out.z = rz_s - 5.8
	# Keep formation slots on the same side of the North-South tributary stream (z in [-41.5, 12.0]) as General
	if gpos.z >= -41.5 and gpos.z < 12.0:
		var sx_g := Soldier._stream_center_x(gpos.z)
		var sx_s := Soldier._stream_center_x(out.z)
		if absf(gpos.x - sx_g) >= 4.6 and out.z < 12.0:
			if gpos.x < sx_g and out.x > sx_s - 5.0:
				out.x = sx_s - 5.0
			elif gpos.x > sx_g and out.x < sx_s + 5.0:
				out.x = sx_s + 5.0
	return out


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
	if use_mass_battle and battle_bridge != null:
		for mk_p in battle_bridge.get_map_squad_markers():
			if int(mk_p["faction"]) == WorldBattleBridge.FACTION_PLAYER:
				arr.append({
					"id": - 1000 - int(mk_p["brain_sid"]),
					"position": mk_p["pos"],
					"radius": 1.1,
					"hp": maxi(1, int(mk_p["count"]) * 40),
					"type": int(mk_p["unit_type"]),
				})
	if garrison_commander.is_active() and _commander_node != null:
		arr.append({
			"id": - 2,
			"position": _commander_node.global_position,
			"radius": 0.6,
			"hp": garrison_commander.hp,
			"type": CombatRules.UnitType.INFANTRY,
		})
	return arr


func _on_soldier_attacked(target_id: int, amount: int, attacker_soldier: Soldier = null) -> void:
	var e := _find_enemy_by_id(target_id)
	if e == null:
		var allow_dam_s := army_controller.current_command == CombatRules.Command.ADVANCE
		if _swamp_region != null and _swamp_region.has_target(target_id, allow_dam_s):
			var spos := attacker_soldier.global_position if is_instance_valid(attacker_soldier) else (general.global_position if general != null else Vector3.ZERO)
			var sid := attacker_soldier.unit_state.id if is_instance_valid(attacker_soldier) else 0
			var tpos := spos
			for ed in _swamp_region.gather_enemy_dicts(allow_dam_s):
				if int(ed.get("id", -1)) == target_id:
					tpos = ed.get("position", spos)
					break
			var s_ref := attacker_soldier
			if s_ref == null:
				for s in _soldier_nodes:
					if s.current_target_id == target_id:
						s_ref = s
						spos = s.global_position
						sid = s.unit_state.id
						break
			if is_instance_valid(s_ref):
				CombatFX.play_anim(s_ref, "attack", true)
				if s_ref.unit_state.type == CombatRules.UnitType.ARCHER:
					_spawn_arrow(s_ref.global_position, tpos)
					sfx.play_3d("bow", s_ref.global_position, 70)
				else:
					_play_swing_fx(s_ref)
					sfx.play_3d("sword", s_ref.global_position, 65)
			_swamp_region.apply_hit(target_id, amount, spos, sid)
		return
	var attacker_pos := general.global_position if general != null else e.global_position
	for s in _soldier_nodes:
		if s.current_target_id == target_id:
			attacker_pos = s.global_position
			CombatFX.play_anim(s, "attack", true)
			if s.unit_state.type == CombatRules.UnitType.ARCHER:
				_spawn_arrow(s.global_position, e.global_position)
				sfx.play_3d("bow", s.global_position, 70)
			else:
				_play_swing_fx(s)
				sfx.play_3d("sword", e.global_position, 65)
			break
	e.take_damage(amount)
	_play_hit_fx(e, attacker_pos)
	CombatFX.spawn_damage_number(self, e.global_position, amount, Color(1.0, 0.85, 0.2))
	CombatFX.spawn_hit_sparks(self, e.global_position, Color(1.0, 0.85, 0.3))
	CombatFX.update_overhead_hp(e, e.unit_state.hp, e.unit_state.max_hp)
	if e.unit_state.is_down():
		e.visible = false
		sfx.play_3d("monster_die", e.global_position, 140)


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
				if e.global_position.distance_to(target_pos) <= e.attack_range + 2.0:
					_spawn_arrow(e.global_position, target_pos)
					sfx.play("bow")
					break

	for re in _raiders:
		if is_instance_valid(re) and not re.unit_state.is_down() and re.unit_state.type == CombatRules.UnitType.ARCHER and re.state == Enemy.State.ATTACK:
			if re.global_position.distance_to(target_pos) <= re.attack_range + 2.0:
				_spawn_arrow(re.global_position, target_pos)
				sfx.play("bow")
				break

	if target_id == 0 and general != null:
		general.unit_state.take_damage(amount)
		_play_hit_fx(general, general.global_position - general.facing)
		CombatFX.spawn_damage_number(self, general.global_position, amount, Color(1.0, 0.25, 0.25))
		CombatFX.spawn_hit_sparks(self, general.global_position, Color(1.0, 0.3, 0.2))
		if hud != null:
			hud.on_general_hp_changed(general.unit_state.hp, general.unit_state.max_hp)
		if general.unit_state.is_down():
			if raid_director.state == RaidDirector.State.ACTIVE:
				general.global_position = Vector3(0, _ground_y(0, 4.0) + 0.2, 4.0)
				general.unit_state.hp = maxi(1, int(general.unit_state.max_hp * 0.5))
				if hud != null:
					hud.on_general_hp_changed(general.unit_state.hp, general.unit_state.max_hp)
					hud.set_hint("Tướng trọng thương được đưa về Nhà chính – Đợt tập kích vẫn tiếp diễn!")
			else:
				expedition.general_down()
		return
	if target_id <= -1000 and use_mass_battle and battle_bridge != null:
		var bsid := -1000 - target_id
		if battle_bridge.brain.squads.has(bsid):
			var sq_t: Dictionary = battle_bridge.brain.squads[bsid]
			var cpos_t: Vector3 = sq_t.get("centroid", sq_t.get("anchor", Vector3.ZERO))
			battle_bridge.apply_external_aoe_damage(cpos_t, 2.5, amount, WorldBattleBridge.FACTION_PLAYER)
		return
	if target_id == -2 and garrison_commander.is_active():
		garrison_commander.take_damage(amount)
		if _commander_node != null:
			_play_hit_fx(_commander_node, CAMP_CENTER)
			CombatFX.spawn_damage_number(self, _commander_node.global_position, amount, Color(1.0, 0.35, 0.25))
			CombatFX.update_overhead_hp(_commander_node, garrison_commander.hp, garrison_commander.max_hp)
		return
	if target_id >= 100000:
		_on_civilian_attacked(target_id - 100000, amount)
		return
	for s in _soldier_nodes:
		if s.unit_state.id == target_id:
			var final_amt := maxi(1, int(round(float(amount) * s.aura_dr_mul)))
			s.unit_state.take_damage(final_amt)
			_play_hit_fx(s, s.global_position)
			CombatFX.spawn_damage_number(self, s.global_position, final_amt, Color(1.0, 0.25, 0.25))
			CombatFX.spawn_hit_sparks(self, s.global_position, Color(1.0, 0.3, 0.2))
			CombatFX.update_overhead_hp(s, s.unit_state.hp, s.unit_state.max_hp)
			if s.unit_state.is_down():
				s.play_death_and_hide()
			if hud != null:
				hud.on_army_changed(army)
			return


func _on_enemy_down(_id: int, gold: int) -> void:
	economy.add_pending(gold)


func _on_boss_down(_id: int) -> void:
	if general != null and general.unit_state.is_down():
		return
	expedition.boss_killed()
	sfx.play("gold")
	_sync_hud_resources()
	_auto_save()


func _try_open_nearby_chest() -> void:
	for cid in _chests.keys():
		if general.global_position.distance_to(_chests[cid]["pos"]) <= 2.5:
			if expedition.open_chest(cid):
				_update_chest_visuals()
				sfx.play("gold")
				if hud != null:
					hud.set_hint("Đã mở rương (+%d Vàng chờ cất)!" % int(Expedition.CHEST_GOLD.get(cid, 100)))
			return


func _revive_all_soldiers(force_reposition_all_in_camp: bool = false) -> void:
	army.restore_all()
	_mark_mass_battle_army_dirty()
	var gar_i := 0
	for s in _soldier_nodes:
		if not is_instance_valid(s) or s.unit_state == null:
			continue
		var t := command_center.ensure_unit_task(s.unit_state.id)
		var pid := int(t["post_id"])
		var pool_val := int(t.get("pool", CommandCenter.Pool.GARRISON))
		var floor_y := _ground_y(s.global_position.x, s.global_position.z)
		var trapped_in_hall := Vector2(s.global_position.x, s.global_position.z).length() < 3.6
		var fell_under := s.global_position.y < floor_y - 0.35 or absf(s.global_position.x) > 190.0 or s.global_position.z > 72.0 or s.global_position.z < -212.0
		if not s.visible or fell_under or trapped_in_hall or force_reposition_all_in_camp:
			var spawn_p := CAMP_CENTER
			if pid > 0 and command_center.posts.has(pid):
				spawn_p = command_center.post_slot_pos(pid, int(t["slot_idx"]), s.unit_state.type)
				if _tgen != null and (_tgen.surface_at(spawn_p.x, spawn_p.z) == TerrainGen.Surface.WATER or _ground_y(spawn_p.x, spawn_p.z) < 0.0):
					spawn_p = command_center.posts[pid]["pos"]
			elif pool_val == CommandCenter.Pool.EXPEDITION and general != null:
				var ang := float(gar_i) * 0.9
				spawn_p = general.global_position + Vector3(cos(ang) * 2.5, 0.0, sin(ang) * 2.5)
			else:
				spawn_p = command_center.garrison_slot_pos(gar_i, s.unit_state.type, CAMP_CENTER)
			spawn_p.x = clampf(spawn_p.x, -185.0, 665.0)
			spawn_p.z = clampf(spawn_p.z, -425.0, 265.0)
			spawn_p.y = _ground_y(spawn_p.x, spawn_p.z) + 0.25
			s.global_position = spawn_p
			s.velocity = Vector3.ZERO
		gar_i += 1
		s.reset_death_visual()
		CombatFX.update_overhead_hp(s, s.unit_state.hp, s.unit_state.max_hp)
	if hud != null:
		hud.on_army_changed(army)


func _clamp_body_above_ground(body: CharacterBody3D) -> void:
	if body == null or not is_instance_valid(body) or not body.is_inside_tree():
		return
	var p := body.global_position
	var clamped_x := clampf(p.x, -188.0, 668.0)
	var clamped_z := clampf(p.z, -428.0, 268.0)
	var fy := _ground_y(clamped_x, clamped_z)
	if p.x != clamped_x or p.z != clamped_z or p.y < fy - 0.30:
		body.global_position = Vector3(clamped_x, fy + 0.18, clamped_z)
		if body.velocity.y < 0.0:
			body.velocity.y = 0.0


func _clamp_characters_above_terrain() -> void:
	if general != null:
		_clamp_body_above_ground(general)
	for s in _soldier_nodes:
		if is_instance_valid(s) and s.visible:
			_clamp_body_above_ground(s)
	for camp in _camps:
		if camp.is_dormant:
			continue
		for e in camp.enemies:
			if is_instance_valid(e) and e.visible and not e.is_perched:
				_clamp_body_above_ground(e)
	for re in _raiders:
		if is_instance_valid(re) and re.visible:
			_clamp_body_above_ground(re)


func _on_battle_ended() -> void:
	# KHONG hoi sinh linh giua duong vien chinh khi vua roi khoi giao tranh!
	# Linh chi duoc hoi sinh khi Chi huy thuc su ve toi ben trong Tuong Thanh (check_camp_entry) hoac ket thuc dot Tap kich.
	for camp in _camps:
		camp.on_battle_ended()


func _is_inside_city_stronghold(pos: Vector3) -> bool:
	if construction != null and construction.grid != null:
		var wb := construction.grid._wall_box_bounds()
		if not wb.is_empty() and (wb[1] - wb[0]) >= 8 and (wb[3] - wb[2]) >= 8:
			var gc := BaseGrid.world_to_cell(pos)
			return gc.x >= (wb[0] + 2) and gc.x <= (wb[1] - 2) and gc.y >= (wb[2] + 2) and gc.y <= (wb[3] - 2)
	return CityZone.contains(pos)


func _on_returned_to_camp() -> void:
	_revive_all_soldiers(false)
	for camp in _camps:
		if not camp.is_boss_camp or not expedition.boss_defeated:
			camp.respawn_all()
		for e in camp.enemies:
			e.visible = not e.unit_state.is_down()
	_update_chest_visuals()
	_sync_hud_resources()
	_auto_save()


func _on_defeated() -> void:
	if general != null:
		general.global_position = Vector3(0, _ground_y(0, 6.0) + 0.25, 6.0)
		general.velocity = Vector3.ZERO
		general.unit_state.restore()
		if hud != null:
			hud.on_general_hp_changed(general.unit_state.hp, general.unit_state.max_hp)
			hud.set_hint("Đã thất bại! Rút về thành trì, mất chiến lợi phẩm chưa cất.")
	_revive_all_soldiers(true)
	for camp in _camps:
		if not camp.is_boss_camp or not expedition.boss_defeated:
			camp.respawn_all()
		for e in camp.enemies:
			e.visible = not e.unit_state.is_down()
	_update_chest_visuals()
	_sync_hud_resources()
	_auto_save()


func _on_victory() -> void:
	if hud != null:
		hud.set_hint("🏆 CHIẾN THẮNG! Đã tiêu diệt Chúa Quỷ (+500 Vàng)!")


func check_camp_entry(general_pos: Vector3) -> void:
	var in_camp := _is_inside_city_stronghold(general_pos)
	var raid_ongoing := (
		raid_director.state == RaidDirector.State.ACTIVE
		or not _raiders.is_empty()
		or not alert_system.alerts.is_empty()
		or (use_mass_battle and battle_bridge != null and battle_bridge.has_active_raid_units())
	)
	if in_camp and not was_in_camp:
		if general != null and not general.unit_state.is_down():
			general.unit_state.restore()
			if hud != null:
				hud.on_general_hp_changed(general.unit_state.hp, general.unit_state.max_hp)
		stockpile.bank_pending()
		_revive_all_soldiers(false)
		if expedition != null and not battle_tracker.in_battle():
			expedition.return_to_camp()
	elif in_camp and not raid_ongoing and not battle_tracker.in_battle():
		if economy.pending > 0 or (expedition != null and not expedition._session_chests.is_empty()):
			stockpile.bank_pending()
			if expedition != null:
				expedition.return_to_camp()
		# Chi hoi phuc linh khi trong thanh dang HOAN TOAN BINH YEN (khong co tap kich / bao dong)!
		var need_revive := false
		for u_chk in army.get_units():
			if u_chk != null and u_chk.is_down():
				need_revive = true
				break
		if not need_revive:
			for s in _soldier_nodes:
				if not s.visible or s.unit_state.is_down() or s.global_position.y < _ground_y(s.global_position.x, s.global_position.z) - 0.35:
					need_revive = true
					break
		if need_revive:
			economy.bank_pending()
			stockpile.bank_pending()
			_revive_all_soldiers(false)
	was_in_camp = in_camp


func _get_dropoff_pos(btype: String, ref_pos: Vector3 = Vector3.ZERO) -> Vector3:
	var best_pos := CAMP_CENTER
	var found := false
	var best_d := INF
	for bid in construction.buildings.keys():
		var b: Dictionary = construction.buildings[bid]
		if b.get("type", "") == btype and not bool(b.get("ruined", false)):
			var bp := _placement_world_pos(btype, b["cell"], int(b["rot"]))
			var d := bp.distance_to(ref_pos)
			if not found or d < best_d:
				best_d = d
				best_pos = bp
				found = true
	return best_pos


func _alloc_civ_uid(kind: String) -> int:
	var uid := _next_civ_uid
	_next_civ_uid += 1
	civilian_shelter.register_civilian(uid, kind)
	return uid


func _make_worker_dict(n: Node3D, default_res: String, civ_kind: String = "") -> Dictionary:
	var k := civ_kind if civ_kind != "" else ("woodcutter" if default_res == "wood" else "miner")
	return {
		"node": n,
		"civ_uid": _alloc_civ_uid(k),
		"state": "TO_NODE",
		"timer": 0.0,
		"carry": 0,
		"res": default_res,
		"target_idx": - 1,
		"path": [],
		"path_i": 0,
		"huddle_offset": Vector3(randf_range(-2.4, 2.4), 0.0, randf_range(3.6, 5.8)),
	}


func _on_buy_sawmill() -> void:
	if _has_building_type("sawmill"):
		if hud != null: hud.set_hint("Đã có Xưởng cưa!")
		return
	_on_select_building("sawmill")


func effective_worker_mul(kind: String) -> float:
	var lvl := clampi(int(worker_mastery_level.get(kind, 1)), 1, MAX_MASTERY_LEVEL)
	var lvl_mul := float(MASTERY_LEVEL_MULS.get(lvl, 1.0))
	return maxf(maxf(1.0, float(worker_mastery_mul.get(kind, 1.0))), lvl_mul)


func _sync_worker_mastery_systems() -> void:
	if repair_system != null:
		repair_system.builder_mastery_mul = effective_worker_mul("builder")


func _try_upgrade_worker_mastery(kind: String, vn_name: String, cap_cnt: int) -> void:
	var cur_mul := effective_worker_mul(kind)
	var nxt_lvl := -1
	for lv in [2, 3, 4]:
		if float(MASTERY_LEVEL_MULS[lv]) > cur_mul + 0.01:
			nxt_lvl = lv
			break
	if nxt_lvl < 0:
		if hud != null:
			hud.set_hint("Đã đạt tối đa %d %s & Tinh Thông tối đa (Hiệu suất x%.2f)!" % [cap_cnt, vn_name, cur_mul])
		return
	var ucost := int(MASTERY_UPGRADE_COSTS.get(nxt_lvl, 160))
	if economy.spend(ucost):
		worker_mastery_level[kind] = nxt_lvl
		worker_mastery_mul[kind] = maxf(float(worker_mastery_mul.get(kind, 1.0)), float(MASTERY_LEVEL_MULS[nxt_lvl]))
		_sync_worker_mastery_systems()
		sfx.play("advance")
		if hud != null:
			hud.set_hint("⚡ Đã nâng Tinh Thông %s lên Cấp %d (Sản lượng/Tốc độ x%.2f với %d thợ)!" % [vn_name, nxt_lvl, effective_worker_mul(kind), cap_cnt])
		_auto_save()
	elif hud != null:
		hud.set_hint("Đã đủ %d %s — Cần %d Vàng để nâng Tinh Thông lên Cấp %d (x%.2f)!" % [cap_cnt, vn_name, ucost, nxt_lvl, float(MASTERY_LEVEL_MULS[nxt_lvl])])


func _on_buy_woodcutter() -> void:
	if _woodcutters.size() >= MAX_WOODCUTTERS:
		_try_upgrade_worker_mastery("woodcutter", "Tiều phu", MAX_WOODCUTTERS)
		return
	if economy.spend(30):
		var spawn_p := _get_dropoff_pos("sawmill") + Vector3(randf_range(-1.5, 1.5), 0, 2.0)
		spawn_p.y = _ground_y(spawn_p.x, spawn_p.z)
		var wc := _place_glb("res://assets/models/woodcutter.glb", spawn_p)
		_woodcutters.append(_make_worker_dict(wc, "wood"))
		sfx.play("gold")
		if hud != null: hud.set_hint("Đã thuê thêm 1 Tiều phu (%d/%d)!" % [_woodcutters.size(), MAX_WOODCUTTERS])
		_auto_save()
	elif hud != null:
		hud.set_hint("Thiếu vàng (cần 30 Vàng)!")


func _follow_worker_waypoints(w: Dictionary, final_dest: Vector3, speed: float, delta: float) -> void:
	var n: Node3D = w.get("node")
	if n == null:
		return
	var w_wall_timer := float(w.get("wall_timer", 0.0)) - delta
	var w_wall_path: Array = w.get("wall_path", [])
	var w_wall_dest: Vector3 = w.get("wall_dest", Vector3(99999, 0, 99999))
	var w_dest_changed := Vector2(final_dest.x - w_wall_dest.x, final_dest.z - w_wall_dest.z).length() > 3.5
	var w_wp_blocked := (not w_wall_path.is_empty()) and w_wall_timer <= 0.0 and construction.grid.has_wall_on_segment(n.global_position, w_wall_path[0])
	if w_wall_path.is_empty() or w_dest_changed or w_wp_blocked:
		if construction.grid.has_wall_on_segment(n.global_position, final_dest):
			w_wall_path = construction.grid.find_wall_path(n.global_position, final_dest)
		else:
			w_wall_path = [final_dest]
		w["wall_path"] = w_wall_path
		w["wall_dest"] = final_dest
		w["wall_timer"] = 0.8
	else:
		w["wall_timer"] = w_wall_timer
	while w_wall_path.size() > 1:
		var wp_w: Vector3 = w_wall_path[0]
		if Vector2(wp_w.x - n.global_position.x, wp_w.z - n.global_position.z).length() <= 1.4 or not construction.grid.has_wall_on_segment(n.global_position, w_wall_path[1]):
			w_wall_path.remove_at(0)
		else:
			break
	var routed_dest: Vector3 = w_wall_path[0] if not w_wall_path.is_empty() else final_dest
	var path: Array = w.get("path", [])
	var need_repath := path.is_empty()
	if not need_repath:
		var last_p: Vector3 = path[path.size() - 1]
		if Vector2(last_p.x - routed_dest.x, last_p.z - routed_dest.z).length() > 2.0:
			need_repath = true
	if need_repath:
		var new_path := WorkerAI.find_terrain_path(n.global_position, routed_dest, _tgen)
		w["path"] = new_path
		w["path_i"] = 0
		path = new_path

	var idx: int = clampi(int(w.get("path_i", 0)), 0, maxi(0, path.size() - 1))
	while idx < path.size() - 1:
		var wp_check: Vector3 = path[idx]
		if Vector2(wp_check.x - n.global_position.x, wp_check.z - n.global_position.z).length() <= 1.3:
			idx += 1
		else:
			break
	w["path_i"] = idx
	var wp: Vector3 = path[idx] if not path.is_empty() else routed_dest
	var diff := Vector3(wp.x - n.global_position.x, 0.0, wp.z - n.global_position.z)
	if diff.length_squared() < 0.0001:
		n.position.y = _ground_y(n.global_position.x, n.global_position.z)
		return
	var dir := diff.normalized()
	var cur_y := _ground_y(n.global_position.x, n.global_position.z)
	var chosen := dir
	var probe := n.global_position + dir * 1.6
	if construction.grid.is_wall_blocked_at(probe) or _ground_y(probe.x, probe.z) - cur_y > WorkerAI.MAX_CLIMB:
		var found_dir := false
		for deg in [35.0, -35.0, 70.0, -70.0, 105.0, -105.0, 140.0, -140.0]:
			var cand := dir.rotated(Vector3.UP, deg_to_rad(deg))
			var cp := n.global_position + cand * 1.8
			if not construction.grid.is_wall_blocked_at(cp) and _ground_y(cp.x, cp.z) - cur_y <= WorkerAI.MAX_CLIMB:
				chosen = cand
				found_dir = true
				break
		if not found_dir:
			# Force repath around blocked cliff
			w["path"] = WorkerAI.find_terrain_path(n.global_position, routed_dest, _tgen)
			w["path_i"] = 0
	var flat_chosen := Vector3(chosen.x, 0.0, chosen.z)
	if n.is_inside_tree() and flat_chosen.length_squared() > 0.0001:
		n.look_at(n.global_position + flat_chosen.normalized(), Vector3.UP)
	n.global_position += chosen * speed * delta
	n.position.y = _ground_y(n.global_position.x, n.global_position.z)


func _on_stockpile_consumed(id: String, amount: int) -> void:
	if _consume_window.has(id) and amount > 0:
		_consume_window[id] = int(_consume_window[id]) + amount


func _step_consumption_rates(delta: float) -> void:
	_consume_rate_timer += delta
	if _consume_rate_timer >= 1.0:
		var inv_dt := 1.0 / _consume_rate_timer
		for k in ["wood", "stone", "iron_ore"]:
			var inst_rate := float(_consume_window.get(k, 0)) * inv_dt
			var prev_rate := float(_consume_rate_per_sec.get(k, 0.0))
			_consume_rate_per_sec[k] = lerpf(prev_rate, inst_rate, 0.5)
			_consume_window[k] = 0
		_consume_rate_timer = 0.0


func compute_needed_workers(kind: String, total_workers: int) -> int:
	if total_workers <= 0 or stockpile == null:
		return 0
	const AVG_TRIP_SEC := 10.0
	var carry_per_trip := 5.0 * effective_worker_mul(kind)
	var cap := stockpile.capacity()
	if kind == "woodcutter":
		var deficit := maxi(0, cap - stockpile.stored("wood"))
		if deficit == 0:
			return 0
		var rate := float(_consume_rate_per_sec.get("wood", 0.0))
		return clampi(int(ceil((float(deficit) + rate * AVG_TRIP_SEC) / carry_per_trip)), 1, total_workers)
	var d_stone := maxi(0, cap - stockpile.stored("stone"))
	var d_iron := maxi(0, cap - stockpile.stored("iron_ore"))
	var n_stone := 0 if d_stone == 0 else int(ceil((float(d_stone) + float(_consume_rate_per_sec.get("stone", 0.0)) * AVG_TRIP_SEC) / carry_per_trip))
	var n_iron := 0 if d_iron == 0 else int(ceil((float(d_iron) + float(_consume_rate_per_sec.get("iron_ore", 0.0)) * AVG_TRIP_SEC) / carry_per_trip))
	return clampi(n_stone + n_iron, 0, total_workers)


func _count_active_workers(workers: Array) -> int:
	var active := 0
	for w in workers:
		var st := str(w.get("state", "TO_NODE"))
		if st in ["TO_NODE", "TO_TREE", "TO_ORE", "TO_DROP", "TO_MILL", "TO_STORAGE"]:
			active += 1
	return active


func _step_woodcutters(delta: float) -> void:
	var assigned_counts: Dictionary = {}
	for wc in _woodcutters:
		if wc.get("state", "TO_NODE") in ["TO_NODE", "TO_TREE"]:
			var tidx: int = int(wc.get("target_idx", -1))
			if tidx >= 0 and tidx < _resource_nodes.size() and int(_resource_nodes[tidx]["remaining"]) > 0:
				assigned_counts[tidx] = int(assigned_counts.get(tidx, 0)) + 1

	var needed := compute_needed_workers("woodcutter", _woodcutters.size())
	var active_count := _count_active_workers(_woodcutters)

	for wc in _woodcutters:
		var n: Node3D = wc["node"]
		if n == null:
			continue
		if _step_single_civilian_evac(wc, delta):
			continue
		var st_name: String = str(wc.get("state", "TO_NODE"))
		if st_name == "TO_TREE":
			st_name = "TO_NODE"
			wc["state"] = "TO_NODE"
		elif st_name == "TO_MILL":
			st_name = "TO_DROP"
			wc["state"] = "TO_DROP"

		var drop_pos := _get_dropoff_pos("sawmill", n.global_position)
		if st_name == "RESTING":
			if active_count < needed:
				wc["state"] = "TO_NODE"
				wc["target_idx"] = -1
				wc["path"] = []
				wc["path_i"] = 0
				n.global_position = drop_pos
				n.visible = true
				active_count += 1
			else:
				n.visible = false
				continue
			st_name = "TO_NODE"
		elif st_name == "TO_REST":
			if active_count < needed:
				wc["state"] = "TO_NODE"
				wc["target_idx"] = -1
				wc["path"] = []
				wc["path_i"] = 0
				n.visible = true
				active_count += 1
				st_name = "TO_NODE"
			else:
				var rdiff := Vector3(drop_pos.x - n.global_position.x, 0.0, drop_pos.z - n.global_position.z)
				if rdiff.length() <= 1.6:
					n.position.y = _ground_y(n.global_position.x, n.global_position.z)
					wc["state"] = "RESTING"
					n.visible = false
				else:
					_follow_worker_waypoints(wc, drop_pos, 4.5, delta)
					CombatFX.play_anim(n, "walk")
				continue

		if st_name == "TO_NODE":
			if active_count > needed and int(wc.get("carry", 0)) == 0 and float(wc.get("timer", 0.0)) <= 0.01:
				wc["state"] = "TO_REST"
				wc["target_idx"] = -1
				wc["path"] = []
				wc["path_i"] = 0
				active_count -= 1
				continue
			var tidx: int = int(wc.get("target_idx", -1))
			if tidx < 0 or tidx >= _resource_nodes.size() or int(_resource_nodes[tidx]["remaining"]) <= 0 or _resource_nodes[tidx]["type"] != "wood":
				tidx = WorkerAI.pick_resource_index("woodcutter", n.global_position, drop_pos, _resource_nodes, assigned_counts, stockpile, {}, _worker_rng)
				wc["target_idx"] = tidx
				wc["path"] = []
				wc["path_i"] = 0
				if tidx >= 0:
					assigned_counts[tidx] = int(assigned_counts.get(tidx, 0)) + 1
			if tidx < 0:
				wc["state"] = "TO_REST"
				active_count -= 1
				continue
			var target_rn: Dictionary = _resource_nodes[tidx]
			var target_pos: Vector3 = target_rn["pos"]
			var diff := Vector3(target_pos.x - n.global_position.x, 0.0, target_pos.z - n.global_position.z)
			if diff.length() <= 1.6:
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				CombatFX.play_anim(n, "chop")
				var tree_node: Node3D = target_rn.get("node")
				if tree_node != null and int(target_rn["remaining"]) > 0:
					tree_node.rotation.z = sin(Time.get_ticks_msec() * 0.035) * 0.08
				var w_mul := effective_worker_mul("woodcutter")
				var chop_dur := 2.0 / sqrt(w_mul)
				var carry_cap := maxi(5, int(round(5.0 * w_mul)))
				wc["timer"] = float(wc["timer"]) + delta
				if float(wc["timer"]) >= chop_dur:
					wc["timer"] = 0.0
					if tree_node != null:
						tree_node.rotation.z = 0.0
					var harvest_amt := mini(carry_cap, int(target_rn["remaining"]))
					wc["carry"] = harvest_amt
					target_rn["remaining"] = int(target_rn["remaining"]) - harvest_amt
					if int(target_rn["remaining"]) <= 0:
						_deplete_resource_node(target_rn)
					wc["target_idx"] = -1
					wc["path"] = []
					wc["path_i"] = 0
					wc["state"] = "TO_DROP"
			else:
				_follow_worker_waypoints(wc, target_pos, 4.5, delta)
				CombatFX.play_anim(n, "walk")
		elif st_name == "TO_DROP":
			var diff := Vector3(drop_pos.x - n.global_position.x, 0.0, drop_pos.z - n.global_position.z)
			if diff.length() <= 1.6:
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				if stockpile.stored("wood") < stockpile.capacity():
					stockpile.add_stored("wood", int(wc["carry"]))
				wc["carry"] = 0
				wc["path"] = []
				wc["path_i"] = 0
				var needed_after := compute_needed_workers("woodcutter", _woodcutters.size())
				if active_count > needed_after:
					wc["state"] = "RESTING"
					n.visible = false
					active_count -= 1
				else:
					wc["state"] = "TO_NODE"
				_sync_hud_resources()
			else:
				_follow_worker_waypoints(wc, drop_pos, 4.5, delta)
				CombatFX.play_anim(n, "carry_walk")


func _on_buy_ore_storage() -> void:
	if _has_building_type("stoneworks"):
		if hud != null: hud.set_hint("Đã có Xưởng đá!")
		return
	_on_select_building("stoneworks")


func _on_buy_miner() -> void:
	if _miners.size() >= MAX_MINERS:
		_try_upgrade_worker_mastery("miner", "Thợ mỏ", MAX_MINERS)
		return
	if economy.spend(35):
		var spawn_p := _get_dropoff_pos("stoneworks") + Vector3(randf_range(-1.5, 1.5), 0, 2.0)
		spawn_p.y = _ground_y(spawn_p.x, spawn_p.z)
		var m := _place_glb("res://assets/models/miner.glb", spawn_p)
		_miners.append(_make_worker_dict(m, "stone"))
		sfx.play("gold")
		if hud != null: hud.set_hint("Đã thuê thêm 1 Thợ mỏ (%d/%d)!" % [_miners.size(), MAX_MINERS])
		_auto_save()
	elif hud != null:
		hud.set_hint("Thiếu vàng (cần 35 Vàng)!")


func _step_miners(delta: float) -> void:
	var assigned_counts: Dictionary = {}
	var assigned_types: Dictionary = {"stone": 0, "iron_ore": 0}
	for m in _miners:
		if m.get("state", "TO_NODE") in ["TO_NODE", "TO_ORE"]:
			var tidx: int = int(m.get("target_idx", -1))
			if tidx >= 0 and tidx < _resource_nodes.size() and int(_resource_nodes[tidx]["remaining"]) > 0:
				assigned_counts[tidx] = int(assigned_counts.get(tidx, 0)) + 1
				var rtype: String = str(_resource_nodes[tidx]["type"])
				assigned_types[rtype] = int(assigned_types.get(rtype, 0)) + 1

	var needed := compute_needed_workers("miner", _miners.size())
	var active_count := _count_active_workers(_miners)

	for m in _miners:
		var n: Node3D = m["node"]
		if n == null:
			continue
		if _step_single_civilian_evac(m, delta):
			continue
		var st_name: String = str(m.get("state", "TO_NODE"))
		if st_name == "TO_ORE":
			st_name = "TO_NODE"
			m["state"] = "TO_NODE"
		elif st_name == "TO_STORAGE":
			st_name = "TO_DROP"
			m["state"] = "TO_DROP"

		var drop_pos := _get_dropoff_pos("stoneworks", n.global_position)
		if st_name == "RESTING":
			if active_count < needed:
				m["state"] = "TO_NODE"
				m["target_idx"] = -1
				m["path"] = []
				m["path_i"] = 0
				n.global_position = drop_pos
				n.visible = true
				active_count += 1
			else:
				n.visible = false
				continue
			st_name = "TO_NODE"
		elif st_name == "TO_REST":
			if active_count < needed:
				m["state"] = "TO_NODE"
				m["target_idx"] = -1
				m["path"] = []
				m["path_i"] = 0
				n.visible = true
				active_count += 1
				st_name = "TO_NODE"
			else:
				var rdiff := Vector3(drop_pos.x - n.global_position.x, 0.0, drop_pos.z - n.global_position.z)
				if rdiff.length() <= 1.6:
					n.position.y = _ground_y(n.global_position.x, n.global_position.z)
					m["state"] = "RESTING"
					n.visible = false
				else:
					_follow_worker_waypoints(m, drop_pos, 4.5, delta)
					CombatFX.play_anim(n, "walk")
				continue

		if st_name == "TO_NODE":
			if active_count > needed and int(m.get("carry", 0)) == 0 and float(m.get("timer", 0.0)) <= 0.01:
				m["state"] = "TO_REST"
				m["target_idx"] = -1
				m["path"] = []
				m["path_i"] = 0
				active_count -= 1
				continue
			var tidx: int = int(m.get("target_idx", -1))
			if tidx < 0 or tidx >= _resource_nodes.size() or int(_resource_nodes[tidx]["remaining"]) <= 0 or not (_resource_nodes[tidx]["type"] in ["stone", "iron_ore"]) or stockpile.stored(str(_resource_nodes[tidx]["type"])) >= stockpile.capacity():
				tidx = WorkerAI.pick_resource_index("miner", n.global_position, drop_pos, _resource_nodes, assigned_counts, stockpile, assigned_types, _worker_rng)
				m["target_idx"] = tidx
				m["path"] = []
				m["path_i"] = 0
				if tidx >= 0:
					assigned_counts[tidx] = int(assigned_counts.get(tidx, 0)) + 1
					var picked_type: String = str(_resource_nodes[tidx]["type"])
					assigned_types[picked_type] = int(assigned_types.get(picked_type, 0)) + 1
			if tidx < 0:
				m["state"] = "TO_REST"
				active_count -= 1
				continue
			var target_rn: Dictionary = _resource_nodes[tidx]
			var target_pos: Vector3 = target_rn["pos"]
			var diff := Vector3(target_pos.x - n.global_position.x, 0.0, target_pos.z - n.global_position.z)
			if diff.length() <= 1.6:
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				CombatFX.play_anim(n, "mine")
				var m_mul := effective_worker_mul("miner")
				var mine_dur := 2.5 / sqrt(m_mul)
				var carry_cap := maxi(5, int(round(5.0 * m_mul)))
				m["timer"] = float(m["timer"]) + delta
				if float(m["timer"]) >= mine_dur:
					m["timer"] = 0.0
					var harvest_amt := mini(carry_cap, int(target_rn["remaining"]))
					m["carry"] = harvest_amt
					m["res"] = str(target_rn["type"])
					target_rn["remaining"] = int(target_rn["remaining"]) - harvest_amt
					if int(target_rn["remaining"]) <= 0:
						_deplete_resource_node(target_rn)
					m["target_idx"] = -1
					m["path"] = []
					m["path_i"] = 0
					m["state"] = "TO_DROP"
			else:
				_follow_worker_waypoints(m, target_pos, 4.5, delta)
				CombatFX.play_anim(n, "walk")
		elif st_name == "TO_DROP":
			var diff := Vector3(drop_pos.x - n.global_position.x, 0.0, drop_pos.z - n.global_position.z)
			if diff.length() <= 1.6:
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				var m_res := str(m["res"])
				if stockpile.stored(m_res) < stockpile.capacity():
					stockpile.add_stored(m_res, int(m["carry"]))
				m["carry"] = 0
				m["path"] = []
				m["path_i"] = 0
				var needed_after := compute_needed_workers("miner", _miners.size())
				if active_count > needed_after:
					m["state"] = "RESTING"
					n.visible = false
					active_count -= 1
				else:
					m["state"] = "TO_NODE"
				_sync_hud_resources()
			else:
				_follow_worker_waypoints(m, drop_pos, 4.5, delta)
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
				rn["remaining"] = 60 if rn["type"] == "iron_ore" else 80
				var node: Node3D = rn.get("node")
				if node != null:
					node.rotation = Vector3.ZERO
					node.scale = Vector3.ONE
					node.visible = true


func _on_recruit_pressed(unit_type: int) -> void:
	_on_recruit_batch_pressed(unit_type, 1)


func _on_recruit_batch_pressed(unit_type: int, requested_count: int) -> void:
	var added_cnt := Barracks.recruit_batch(unit_type, requested_count, economy, army)
	if added_cnt > 0:
		if use_mass_battle and battle_bridge != null:
			battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
		else:
			var units := army.get_units()
			for idx in range(units.size() - added_cnt, units.size()):
				_create_soldier(units[idx])
		sfx.play("gold")
		if hud != null:
			hud.set_hint("Đã tuyển thêm %d lính (%d/%d)!" % [added_cnt, army.total(), Army.MAX_SOLDIERS])
		_auto_save()
	elif hud != null:
		hud.set_hint("Không đủ vàng hoặc đã đạt tối đa %d binh sĩ!" % Army.MAX_SOLDIERS)


func _on_select_building(b_type: String) -> void:
	_set_territory_mode(false)
	if _edit_mode:
		_on_toggle_edit_mode()
	_cancel_place_building()
	_placing_type = b_type
	_placing_from_inventory = false
	_placing_inv_level = 1
	if hud != null:
		hud.close_shop()
		var hint_extra := " (Đặt được cả ngoài thành tới 90m!)" if b_type == "guard_post" else ""
		hud.set_hint("Đang đặt %s%s: Chuột trái đặt, R xoay, Chuột phải hủy" % [GameCatalog.building_name(b_type), hint_extra])
	_create_placement_ghost(b_type, 1)
	_refresh_grid_border_visibility()


func _create_placement_ghost(b_type: String, lvl: int = 1) -> void:
	if b_type == "wall_wood":
		_ghost_node = _place_wall_wood_4(Vector3.ZERO)
	elif b_type == "wall_stone":
		_ghost_node = _place_wall_stone_4(Vector3.ZERO)
	elif b_type == "guard_post":
		_ghost_node = _place_guard_post_visual(Vector3.ZERO)
	else:
		var model_name := ("watchtower_lv%d" % clampi(lvl, 1, 3)) if b_type == "watchtower" else b_type
		_ghost_node = _place_glb("res://assets/models/%s.glb" % model_name, Vector3.ZERO)
	if _ghost_node != null:
		_ghost_node.rotation_degrees.y = float(_placing_rot)


func _cancel_place_building() -> void:
	_placing_type = ""
	_placing_from_inventory = false
	_placing_inv_level = 1
	_placing_rot = 0
	_drag_wall_start = Vector2i(-9999, -9999)
	if _ghost_node != null:
		_ghost_node.queue_free()
		_ghost_node = null
	_refresh_grid_border_visibility()


func _hovered_world_pos() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3.ZERO
	var mpos := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mpos)
	var dir := cam.project_ray_normal(mpos)
	if absf(dir.y) < 0.001:
		return Vector3.ZERO
	var plane_y := 0.0
	var hit := Vector3.ZERO
	for _i in range(3):
		var t := (plane_y - from.y) / dir.y
		hit = from + dir * t
		plane_y = _ground_y(hit.x, hit.z)
	hit.y = plane_y
	return hit


func _hovered_grid_cell() -> Vector2i:
	var hit := _hovered_world_pos()
	return Vector2i(int(round((hit.x + 19.0) / 2.0)), int(round((hit.z + 19.0) / 2.0)))


func _placement_world_pos(b_type: String, cell: Vector2i, rot: int) -> Vector3:
	var p := BaseGrid.cell_to_world(cell)
	if b_type.begins_with("gate_"):
		p += Vector3(1.0, 0.0, 0.0) if (rot % 180) == 0 else Vector3(0.0, 0.0, 1.0)
	elif b_type in ["builder_hut", "shelter"]:
		var sz: Vector2i = BaseGrid.SIZES.get(b_type, Vector2i(1, 1))
		if rot % 180 != 0:
			sz = Vector2i(sz.y, sz.x)
		p += Vector3(float(sz.x - 1), 0.0, float(sz.y - 1))
	p.y = _ground_y(p.x, p.z)
	return p


func _update_building_ghost() -> void:
	if _ghost_node == null:
		return
	if _moving_outpost_pid > 0:
		var hw_out := _hovered_world_pos()
		_ghost_node.global_position = Vector3(roundf(hw_out.x), _ground_y(hw_out.x, hw_out.z), roundf(hw_out.z))
		return
	var btype := _placing_type
	if btype == "" and _moving_bid > 0 and construction.buildings.has(_moving_bid):
		btype = construction.buildings[_moving_bid]["type"]
	if btype == "":
		return
	if btype == "guard_post" and _placing_type == "guard_post":
		var hw := _hovered_world_pos()
		if not territory_system.is_world_owned(hw):
			_ghost_node.global_position = Vector3(roundf(hw.x), _ground_y(hw.x, hw.z), roundf(hw.z))
			return
	var cell := _hovered_grid_cell()
	_ghost_node.global_position = _placement_world_pos(btype, cell, _placing_rot)


func _place_guard_post_visual(pos: Vector3, lvl: int = 1) -> Node3D:
	if lvl == 2 and ResourceLoader.exists("res://assets/models/camp_watch_lv2.glb"):
		return _place_glb("res://assets/models/camp_watch_lv2.glb", pos)
	if lvl >= 3 and ResourceLoader.exists("res://assets/models/camp_beacon_lv3.glb"):
		return _place_glb("res://assets/models/camp_beacon_lv3.glb", pos)
	if ResourceLoader.exists("res://assets/models/guard_post.glb"):
		return _place_glb("res://assets/models/guard_post.glb", pos)
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var deck := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.2, 0.2, 3.2)
	deck.mesh = bm
	deck.position.y = 0.1
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.46, 0.34, 0.22)
	deck.material_override = dmat
	holder.add_child(deck)
	var banner := _attach_glb(holder, "res://assets/models/camp_banner.glb")
	if banner != null:
		banner.position = Vector3(0, 0.2, 0)
	var rack := _attach_glb(holder, "res://assets/models/weapon_rack.glb")
	if rack != null:
		rack.position = Vector3(0.9, 0.2, -0.7)
	var torch := _attach_glb(holder, "res://assets/models/torch_post.glb")
	if torch != null:
		torch.position = Vector3(-1.1, 0.2, 1.0)
	return holder


func _attach_raider_wall_collider(id: int, holder: Node3D, btype: String, is_corner: bool = false) -> void:
	if holder == null:
		return
	var fp: Vector2i = BaseGrid.SIZES.get(btype, Vector2i(1, 1))
	var sz := Vector3(float(fp.x) * 1.9, 4.5, float(fp.y) * 1.9)
	if btype.begins_with("wall_"):
		sz = Vector3(2.0, 4.5, 2.0) if is_corner else Vector3(2.0, 4.5, 1.1)
	elif btype.begins_with("gate_"):
		sz = Vector3(3.8, 4.5, 1.3)
	var sb := StaticBody3D.new()
	sb.collision_layer = 16
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sz
	col.shape = box
	col.position.y = sz.y * 0.5
	sb.add_child(col)
	holder.add_child(sb)
	_wall_colliders[id] = col


func _has_wall_or_gate_at(cell: Vector2i) -> bool:
	if not construction.grid._cells.has(cell):
		return false
	var bid := int(construction.grid._cells[cell].get("id", -1))
	if bid <= 0 or not construction.buildings.has(bid):
		return false
	var b: Dictionary = construction.buildings[bid]
	var bt := str(b.get("type", ""))
	return (bt.begins_with("wall_") or bt.begins_with("gate_")) and not bool(b.get("ruined", false))


func _wall_neighbor_flags(cell: Vector2i) -> Dictionary:
	var has_n := _has_wall_or_gate_at(cell + Vector2i(0, -1))
	var has_s := _has_wall_or_gate_at(cell + Vector2i(0, 1))
	var has_e := _has_wall_or_gate_at(cell + Vector2i(1, 0))
	var has_w := _has_wall_or_gate_at(cell + Vector2i(-1, 0))
	return {
		"n": has_n,
		"s": has_s,
		"e": has_e,
		"w": has_w,
		"count": int(has_n) + int(has_s) + int(has_e) + int(has_w),
		"is_junction": (has_n or has_s) and (has_e or has_w),
	}


func _get_baked_wall_junction_mesh(glb_path: String, mask: int) -> ArrayMesh:
	var key := "%s#%d" % [glb_path, mask]
	if _baked_wall_junction_meshes.has(key):
		return _baked_wall_junction_meshes[key] as ArrayMesh
	if not ResourceLoader.exists(glb_path):
		return null
	var sc := load(glb_path) as PackedScene
	if sc == null:
		return null
	var inst := sc.instantiate() as Node3D
	if inst == null:
		return null
	var mesh_entries: Array = []
	_collect_submeshes(inst, Transform3D.IDENTITY, mesh_entries)
	inst.free()
	if mesh_entries.is_empty():
		return null

	var offsets: Array[Vector3] = [Vector3.ZERO]
	if (mask & 1) != 0: # North (-Z)
		offsets.append(Vector3(0.0, 0.0, -0.38))
		offsets.append(Vector3(0.0, 0.0, -0.78))
	if (mask & 2) != 0: # South (+Z)
		offsets.append(Vector3(0.0, 0.0, 0.38))
		offsets.append(Vector3(0.0, 0.0, 0.78))
	if (mask & 4) != 0: # East (+X)
		offsets.append(Vector3(0.38, 0.0, 0.0))
		offsets.append(Vector3(0.78, 0.0, 0.0))
	if (mask & 8) != 0: # West (-X)
		offsets.append(Vector3(-0.38, 0.0, 0.0))
		offsets.append(Vector3(-0.78, 0.0, 0.0))

	var st_by_mat: Dictionary = {}
	var mat_order: Array = []
	if _shared_mat_lib == null:
		_shared_mat_lib = MedievalMaterialLibrary.new()
	for off in offsets:
		var off_xf := Transform3D(Basis.IDENTITY, off)
		for entry in mesh_entries:
			var sub_mesh: Mesh = entry["mesh"]
			var rel_xf: Transform3D = entry["xform"]
			var full_xf := off_xf * rel_xf
			for si in range(sub_mesh.get_surface_count()):
				var mat := _shared_mat_lib.map_material(sub_mesh.surface_get_material(si), glb_path, false)
				if not st_by_mat.has(mat):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					st_by_mat[mat] = st
					mat_order.append(mat)
				(st_by_mat[mat] as SurfaceTool).append_from(sub_mesh, si, full_xf)

	var out_mesh := ArrayMesh.new()
	for si in range(mat_order.size()):
		var mat = mat_order[si]
		var st: SurfaceTool = st_by_mat[mat]
		st.commit(out_mesh)
		if mat != null:
			out_mesh.surface_set_material(si, mat)
	_baked_wall_junction_meshes[key] = out_mesh
	return out_mesh


func _get_wall_lv3_cross_mesh() -> ArrayMesh:
	if _baked_wall_lv3_cross_mesh != null:
		return _baked_wall_lv3_cross_mesh
	if _shared_mat_lib == null:
		_shared_mat_lib = MedievalMaterialLibrary.new()
	var st_by_mat: Dictionary = {}
	var mat_order: Array = []
	if ResourceLoader.exists("res://assets/models/wall_lv3_post.glb"):
		var psc := load("res://assets/models/wall_lv3_post.glb") as PackedScene
		if psc != null:
			var pinst := psc.instantiate() as Node3D
			var entries: Array = []
			_collect_submeshes(pinst, Transform3D.IDENTITY, entries)
			pinst.free()
			for corner in [Vector3(-0.64, 0, -0.64), Vector3(0.64, 0, -0.64), Vector3(-0.64, 0, 0.64), Vector3(0.64, 0, 0.64)]:
				var xf := Transform3D(Basis.IDENTITY, corner)
				for entry in entries:
					var sm: Mesh = entry["mesh"]
					var rxf: Transform3D = entry["xform"]
					for si in range(sm.get_surface_count()):
						var mat := _shared_mat_lib.map_material(sm.surface_get_material(si), "wall_lv3_post.glb", true)
						if not st_by_mat.has(mat):
							var st := SurfaceTool.new()
							st.begin(Mesh.PRIMITIVE_TRIANGLES)
							st_by_mat[mat] = st
							mat_order.append(mat)
						(st_by_mat[mat] as SurfaceTool).append_from(sm, si, xf * rxf)
	var deck_st := SurfaceTool.new()
	deck_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bm := BoxMesh.new()
	bm.size = Vector3(2.0, 2.95, 2.0)
	var dmat := _shared_mat_lib.stone_walkway_material(true)
	deck_st.append_from(bm, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.475, 0.0)))
	var out_mesh := ArrayMesh.new()
	var surf_i := 0
	for si in range(mat_order.size()):
		var mat = mat_order[si]
		var st: SurfaceTool = st_by_mat[mat]
		st.commit(out_mesh)
		if mat != null:
			out_mesh.surface_set_material(surf_i, mat)
		surf_i += 1
	deck_st.commit(out_mesh)
	out_mesh.surface_set_material(surf_i, dmat)
	_baked_wall_lv3_cross_mesh = out_mesh
	return out_mesh


func _canonicalize_wall_lv3_material(mat: Material) -> Material:
	_ensure_art_systems()
	return _mat_lib.map_material(mat, "wall_lv3_segment.glb", true)


func _get_wall_lv3_shape_submeshes(shape_name: String) -> Array:
	if _wall_lv3_submeshes.has(shape_name):
		return _wall_lv3_submeshes[shape_name]
	var entries: Array = []
	if shape_name == "cross":
		var cm := _get_wall_lv3_cross_mesh()
		if cm != null:
			entries.append({"mesh": cm, "xform": Transform3D.IDENTITY})
		_wall_lv3_submeshes[shape_name] = entries
		return entries
	var path := "res://assets/models/wall_lv3_segment.glb"
	if shape_name == "t_junction":
		path = "res://assets/models/wall_lv3_access.glb"
	elif shape_name == "corner":
		path = "res://assets/models/wall_lv3_corner.glb"
	if ResourceLoader.exists(path):
		var sc := load(path) as PackedScene
		if sc != null:
			var inst := sc.instantiate() as Node3D
			if inst != null:
				_collect_submeshes(inst, Transform3D.IDENTITY, entries)
				inst.free()
	_wall_lv3_submeshes[shape_name] = entries
	return entries


func _mark_wall_lv3_plot_dirty(plot: Vector2i, flush_now: bool = false) -> void:
	_dirty_wall_lv3_plots[plot] = true
	if flush_now and not _bulk_wall_batching:
		_flush_dirty_wall_lv3_plots()


func _flush_dirty_wall_lv3_plots() -> void:
	if _dirty_wall_lv3_plots.is_empty():
		return
	var plots := _dirty_wall_lv3_plots.keys()
	_dirty_wall_lv3_plots.clear()
	for p_v in plots:
		_rebuild_wall_lv3_plot(p_v as Vector2i)


func _rebuild_wall_lv3_plot(plot: Vector2i) -> void:
	var c0_x := plot.x * TerritorySystem.PLOT_CELLS
	var c0_y := plot.y * TerritorySystem.PLOT_CELLS
	var st_by_mat: Dictionary = {}
	var mat_order: Array = []
	var merged_tiles := 0
	for cy in range(c0_y, c0_y + TerritorySystem.PLOT_CELLS):
		for cx in range(c0_x, c0_x + TerritorySystem.PLOT_CELLS):
			var cell := Vector2i(cx, cy)
			if not construction.grid._cells.has(cell):
				continue
			var bid := int(construction.grid._cells[cell].get("id", -1))
			if bid <= 0 or not construction.buildings.has(bid):
				continue
			var b: Dictionary = construction.buildings[bid]
			if str(b.get("type", "")) != "wall_stone" or int(b.get("level", 1)) < 3:
				continue
			if bool(b.get("ruined", false)) or int(b.get("hp", 0)) <= 0:
				continue
			var holder: Node3D = _building_nodes.get(bid)
			if holder == null or not is_instance_valid(holder):
				continue
			var shape_name := str(holder.get_meta("wall_shape", "segment"))
			var vis_rot := float(holder.get_meta("wall_visual_rot", 0.0))
			var tile_xf := Transform3D(Basis(Vector3.UP, deg_to_rad(vis_rot)), holder.position)
			var sub_entries := _get_wall_lv3_shape_submeshes(shape_name)
			if sub_entries.is_empty():
				continue
			merged_tiles += 1
			for entry in sub_entries:
				var sub_mesh: Mesh = entry["mesh"]
				var rel_xf: Transform3D = entry["xform"]
				var full_xf := tile_xf * rel_xf
				for si in range(sub_mesh.get_surface_count()):
					var mat := _canonicalize_wall_lv3_material(sub_mesh.surface_get_material(si))
					if not st_by_mat.has(mat):
						var st := SurfaceTool.new()
						st.begin(Mesh.PRIMITIVE_TRIANGLES)
						st_by_mat[mat] = st
						mat_order.append(mat)
					(st_by_mat[mat] as SurfaceTool).append_from(sub_mesh, si, full_xf)

	if merged_tiles <= 0 or mat_order.is_empty():
		if _wall_lv3_plot_meshes.has(plot):
			var old_mi: MeshInstance3D = _wall_lv3_plot_meshes[plot]
			if is_instance_valid(old_mi):
				old_mi.queue_free()
			_wall_lv3_plot_meshes.erase(plot)
		return

	var out_mesh := ArrayMesh.new()
	for si in range(mat_order.size()):
		var mat = mat_order[si]
		var st: SurfaceTool = st_by_mat[mat]
		st.commit(out_mesh)
		if mat != null:
			out_mesh.surface_set_material(si, mat)

	var plot_mi: MeshInstance3D = _wall_lv3_plot_meshes.get(plot)
	if plot_mi == null or not is_instance_valid(plot_mi):
		plot_mi = MeshInstance3D.new()
		plot_mi.name = "PlotWallLv3_%d_%d" % [plot.x, plot.y]
		plot_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if graphics_preset != "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(plot_mi)
		_wall_lv3_plot_meshes[plot] = plot_mi
	else:
		plot_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if graphics_preset != "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plot_mi.mesh = out_mesh
	plot_mi.set_meta("merged_tile_count", merged_tiles)


func _create_auto_wall_node(id: int, btype: String, wpos: Vector3, rot: int, lvl: int) -> Dictionary:
	var cell := Vector2i(int(round((wpos.x + 19.0) / 2.0)), int(round((wpos.z + 19.0) / 2.0)))
	if construction.buildings.has(id):
		cell = construction.buildings[id]["cell"]
	var nf := _wall_neighbor_flags(cell)
	var has_n: bool = nf["n"]
	var has_s: bool = nf["s"]
	var has_e: bool = nf["e"]
	var has_w: bool = nf["w"]
	var cnt: int = int(nf["count"])
	var is_junc: bool = bool(nf["is_junction"])

	if btype == "wall_stone" and lvl >= 3:
		var holder := Node3D.new()
		holder.position = wpos
		add_child(holder)
		var shape_name := "segment"
		var vis_rot := 90.0 if (rot % 180) == 0 else 0.0
		if has_n and has_s and has_e and has_w:
			shape_name = "cross"
			vis_rot = 0.0
		elif cnt == 3:
			shape_name = "t_junction"
			if not has_e: vis_rot = 0.0
			elif not has_s: vis_rot = 90.0
			elif not has_w: vis_rot = 180.0
			else: vis_rot = 270.0
		elif is_junc:
			shape_name = "corner"
			if has_n and has_e: vis_rot = 0.0
			elif has_n and has_w: vis_rot = 90.0
			elif has_s and has_w: vis_rot = 180.0
			else: vis_rot = 270.0
		else:
			shape_name = "segment"
			if has_n or has_s:
				vis_rot = 0.0
			elif has_e or has_w:
				vis_rot = 90.0
			else:
				vis_rot = 90.0 if (rot % 180) == 0 else 0.0
		holder.set_meta("wall_shape", shape_name)
		holder.set_meta("wall_visual_rot", vis_rot)
		holder.set_meta("wall_lv3_batched", true)
		holder.set_meta("wall_cell", cell)
		_mark_wall_lv3_plot_dirty(TerritorySystem.cell_to_plot(cell), false)
		return {"node": holder, "is_corner": is_junc}

	var glb_path := "res://assets/models/wall_wood_post.glb" if btype == "wall_wood" else "res://assets/models/wall_stone_post.glb"
	if is_junc:
		var mask := (1 if has_n else 0) | (2 if has_s else 0) | (4 if has_e else 0) | (8 if has_w else 0)
		var holder := Node3D.new()
		holder.position = wpos
		add_child(holder)
		var baked := _get_baked_wall_junction_mesh(glb_path, mask)
		if baked != null:
			var mi := MeshInstance3D.new()
			mi.name = "MergedWallMesh"
			mi.mesh = baked
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if graphics_preset != "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
		holder.set_meta("wall_shape", "junction_%d" % mask)
		holder.set_meta("wall_visual_rot", 0.0)
		return {"node": holder, "is_corner": true}

	var straight_node := _place_wall_4_merged(wpos, glb_path)
	var srot := float(rot)
	if has_n or has_s:
		srot = 90.0
	elif has_e or has_w:
		srot = 0.0
	straight_node.rotation_degrees.y = srot
	straight_node.set_meta("wall_shape", "straight")
	straight_node.set_meta("wall_visual_rot", srot)
	return {"node": straight_node, "is_corner": false}


func _refresh_wall_at_cell(cell: Vector2i) -> void:
	if not construction.grid._cells.has(cell):
		return
	var bid := int(construction.grid._cells[cell].get("id", -1))
	if bid <= 0 or not construction.buildings.has(bid):
		return
	var b: Dictionary = construction.buildings[bid]
	var bt := str(b.get("type", ""))
	if not bt.begins_with("wall_"):
		return
	if _building_nodes.has(bid) and is_instance_valid(_building_nodes[bid]):
		_building_nodes[bid].queue_free()
	var wpos := _placement_world_pos(bt, b["cell"], b["rot"])
	_spawn_building_visual(bid, bt, wpos, int(b["rot"]), int(b["level"]), true)


func _refresh_wall_and_neighbors(cell: Vector2i, include_center: bool = true) -> void:
	var was_batch := _bulk_wall_batching
	_bulk_wall_batching = true
	if include_center:
		_refresh_wall_at_cell(cell)
	for off in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
		_refresh_wall_at_cell(cell + off)
	_bulk_wall_batching = was_batch
	if not _bulk_wall_batching:
		_flush_dirty_wall_lv3_plots()


func _auto_outward_gate_rot(wpos: Vector3, rot: int) -> int:
	var r := ((rot % 360) + 360) % 360
	if (r % 180) == 0 and wpos.z < CAMP_CENTER.z - 2.0 and r == 0:
		return 180
	if (r % 180) == 90 and wpos.x < CAMP_CENTER.x - 2.0 and r == 90:
		return 270
	return r


func _spawn_building_visual(id: int, btype: String, wpos: Vector3, rot: int, lvl: int = 1, skip_neighbor_refresh: bool = false) -> Node3D:
	var n: Node3D = null
	var is_corner_wall := false
	if btype == "wall_wood" or btype == "wall_stone":
		var res := _create_auto_wall_node(id, btype, wpos, rot, lvl)
		n = res["node"]
		is_corner_wall = bool(res["is_corner"])
	elif btype == "guard_post":
		n = _place_guard_post_visual(wpos, lvl)
		if n != null:
			n.rotation_degrees.y = float(rot)
			if btype.begins_with("gate_"):
				var gs := 1.0
				if construction.buildings.has(id):
					gs = float(construction.buildings[id].get("gate_scale", 1.0))
				n.scale.x = gs
				var g_ap := CombatFX.get_anim_player(n)
				if g_ap != null and g_ap.has_animation("open"):
					g_ap.play("open")
	else:
		var mname := btype
		if btype == "watchtower": mname = "watchtower_lv%d" % clampi(lvl, 1, 3)
		elif btype == "town_hall": mname = "town_hall_lv%d" % clampi(lvl, 1, 3)
		elif btype == "gate_stone" and lvl >= 3 and ResourceLoader.exists("res://assets/models/gate_lv3.glb"):
			mname = "gate_lv3"
		n = _place_glb("res://assets/models/%s.glb" % mname, wpos)
		if n != null:
			if btype == "shelter":
				_attach_shelter_roof_cap(n)
			n.rotation_degrees.y = float(rot)
			if btype.begins_with("gate_"):
				var gs := 1.0
				if construction.buildings.has(id):
					gs = float(construction.buildings[id].get("gate_scale", 1.0))
				n.scale.x = gs
				var g_ap := CombatFX.get_anim_player(n)
				if g_ap != null and g_ap.has_animation("open"):
					g_ap.play("open")
	if n != null:
		_building_nodes[id] = n
		_attach_raider_wall_collider(id, n, btype, is_corner_wall)
	if not skip_neighbor_refresh and (btype.begins_with("wall_") or btype.begins_with("gate_")) and construction.buildings.has(id):
		if btype.begins_with("wall_"):
			_refresh_wall_and_neighbors(construction.buildings[id]["cell"], false)
		elif construction.grid._buildings.has(id):
			for gc in construction.grid._buildings[id]["cells"]:
				_refresh_wall_and_neighbors(gc, false)
	if btype in ["sawmill", "stoneworks", "smelter"] and not _workshop_workers.has(id):
		var w_model := "carpenter" if btype == "sawmill" else ("stonemason" if btype == "stoneworks" else "smelter_worker")
		var recipe := "plank" if btype == "sawmill" else ("stone_block" if btype == "stoneworks" else "iron_ingot")
		var home_p := wpos + Vector3(0, 0, 2.2)
		home_p.y = _ground_y(home_p.x, home_p.z)
		var wn := _place_glb("res://assets/models/%s.glb" % w_model, home_p)
		if wn != null:
			_workshop_workers[id] = {
				"node": wn,
				"civ_uid": _alloc_civ_uid("workshop"),
				"type": btype,
				"recipe": recipe,
				"timer": 0.0,
				"home_pos": home_p,
				"path": [],
				"path_i": 0,
				"carry": 0,
				"res": "",
				"huddle_offset": Vector3(randf_range(-2.0, 2.0), 0.0, 4.2),
			}
	_raid_bldgs_dirty = true
	_sync_building_damage_visual(id)
	if _night_fires != null:
		_night_fires.remove_anchors_with_prefix("bldg_%d_" % id)
		if btype.begins_with("gate_"):
			var rad_r := deg_to_rad(float(rot))
			var side_dir := Vector3(cos(rad_r), 0.0, -sin(rad_r)) * 1.55
			_night_fires.register_fire_source("bldg_%d_l" % id, wpos + side_dir + Vector3(0.0, 2.0, 0.0), wpos.y, 5.8, 0.9, false)
			_night_fires.register_fire_source("bldg_%d_r" % id, wpos - side_dir + Vector3(0.0, 2.0, 0.0), wpos.y, 5.8, 0.9, false)
		elif btype in ["watchtower", "guard_post"]:
			_night_fires.register_fire_source("bldg_%d_top" % id, wpos + Vector3(0.0, 3.6, 0.0), wpos.y, 5.6, 0.85, false)
		elif btype in ["forge", "smelter"]:
			_night_fires.register_fire_source("bldg_%d_hearth" % id, wpos + Vector3(0.0, 1.3, 1.4), wpos.y, 6.2, 1.05, true)
	if not _bulk_wall_batching:
		_flush_dirty_wall_lv3_plots()
		_refresh_medieval_ground_and_scatter()
	return n


func _attach_shelter_roof_cap(shelter_node: Node3D) -> void:
	if shelter_node == null or shelter_node.get_node_or_null("ShelterRoofCap") != null:
		return
	_ensure_art_systems()
	var hx := 3.65
	# Barrel-vault 5-profile canopy hugging the curved shelter ribs (no ribs poking through!)
	var prof := [
		Vector2(-3.60, 2.68),
		Vector2(-2.55, 4.02),
		Vector2(-1.25, 4.58),
		Vector2(0.0, 4.76),
		Vector2(1.25, 4.58),
		Vector2(2.55, 4.02),
		Vector2(3.60, 2.68),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(prof.size() - 1):
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		var p0 := Vector3(-hx, a.y, a.x)
		var p1 := Vector3(hx, a.y, a.x)
		var p2 := Vector3(hx, b.y, b.x)
		var p3 := Vector3(-hx, b.y, b.x)
		var nrm: Vector3 = ((p2 - p0).cross(p1 - p0)).normalized()
		for v in [p0, p2, p1, p0, p3, p2]:
			st.set_normal(nrm)
			st.add_vertex(v)
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "ShelterRoofCap"
	mi.mesh = mesh
	mi.material_override = _mat_lib.roof_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if graphics_preset != "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shelter_node.add_child(mi)


func _get_baked_wall_4_mesh(glb_path: String) -> ArrayMesh:
	if _baked_wall_meshes.has(glb_path):
		return _baked_wall_meshes[glb_path] as ArrayMesh
	if not ResourceLoader.exists(glb_path):
		return null
	var sc := load(glb_path) as PackedScene
	if sc == null:
		return null
	var inst := sc.instantiate() as Node3D
	if inst == null:
		return null

	var mesh_entries: Array = []
	_collect_submeshes(inst, Transform3D.IDENTITY, mesh_entries)
	inst.free()
	if mesh_entries.is_empty():
		return null

	if _shared_mat_lib == null:
		_shared_mat_lib = MedievalMaterialLibrary.new()
	var is_wood_palisade := glb_path.find("wall_wood") >= 0
	var y_scales: Array[float] = [0.95, 1.06, 0.98, 1.03]
	var z_jitters: Array[float] = [-0.02, 0.015, -0.01, 0.02]
	var st_by_mat: Dictionary = {} # Material (or null) -> SurfaceTool
	var mat_order: Array = []
	var idx_o := 0
	for ox in [-0.75, -0.25, 0.25, 0.75]:
		var basis_o := Basis.from_scale(Vector3(1.0, y_scales[idx_o], 1.0)) if is_wood_palisade else Basis.IDENTITY
		var z_o: float = z_jitters[idx_o] if is_wood_palisade else 0.0
		var off_xf := Transform3D(basis_o, Vector3(ox, 0.0, z_o))
		idx_o += 1
		for entry in mesh_entries:
			var sub_mesh: Mesh = entry["mesh"]
			var rel_xf: Transform3D = entry["xform"]
			var full_xf := off_xf * rel_xf
			for si in range(sub_mesh.get_surface_count()):
				var mat := _shared_mat_lib.map_material(sub_mesh.surface_get_material(si), glb_path, false)
				if not st_by_mat.has(mat):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					st_by_mat[mat] = st
					mat_order.append(mat)
				(st_by_mat[mat] as SurfaceTool).append_from(sub_mesh, si, full_xf)

	var out_mesh := ArrayMesh.new()
	for si in range(mat_order.size()):
		var mat = mat_order[si]
		var st: SurfaceTool = st_by_mat[mat]
		st.commit(out_mesh)
		if mat != null:
			out_mesh.surface_set_material(si, mat)
	_baked_wall_meshes[glb_path] = out_mesh
	return out_mesh


func _collect_submeshes(node: Node, parent_xf: Transform3D, out: Array) -> void:
	var cur_xf := parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out.append({"mesh": mi.mesh, "xform": cur_xf})
	for c in node.get_children():
		_collect_submeshes(c, cur_xf, out)


func _place_wall_4_merged(pos: Vector3, glb_path: String) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var baked := _get_baked_wall_4_mesh(glb_path)
	if baked != null:
		var mi := MeshInstance3D.new()
		mi.name = "MergedWallMesh"
		mi.mesh = baked
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if graphics_preset != "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		return holder
	for ox in [-0.75, -0.25, 0.25, 0.75]:
		var p := _attach_glb(holder, glb_path)
		if p != null:
			p.position = Vector3(ox, 0, 0)
	return holder


func _place_wall_stone_4(pos: Vector3) -> Node3D:
	return _place_wall_4_merged(pos, "res://assets/models/wall_stone_post.glb")


func _confirm_drag_walls(a: Vector2i, b: Vector2i) -> void:
	var cells := BaseGrid.line_cells(a, b)
	var placed := 0
	var used_bag := _placing_from_inventory
	var bag_lvl := _placing_inv_level
	var saved_type := _placing_type
	var prev_batch := _bulk_wall_batching
	_bulk_wall_batching = true
	var placed_cells: Array[Vector2i] = []
	for c in cells:
		if used_bag:
			if building_inventory.count_of(saved_type, bag_lvl) <= 0:
				break
			if construction.grid.can_place(saved_type, c, _placing_rot) != OK:
				continue
			var item := building_inventory.take_building(saved_type, bag_lvl)
			if not bool(item.get("ok", false)):
				break
			var id_bag := construction.place_from_inventory(saved_type, bag_lvl, c, _placing_rot, item.get("paid", {}), stockpile)
			if id_bag > 0:
				var wpos_b := _placement_world_pos(saved_type, c, _placing_rot)
				_spawn_building_visual(id_bag, saved_type, wpos_b, _placing_rot, bag_lvl, true)
				placed_cells.append(c)
				placed += 1
		else:
			var id := construction.start(saved_type, c, _placing_rot, stockpile, economy)
			if id > 0:
				var wpos := _placement_world_pos(saved_type, c, _placing_rot)
				_spawn_building_visual(id, saved_type, wpos, _placing_rot, 1, true)
				placed_cells.append(c)
				placed += 1
			else:
				break
	for pc in placed_cells:
		_refresh_wall_and_neighbors(pc, true)
	_bulk_wall_batching = prev_batch
	_flush_dirty_wall_lv3_plots()
	_refresh_medieval_ground_and_scatter()
	if placed > 0:
		sfx.play("gold")
		_sync_hud_resources()
		_auto_save()
		if used_bag:
			var rem := building_inventory.count_of(saved_type, bag_lvl)
			if rem > 0:
				if hud != null:
					hud.set_hint("🎒 Đã đặt %d ô tường từ Túi đồ (Còn %d cái — Kéo chuột đặt tiếp hoặc Chuột phải thoát)" % [placed, rem])
				return
			if hud != null:
				hud.set_hint("🎒 Đã đặt hết %d ô tường từ Túi đồ!" % placed)
		elif hud != null:
			hud.set_hint("Đã đặt %d ô tường!" % placed)
	_cancel_place_building()


func _recalc_warehouse_count() -> void:
	var c: int = 0
	for bid in construction.buildings.keys():
		var b: Dictionary = construction.buildings[bid]
		if b.get("type", "") == "warehouse" and not bool(b.get("ruined", false)):
			c += 1
	stockpile.warehouse_count = c
	if hud != null:
		hud.storage_cap = stockpile.capacity()
		hud._refresh()


func _confirm_place_building() -> void:
	var used_bag := _placing_from_inventory
	var bag_lvl := _placing_inv_level
	var cur_type := _placing_type

	# Allow placing Guard Posts OUTSIDE owned territory up to 90m away!
	if cur_type == "guard_post":
		var hw := _hovered_world_pos()
		if not territory_system.is_world_owned(hw):
			if Vector2(hw.x, hw.z).length() > 90.0:
				if hud != null: hud.set_hint("Trạm gác chỉ được đặt trong bán kính 90m quanh Nhà chính!")
				return
			if _tgen != null and _tgen.surface_at(hw.x, hw.z) == TerrainGen.Surface.WATER:
				if hud != null: hud.set_hint("Không thể đặt Trạm gác trên mặt sông!")
				return
			if used_bag:
				if building_inventory.count_of("guard_post", bag_lvl) <= 0:
					_cancel_place_building()
					return
			else:
				var gp_cost: Dictionary = Construction.COSTS["guard_post"][1]
				if not stockpile.spend(gp_cost):
					if hud != null: hud.set_hint("Cần 30 Gỗ và 20 Đá để dựng Trạm gác!")
					return
			var gp_pos := Vector3(roundf(hw.x), _ground_y(hw.x, hw.z), roundf(hw.z))
			var pid := command_center.register_post(gp_pos, _placing_rot, -1, -1, bag_lvl if used_bag else 1)
			if pid > 0:
				var gp_lvl := bag_lvl if used_bag else 1
				if used_bag:
					var taken := building_inventory.take_building("guard_post", bag_lvl)
					if command_center.posts.has(pid) and taken.has("paid"):
						command_center.posts[pid]["paid"] = taken["paid"]
				var gp_vis := _place_guard_post_visual(gp_pos, gp_lvl)
				gp_vis.rotation_degrees.y = float(_placing_rot)
				_outpost_post_nodes[pid] = gp_vis
				sfx.play("gold")
				_sync_hud_resources()
				_auto_save()
				if used_bag and building_inventory.count_of("guard_post", bag_lvl) > 0:
					if hud != null: hud.set_hint("🎒 Đã đặt Trạm gác từ Túi đồ (Còn %d cái trong túi)!" % building_inventory.count_of("guard_post", bag_lvl))
					return
				if hud != null: hud.set_hint("🚩 Đã dựng Trạm gác tiền tiêu #%d! Bấm [T] để cử Đội ra canh gác." % pid)
				_cancel_place_building()
			elif hud != null:
				if not used_bag:
					stockpile.add_stored("wood", 30, true)
					stockpile.add_stored("stone", 20, true)
				hud.set_hint("Đã đạt giới hạn tối đa 6 Trạm gác!")
			return

	var cell := _hovered_grid_cell()
	var place_rot := _placing_rot
	if cur_type.begins_with("gate_"):
		place_rot = _auto_outward_gate_rot(_placement_world_pos(cur_type, cell, _placing_rot), _placing_rot)
	var id := -1
	var placed_lvl := 1
	if used_bag:
		if construction.grid.can_place(cur_type, cell, place_rot) != OK:
			if hud != null:
				hud.set_hint("Vị trí không hợp lệ hoặc nằm ngoài vùng lãnh thổ đã mua (Bấm [L] mở rộng đất)!")
			return
		var item := building_inventory.take_building(cur_type, bag_lvl)
		if not bool(item.get("ok", false)):
			_cancel_place_building()
			return
		placed_lvl = int(item.get("level", 1))
		id = construction.place_from_inventory(cur_type, placed_lvl, cell, place_rot, item.get("paid", {}), stockpile)
	else:
		id = construction.start(cur_type, cell, place_rot, stockpile, economy)
		placed_lvl = 1

	if id > 0:
		construction.buildings[id]["build_left"] = 0.0
		var wpos := _placement_world_pos(cur_type, cell, place_rot)
		if cur_type == "sawmill":
			_sawmill_pos = wpos
		elif cur_type == "stoneworks":
			_ore_storage_pos = wpos
		_spawn_building_visual(id, cur_type, wpos, place_rot, placed_lvl)
		if cur_type == "watchtower":
			_watchtowers.append({"id": id, "pos": BaseGrid.cell_to_world(cell), "cooldown": 0.0, "level": placed_lvl})
		elif cur_type == "guard_post":
			var pid := command_center.register_post(wpos, place_rot, id, -1, placed_lvl)
			if hud != null and pid > 0:
				hud.set_hint("🚩 Đã đặt Trạm gác #%d! Mở Chỉ huy [T] để cử quân canh gác." % pid)
		_recalc_warehouse_count()
		sfx.play("gold")
		_sync_hud_resources()
		_auto_save()
		if used_bag:
			var rem := building_inventory.count_of(cur_type, bag_lvl)
			if rem > 0:
				if hud != null:
					hud.set_hint("🎒 Đã đặt %s (Cấp %d) từ Túi đồ — Còn %d cái cùng loại (Chuột trái đặt tiếp, Chuột phải thoát)" % [GameCatalog.building_name(cur_type), placed_lvl, rem])
				return
		if cur_type != "guard_post" and hud != null:
			hud.set_hint("Đã đặt %s%s!" % [GameCatalog.building_name(cur_type), " (từ Túi đồ)" if used_bag else ""])
		_cancel_place_building()
	elif hud != null:
		if not territory_system.is_cell_owned(cell):
			hud.set_hint("Ô đất này nằm ngoài Lãnh thổ! Bấm [🗺️ Mở rộng đất (L)] để mua & san phẳng vùng đất này.")
		else:
			hud.set_hint("Không thể đặt ở đây hoặc thiếu tài nguyên!")


func _sync_hud_resources() -> void:
	if hud == null: return
	hud.storage_cap = stockpile.capacity()
	hud.wood_stored = stockpile.stored("wood")
	hud.stone_stored = stockpile.stored("stone")
	hud.iron_stored = stockpile.stored("iron_ore")
	hud.plank_stored = stockpile.stored("plank")
	hud.block_stored = stockpile.stored("stone_block")
	hud.ingot_stored = stockpile.stored("iron_ingot")
	hud.on_gold_changed(economy.banked, economy.pending)


func _highest_building_level(btype: String) -> int:
	var best: int = 0
	for id in construction.buildings.keys():
		var b: Dictionary = construction.buildings[id]
		if b.get("type", "") == btype and not bool(b.get("ruined", false)):
			best = maxi(best, int(b.get("level", 1)))
	return best


func _unit_type_label(unit_type: int) -> String:
	match unit_type:
		CombatRules.UnitType.INFANTRY:
			return "Bộ binh"
		CombatRules.UnitType.ARCHER:
			return "Cung thủ"
		CombatRules.UnitType.CAVALRY:
			return "Kỵ binh"
	return "Quân"


func _on_upgrade_unit_pressed(unit_type: int) -> void:
	var label := _unit_type_label(unit_type)
	var cur := army.level_of(unit_type)
	if cur >= Army.MAX_LEVEL:
		if hud != null: hud.set_hint("%s đã đạt cấp tối đa (Cấp 3)!" % label)
		return
	var cost := Barracks.upgrade_cost(cur)
	if Barracks.upgrade(unit_type, economy, army):
		if use_mass_battle and battle_bridge != null:
			battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
		for s in _soldier_nodes:
			if s.unit_state.type == unit_type:
				CombatFX.update_overhead_hp(s, s.unit_state.hp, s.unit_state.max_hp)
		sfx.play("advance")
		_sync_hud_resources()
		if hud != null:
			hud.on_army_changed(army, command_center)
			hud.set_hint("Đã nâng %s lên Cấp %d!" % [label, army.level_of(unit_type)])
		_auto_save()
	elif hud != null:
		hud.set_hint("Cần %d Vàng để nâng %s lên Cấp %d!" % [cost, label, cur + 1])


func _on_upgrade_weapon_pressed(unit_type: int) -> void:
	var label := _unit_type_label(unit_type)
	var cur: int = int(equipment.weapon_levels.get(unit_type, 0))
	if cur >= 3:
		if hud != null: hud.set_hint("Vũ khí %s đã đạt cấp tối đa (Cấp 3)!" % label)
		return
	var nxt := cur + 1
	var forge_lvl := _highest_building_level("forge")
	if forge_lvl < nxt:
		if hud != null: hud.set_hint("Cần xây/nâng Lò rèn Cấp %d trước!" % nxt)
		return
	if equipment.upgrade_weapon(unit_type, forge_lvl, stockpile, economy):
		army.apply_equipment(unit_type, int(equipment.weapon_levels[unit_type]), int(equipment.armor_levels[unit_type]))
		if use_mass_battle and battle_bridge != null:
			battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
		sfx.play("advance")
		_sync_hud_resources()
		if hud != null:
			hud.set_hint("Đã rèn Vũ khí %s lên Cấp %d (+%d%% công)!" % [label, nxt, nxt * 10])
		_auto_save()
	elif hud != null:
		var c: Dictionary = Equipment.WEAPON_COSTS[nxt]
		hud.set_hint("Cần %d Thỏi sắt, %d Ván, %d Vàng!" % [int(c["iron_ingot"]), int(c["plank"]), int(c["gold"])])


func _on_upgrade_armor_pressed(unit_type: int) -> void:
	var label := _unit_type_label(unit_type)
	var cur: int = int(equipment.armor_levels.get(unit_type, 0))
	if cur >= 3:
		if hud != null: hud.set_hint("Giáp %s đã đạt cấp tối đa (Cấp 3)!" % label)
		return
	var nxt := cur + 1
	var armory_lvl := _highest_building_level("armory")
	if armory_lvl < nxt:
		if hud != null: hud.set_hint("Cần xây/nâng Xưởng giáp Cấp %d trước!" % nxt)
		return
	if equipment.upgrade_armor(unit_type, armory_lvl, stockpile, economy):
		army.apply_equipment(unit_type, int(equipment.weapon_levels[unit_type]), int(equipment.armor_levels[unit_type]))
		if use_mass_battle and battle_bridge != null:
			battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
		for s in _soldier_nodes:
			if s.unit_state.type == unit_type:
				CombatFX.update_overhead_hp(s, s.unit_state.hp, s.unit_state.max_hp)
		sfx.play("advance")
		_sync_hud_resources()
		if hud != null:
			hud.set_hint("Đã rèn Giáp %s lên Cấp %d (+%d%% máu)!" % [label, nxt, nxt * 10])
		_auto_save()
	elif hud != null:
		var c: Dictionary = Equipment.ARMOR_COSTS[nxt]
		hud.set_hint("Cần %d Thỏi sắt, %d Đá khối, %d Vàng!" % [int(c["iron_ingot"]), int(c["stone_block"]), int(c["gold"])])


func _has_building_type(btype: String) -> bool:
	for id in construction.buildings.keys():
		if construction.buildings[id]["type"] == btype:
			return true
	return false


func _on_craft_pressed(recipe: String, count: int) -> void:
	var req_b := "sawmill" if recipe == "plank" else ("stoneworks" if recipe == "stone_block" else "smelter")
	if not _has_building_type(req_b):
		if hud != null: hud.set_hint("Cần xây %s trước!" % GameCatalog.building_name(req_b))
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
		if wn != null and _step_single_civilian_evac(ww, delta):
			continue
		var b: Dictionary = construction.buildings.get(bid, {})
		if b.is_empty() or b.get("ruined", false):
			if wn != null: CombatFX.play_anim(wn, "idle")
			continue
		if wn != null:
			var hp_dest: Vector3 = ww.get("home_pos", _building_world_pos(int(bid)) + Vector3(0, 0, 2.2))
			var d_home := Vector2(hp_dest.x - wn.global_position.x, hp_dest.z - wn.global_position.z).length()
			if d_home > 0.7:
				_follow_worker_waypoints(ww, hp_dest, 4.5, delta)
				CombatFX.play_anim(wn, "walk")
				continue
			wn.position.y = _ground_y(wn.global_position.x, wn.global_position.z)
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
	_set_territory_mode(false)
	if _placing_type != "":
		_cancel_place_building()
	_edit_mode = not _edit_mode
	_set_selected_bids([])
	_selected_outpost_pid = -1
	_cancel_move_building()
	_cancel_resize_gate()
	_refresh_grid_border_visibility()
	if hud != null:
		hud.set_edit_mode_ui(_edit_mode, "", "")
		hud.set_hint("🛠️ Click công trình để sửa • Bấm [☑️ Chọn tất cả (A)] để Nâng cấp / Cất vào túi [K] hàng loạt!" if _edit_mode else "")


func _just_pressed_key(k: int) -> bool:
	var now := Input.is_key_pressed(k)
	var prev: bool = _prev_edit_keys.get(k, false)
	_prev_edit_keys[k] = now
	return now and not prev


func _select_building_at_cursor() -> void:
	var raw_hit := _hovered_world_pos()
	var picked_bid := -1
	var best_b_dist := 5.5

	# 1. Check outpost Guard Posts (placed outside CityZone)
	var picked_outpost_pid := -1
	var best_outpost_dist := 4.2
	for pid in _outpost_post_nodes.keys():
		var gn: Node3D = _outpost_post_nodes[pid]
		if is_instance_valid(gn) and command_center.posts.has(pid):
			var d_xz := Vector2(gn.global_position.x - raw_hit.x, gn.global_position.z - raw_hit.z).length()
			if d_xz < best_outpost_dist:
				best_outpost_dist = d_xz
				picked_outpost_pid = int(pid)

	# 2. Check owned territory grid & _building_nodes
	if territory_system.is_world_owned(raw_hit, 4.5) or CityZone.contains(raw_hit, 22.5):
		var cell := _hovered_grid_cell()
		if construction.grid._cells.has(cell):
			picked_bid = int(construction.grid._cells[cell]["id"])
			best_b_dist = 0.0
		else:
			for bid in _building_nodes.keys():
				var bn: Node3D = _building_nodes[bid]
				if is_instance_valid(bn):
					var d := Vector2(bn.global_position.x - raw_hit.x, bn.global_position.z - raw_hit.z).length()
					if d < best_b_dist:
						best_b_dist = d
						picked_bid = int(bid)

	if picked_outpost_pid > 0 and (picked_bid <= 0 or best_outpost_dist < best_b_dist):
		_set_selected_bids([])
		_selected_outpost_pid = picked_outpost_pid
		var gn_sel: Node3D = _outpost_post_nodes[_selected_outpost_pid]
		if is_instance_valid(gn_sel):
			_play_hit_fx(gn_sel, gn_sel.global_position)
		_refresh_selected_edit_bar()
		return

	_selected_outpost_pid = -1
	if picked_bid <= 0 or not construction.buildings.has(picked_bid):
		_set_selected_bids([])
		if hud != null: hud.set_edit_mode_ui(true, "", "")
		return
	_set_selected_bids([picked_bid])
	if _building_nodes.has(_selected_bid) and is_instance_valid(_building_nodes[_selected_bid]):
		_play_hit_fx(_building_nodes[_selected_bid], _building_nodes[_selected_bid].global_position)
	_refresh_selected_edit_bar()


func _refresh_selected_edit_bar() -> void:
	if hud == null:
		return
	if not _edit_mode:
		hud.set_edit_mode_ui(false, "", "")
		return
	if _selected_outpost_pid > 0 and command_center.posts.has(_selected_outpost_pid):
		var title_gp := "Trạm gác tiền tiêu #%d • ❤️ 700/700 [Bình thường]" % _selected_outpost_pid
		hud.set_edit_mode_ui(true, title_gp, GameCatalog.building_desc("guard_post"), 1, false)
		return
	if _selected_bid <= 0 or not construction.buildings.has(_selected_bid):
		hud.set_edit_mode_ui(_edit_mode, "", "")
		return
	var b: Dictionary = construction.buildings[_selected_bid]
	var bt: String = str(b.get("type", ""))
	var blvl := int(b.get("level", 1))
	var same_ids := construction.ids_matching_type_and_level(bt, blvl, true)
	var same_cnt := same_ids.size() if _selected_bid != 1 else 1
	var is_multi := _selected_bids.size() > 1
	if is_multi:
		var title_m := "☑️ Đang chọn hàng loạt: %d × %s (Cấp %d)" % [_selected_bids.size(), GameCatalog.building_name(bt), blvl]
		var desc_m := "Thao tác nhanh cho toàn bộ %d công trình đã chọn: [🔄 Xoay (R)] • [⬆️ Nâng cấp (U)] • [🎒 Cất vào túi (K)] • [🗑️ Xóa (X)]" % _selected_bids.size()
		hud.set_edit_mode_ui(true, title_m, desc_m, same_cnt, true)
		return
	var hp := int(b.get("hp", 500))
	var mhp := int(b.get("max_hp", 500))
	var st_txt := "ĐỔ NÁT" if bool(b.get("ruined", false)) else ("Hư hại" if hp < mhp else "Bình thường")
	var title := "%s (Cấp %d) • ❤️ %d/%d [%s]" % [GameCatalog.building_name(bt), blvl, hp, mhp, st_txt]
	hud.set_edit_mode_ui(true, title, GameCatalog.building_desc(bt), same_cnt, false, bt.begins_with("gate_"), hp < mhp or bool(b.get("ruined", false)))


func _on_edit_resize_gate() -> void:
	if not _edit_mode or _selected_bid <= 0 or not construction.buildings.has(_selected_bid):
		return
	var b: Dictionary = construction.buildings[_selected_bid]
	if not str(b.get("type", "")).begins_with("gate_"):
		return
	_cancel_move_building()
	_resizing_gate_bid = _selected_bid
	_resizing_gate_preview_scale = float(b.get("gate_scale", 1.0))
	_update_resize_gate_preview()


func _update_resize_gate_preview() -> void:
	if _resizing_gate_bid <= 0 or not construction.buildings.has(_resizing_gate_bid) or not _building_nodes.has(_resizing_gate_bid):
		_cancel_resize_gate()
		return
	var b: Dictionary = construction.buildings[_resizing_gate_bid]
	var gn: Node3D = _building_nodes[_resizing_gate_bid]
	if not is_instance_valid(gn):
		_cancel_resize_gate()
		return
	var old_scale := float(b.get("gate_scale", 1.0))
	var hit := _hovered_world_pos()
	var rot_rad := deg_to_rad(float(b.get("rot", 0)))
	var right_axis := Vector3(cos(rot_rad), 0.0, -sin(rot_rad)).normalized()
	var delta_v := Vector3(hit.x - gn.global_position.x, 0.0, hit.z - gn.global_position.z)
	var proj := absf(delta_v.dot(right_axis))
	_resizing_gate_preview_scale = snappedf(clampf(proj / 1.5, old_scale, Construction.GATE_MAX_SCALE), 0.05)
	gn.scale.x = _resizing_gate_preview_scale
	var cost := construction.gate_resize_cost(_resizing_gate_bid, _resizing_gate_preview_scale)
	var cost_txt := "Miễn phí" if cost.is_empty() else _format_cost_dict(cost)
	if hud != null:
		hud.set_hint("↔️ Kéo chuột để mở rộng cổng: x%.2f (tối đa x4.0) | Chi phí: %s | Click trái: Xác nhận • Phải/Esc: Hủy" % [_resizing_gate_preview_scale, cost_txt])


func _format_cost_dict(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k in cost.keys():
		parts.append("%s: %d" % [GameCatalog.resource_name(str(k)), int(cost[k])])
	return ", ".join(parts)


func _confirm_resize_gate() -> void:
	if _resizing_gate_bid <= 0:
		return
	var bid := _resizing_gate_bid
	var new_scale := _resizing_gate_preview_scale
	var res := construction.resize_gate(bid, new_scale, stockpile, economy)
	if bool(res.get("ok", false)):
		_resizing_gate_bid = -1
		var stored_walls := _store_walls_overlapping_gate(bid, float(res["new_scale"]))
		sfx.play("build")
		if hud != null:
			if stored_walls > 0:
				hud.set_hint("✅ Đã kéo dài cổng thành x%.2f và cất %d đoạn tường vào Túi đồ [I]!" % [float(res["new_scale"]), stored_walls])
			else:
				hud.set_hint("✅ Đã kéo dài cổng thành x%.2f!" % float(res["new_scale"]))
		_refresh_selected_edit_bar()
		_auto_save(true)
	else:
		var reason := str(res.get("reason", ""))
		if hud != null and reason == "insufficient_resources":
			hud.set_hint("❌ Thiếu tài nguyên để mở rộng cổng: %s" % _format_cost_dict(res.get("cost", {})))
		_cancel_resize_gate()


func _store_walls_overlapping_gate(gate_bid: int, gate_scale: float) -> int:
	if not construction.buildings.has(gate_bid) or not _building_nodes.has(gate_bid):
		return 0
	var gb: Dictionary = construction.buildings[gate_bid]
	var gn: Node3D = _building_nodes[gate_bid]
	if not is_instance_valid(gn):
		return 0
	var rot_rad := deg_to_rad(float(gb.get("rot", 0)))
	var right_axis := Vector3(cos(rot_rad), 0.0, -sin(rot_rad)).normalized()
	var perp_axis := Vector3(-right_axis.z, 0.0, right_axis.x)
	var half_span := 2.0 * gate_scale
	var gpos := gn.global_position

	var to_remove: Array[int] = []
	for wid_v in construction.buildings.keys():
		var wid := int(wid_v)
		if wid == gate_bid or wid <= 1:
			continue
		var wb: Dictionary = construction.buildings[wid]
		var wbt := str(wb.get("type", ""))
		if not wbt.begins_with("wall_"):
			continue
		var wpos := BaseGrid.cell_to_world(wb["cell"])
		if _building_nodes.has(wid) and is_instance_valid(_building_nodes[wid]):
			wpos = (_building_nodes[wid] as Node3D).global_position
		var dv := Vector3(wpos.x - gpos.x, 0.0, wpos.z - gpos.z)
		if absf(dv.dot(perp_axis)) <= 1.5 and absf(dv.dot(right_axis)) <= half_span - 0.1:
			to_remove.append(wid)

	var stored_cnt := 0
	var cells_to_refresh: Array[Vector2i] = []
	for wid in to_remove:
		if not construction.buildings.has(wid):
			continue
		var wcell: Vector2i = construction.buildings[wid]["cell"]
		var snap := construction.remove_for_inventory(wid)
		if not snap.is_empty():
			_cleanup_removed_building_visuals(wid)
			building_inventory.store_building(str(snap["type"]), int(snap["level"]), snap["paid"])
			cells_to_refresh.append(wcell)
			stored_cnt += 1
	for wc in cells_to_refresh:
		_refresh_wall_and_neighbors(wc, false)
	return stored_cnt


func _cancel_resize_gate() -> void:
	if _resizing_gate_bid > 0 and construction.buildings.has(_resizing_gate_bid) and _building_nodes.has(_resizing_gate_bid):
		var gn: Node3D = _building_nodes[_resizing_gate_bid]
		if is_instance_valid(gn):
			gn.scale.x = float(construction.buildings[_resizing_gate_bid].get("gate_scale", 1.0))
	_resizing_gate_bid = -1
	if hud != null and _edit_mode:
		hud.set_hint("")


func _on_edit_rotate() -> void:
	if _selected_outpost_pid > 0 and command_center.posts.has(_selected_outpost_pid):
		var pinfo: Dictionary = command_center.posts[_selected_outpost_pid]
		var new_rot := (int(pinfo.get("rot", 0)) + 90) % 360
		pinfo["rot"] = new_rot
		if _outpost_post_nodes.has(_selected_outpost_pid) and is_instance_valid(_outpost_post_nodes[_selected_outpost_pid]):
			_outpost_post_nodes[_selected_outpost_pid].rotation_degrees.y = float(new_rot)
		sfx.play("hold")
		_auto_save()
		return
	if _selected_bid <= 1 and _selected_bids.size() <= 1:
		return
	var targets := _selected_bids.duplicate() if _selected_bids.size() > 1 else [_selected_bid]
	var rotated_cnt := 0
	for bid in targets:
		if bid <= 1 or not construction.buildings.has(bid):
			continue
		if construction.rotate_building(bid):
			var b: Dictionary = construction.buildings[bid]
			if str(b.get("type", "")).begins_with("wall_"):
				_refresh_wall_and_neighbors(b["cell"], true)
			else:
				var wpos := _placement_world_pos(b["type"], b["cell"], b["rot"])
				if _building_nodes.has(bid) and is_instance_valid(_building_nodes[bid]):
					_building_nodes[bid].position = wpos
					_building_nodes[bid].rotation_degrees.y = float(b["rot"])
				if str(b.get("type", "")).begins_with("gate_") and construction.grid._buildings.has(bid):
					for gc in construction.grid._buildings[bid]["cells"]:
						_refresh_wall_and_neighbors(gc, false)
			rotated_cnt += 1
	if rotated_cnt > 0:
		_sync_selection_highlights()
		sfx.play("hold")
		if targets.size() > 1 and hud != null:
			hud.set_hint("🔄 Đã xoay hàng loạt %d/%d công trình!" % [rotated_cnt, targets.size()])
		_auto_save()
	elif hud != null:
		hud.set_hint("Không thể xoay ở vị trí này!")


func _on_edit_move() -> void:
	if _selected_outpost_pid > 0 and command_center.posts.has(_selected_outpost_pid):
		_moving_outpost_pid = _selected_outpost_pid
		_placing_rot = int(command_center.posts[_moving_outpost_pid].get("rot", 0))
		if _outpost_post_nodes.has(_moving_outpost_pid) and is_instance_valid(_outpost_post_nodes[_moving_outpost_pid]):
			_ghost_node = _outpost_post_nodes[_moving_outpost_pid]
		if hud != null: hud.set_hint("Di chuột chọn vị trí mới cho Trạm gác, Chuột trái đặt, Chuột phải hủy")
		return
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
	if _moving_outpost_pid > 0 and command_center.posts.has(_moving_outpost_pid):
		var pinfo: Dictionary = command_center.posts[_moving_outpost_pid]
		if _outpost_post_nodes.has(_moving_outpost_pid) and is_instance_valid(_outpost_post_nodes[_moving_outpost_pid]):
			_outpost_post_nodes[_moving_outpost_pid].position = pinfo["pos"]
			_outpost_post_nodes[_moving_outpost_pid].rotation_degrees.y = float(pinfo.get("rot", 0))
		_moving_outpost_pid = -1
		_ghost_node = null
		return
	if _moving_bid > 0 and construction.buildings.has(_moving_bid):
		var b: Dictionary = construction.buildings[_moving_bid]
		var wpos := _placement_world_pos(b["type"], b["cell"], b["rot"])
		if _building_nodes.has(_moving_bid) and is_instance_valid(_building_nodes[_moving_bid]):
			_building_nodes[_moving_bid].position = wpos
			_building_nodes[_moving_bid].rotation_degrees.y = float(b["rot"])
	_moving_bid = -1
	_ghost_node = null


func _confirm_move_building() -> void:
	if _moving_outpost_pid > 0 and command_center.posts.has(_moving_outpost_pid):
		var hw := _hovered_world_pos()
		if Vector2(hw.x, hw.z).length() > 90.0:
			if hud != null: hud.set_hint("Trạm gác chỉ được đặt trong bán kính 90m quanh Nhà chính!")
			return
		if _tgen != null and _tgen.surface_at(hw.x, hw.z) == TerrainGen.Surface.WATER:
			if hud != null: hud.set_hint("Không thể đặt Trạm gác trên mặt sông!")
			return
		var new_p := Vector3(roundf(hw.x), _ground_y(hw.x, hw.z), roundf(hw.z))
		command_center.move_post(_moving_outpost_pid, new_p, _placing_rot)
		if _outpost_post_nodes.has(_moving_outpost_pid) and is_instance_valid(_outpost_post_nodes[_moving_outpost_pid]):
			_outpost_post_nodes[_moving_outpost_pid].position = new_p
			_outpost_post_nodes[_moving_outpost_pid].rotation_degrees.y = float(_placing_rot)
		_moving_outpost_pid = -1
		_ghost_node = null
		sfx.play("gold")
		if hud != null: hud.set_hint("🚩 Đã di chuyển Trạm gác! Đội canh gác sẽ tự tiến sang vị trí mới.")
		_auto_save()
		return

	var cell := _hovered_grid_cell()
	var b: Dictionary = construction.buildings.get(_moving_bid, {})
	var old_cell: Vector2i = b.get("cell", cell)
	var b_type_mv := str(b.get("type", ""))
	if construction.move_building(_moving_bid, cell, _placing_rot):
		var wpos := _placement_world_pos(b_type_mv, cell, _placing_rot)
		if b_type_mv.begins_with("wall_"):
			_refresh_wall_and_neighbors(old_cell, false)
			_refresh_wall_and_neighbors(cell, true)
		elif _building_nodes.has(_moving_bid):
			_building_nodes[_moving_bid].position = wpos
			_building_nodes[_moving_bid].rotation_degrees.y = float(_placing_rot)
		if b["type"] == "sawmill": _sawmill_pos = wpos
		elif b["type"] == "stoneworks": _ore_storage_pos = wpos
		elif b["type"] == "guard_post":
			for pid in command_center.posts.keys():
				if int(command_center.posts[pid].get("building_id", -1)) == _moving_bid:
					command_center.move_post(int(pid), wpos, _placing_rot)
		for wt in _watchtowers:
			if wt.get("id", -1) == _moving_bid: wt["pos"] = wpos
		if _workshop_workers.has(_moving_bid):
			var new_hp := wpos + Vector3(0, 0, 2.2)
			new_hp.y = _ground_y(new_hp.x, new_hp.z)
			_workshop_workers[_moving_bid]["home_pos"] = new_hp
			var wwn: Node3D = _workshop_workers[_moving_bid].get("node")
			if wwn != null and not civilian_shelter.evacuation_active:
				wwn.position = new_hp
		_moving_bid = -1
		_ghost_node = null
		_raid_bldgs_dirty = true
		sfx.play("gold")
		if hud != null: hud.set_hint("Đã di chuyển công trình!")
		_auto_save()
	elif hud != null:
		hud.set_hint("Vị trí mới không hợp lệ!")


func _on_upgrade_town_hall() -> void:
	var prev_bids := _selected_bids.duplicate()
	_set_selected_bids([1])
	_on_edit_upgrade()
	_set_selected_bids(prev_bids)


func _on_edit_upgrade() -> void:
	if _selected_outpost_pid > 0 and command_center.posts.has(_selected_outpost_pid):
		var pid := _selected_outpost_pid
		var up_res := command_center.upgrade_outpost_post(pid, construction.town_hall_level(), stockpile, economy)
		if bool(up_res.get("ok", false)):
			var pinfo: Dictionary = command_center.posts[pid]
			var new_lvl := int(pinfo.get("level", 1))
			if _outpost_post_nodes.has(pid) and is_instance_valid(_outpost_post_nodes[pid]):
				_outpost_post_nodes[pid].queue_free()
			var gp_vis := _place_guard_post_visual(pinfo["pos"], new_lvl)
			gp_vis.rotation_degrees.y = float(pinfo.get("rot", 0))
			_outpost_post_nodes[pid] = gp_vis
			sfx.play("advance")
			_sync_hud_resources()
			_sync_selection_highlights()
			if hud != null:
				hud.set_hint("⬆️ Đã nâng cấp Trạm gác #%d lên Cấp %d (Tầm phát hiện %dm)!" % [pid, new_lvl, int(command_center.post_detect_radius(pid))])
			_auto_save()
		elif hud != null:
			hud.set_hint(str(up_res.get("reason", "Không thể nâng cấp Trạm gác!")))
		return

	if _selected_bid <= 0:
		return
	if _selected_bids.size() > 1:
		var targets := _selected_bids.duplicate()
		var upgraded_ids: Array[int] = []
		var last_name := ""
		var last_lvl := 1
		for bid in targets:
			if bid <= 0 or not construction.buildings.has(bid):
				continue
			if construction.upgrade(bid, stockpile, economy):
				var b_up: Dictionary = construction.buildings[bid]
				if str(b_up.get("type", "")).begins_with("gate_"):
					var wp_chk := _placement_world_pos(b_up["type"], b_up["cell"], b_up["rot"])
					b_up["rot"] = _auto_outward_gate_rot(wp_chk, int(b_up["rot"]))
				if _building_nodes.has(bid) and is_instance_valid(_building_nodes[bid]):
					if bool(_building_nodes[bid].get_meta("wall_lv3_batched", false)):
						_mark_wall_lv3_plot_dirty(TerritorySystem.cell_to_plot(_building_nodes[bid].get_meta("wall_cell", b_up["cell"])), false)
					_building_nodes[bid].queue_free()
				var wpos_u := CAMP_CENTER if bid == 1 else _placement_world_pos(b_up["type"], b_up["cell"], b_up["rot"])
				_spawn_building_visual(bid, b_up["type"], wpos_u, b_up["rot"], b_up["level"])
				for wt in _watchtowers:
					if int(wt.get("id", -1)) == bid:
						wt["level"] = int(b_up["level"])
				upgraded_ids.append(bid)
				last_name = GameCatalog.building_name(str(b_up["type"]))
				last_lvl = int(b_up["level"])
			else:
				break
		if not upgraded_ids.is_empty():
			sfx.play("advance")
			_sync_hud_resources()
			_set_selected_bids(upgraded_ids)
			_refresh_selected_edit_bar()
			if hud != null:
				hud.set_hint("⬆️ Đã nâng cấp hàng loạt %d/%d công trình → %s (Cấp %d)!" % [upgraded_ids.size(), targets.size(), last_name, last_lvl])
			_auto_save()
			return

	if construction.upgrade(_selected_bid, stockpile, economy):
		var b: Dictionary = construction.buildings[_selected_bid]
		if str(b.get("type", "")).begins_with("gate_"):
			var wp_chk2 := _placement_world_pos(b["type"], b["cell"], b["rot"])
			b["rot"] = _auto_outward_gate_rot(wp_chk2, int(b["rot"]))
		if _building_nodes.has(_selected_bid) and is_instance_valid(_building_nodes[_selected_bid]):
			if bool(_building_nodes[_selected_bid].get_meta("wall_lv3_batched", false)):
				_mark_wall_lv3_plot_dirty(TerritorySystem.cell_to_plot(_building_nodes[_selected_bid].get_meta("wall_cell", b["cell"])), false)
			_building_nodes[_selected_bid].queue_free()
		var wpos := CAMP_CENTER if _selected_bid == 1 else _placement_world_pos(b["type"], b["cell"], b["rot"])
		_spawn_building_visual(_selected_bid, b["type"], wpos, b["rot"], b["level"])
		for wt in _watchtowers:
			if int(wt.get("id", -1)) == _selected_bid:
				wt["level"] = int(b["level"])
		if str(b.get("type", "")) == "guard_post":
			for pid in command_center.posts.keys():
				if int(command_center.posts[pid].get("building_id", -1)) == _selected_bid:
					var nlvl := int(b["level"])
					command_center.posts[pid]["level"] = nlvl
					command_center.posts[pid]["max_hp"] = int(b["max_hp"])
					command_center.posts[pid]["hp"] = int(b["hp"])
					command_center.posts[pid]["paid"] = (b.get("paid", {}) as Dictionary).duplicate(true)
		sfx.play("advance")
		_sync_hud_resources()
		_sync_selection_highlights()
		if hud != null:
			if _edit_mode:
				_refresh_selected_edit_bar()
			hud.set_hint("⬆️ Đã nâng cấp %s lên Cấp %d!" % [GameCatalog.building_name(str(b["type"])), int(b["level"])])
		_auto_save()
	elif hud != null:
		var b_fail: Dictionary = construction.buildings.get(_selected_bid, {})
		var nxt_lvl := int(b_fail.get("level", 1)) + 1
		var c_req: Dictionary = Construction.COSTS.get(str(b_fail.get("type", "")), {}).get(nxt_lvl, {})
		if c_req.is_empty() and not str(b_fail.get("type", "")).ends_with("_wood"):
			hud.set_hint("Công trình này đã đạt cấp tối đa!")
		elif _selected_bid != 1 and nxt_lvl > construction.town_hall_level() and not str(b_fail.get("type", "")).ends_with("_wood"):
			hud.set_hint("Cần nâng cấp Nhà chính lên Cấp %d trước!" % nxt_lvl)
		else:
			hud.set_hint("Chưa đủ tài nguyên hoặc cần Nhà chính cấp cao hơn để nâng cấp!")


func _on_edit_repair_priority() -> void:
	if _selected_bid <= 0 or not construction.buildings.has(_selected_bid):
		return
	var targets := _selected_bids if not _selected_bids.is_empty() else [_selected_bid]
	var cnt := 0
	for bid in targets:
		if construction.buildings.has(bid):
			var b: Dictionary = construction.buildings[bid]
			if int(b["hp"]) < int(b["max_hp"]):
				repair_system.queue_repair(bid)
				cnt += 1
	if cnt <= 0:
		if hud != null: hud.set_hint("Công trình đã chọn đang nguyên vẹn!")
		return
	sfx.play("hold")
	if hud != null:
		hud.set_hint("🔧 Đã đưa %d công trình lên đầu hàng đợi cho Thợ xây sửa chữa!" % cnt)


func _on_edit_quick_repair() -> void:
	if _selected_bid <= 0 or not construction.buildings.has(_selected_bid):
		return
	var targets := _selected_bids if not _selected_bids.is_empty() else [_selected_bid]
	if targets.size() == 1 and str(construction.buildings.get(_selected_bid, {}).get("type", "")) == "town_hall":
		if hud != null: hud.set_hint("Nhà chính chỉ có thể sửa bằng Thợ xây (không sửa gấp)!")
		return
	var fixed := 0
	for bid in targets:
		if repair_system.quick_repair(bid, construction, stockpile):
			fixed += 1
	if fixed > 0:
		sfx.play("advance")
		_sync_hud_resources()
		_refresh_selected_edit_bar()
		if hud != null: hud.set_hint("⚡ Đã sửa gấp %d công trình trở lại 100%% máu!" % fixed)
		_auto_save()
	elif hud != null:
		hud.set_hint("Công trình đã đầy máu hoặc không đủ gấp đôi vật liệu để sửa gấp!")


func _cleanup_removed_building_visuals(bid: int) -> void:
	_raid_bldgs_dirty = true
	if _building_nodes.has(bid) and is_instance_valid(_building_nodes[bid]):
		var old_bn: Node3D = _building_nodes[bid]
		if bool(old_bn.get_meta("wall_lv3_batched", false)):
			var old_c: Vector2i = old_bn.get_meta("wall_cell", Vector2i.ZERO)
			_building_nodes.erase(bid)
			old_bn.queue_free()
			_mark_wall_lv3_plot_dirty(TerritorySystem.cell_to_plot(old_c), true)
		else:
			old_bn.queue_free()
	_building_nodes.erase(bid)
	_wall_colliders.erase(bid)
	if _rubble_nodes.has(bid) and is_instance_valid(_rubble_nodes[bid]):
		_rubble_nodes[bid].queue_free()
	_rubble_nodes.erase(bid)
	command_center.remove_post_by_building(bid)
	if _workshop_workers.has(bid):
		civilian_shelter.unregister_civilian(int(_workshop_workers[bid].get("civ_uid", -1)))
		var wwn: Node3D = _workshop_workers[bid].get("node")
		if is_instance_valid(wwn): wwn.queue_free()
		_workshop_workers.erase(bid)
	for i in range(_watchtowers.size() - 1, -1, -1):
		if _watchtowers[i].get("id", -1) == bid:
			_watchtowers.remove_at(i)
	if _night_fires != null:
		_night_fires.remove_anchors_with_prefix("bldg_%d_" % bid)
	_refresh_medieval_ground_and_scatter()


func _on_delete_guard_post_by_pid(pid: int) -> void:
	if not command_center.posts.has(pid):
		return
	var b_id := int(command_center.posts[pid].get("building_id", -1))
	if b_id > 1 and construction.buildings.has(b_id):
		_selected_outpost_pid = -1
		_set_selected_bids([b_id])
		_on_edit_delete()
		return
	_set_selected_bids([])
	_selected_outpost_pid = pid
	_on_edit_delete()


func _on_edit_delete() -> void:
	if _selected_outpost_pid > 0 and command_center.posts.has(_selected_outpost_pid):
		var pid := _selected_outpost_pid
		var gp_paid: Dictionary = command_center.posts[pid].get("paid", Construction.COSTS["guard_post"][1]).duplicate()
		if _outpost_post_nodes.has(pid) and is_instance_valid(_outpost_post_nodes[pid]):
			_outpost_post_nodes[pid].queue_free()
		_outpost_post_nodes.erase(pid)
		command_center.remove_post(pid)
		for k in gp_paid.keys():
			var refund := int(floor(float(gp_paid[k]) * 0.5))
			if refund > 0:
				if str(k) == "gold": economy.banked += refund
				else: stockpile.add_stored(str(k), refund, true)
		_selected_outpost_pid = -1
		_moving_outpost_pid = -1
		sfx.play("retreat")
		_sync_hud_resources()
		if hud != null:
			hud.set_edit_mode_ui(_edit_mode, "", "")
			hud.set_hint("🗑️ Đã xóa Trạm gác #%d (hoàn 50%% tài nguyên)! Quân canh tự quay về theo Tướng." % pid)
		_auto_save()
		return

	if _selected_bid <= 1 and _selected_bids.size() <= 1:
		if hud != null: hud.set_hint("Không thể xóa Nhà chính!")
		return
	var targets := _selected_bids.duplicate() if not _selected_bids.is_empty() else [_selected_bid]
	var deleted_cnt := 0
	var last_was_ruined := false
	for bid in targets:
		if bid <= 1 or not construction.buildings.has(bid):
			continue
		var old_cell: Vector2i = construction.buildings[bid]["cell"]
		var old_bt := str(construction.buildings[bid].get("type", ""))
		last_was_ruined = bool(construction.buildings[bid].get("ruined", false))
		if construction.demolish(bid, stockpile, economy):
			_cleanup_removed_building_visuals(bid)
			if old_bt.begins_with("wall_") or old_bt.begins_with("gate_"):
				_refresh_wall_and_neighbors(old_cell, false)
			deleted_cnt += 1
	if deleted_cnt > 0:
		_recalc_warehouse_count()
		_set_selected_bids([])
		sfx.play("retreat")
		_sync_hud_resources()
		if hud != null:
			hud.set_edit_mode_ui(true, "", "")
			if deleted_cnt > 1:
				hud.set_hint("🗑️ Đã xóa hàng loạt %d công trình (hoàn tài nguyên vào kho)!" % deleted_cnt)
			else:
				hud.set_hint("Đã xóa công trình (hoàn %d%% tài nguyên)!" % (25 if last_was_ruined else 50))
		_auto_save()


func _step_watchtowers(delta: float) -> void:
	if _watchtowers.is_empty():
		return
	var enemy_dicts := _gather_enemy_dicts()
	for wt in _watchtowers:
		var bid := int(wt.get("id", -1))
		if bid > 0 and construction.buildings.has(bid) and bool(construction.buildings[bid].get("ruined", false)):
			continue
		wt["cooldown"] = maxf(0.0, float(wt["cooldown"]) - delta)
		if float(wt["cooldown"]) > 0.0:
			continue
		var st: Dictionary = Tower.stats(int(wt.get("level", 1)))
		var wpos: Vector3 = wt["pos"]
		var tid := Tower.pick_target(wpos, float(st["range"]), enemy_dicts)
		if tid < 0:
			if use_mass_battle and battle_bridge != null:
				var hit_pos := battle_bridge.try_tower_shot(wpos, float(st["range"]), int(st["damage"]))
				if hit_pos.x < 90000.0:
					wt["cooldown"] = float(st["cooldown"])
					sfx.play_3d("bow", wpos, 90)
			continue
		var best_e := _find_enemy_by_id(tid)
		if best_e != null and not best_e.unit_state.is_down():
			var dmg_val := int(st["damage"])
			wt["cooldown"] = float(st["cooldown"])
			_spawn_arrow(wpos + Vector3(0, 2.5, 0), best_e.global_position)
			sfx.play_3d("bow", wpos, 90)
			best_e.take_damage(dmg_val)
			_play_hit_fx(best_e, wpos)
			CombatFX.spawn_damage_number(self, best_e.global_position, dmg_val, Color(0.85, 0.95, 1.0))
			CombatFX.spawn_hit_sparks(self, best_e.global_position, Color(0.9, 0.95, 1.0))
			CombatFX.update_overhead_hp(best_e, best_e.unit_state.hp, best_e.unit_state.max_hp)
			if best_e.unit_state.is_down():
				best_e.visible = false


func _place_wall_wood_4(pos: Vector3) -> Node3D:
	return _place_wall_4_merged(pos, "res://assets/models/wall_wood_post.glb")


func _build_monster_fortresses() -> void:
	# Camp 1 (-18, -96): Open Outpost (no walls, 1 watchtower + archer)
	var c1_arr: Array = _wcfg.get("camps", {}).get("camp_1", {}).get("center", [-18, -96])
	var c1x := float(c1_arr[0]) - 8.0
	var c1z := float(c1_arr[1])
	_place_tower_archer(Vector3(c1x, _ground_y(c1x, c1z), c1z), "monster_watchtower_lv1", 0)

	# Camp 2 (-85, -100): Open Outpost (no walls, 2 watchtowers + archers)
	_place_tower_archer(Vector3(-95, _ground_y(-95, -94), -94), "monster_watchtower_lv1", 1)
	_place_tower_archer(Vector3(-75, _ground_y(-75, -94), -94), "monster_watchtower_lv1", 1)
	var mb2 := _place_glb("res://assets/models/monster_barracks.glb", Vector3(-85, _ground_y(-85, -108), -108))
	if mb2 != null: _configure_prop_culling(mb2, false, 195.0)

	# Camp 3 (85, -110): Dark Citadel WITH walls & gate
	_build_fort_ring(Vector3(85, 0, -110), 14.0, "monster_wall_dark", "monster_gate_dark", 2)
	_place_tower_archer(Vector3(75, _ground_y(75, -100), -100), "monster_watchtower_lv2", 2)
	_place_tower_archer(Vector3(95, _ground_y(95, -100), -100), "monster_watchtower_lv2", 2)
	var ma3 := _place_glb("res://assets/models/monster_altar.glb", Vector3(85, _ground_y(85, -110), -110))
	var mb3 := _place_glb("res://assets/models/monster_barracks.glb", Vector3(85, _ground_y(85, -118), -118))
	if ma3 != null: _configure_prop_culling(ma3, false, 195.0)
	if mb3 != null: _configure_prop_culling(mb3, false, 195.0)

	# Boss Lair (0, -170): Grand Citadel WITH walls & gate
	_build_fort_ring(Vector3(0, 0, -170), 15.0, "monster_wall_dark", "monster_gate_boss", 3)
	_place_tower_archer(Vector3(-12, _ground_y(-12, -158), -158), "monster_watchtower_lv2", 3)
	_place_tower_archer(Vector3(12, _ground_y(12, -158), -158), "monster_watchtower_lv2", 3)
	var bt_throne := _place_glb("res://assets/models/boss_throne.glb", Vector3(0, _ground_y(0, -176), -176))
	if bt_throne != null: _configure_prop_culling(bt_throne, false, 195.0)


func _build_fort_ring(center: Vector3, half: float, wall_model: String, gate_model: String, camp_idx: int) -> void:
	var gpos := Vector3(center.x, _ground_y(center.x, center.z + half), center.z + half)
	var g := _place_glb("res://assets/models/%s.glb" % gate_model, gpos)
	if g != null:
		g.scale = Vector3(1.4, 1.6, 1.4)
		_configure_prop_culling(g, false, 195.0)
		var anim := CombatFX.get_anim_player(g)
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
				_configure_prop_culling(w, false, 195.0)
				_add_wall_collider(w, Vector3(2.0, 3.5, 1.5))
		var wn := _place_glb("res://assets/models/%s.glb" % wall_model, Vector3(x, _ground_y(x, center.z - half), center.z - half))
		if wn != null:
			wn.scale = Vector3(1.0, 1.5, 1.0)
			_configure_prop_culling(wn, false, 195.0)
			_add_wall_collider(wn, Vector3(2.0, 3.5, 1.5))
	for z in range(int(center.z - half + 2), int(center.z + half), 2):
		var w1 := _place_glb("res://assets/models/%s.glb" % wall_model, Vector3(center.x - half, _ground_y(center.x - half, z), z))
		if w1 != null:
			w1.rotation_degrees.y = 90.0
			w1.scale = Vector3(1.0, 1.5, 1.0)
			_configure_prop_culling(w1, false, 195.0)
			_add_wall_collider(w1, Vector3(2.0, 3.5, 1.5))
		var w2 := _place_glb("res://assets/models/%s.glb" % wall_model, Vector3(center.x + half, _ground_y(center.x + half, z), z))
		if w2 != null:
			w2.rotation_degrees.y = 90.0
			w2.scale = Vector3(1.0, 1.5, 1.0)
			_configure_prop_culling(w2, false, 195.0)
			_add_wall_collider(w2, Vector3(2.0, 3.5, 1.5))


func _place_tower_archer(pos: Vector3, tower_model: String, camp_idx: int) -> void:
	var t := _place_glb("res://assets/models/%s.glb" % tower_model, pos)
	if t != null:
		t.scale = Vector3(1.5, 1.7, 1.5)
		_configure_prop_culling(t, false, 195.0)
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
		e.terrain_ref = _tgen
		e.is_perched = true
		e.setup(_next_enemy_id, "RANGED", pos + Vector3(0, 4.8, 0))
		e.attack_range = 16.0
		_next_enemy_id += 1
		_attach_glb(e, "res://assets/models/enemy_ranged.glb")
		e.attacked.connect(_on_enemy_attacked)
		_camps[camp_idx].add_enemy(e)


func _configure_prop_culling(node: Node, cast_shadow: bool, vis_end: float, vis_margin: float = 4.0) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_end > 0.0:
			gi.visibility_range_end = vis_end
			gi.visibility_range_end_margin = vis_margin
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	for c in node.get_children():
		_configure_prop_culling(c, cast_shadow, vis_end, vis_margin)


func _spawn_rich_world_props() -> void:
	_ensure_art_systems()
	if general != null:
		general.apply_art_theme(art_theme)

	var lg_vis := art_theme.large_prop_vis_dist
	var sm_vis := art_theme.small_deco_vis_medium
	var cl_vis := art_theme.cliff_vis_dist
	var mt_vis := art_theme.mountain_vis_dist

	# Sky, Filmic Tonemap & Fog via AtmosphereController
	_sun_light = get_node_or_null("DirectionalLight3D")
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	_world_env = env
	var e := Environment.new()
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = _sky_mat
	e.sky = sky
	env.environment = e
	add_child(env)

	_atmo_ctrl = AtmosphereController.new()
	_atmo_ctrl.name = "AtmosphereController"
	add_child(_atmo_ctrl)
	_atmo_ctrl.setup(art_theme, _sun_light, _world_env, _sky_mat)

	# Chunked MultiMesh Prop Scatter (Pines, Grass, Bushes, Barrels, Carts, Tents, Reeds & Plan A Cliffs)
	_prop_scatter = PropScatterManager.new()
	_prop_scatter.name = "PropScatterManager"
	add_child(_prop_scatter)
	_prop_scatter.setup(art_theme, _mat_lib, _tgen, _wcfg, construction.grid, construction.buildings, false)

	# Night Fires, Ground Glow Decals & Pooled OmniLight3D Manager
	_night_fires = NightFireManager.new()
	_night_fires.name = "NightFireManager"
	add_child(_night_fires)
	_night_fires.setup(art_theme)
	_night_fires.register_fire_source("camp_main", Vector3(5.5, _ground_y(5.5, -3.5) + 0.35, -3.5), _ground_y(5.5, -3.5), 7.8, 1.25, true)
	_night_fires.register_fire_source("hall_l", Vector3(-2.1, 1.5, 3.0), 0.0, 5.2, 0.85, false)
	_night_fires.register_fire_source("hall_r", Vector3(2.1, 1.5, 3.0), 0.0, 5.2, 0.85, false)
	if not _arrow_pool.is_empty():
		_night_fires.attach_arrow_fire_tips(_arrow_pool)
	add_child(CitadelRampProps.build(_tgen, _mat_lib, _night_fires))
	_enemy_citadel = EnemyCitadel.build(_tgen, _mat_lib, _night_fires)
	add_child(_enemy_citadel)
	_enemy_citadel.structure_destroyed.connect(_on_citadel_structure_destroyed)
	_enemy_citadel.main_hall_destroyed.connect(_on_citadel_main_hall_destroyed)
	if use_mass_battle:
		battle_bridge = WorldBattleBridge.new()
		battle_bridge.setup_world_refs(_tgen, construction.grid if construction != null else null)
		battle_bridge.spawn_citadel_garrison(_enemy_citadel)
		battle_bridge.sync_player_army(army, command_center, general.global_position if general != null else Vector3.ZERO, CAMP_CENTER, true)
		_mass_battle_army_dirty = false
		add_child(battle_bridge)
		_formation_ghost = SquadFormationGhost.new()
		add_child(_formation_ghost)

	_sky_initialized = false
	_step_sky_and_clouds(0.0)

	# River & Road props
	var br := _place_glb("res://assets/models/bridge_stone.glb", Vector3(0, 0.0, -30))
	if br != null:
		br.rotation_degrees.y = 90.0
		var deck_sb := StaticBody3D.new()
		deck_sb.collision_layer = 1
		var deck_col := CollisionShape3D.new()
		var deck_box := BoxShape3D.new()
		deck_box.size = Vector3(13.0, 0.35, 3.4)
		deck_col.shape = deck_box
		deck_col.position.y = -0.16
		deck_sb.add_child(deck_col)
		var deck_mi := MeshInstance3D.new()
		var deck_mesh := BoxMesh.new()
		deck_mesh.size = Vector3(13.0, 0.35, 3.4)
		deck_mi.mesh = deck_mesh
		deck_mi.position.y = -0.12
		deck_mi.material_override = _mat_lib.stone_walkway_material(false)
		deck_sb.add_child(deck_mi)
		br.add_child(deck_sb)
	var wf := _place_glb("res://assets/models/waterfall.glb", Vector3(-130, 0, -22))
	if wf != null:
		_configure_prop_culling(wf, false, lg_vis)
	for lz in [-24, -38, -56, -72, -92]:
		var ly := _ground_y(2.5, float(lz))
		var lp_post := _place_glb("res://assets/models/lantern_post.glb", Vector3(2.5, ly, float(lz)))
		if lp_post != null:
			_configure_prop_culling(lp_post, false, lg_vis)
		_night_fires.register_fire_source("road_lantern_%d" % lz, Vector3(2.5, ly + 2.05, float(lz)), ly, 5.2, 0.80, false)
		var pb := _place_glb("res://assets/models/pebbles.glb", Vector3(-1.5, _ground_y(-1.5, float(lz)), float(lz)))
		if pb != null:
			_configure_prop_culling(pb, false, sm_vis)
			_small_deco_props.append(pb)

	var tgen := _tgen if _tgen != null else TerrainGen.new({}, 20261223)
	var pine_variants := [
		"res://assets/models/tree_pine_v1.glb",
		"res://assets/models/tree_pine_v2.glb",
		"res://assets/models/tree_pine_v3.glb",
	]
	for i in range(42):
		var p := Vector3(randf_range(-100, 100), 0, randf_range(-110, 35))
		if CityZone.distance_to_edge(p) < 8.0 or tgen.surface_at(p.x, p.z) == TerrainGen.Surface.WATER: continue
		p.y = tgen.cached_height_at(p.x, p.z)
		var tp := _place_glb(pine_variants[i % pine_variants.size()], p)
		var dg := _place_glb("res://assets/models/deco_grass.glb", p + Vector3(1.5, 0, 1.0))
		if tp != null:
			tp.rotation_degrees.y = randf_range(0.0, 360.0)
			tp.scale = Vector3.ONE * randf_range(art_theme.pine_scale_min, art_theme.pine_scale_max)
			_configure_prop_culling(tp, graphics_preset != "low", lg_vis)
			_env_props.append(tp)
		if dg != null:
			_configure_prop_culling(dg, false, sm_vis)
			_env_props.append(dg)
			_small_deco_props.append(dg)
	for i in range(6):
		var p := Vector3(randf_range(-80, 80), 0, randf_range(-100, 20))
		if CityZone.distance_to_edge(p) < 8.0 or tgen.surface_at(p.x, p.z) == TerrainGen.Surface.WATER: continue
		p.y = tgen.cached_height_at(p.x, p.z)
		var df := _place_glb("res://assets/models/deco_flowers.glb", p)
		var db := _place_glb("res://assets/models/deco_bush.glb", p + Vector3(2, 0, 0))
		if df != null:
			_configure_prop_culling(df, false, sm_vis)
			_env_props.append(df)
			_small_deco_props.append(df)
		if db != null:
			_configure_prop_culling(db, false, sm_vis)
			_env_props.append(db)
			_small_deco_props.append(db)
	for i in range(4):
		var rp := Vector3(randf_range(-90, 90), 0, randf_range(-120, -25))
		if tgen.surface_at(rp.x, rp.z) != TerrainGen.Surface.WATER:
			var rb := _place_glb("res://assets/models/rock_big.glb", Vector3(rp.x, _ground_y(rp.x, rp.z), rp.z))
			if rb != null:
				_configure_prop_culling(rb, graphics_preset != "low", lg_vis)
				_env_props.append(rb)
		var lp := Vector3(randf_range(-70, 70), 0, randf_range(-80, 20))
		if tgen.surface_at(lp.x, lp.z) != TerrainGen.Surface.WATER and CityZone.distance_to_edge(lp) >= 6.0:
			var dl := _place_glb("res://assets/models/deco_log.glb", Vector3(lp.x, _ground_y(lp.x, lp.z), lp.z))
			if dl != null:
				_configure_prop_culling(dl, false, sm_vis)
				_env_props.append(dl)
				_small_deco_props.append(dl)

	# Border cliffs & distant mountains
	for bx in range(-180, 181, 20):
		var cs := _place_glb("res://assets/models/cliff_segment.glb", Vector3(bx, 0, -210))
		if cs != null: _configure_prop_culling(cs, false, cl_vis)
	var mp1 := _place_glb("res://assets/models/mountain_peak.glb", Vector3(-160, 0, -215))
	var mp2 := _place_glb("res://assets/models/mountain_peak.glb", Vector3(160, 0, -215))
	if mp1 != null: _configure_prop_culling(mp1, false, mt_vis)
	if mp2 != null: _configure_prop_culling(mp2, false, mt_vis)

	# Enemy camp & boss lair props + night bonfires
	var camps_cfg: Dictionary = _wcfg.get("camps", {})
	var c1_cfg: Array = camps_cfg.get("camp_1", {}).get("center", [-18, -96])
	var c2_cfg: Array = camps_cfg.get("camp_2", {}).get("center", [-85, -100])
	var c3_cfg: Array = camps_cfg.get("camp_3", {}).get("center", [85, -110])
	var c_idx := 1
	for c_arr in [c1_cfg, c2_cfg, c3_cfg]:
		var cp := Vector3(float(c_arr[0]), 0.0, float(c_arr[1]))
		var cy := _ground_y(cp.x, cp.z)
		var pt := _place_glb("res://assets/models/enemy_tent.glb", Vector3(cp.x + 4, _ground_y(cp.x + 4, cp.z - 3), cp.z - 3))
		var ps := _place_glb("res://assets/models/skull_pole.glb", Vector3(cp.x - 4, _ground_y(cp.x - 4, cp.z + 2), cp.z + 2))
		var pb2 := _place_glb("res://assets/models/bone_pile.glb", Vector3(cp.x + 2, _ground_y(cp.x + 2, cp.z + 3), cp.z + 3))
		var pf := _place_glb("res://assets/models/spike_fence.glb", Vector3(cp.x, cy, cp.z + 5))
		for cprop in [pt, ps, pb2, pf]:
			if cprop != null:
				cprop.set_meta("camp_prop", true)
				_configure_prop_culling(cprop, false, lg_vis)
		_night_fires.register_fire_source("enemy_camp_%d" % c_idx, Vector3(cp.x, cy + 0.4, cp.z + 1.5), cy, 7.2, 1.25, true)
		c_idx += 1
	_night_fires.register_fire_source("boss_lair_fire", Vector3(0.0, _ground_y(0, -166) + 0.5, -166.0), _ground_y(0, -166), 8.5, 1.4, true)
	for bl_p in [
		_place_glb("res://assets/models/crystal_red.glb", Vector3(-6, _ground_y(-6, -170), -170)),
		_place_glb("res://assets/models/crystal_red.glb", Vector3(6, _ground_y(6, -170), -170)),
		_place_glb("res://assets/models/tree_dead.glb", Vector3(-12, _ground_y(-12, -165), -165)),
		_place_glb("res://assets/models/tree_dead.glb", Vector3(12, _ground_y(12, -165), -165)),
	]:
		if bl_p != null:
			_configure_prop_culling(bl_p, false, lg_vis)
	_refresh_medieval_ground_and_scatter()
	apply_graphics_preset(graphics_preset)


func apply_graphics_preset(preset: String) -> void:
	graphics_preset = preset
	if hud != null:
		hud.set_graphics_preset(preset)
	var vp := get_viewport() if is_inside_tree() else null
	var sh_high := art_theme.shadow_max_dist_high if art_theme != null else 145.0
	var sh_med := art_theme.shadow_max_dist_medium if art_theme != null else 128.0
	var dec_high := art_theme.small_deco_vis_high if art_theme != null else 145.0
	var dec_med := art_theme.small_deco_vis_medium if art_theme != null else 128.0
	match preset:
		"high":
			if vp != null:
				vp.scaling_3d_scale = 1.0
			if _sun_light != null:
				_sun_light.shadow_enabled = true
				_sun_light.directional_shadow_max_distance = sh_high
			if _world_env != null and _world_env.environment != null:
				_world_env.environment.fog_enabled = true
			_set_small_deco_state(true, dec_high)
		"low":
			graphics_preset = "low"
			if vp != null:
				vp.scaling_3d_scale = 0.65
			if _sun_light != null:
				_sun_light.shadow_enabled = false
			if _world_env != null and _world_env.environment != null:
				_world_env.environment.fog_enabled = false
			_set_small_deco_state(false, 0.0)
		_:
			graphics_preset = "medium"
			if vp != null:
				vp.scaling_3d_scale = 0.80
			if _sun_light != null:
				_sun_light.shadow_enabled = true
				_sun_light.directional_shadow_max_distance = sh_med
			if _world_env != null and _world_env.environment != null:
				_world_env.environment.fog_enabled = true
			_set_small_deco_state(true, dec_med)
	var cast_sh := graphics_preset != "low"
	var sh_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for plot_mi in _wall_lv3_plot_meshes.values():
		if is_instance_valid(plot_mi):
			(plot_mi as MeshInstance3D).cast_shadow = sh_mode
	for bnode in _building_nodes.values():
		if is_instance_valid(bnode):
			var wmi := (bnode as Node3D).get_node_or_null("MergedWallMesh") as MeshInstance3D
			if wmi != null:
				wmi.cast_shadow = sh_mode
	if _prop_scatter != null:
		_prop_scatter.apply_graphics_preset(graphics_preset)
	if _night_fires != null:
		_night_fires.apply_graphics_preset(graphics_preset)


func _set_small_deco_state(vis: bool, vis_end: float) -> void:
	for dp in _small_deco_props:
		if not is_instance_valid(dp):
			continue
		dp.visible = vis
		if vis and vis_end > 0.0:
			_update_vis_range_recursive(dp, vis_end)


func _update_vis_range_recursive(node: Node, vis_end: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = vis_end
	for c in node.get_children():
		_update_vis_range_recursive(c, vis_end)


func _step_sky_and_clouds(delta: float) -> void:
	var spd := art_theme.day_night_speed_scale if art_theme != null else 1.0
	if art_theme == null or art_theme.day_night_enabled:
		_day_night.advance(delta * spd)
	if _atmo_ctrl != null:
		_atmo_ctrl.apply_cycle(_day_night.t, not _sky_initialized, graphics_preset != "low")
		_sky_initialized = true
	var nf := DayNight.night_factor(_day_night.t)
	if _tview != null:
		_tview.set_night_factor(nf)
	if _mat_lib != null:
		_mat_lib.set_night_factor(nf)
	if _night_fires != null:
		var fp := general.global_position if general != null else CAMP_CENTER
		_night_fires.step_fires(delta, nf, fp)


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
		if _save_dirty:
			flush_auto_save_now()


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
				stockpile._stored[id] = 0
				stockpile.add_stored(id, int(stk.get(id, 0)), true)
			expedition.boss_defeated = bool(st.get("boss_defeated", false))
			expedition.chests_opened.clear()
			for cid_v in st.get("chests_opened", []):
				expedition.chests_opened.append(str(cid_v))
			_update_chest_visuals()
			if expedition.boss_defeated:
				for camp in _camps:
					if camp.is_boss_camp:
						for e in camp.enemies:
							e.unit_state.hp = 0
							e.visible = false

			# Restore unit levels, equipment, and extra soldiers
			var u_map: Dictionary = st.get("units", {})
			var type_keys := [
				["infantry", CombatRules.UnitType.INFANTRY, 5],
				["archer", CombatRules.UnitType.ARCHER, 3],
				["cavalry", CombatRules.UnitType.CAVALRY, 0],
			]
			for tk in type_keys:
				var k_str: String = tk[0]
				var utype: int = int(tk[1])
				var def_cnt: int = int(tk[2])
				var uinfo: Dictionary = u_map.get(k_str, {})
				var saved_lvl := clampi(int(uinfo.get("level", 1)), 1, 3)
				var saved_wp := clampi(int(uinfo.get("weapon", 0)), 0, 3)
				var saved_ar := clampi(int(uinfo.get("armor", 0)), 0, 3)
				equipment.weapon_levels[utype] = saved_wp
				equipment.armor_levels[utype] = saved_ar
				army.set_type_level(utype, saved_lvl)
				army.apply_equipment(utype, saved_wp, saved_ar)
				var extra_cnt := maxi(0, int(uinfo.get("count", def_cnt)) - army.count(utype))
				if use_mass_battle:
					army.recruit_batch(utype, extra_cnt)
				else:
					for i in range(extra_cnt):
						_create_soldier(army.add_unit(utype))

			# Restore expanded territory plots & personal building inventory BEFORE restoring buildings!
			if st.has("territory_plots") and st["territory_plots"] is Array:
				territory_system.load_save_array(st["territory_plots"])
				_apply_all_owned_territory_flattening()
			if st.has("inventory") and st["inventory"] is Array:
				building_inventory.load_save_array(st["inventory"])
			if hud != null:
				hud.refresh_inventory_ui(building_inventory)

			# Restore buildings (batch wall neighbor refresh & Lv3 plot mesh merging once at end of restore!)
			_bulk_wall_batching = true
			var restored_wall_cells: Array[Vector2i] = []
			for b in st.get("buildings", []):
				var bt: String = b.get("type", "")
				if bt == "town_hall":
					var th_lvl := clampi(int(b.get("level", 1)), 1, 3)
					construction.buildings[1]["level"] = th_lvl
					var th_mhp := int(Construction.MAX_HP["town_hall"].get(th_lvl, 1500))
					construction.buildings[1]["max_hp"] = th_mhp
					construction.buildings[1]["hp"] = clampi(int(b.get("hp", th_mhp)), 1, th_mhp)
					construction.buildings[1]["paid"] = b.get("paid", {})
					if th_lvl > 1:
						if _building_nodes.has(1) and is_instance_valid(_building_nodes[1]):
							_building_nodes[1].queue_free()
						_spawn_building_visual(1, "town_hall", CAMP_CENTER, 0, th_lvl)
				elif bt != "":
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
						var blvl := int(b.get("level", 1))
						var bmhp := int(Construction.MAX_HP.get(bt, {}).get(blvl, 500))
						var bhp := clampi(int(b.get("hp", bmhp)), 0, bmhp)
						var bruined := bool(b.get("ruined", false)) or bhp <= 0
						var b_gate_scale := clampf(float(b.get("gate_scale", 1.0)), 1.0, Construction.GATE_MAX_SCALE)
						construction.grid.place(new_id, bt, cell, rot)
						construction.buildings[new_id] = {"id": new_id, "type": bt, "cell": cell, "rot": rot, "level": blvl, "hp": bhp, "max_hp": bmhp, "ruined": bruined, "build_left": 0.0, "paid": saved_paid, "gate_scale": b_gate_scale}
						if bruined:
							construction.set_ruined_passable(new_id, true)
						var wpos := _placement_world_pos(bt, cell, rot)
						if bt == "sawmill": _sawmill_pos = wpos
						elif bt == "stoneworks": _ore_storage_pos = wpos
						var is_w := bt.begins_with("wall_")
						_spawn_building_visual(new_id, bt, wpos, rot, blvl, is_w)
						if is_w:
							restored_wall_cells.append(cell)
						if bt == "watchtower": _watchtowers.append({"id": new_id, "pos": BaseGrid.cell_to_world(cell), "cooldown": 0.0, "level": blvl})
						elif bt == "guard_post":
							# Ensure city guard_post is registered in command_center if not already in command save
							var has_linked := false
							for spv in st.get("command", {}).get("posts", []):
								if int(spv.get("building_id", -1)) == new_id:
									has_linked = true
									break
							if not has_linked:
								command_center.register_post(wpos, rot, new_id)
			for rwc in restored_wall_cells:
				_refresh_wall_at_cell(rwc)
			_bulk_wall_batching = false
			_flush_dirty_wall_lv3_plots()
			_refresh_medieval_ground_and_scatter()
			_raid_bldgs_dirty = true
			_recalc_warehouse_count()

			# Restore workers with CAP-02 caps (4 / 5 / 4) & automatic zero-loss Mastery Multiplier conversion!
			var wk: Dictionary = st.get("workers", {})
			var saved_wm: Dictionary = st.get("worker_mastery", {}) if st.get("worker_mastery", {}) is Dictionary else {}
			var raw_wc := maxi(0, int(wk.get("woodcutter", 0)))
			var raw_mn := maxi(0, int(wk.get("miner", 0)))
			var raw_bd := maxi(0, int(wk.get("builder", 0)))
			worker_mastery_level["woodcutter"] = clampi(int(saved_wm.get("woodcutter_lvl", 1)), 1, MAX_MASTERY_LEVEL)
			worker_mastery_level["miner"] = clampi(int(saved_wm.get("miner_lvl", 1)), 1, MAX_MASTERY_LEVEL)
			worker_mastery_level["builder"] = clampi(int(saved_wm.get("builder_lvl", 1)), 1, MAX_MASTERY_LEVEL)
			var conv_wc := (float(raw_wc) / float(MAX_WOODCUTTERS)) if raw_wc > MAX_WOODCUTTERS else 1.0
			var conv_mn := (float(raw_mn) / float(MAX_MINERS)) if raw_mn > MAX_MINERS else 1.0
			var conv_bd := (float(raw_bd) / float(MAX_BUILDERS)) if raw_bd > MAX_BUILDERS else 1.0
			worker_mastery_mul["woodcutter"] = maxf(maxf(1.0, float(saved_wm.get("woodcutter_mul", 1.0))), conv_wc)
			worker_mastery_mul["miner"] = maxf(maxf(1.0, float(saved_wm.get("miner_mul", 1.0))), conv_mn)
			worker_mastery_mul["builder"] = maxf(maxf(1.0, float(saved_wm.get("builder_mul", 1.0))), conv_bd)
			_sync_worker_mastery_systems()

			for i in range(mini(raw_wc, MAX_WOODCUTTERS)):
				var wsp := _get_dropoff_pos("sawmill") + Vector3(randf_range(-1.5, 1.5), 0, 2.0)
				wsp.y = _ground_y(wsp.x, wsp.z)
				var wc := _place_glb("res://assets/models/woodcutter.glb", wsp)
				_woodcutters.append(_make_worker_dict(wc, "wood"))
			for i in range(mini(raw_mn, MAX_MINERS)):
				var msp := _get_dropoff_pos("stoneworks") + Vector3(randf_range(-1.5, 1.5), 0, 2.0)
				msp.y = _ground_y(msp.x, msp.z)
				var m := _place_glb("res://assets/models/miner.glb", msp)
				_miners.append(_make_worker_dict(m, "stone"))
			for i in range(mini(raw_bd, MAX_BUILDERS)):
				_spawn_builder_worker()

			# Restore auto_repair, command_center (posts, squads, lieutenants), and raid_director
			repair_system.auto_repair = bool(st.get("auto_repair", true))
			if hud != null:
				hud.set_auto_repair_ui(repair_system.auto_repair)
			if st.has("command") and st["command"] is Dictionary:
				command_center.load_save_dict(st["command"], army, _clamp_slot_to_valid_ground)
				for pid in command_center.posts.keys():
					var pinfo: Dictionary = command_center.posts[pid]
					if int(pinfo.get("building_id", -1)) < 0 and not _outpost_post_nodes.has(pid):
						var gv := _place_guard_post_visual(pinfo["pos"], int(pinfo.get("level", 1)))
						gv.rotation_degrees.y = float(pinfo.get("rot", 0))
						_outpost_post_nodes[pid] = gv
				_refresh_lieutenant_badges()
			if st.has("raid_director") and st["raid_director"] is Dictionary:
				raid_director.load_save_dict(st["raid_director"])
				# Khi mới vào game, luôn cho người chơi giai đoạn bình yên (nhạc PEACE) thay vì bật cảnh báo ngay
				if raid_director.state == RaidDirector.State.WARNING:
					raid_director.state = RaidDirector.State.COOLDOWN
					raid_director.cooldown_left = maxf(raid_director.cooldown_left, 240.0)
				elif raid_director.state == RaidDirector.State.COOLDOWN:
					raid_director.cooldown_left = maxf(raid_director.cooldown_left, 120.0)
			if st.has("garrison_commander") and st["garrison_commander"] is Dictionary:
				garrison_commander.load_save_dict(st["garrison_commander"])
			if _swamp_region != null and st.has("swamp") and st["swamp"] is Dictionary:
				_swamp_region.state.load_save_dict(st["swamp"])
			if _swamp_region != null:
				if st.has("swamp_story") and st["swamp_story"] is Dictionary:
					_swamp_region.story_state.load_save_dict(st["swamp_story"])
				else:
					_swamp_region.story_state.load_save_dict({
						"village_met": bool(st.get("village_met", false)),
						"fang_weapon_owned": bool(st.get("fang_weapon_owned", false)),
					})
				if _swamp_region.story_state.fang_weapon_owned:
					_swamp_region.equip_all_fang_weapons()
			_sync_commander_visuals()
			if bool(st.get("citadel_conquered", false)) and _enemy_citadel != null:
				_enemy_citadel.conquered = true
				_enemy_citadel.main_hall_hp = 0
				for cst in _enemy_citadel.structures:
					if str(cst.get("kind", "")) == "main_hall":
						cst["hp"] = 0
						cst["alive"] = false
						var cn: Node3D = cst.get("node")
						if cn != null and is_instance_valid(cn):
							cn.visible = false
				if battle_bridge != null:
					battle_bridge.clear_citadel_enemies()
			if use_mass_battle and battle_bridge != null:
				battle_bridge.commander_controlled = (garrison_commander != null and garrison_commander.is_active() and command_center != null and command_center.commander_delegated)
				battle_bridge.sync_player_army(army, command_center, general.global_position if general != null else Vector3.ZERO, CAMP_CENTER, true)
				_mass_battle_army_dirty = false
			if hud != null:
				hud.refresh_commander_shop_ui(garrison_commander)

			if hud != null:
				_sync_hud_resources()
				hud.on_army_changed(army, command_center)
		else:
			flush_auto_save_now()
		if not stockpile.changed.is_connected(request_auto_save):
			stockpile.changed.connect(request_auto_save)
		if not economy.gold_changed.is_connected(_on_gold_changed_auto_save):
			economy.gold_changed.connect(_on_gold_changed_auto_save)
	if hud != null:
		hud.set_hint("👤 Tài khoản: %s • Bấm [H] xem Luật chơi, [T] mở Bảng Chỉ huy" % _current_user)


func _on_gold_changed_auto_save(_banked: int, _pending: int) -> void:
	request_auto_save()


func request_auto_save() -> void:
	if _save_path == "" or expedition == null or territory_system == null or building_inventory == null:
		return
	_save_dirty = true


func step_auto_save(delta: float) -> void:
	if not _save_dirty:
		return
	_save_timer += delta
	if _save_timer >= _save_cooldown_sec:
		flush_auto_save_now()


func _auto_save(immediate: bool = false) -> void:
	if immediate:
		flush_auto_save_now()
	else:
		request_auto_save()


func flush_auto_save_now() -> bool:
	if _save_path == "" or expedition == null or territory_system == null or building_inventory == null:
		return false
	var st := SaveData.new_game()
	st["gold"] = economy.banked
	st["boss_defeated"] = expedition.boss_defeated
	st["citadel_conquered"] = (_enemy_citadel != null and _enemy_citadel.conquered)
	st["chests_opened"] = expedition.chests_opened
	st["units"] = {
		"infantry": {"count": army.count(CombatRules.UnitType.INFANTRY), "level": army.level_of(CombatRules.UnitType.INFANTRY), "weapon": army.weapon_of(CombatRules.UnitType.INFANTRY), "armor": army.armor_of(CombatRules.UnitType.INFANTRY)},
		"archer": {"count": army.count(CombatRules.UnitType.ARCHER), "level": army.level_of(CombatRules.UnitType.ARCHER), "weapon": army.weapon_of(CombatRules.UnitType.ARCHER), "armor": army.armor_of(CombatRules.UnitType.ARCHER)},
		"cavalry": {"count": army.count(CombatRules.UnitType.CAVALRY), "level": army.level_of(CombatRules.UnitType.CAVALRY), "weapon": army.weapon_of(CombatRules.UnitType.CAVALRY), "armor": army.armor_of(CombatRules.UnitType.CAVALRY)},
	}
	for id in Stockpile.IDS:
		st["stock"][id] = stockpile.stored(id)
	var blist: Array = []
	for id in construction.buildings.keys():
		var b: Dictionary = construction.buildings[id]
		blist.append({
			"id": id, "type": b["type"], "cell": [b["cell"].x, b["cell"].y],
			"rot": b["rot"], "level": b["level"], "hp": int(b.get("hp", 500)), "max_hp": int(b.get("max_hp", 500)),
			"ruined": b["ruined"], "build_left": b["build_left"], "paid": b.get("paid", {}), "gate_scale": float(b.get("gate_scale", 1.0)), "queue": 0, "progress": 0.0
		})
	st["buildings"] = blist
	st["workers"] = {"woodcutter": _woodcutters.size(), "miner": _miners.size(), "builder": _builders.size()}
	st["worker_mastery"] = {
		"woodcutter_mul": effective_worker_mul("woodcutter"),
		"miner_mul": effective_worker_mul("miner"),
		"builder_mul": effective_worker_mul("builder"),
		"woodcutter_lvl": int(worker_mastery_level.get("woodcutter", 1)),
		"miner_lvl": int(worker_mastery_level.get("miner", 1)),
		"builder_lvl": int(worker_mastery_level.get("builder", 1)),
	}
	st["auto_repair"] = repair_system.auto_repair
	st["command"] = command_center.to_save_dict()
	st["raid_director"] = raid_director.to_save_dict()
	st["garrison_commander"] = garrison_commander.to_save_dict()
	st["territory_plots"] = territory_system.to_save_array()
	st["inventory"] = building_inventory.to_save_array()
	if _swamp_region != null:
		st["swamp"] = _swamp_region.state.to_save_dict()
		st["swamp_story"] = _swamp_region.story_state.to_save_dict()
		st["village_met"] = _swamp_region.story_state.village_met
		st["fang_weapon_owned"] = _swamp_region.story_state.fang_weapon_owned
	var write_err := SaveData.write(st, _save_path)
	if write_err == OK:
		_save_dirty = false
		_save_timer = 0.0
		_save_flush_count += 1
		return true
	return false


# ==============================================================================
# M25–M30: Builders, Auto-Repair, Tactical Squads, Lieutenants & Raids
# ==============================================================================

func _on_buy_builder() -> void:
	var max_b := mini(MAX_BUILDERS, repair_system.max_builders_for_hall(construction.town_hall_level()))
	if _builders.size() >= MAX_BUILDERS:
		_try_upgrade_worker_mastery("builder", "Thợ xây", MAX_BUILDERS)
		return
	if _builders.size() >= max_b:
		if hud != null:
			hud.set_hint("Nhà chính Cấp %d tối đa %d Thợ xây (nâng Nhà chính để mở tới %d Thợ xây)!" % [construction.town_hall_level(), max_b, MAX_BUILDERS])
		return
	var cost := repair_system.builder_cost()
	if economy.spend(cost):
		_spawn_builder_worker()
		sfx.play("gold")
		if hud != null:
			hud.set_hint("👷 Đã thuê 1 Thợ xây (%d/%d)! Sẽ tự đi sửa công trình hư hại." % [_builders.size(), max_b])
		_auto_save()
	elif hud != null:
		hud.set_hint("Cần %d Vàng để thuê Thợ xây!" % cost)


func _spawn_builder_worker() -> void:
	var bi := _builders.size()
	var bpos_map: Dictionary = {}
	for bid in construction.buildings.keys():
		bpos_map[bid] = _building_world_pos(int(bid))
	var sp := repair_system.builder_idle_slot_pos(bi, construction.buildings, bpos_map, CAMP_CENTER)
	sp.y = _ground_y(sp.x, sp.z)
	var has_builder_glb := ResourceLoader.exists("res://assets/models/builder.glb")
	var model_path := "res://assets/models/builder.glb" if has_builder_glb else "res://assets/models/woodcutter.glb"
	var bn := _place_glb(model_path, sp)
	if bn != null:
		if not has_builder_glb:
			var hat := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.24
			sm.height = 0.24
			sm.is_hemisphere = true
			hat.mesh = sm
			hat.position = Vector3(0, 1.48, 0)
			var hmat := StandardMaterial3D.new()
			hmat.albedo_color = Color(1.0, 0.82, 0.12)
			hat.material_override = hmat
			bn.add_child(hat)
		CombatFX.play_anim(bn, "idle")
	_builders.append({
		"node": bn,
		"civ_uid": _alloc_civ_uid("builder"),
		"target_bid": - 1,
		"path": [],
		"path_i": 0,
		"carry": 0,
		"res": "",
		"huddle_offset": Vector3(randf_range(-2.2, 2.2), 0.0, randf_range(3.2, 5.2)),
	})


func _on_toggle_auto_repair() -> void:
	repair_system.auto_repair = not repair_system.auto_repair
	if hud != null:
		hud.set_auto_repair_ui(repair_system.auto_repair)
		hud.set_hint("🔧 Chế độ Tự động sửa chữa: %s" % ("BẬT" if repair_system.auto_repair else "TẮT"))
	_auto_save()


func _on_repair_all_requested() -> void:
	var cnt := repair_system.queue_all_damaged(construction.buildings)
	if hud != null:
		if cnt > 0:
			hud.set_hint("🔧 Đã đưa %d công trình hư hại vào hàng đợi sửa chữa!" % cnt)
		else:
			hud.set_hint("Toàn bộ công trình trong thành đang nguyên vẹn 100%%!")


func _building_world_pos(bid: int) -> Vector3:
	if bid == 1:
		return CAMP_CENTER
	if not construction.buildings.has(bid):
		return CAMP_CENTER
	var b: Dictionary = construction.buildings[bid]
	return _placement_world_pos(str(b["type"]), b["cell"], int(b["rot"]))


func _sync_building_damage_visual(bid: int) -> void:
	if not construction.buildings.has(bid):
		return
	var b: Dictionary = construction.buildings[bid]
	var ruined := bool(b.get("ruined", false))
	var hp := int(b.get("hp", 500))
	var mhp := maxi(1, int(b.get("max_hp", 500)))
	if _building_nodes.has(bid) and is_instance_valid(_building_nodes[bid]):
		var bn: Node3D = _building_nodes[bid]
		var was_vis := bn.visible
		bn.visible = not ruined
		if not ruined:
			CombatFX.update_overhead_hp(bn, hp, mhp)
		if was_vis != bn.visible:
			_raid_bldgs_dirty = true
			if bool(bn.get_meta("wall_lv3_batched", false)):
				_mark_wall_lv3_plot_dirty(TerritorySystem.cell_to_plot(bn.get_meta("wall_cell", b.get("cell", Vector2i.ZERO))), true)
	if _cached_raid_bldg_by_id.has(bid):
		var c_entry: Dictionary = _cached_raid_bldg_by_id[bid]
		c_entry["hp"] = hp
		c_entry["ruined"] = ruined
		if ruined:
			_raid_bldgs_dirty = true
	if _wall_colliders.has(bid) and is_instance_valid(_wall_colliders[bid]):
		var wc: CollisionShape3D = _wall_colliders[bid]
		wc.disabled = ruined

	if ruined:
		if not _rubble_nodes.has(bid) or not is_instance_valid(_rubble_nodes[bid]):
			var wpos := _building_world_pos(bid)
			var rub := _place_glb("res://assets/models/rubble.glb", wpos)
			if rub == null:
				rub = _place_glb("res://assets/models/construction_site.glb", wpos)
			if rub != null:
				_rubble_nodes[bid] = rub
		else:
			_rubble_nodes[bid].visible = true
	else:
		if _rubble_nodes.has(bid) and is_instance_valid(_rubble_nodes[bid]):
			_rubble_nodes[bid].visible = false


var _last_shortage_hint_ms: int = 0

func _on_repair_material_shortage(bid: int, res_id: String) -> void:
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_shortage_hint_ms < 8000:
		return
	_last_shortage_hint_ms = now_ms
	var btype := str(construction.buildings.get(bid, {}).get("type", ""))
	if hud != null:
		hud.set_hint("⚠️ Tạm dừng sửa %s: Kho hết %s!" % [GameCatalog.building_name(btype), GameCatalog.resource_name(res_id)])


func _on_building_repaired(bid: int) -> void:
	_raid_bldgs_dirty = true
	_recalc_warehouse_count()
	_sync_building_damage_visual(bid)
	sfx.play("hold")
	if hud != null and bid == 1:
		hud.set_hint("🏰 Đã sửa xong Nhà chính (100%% Máu)!")
	if _edit_mode and _selected_bid == bid:
		_refresh_selected_edit_bar()


func _step_builders(delta: float, enemy_dicts: Array) -> void:
	if _builders.is_empty():
		return
	var bpos_map: Dictionary = {}
	for bid in construction.buildings.keys():
		bpos_map[bid] = _building_world_pos(int(bid))
	var worker_positions: Array = []
	var cur_assignments: Array = []
	for bw in _builders:
		var n: Node3D = bw["node"]
		worker_positions.append(n.global_position if n != null else CAMP_CENTER)
		cur_assignments.append(int(bw.get("target_bid", -1)))

	var raid_act := raid_director.state == RaidDirector.State.ACTIVE
	var assign := repair_system.assign_builders(construction.buildings, bpos_map, worker_positions, enemy_dicts, raid_act, cur_assignments, stockpile)
	var on_site_builders: Dictionary = {}

	for bi in range(_builders.size()):
		var bw: Dictionary = _builders[bi]
		var n: Node3D = bw["node"]
		if n == null:
			continue
		var uid := int(bw.get("civ_uid", -1))
		if civilian_shelter.civilians.has(uid):
			var cst := int(civilian_shelter.civilians[uid]["state"])
			if cst == CivilianShelterSystem.CivState.DEAD:
				continue
			if cst == CivilianShelterSystem.CivState.WOUNDED:
				n.visible = true
				n.rotation.z = PI * 0.5
				continue
		n.rotation.z = 0.0
		var home_p := repair_system.builder_idle_slot_pos(bi, construction.buildings, bpos_map, CAMP_CENTER)
		var target_bid := int(assign.get(bi, -1))
		var has_safe_job := target_bid > 0 and construction.buildings.has(target_bid)
		var b_evac := civilian_shelter.set_builder_working_in_raid(uid, has_safe_job, n.global_position, home_p)
		if not bool(b_evac.get("working", true)):
			_step_single_civilian_evac(bw, delta)
			continue
		n.visible = true
		if target_bid != int(bw.get("target_bid", -1)):
			bw["target_bid"] = target_bid
			bw["path"] = []
			bw["path_i"] = 0
		if not has_safe_job:
			var hd := Vector2(home_p.x - n.global_position.x, home_p.z - n.global_position.z).length()
			if hd > 0.65:
				bw["state"] = "TO_REST"
				_follow_worker_waypoints(bw, home_p, 4.6, delta)
				CombatFX.play_anim(n, "walk")
			else:
				n.position.y = _ground_y(n.global_position.x, n.global_position.z)
				bw["state"] = "RESTING"
				n.visible = false
			continue
		bw["state"] = "WORK"
		n.visible = true

		var site_p: Vector3 = bpos_map[target_bid]
		var d_site := Vector2(site_p.x - n.global_position.x, site_p.z - n.global_position.z).length()
		if d_site <= 2.6:
			n.position.y = _ground_y(n.global_position.x, n.global_position.z)
			if d_site > 0.05 and n.is_inside_tree():
				var face_p := Vector3(site_p.x, n.global_position.y, site_p.z)
				if n.global_position.distance_squared_to(face_p) > 0.002:
					n.look_at(face_p, Vector3.UP)
			if not on_site_builders.has(target_bid):
				on_site_builders[target_bid] = []
			(on_site_builders[target_bid] as Array).append(n)
		else:
			_follow_worker_waypoints(bw, site_p, 4.8, delta)
			CombatFX.play_anim(n, "walk")

	for bid in on_site_builders.keys():
		var b_nodes: Array = on_site_builders[bid]
		var waiting_mat := false
		if construction.buildings.has(bid):
			var b: Dictionary = construction.buildings[bid]
			var rep_res := repair_system.step_building_repair(b, b_nodes.size(), delta, stockpile, construction)
			waiting_mat = bool(rep_res.get("waiting_material", false))
			_sync_building_damage_visual(int(bid))
			_sync_hud_resources()
		for n_item in b_nodes:
			var n: Node3D = n_item
			if waiting_mat:
				CombatFX.play_anim(n, "idle")
			else:
				var ap := CombatFX.get_anim_player(n)
				if ap != null and ap.has_animation("work"):
					CombatFX.play_anim(n, "work")
				else:
					CombatFX.play_anim(n, "chop")


func _refresh_lieutenant_badges() -> void:
	for s in _soldier_nodes:
		var is_lt := s.unit_state.id in command_center.lieutenants
		var existing := s.get_node_or_null("LtBanner") as Node3D
		if is_lt and existing == null:
			var badge := Node3D.new()
			badge.name = "LtBanner"
			if ResourceLoader.exists("res://assets/models/lieutenant_banner.glb"):
				_attach_glb(badge, "res://assets/models/lieutenant_banner.glb")
			else:
				var star := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.22
				sm.height = 0.44
				star.mesh = sm
				star.position = Vector3(0, 1.95, 0)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(1.0, 0.85, 0.15)
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				star.material_override = mat
				badge.add_child(star)
			s.add_child(badge)
		elif not is_lt and existing != null:
			existing.queue_free()


func _clamp_slot_to_valid_ground(pos: Vector3, facing_dir: Vector3 = Vector3(0, 0, -1)) -> Vector3:
	var p := Vector3(clampf(pos.x, -196.0, 676.0), 0.0, clampf(pos.z, -436.0, 272.0))
	var fdir := Vector3(facing_dir.x, 0.0, facing_dir.z)
	fdir = fdir.normalized() if fdir.length_squared() > 0.001 else Vector3(0, 0, -1)
	var is_valid := func(cand: Vector3) -> bool:
		if _tgen != null and _tgen.surface_at(cand.x, cand.z) == TerrainGen.Surface.WATER:
			return false
		var cell := BaseGrid.world_to_cell(cand)
		if construction.grid._cells.has(cell):
			return construction.grid.is_passable(cell)
		return true
	if is_valid.call(p):
		p.y = _ground_y(p.x, p.z) + 0.2
		return p
	for step_r in [1.5, 3.0, 4.5, 6.0]:
		var back: Vector3 = p - fdir * step_r
		back.x = clampf(back.x, -196.0, 676.0)
		back.z = clampf(back.z, -436.0, 272.0)
		if is_valid.call(back):
			back.y = _ground_y(back.x, back.z) + 0.2
			return back
		for ang_i in range(8):
			var a := float(ang_i) * (TAU / 8.0)
			var cand := Vector3(clampf(p.x + cos(a) * step_r, -196.0, 196.0), 0.0, clampf(p.z + sin(a) * step_r, -216.0, 152.0))
			if is_valid.call(cand):
				cand.y = _ground_y(cand.x, cand.z) + 0.2
				return cand
	p.y = _ground_y(p.x, p.z) + 0.2
	return p


func _on_create_squad_by_counts_requested(counts: Dictionary, squad_name: String) -> void:
	var res := command_center.create_squad_by_counts(counts, army, squad_name, Squad.Role.GARRISON)
	if bool(res.get("ok", false)):
		if use_mass_battle and battle_bridge != null:
			battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
		sfx.play("advance")
		_refresh_tactical_hud_now()
		_auto_save()
	if hud != null:
		hud.set_hint(str(res.get("reason", "")))


func _on_create_pure_squad_requested(unit_type: int) -> void:
	var res := command_center.create_pure_squad(unit_type, army, Squad.Role.GARRISON)
	if bool(res.get("ok", false)):
		if use_mass_battle and battle_bridge != null:
			battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
		sfx.play("advance")
		_refresh_tactical_hud_now()
		_auto_save(true)
	if hud != null:
		hud.set_hint(str(res.get("reason", "")))


func _on_set_all_squads_role_requested(new_role: int) -> void:
	var gen_dist := general.global_position.distance_to(CAMP_CENTER) if general != null else 0.0
	var moved := command_center.set_all_squads_role(new_role, gen_dist)
	if moved > 0:
		if use_mass_battle and battle_bridge != null:
			battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
		sfx.play("advance" if new_role == Squad.Role.EXPEDITION else "retreat")
		_refresh_tactical_hud_now()
		_auto_save(true)
		if hud != null:
			var label := "Viễn Chinh" if new_role == Squad.Role.EXPEDITION else "Đồn Trú"
			hud.set_hint("Đã chuyển %d Đội sang trạng thái %s!" % [moved, label])


func _on_squad_ghost_requested(cmd_sid: int) -> void:
	if _placing_formation_sid == cmd_sid:
		_cancel_place_formation_ghost()
		return
	_cancel_place_building()
	_set_territory_mode(false)
	_placing_formation_sid = cmd_sid
	if command_center.squads.has(cmd_sid):
		_placing_formation_cols = (command_center.squads[cmd_sid] as Squad).formation_cols
	else:
		_placing_formation_cols = 6
	if hud != null:
		hud.set_hint("Đang bày trận Đội #%d (%d cột) · Di chuột quanh Tướng · [R] Đổi hàng · Click trái đặt · Chuột phải/ESC hủy" % [cmd_sid, _placing_formation_cols])


func _on_reset_formations_requested() -> void:
	if battle_bridge != null:
		battle_bridge.reset_custom_formations(command_center)
	_cancel_place_formation_ghost()
	_auto_save(true)
	if hud != null:
		hud.set_hint("🔄 Đã khôi phục đội hình mặc định quanh Tướng!")


func _update_formation_ghost_preview() -> void:
	if _formation_ghost == null or battle_bridge == null or general == null:
		return
	var hit := _hovered_world_pos()
	var d := Vector2(hit.x - general.global_position.x, hit.z - general.global_position.z)
	var valid := d.length() <= 42.0 and (_tgen == null or _tgen.walkable_height_at(hit.x, hit.z) > -0.5)
	var other_anchors: Array = []
	var cnt := 30
	var vkind := UnitMeshBaker.VisualKind.SOLDIER_INFANTRY
	for info in battle_bridge.get_expedition_squad_infos():
		if int(info["cmd_sid"]) == _placing_formation_sid:
			cnt = int(info["alive_count"])
			var ut := int(info["unit_type"])
			vkind = UnitStore._resolve_visual_kind(0, ut)
		else:
			other_anchors.append(info["anchor"])
	_formation_ghost.show_ghost(cnt, vkind, _placing_formation_cols, hit, battle_bridge.brain.smoothed_formation_yaw, valid, _tgen, other_anchors)


func _confirm_place_formation_ghost() -> void:
	if battle_bridge == null or general == null or _placing_formation_sid <= 0:
		_cancel_place_formation_ghost()
		return
	var hit := _hovered_world_pos()
	battle_bridge.set_squad_formation_world(_placing_formation_sid, hit, _placing_formation_cols, general.global_position, command_center)
	sfx.play("advance")
	if hud != null:
		hud.set_hint("📍 Đã cố định vị trí Đội #%d quanh Tướng! Khi Tướng di chuyển, Đội sẽ giữ nguyên hàng ngũ này." % _placing_formation_sid)
	_cancel_place_formation_ghost()
	_auto_save(true)


func _cancel_place_formation_ghost() -> void:
	_placing_formation_sid = -1
	if _formation_ghost != null:
		_formation_ghost.hide_ghost()


func _on_edit_squad_counts_requested(squad_id: int, counts: Dictionary, squad_name: String) -> void:
	var res := command_center.edit_squad_counts(squad_id, counts, army, squad_name, _clamp_slot_to_valid_ground)
	if bool(res.get("ok", false)):
		if use_mass_battle and battle_bridge != null:
			battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
		_refresh_lieutenant_badges()
		sfx.play("hold")
		_refresh_tactical_hud_now()
		_auto_save()
	if hud != null:
		hud.on_army_changed(army, command_center)
		hud.set_hint(str(res.get("reason", "")))


func _on_auto_group_reserve_requested() -> void:
	var created := command_center.auto_group_reserve_into_squads(army)
	if created.is_empty():
		if hud != null:
			hud.set_hint("Không có Quân Dự Bị hoặc đã đạt tối đa số Đội!")
		return
	sfx.play("advance")
	if use_mass_battle and battle_bridge != null:
		battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
	if hud != null:
		hud.set_hint("⚡ Đã tự động lập %d Đội mới từ Quân Dự Bị! Mở Bản đồ Chiến lược [M] để dàn quân." % created.size())
	_refresh_tactical_hud_now()
	_auto_save()


func _on_set_squad_role_requested(squad_id: int, new_role: int) -> void:
	var gen_dist := general.global_position.distance_to(CAMP_CENTER) if general != null else 0.0
	var res := command_center.set_squad_role(squad_id, new_role, gen_dist)
	if bool(res.get("ok", false)):
		if use_mass_battle and battle_bridge != null:
			battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
		sfx.play("advance" if new_role == Squad.Role.EXPEDITION else "retreat")
		_refresh_tactical_hud_now()
		_auto_save(true)
	if hud != null and str(res.get("reason", "")) != "":
		hud.set_hint(str(res.get("reason", "")))


func _mark_mass_battle_army_dirty() -> void:
	if use_mass_battle and battle_bridge != null:
		_mass_battle_army_dirty = true


func _on_toggle_commander_delegation() -> void:
	if not garrison_commander.is_appointed():
		if hud != null:
			hud.set_hint("Bạn chưa chiêu mộ Đồn Trưởng! Hãy vào Cửa hàng [B] → Tab Quân lính để chiêu mộ.")
		return
	command_center.commander_delegated = not command_center.commander_delegated
	if command_center.commander_delegated:
		for sid_d in command_center.squads.keys():
			(command_center.squads[sid_d] as Squad).player_pinned = false
		garrison_commander.decision_cooldown_timer = 0.0
		_tactical_tick_timer = 0.25
	_mark_mass_battle_army_dirty()
	sfx.play("advance" if command_center.commander_delegated else "hold")
	if hud != null:
		if command_center.commander_delegated:
			hud.set_hint("🤝 Đã ỦY QUYỀN cho Đồn Trưởng tự động điều quân giữ thành đánh chặn tập kích!")
		else:
			hud.set_hint("👑 Đã thu hồi quyền về Chỉ huy: Bạn toàn quyền điều binh trên Bản đồ Chiến lược [M]!")
	_refresh_tactical_hud_now()
	_sync_strategic_map_now()
	_auto_save()


func _on_toggle_strategic_map() -> void:
	if strategic_map == null:
		return
	if strategic_map.visible:
		strategic_map.close_map()
	else:
		_on_open_strategic_map()


func _on_open_strategic_map() -> void:
	if strategic_map == null:
		return
	if hud != null:
		hud.close_shop()
		hud.close_feature_menu()
	if tactical_hud != null:
		tactical_hud.close_all_modals()
	strategic_map.bake_terrain_texture(_tgen, territory_system)
	strategic_map.open_map()
	_sync_strategic_map_now()


func _sync_strategic_map_now() -> void:
	if strategic_map == null or not strategic_map.visible:
		return
	var upos := {}
	for s in _soldier_nodes:
		if is_instance_valid(s) and not s.unit_state.is_down():
			upos[s.unit_state.id] = s.global_position
	var rpts: Array = []
	for re in _raiders:
		if is_instance_valid(re) and not re.unit_state.is_down():
			rpts.append(re.global_position)
	var apts: Array = []
	for aid in alert_system.alerts.keys():
		apts.append(alert_system.alerts[aid]["pos"])
	strategic_map.sync_world_state(
		command_center,
		army,
		garrison_commander,
		construction.buildings,
		_building_world_pos,
		_camps,
		general.global_position if general != null else Vector3.ZERO,
		upos,
		rpts,
		apts,
		_clamp_slot_to_valid_ground
	)
	if _swamp_region != null:
		strategic_map.sync_swamp_landmarks(
			_swamp_region.gather_map_targets(),
			_swamp_region.state.blacksmith_pos,
			_swamp_region.state.dam_broken,
			_swamp_region.state.carcass_used
		)


func _on_swamp_replay_requested() -> void:
	if general != null:
		general.unit_state.restore()
		general.global_position = SwampTerrain.WORLD_DOCK_POS + Vector3(0.0, _ground_y(SwampTerrain.WORLD_DOCK_POS.x, SwampTerrain.WORLD_DOCK_POS.z) + 0.3, 0.0)
		general.velocity = Vector3.ZERO
		if hud != null:
			hud.on_general_hp_changed(general.unit_state.hp, general.unit_state.max_hp)
	_revive_all_soldiers(true)
	for s in _soldier_nodes:
		if is_instance_valid(s):
			if SwampTerrain.is_world_in_swamp(s.global_position):
				s.global_position = SwampTerrain.WORLD_DOCK_POS + Vector3(randf_range(-2.5, 2.5), _ground_y(SwampTerrain.WORLD_DOCK_POS.x, SwampTerrain.WORLD_DOCK_POS.z) + 0.3, randf_range(-2.0, 2.0))
	if hud != null:
		hud.set_hint("🔄 Đã khôi phục lực lượng tại Bến thuyền — sẵn sàng đánh lại Đầm Lầy!")


func _on_deploy_reserve_post_requested(post_id: int) -> void:
	var batch := _take_reserve_batch_up_to_10()
	if batch.is_empty():
		return
	var sq := command_center.create_squad(batch, "", -1)
	if sq != null:
		_on_assign_squad_post_requested(sq.id, post_id)


func _take_reserve_batch_up_to_10() -> Array[int]:
	var batch: Array[int] = []
	for ut in [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.CAVALRY, CombatRules.UnitType.ARCHER]:
		for uid in command_center.reserve_unit_ids_by_type(ut, army):
			if batch.size() < 10:
				batch.append(uid)
	return batch


func _on_recall_all_garrison_requested() -> void:
	var n := command_center.recall_all_garrison_to_camp()
	sfx.play("retreat")
	if hud != null:
		hud.set_hint("🏰 Đã triệu hồi %d Đội Trực Thành rút về phòng thủ trong Thành (đã lưu vị trí cũ)!" % n)
	_refresh_tactical_hud_now()
	_sync_strategic_map_now()
	_auto_save()


func _on_detach_squad_to_requested(cmd_sid: int, target_pos: Vector3) -> void:
	if battle_bridge != null and battle_bridge.detach_squad_to(cmd_sid, target_pos):
		sfx.play("advance")
		if hud != null:
			hud.set_hint("🚩 Đội #%d đang tách cánh tiến tới (%.0f, %.0f)!" % [cmd_sid, target_pos.x, target_pos.z])


func _on_reattach_all_squads_requested() -> void:
	if battle_bridge != null:
		var cnt := battle_bridge.reattach_all_squads()
		sfx.play("hold")
		if hud != null:
			hud.set_hint("🔄 Đã thu %d Đội tách cánh trở về trận hình quanh Tướng!" % cnt)


func _on_citadel_structure_destroyed(_kind: String, _pos: Vector3, gold_reward: int) -> void:
	if economy != null and gold_reward > 0:
		economy.add_pending(gold_reward)
	sfx.play("gold")
	if hud != null and gold_reward > 0:
		hud.set_hint("💥 Phá hủy công trình Hắc Thành! (+%d Vàng chiến lợi phẩm)" % gold_reward)


func _on_citadel_main_hall_destroyed() -> void:
	if battle_bridge != null:
		battle_bridge.clear_citadel_enemies()
	if economy != null:
		economy.banked += 2500
		economy.gold_changed.emit(economy.banked, economy.pending)
	if stockpile != null:
		stockpile.add_stored("wood", 150, true)
		stockpile.add_stored("stone", 150, true)
		stockpile.add_stored("iron_ore", 150, true)
	sfx.play_tactical("fanfare_victory", 3.5)
	if hud != null:
		hud.show_citadel_victory_banner(2500)
	_auto_save(true)


func _on_restore_previous_deployments_requested() -> void:
	var n := command_center.restore_previous_deployments(army, _clamp_slot_to_valid_ground)
	if n > 0:
		sfx.play("advance")
		if hud != null:
			hud.set_hint("↩️ %d Đội đang hành quân quay trở lại đúng vị trí chốt / dàn hàng cũ!" % n)
	elif hud != null:
		hud.set_hint("Chưa có vị trí thế trận cũ nào được lưu!")
	_refresh_tactical_hud_now()
	_sync_strategic_map_now()
	_auto_save()


func _on_assign_squad_post_requested(squad_id: int, post_id: int) -> void:
	if command_center.assign_squad_to_post(squad_id, post_id):
		sfx.play("advance")
		if hud != null:
			hud.set_hint("🚩 Đội #%d đang di chuyển sang đóng quân tại Trạm #%d!" % [squad_id, post_id])
		_refresh_tactical_hud_now()
		_sync_strategic_map_now()
		_auto_save()


func _on_disband_squad_requested(squad_id: int) -> void:
	command_center.disband_squad(squad_id)
	if use_mass_battle and battle_bridge != null:
		battle_bridge.sync_player_army(army, command_center, general.global_position, CAMP_CENTER)
	for s_b in _soldier_nodes:
		var st_b := int(command_center.ensure_unit_task(s_b.unit_state.id).get("state", 0))
		if st_b != CommandCenter.AssignState.MESSENGER:
			_set_messenger_badge(s_b, false)
	sfx.play("retreat")
	if hud != null:
		hud.set_hint("Đã giải tán Đội #%d – Binh lính quay về Quân Dự Bị." % squad_id)
	_refresh_tactical_hud_now()
	_sync_strategic_map_now()
	_auto_save()


func _on_appoint_lieutenant_requested(squad_id: int) -> void:
	var candidate: UnitState = null
	# Prefer a member of the requested squad first, else any eligible soldier
	if squad_id > 0 and command_center.squads.has(squad_id):
		var sq: Squad = command_center.squads[squad_id]
		for u in army.get_units():
			if (u.id in sq.member_ids) and not u.is_down() and not (u.id in command_center.lieutenants) and u.level >= 2:
				candidate = u
				break
	if candidate == null:
		for u in army.get_units():
			if not u.is_down() and not (u.id in command_center.lieutenants) and u.level >= 2:
				candidate = u
				break
	if candidate == null and not army.get_units().is_empty():
		candidate = army.get_units()[0]

	var res := command_center.appoint_lieutenant(candidate, construction.town_hall_level(), economy, squad_id)
	if bool(res["ok"]):
		_refresh_lieutenant_badges()
		for s in _soldier_nodes:
			if candidate != null and s.unit_state.id == candidate.id:
				CombatFX.update_overhead_hp(s, s.unit_state.hp, s.unit_state.max_hp)
		sfx.play("advance")
		_sync_hud_resources()
		_auto_save()
	if hud != null:
		hud.set_hint(str(res["reason"]))


func _on_dispatch_support_requested(alert_id: int, count: int, reserve: int, include_lt: bool) -> void:
	if not alert_system.alerts.has(alert_id):
		return
	var a: Dictionary = alert_system.alerts[alert_id]
	var apos: Vector3 = a["pos"]
	var upos_map: Dictionary = {}
	for s in _soldier_nodes:
		upos_map[s.unit_state.id] = s.global_position
	var picked := command_center.pick_responders(count, reserve, apos, army.get_units(), upos_map, [], include_lt)
	var sent := command_center.dispatch_to_alert(alert_id, apos, picked, true)
	if sent > 0:
		sfx.play("advance")
		if hud != null:
			hud.set_hint("⚔️ Đã điều động %d binh sĩ gần nhất chạy ra chi viện %s!" % [sent, GameCatalog.direction_name(int(a["direction"]))])
	elif hud != null:
		hud.set_hint("Không có binh sĩ rảnh ngoài số quân giữ thành tối thiểu!")


func _quick_hotkey_dispatch(fraction: float) -> void:
	var pa := alert_system.primary_alert()
	if pa.is_empty():
		return
	var alive := 0
	for u in army.get_units():
		if not u.is_down():
			alive += 1
	var want := maxi(1, int(round(float(alive) * fraction)))
	_on_dispatch_support_requested(int(pa["id"]), want, 2, fraction >= 0.99)


func _on_lead_general_to_alert(apos: Vector3) -> void:
	if hud != null:
		hud.set_hint("🧭 Điểm báo động tại (%.0f, %.0f) – %s!" % [apos.x, apos.z, GameCatalog.direction_name(AlertSystem.direction_from_pos(apos))])


func _on_alert_created(alert: Dictionary) -> void:
	sfx.play("retreat")
	if garrison_commander != null and garrison_commander.state == GarrisonCommander.State.COMMANDING:
		garrison_commander.decision_cooldown_timer = 0.0
	var upos_map: Dictionary = {}
	var ustate_map: Dictionary = {}
	var total_alive := 0
	for s in _soldier_nodes:
		upos_map[s.unit_state.id] = s.global_position
		ustate_map[s.unit_state.id] = s.unit_state
		if not s.unit_state.is_down():
			total_alive += 1
	# Squads with a Lieutenant near the alert auto-intercept!
	var auto_sent := command_center.check_lieutenant_auto_intercept(alert, upos_map, ustate_map)
	if auto_sent > 0 and hud != null:
		hud.set_hint("⭐ Phó chỉ huy đã tự động dẫn %d quân ra nghênh chiến %s!" % [auto_sent, GameCatalog.direction_name(int(alert["direction"]))])
	if tactical_hud != null:
		tactical_hud.show_alert_prompt(alert, total_alive, (auto_sent == 0 and not garrison_commander.is_active()))


func _on_alert_resolved(alert_id: int) -> void:
	command_center.on_alert_resolved(alert_id)
	if tactical_hud != null:
		var nxt := alert_system.primary_alert()
		var alive := 0
		for u in army.get_units():
			if not u.is_down(): alive += 1
		tactical_hud.show_alert_prompt(nxt, alive, false)


func _home_defense_power() -> float:
	var p := Power.building_power(construction.buildings)
	for u in army.get_units():
		if u.is_down():
			continue
		if not command_center.is_free_follower(u.id):
			p += Power.unit_power(u.type, u.level, u.weapon_level, u.armor_level, u.id in command_center.lieutenants)
	return p


func _on_trigger_test_raid() -> void:
	var p := Power.total_player_power(army, construction.buildings, command_center.lieutenants)
	var hp := _home_defense_power()
	if raid_director.state == RaidDirector.State.ACTIVE:
		if hud != null: hud.set_hint("Đang có đợt tập kích diễn ra!")
		return
	raid_director.state = RaidDirector.State.IDLE
	raid_director.trigger_warning(p, 15.0, hp)


func _on_skip_raid_warning() -> void:
	if raid_director.state == RaidDirector.State.WARNING:
		var p := Power.total_player_power(army, construction.buildings, command_center.lieutenants)
		raid_director.start_active(p, _home_defense_power())


func _on_raid_warning(wave: int, cd: float, dirs: Array, is_major: bool) -> void:
	sfx.play_tactical("horn_monster_raid", 2.5)
	var dnames: Array[String] = []
	for d in dirs:
		dnames.append(GameCatalog.direction_name(int(d)))
	if hud != null:
		if is_major:
			hud.set_hint("🚨 CẢNH BÁO ĐẠI TẬP KÍCH ĐỢT #%d (QUÁI RẤT MẠNH) từ %s sau %.0fs! Chỉ huy hãy quay về ứng cứu!" % [wave, ", ".join(dnames), cd])
		else:
			hud.set_hint("⚠️ Quái tập kích nhỏ Đợt #%d từ %s sau %.0fs (Đồn Trưởng có thể tự lo liệu)." % [wave, ", ".join(dnames), cd])


func _on_raid_started(wave: int, _groups: Array, is_major: bool) -> void:
	civilian_shelter.reset_raid_death_counter()
	_raid_killed_count = 0
	_raid_bldg_damage_taken = 0
	_raid_start_alive = 0
	for u in army.get_units():
		if not u.is_down():
			_raid_start_alive += 1
	_raid_start_bldg_hp = 0
	for bid in construction.buildings.keys():
		_raid_start_bldg_hp += int(construction.buildings[bid].get("hp", 500))
	sfx.play_tactical("monster_charge_roar", 2.0)
	if hud != null:
		if is_major:
			hud.set_hint("🔥 ĐẠI TẬP KÍCH ĐỢT #%d ĐÃ BẮT ĐẦU! Địch rất đông — Hãy đưa quân Viễn Chinh về cứu thành!" % wave)
		else:
			hud.set_hint("⚔️ Đợt tập kích #%d đã bắt đầu! Đồn Trưởng đang điều quân nghênh chiến." % wave)


func _find_dry_raid_spawn(dir_idx: int) -> Vector3:
	# Spawn raiders at ~122m+ (well beyond the 90m Guard Post ring) inside terrain bounds [-172, 172] x [-185, 138]
	var base := Vector3.ZERO
	var d_min := float(raid_director.cfg.get("spawn_distance", 122.0))
	match dir_idx % 4:
		0: base = Vector3(0.0, 0.0, -clampf(maxf(d_min, territory_system.max_extent_in_direction(0) + 65.0), 118.0, 176.0))
		1: base = Vector3(clampf(maxf(d_min, territory_system.max_extent_in_direction(1) + 65.0), 118.0, 168.0), 0.0, 0.0)
		2: base = Vector3(0.0, 0.0, clampf(maxf(d_min, territory_system.max_extent_in_direction(2) + 65.0), 118.0, 136.0))
		3: base = Vector3(-clampf(maxf(d_min, territory_system.max_extent_in_direction(3) + 65.0), 118.0, 168.0), 0.0, 0.0)
	if _tgen == null:
		return base
	var dv := GameCatalog.direction_vector(dir_idx)
	for lateral in [0.0, 8.0, -8.0, 16.0, -16.0]:
		var perp := Vector3(-dv.z, 0.0, dv.x)
		var cand: Vector3 = base + perp * float(lateral)
		cand.x = clampf(cand.x, -168.0, 168.0)
		cand.z = clampf(cand.z, -180.0, 138.0)
		if _tgen.surface_at(cand.x, cand.z) != TerrainGen.Surface.WATER:
			cand.y = _ground_y(cand.x, cand.z) + 0.2
			return cand
	base.y = _ground_y(base.x, base.z) + 0.2
	return base


func _on_raid_group_due(group: Dictionary) -> void:
	var counts: Dictionary = group.get("counts", {})
	if use_mass_battle and battle_bridge != null:
		var melee_n := int(counts.get("MELEE", 0))
		var ranged_n := int(counts.get("RANGED", 0))
		var brute_n := int(counts.get("BRUTE", 0))
		var sp_mass := _find_dry_raid_spawn(int(group.get("direction", group.get("dir", 0))))
		if melee_n > 0 or ranged_n > 0:
			battle_bridge.spawn_mass_raid_wave(sp_mass, melee_n, ranged_n, CAMP_CENTER)
		for _b in range(mini(brute_n, 4)):
			_spawn_raider_enemy("BRUTE", sp_mass, int(group.get("id", 0)), float(group.get("elite_mul", 1.0)))
		return
	var req_kinds: Array[String] = []
	for kind in ["BRUTE", "MELEE", "RANGED"]:
		var cnt := int(counts.get(kind, 0))
		for _i in range(cnt):
			req_kinds.append(kind)
	if req_kinds.is_empty():
		return

	var avail := maxi(0, MAX_ACTIVE_RAIDERS - _living_raider_count())
	if avail <= 0:
		_pending_capped_groups.append(group.duplicate(true))
		_refresh_tactical_hud_now()
		return

	var dir_idx := int(group.get("direction", 0))
	var spawn_center := _find_dry_raid_spawn(dir_idx)
	var total_req := req_kinds.size()
	var spawn_cnt := mini(total_req, avail)
	var grp_idx := int(group.get("index", 0))
	for s_i in range(spawn_cnt):
		var i0 := int(floor(float(s_i * total_req) / float(spawn_cnt)))
		var i1 := maxi(i0 + 1, int(floor(float((s_i + 1) * total_req) / float(spawn_cnt))))
		var primary_kind: String = req_kinds[i0]
		var merged_pow := 0.0
		for k_i in range(i0, mini(i1, total_req)):
			merged_pow += Power.enemy_power(req_kinds[k_i])
		var base_pow := maxf(1.0, Power.enemy_power(primary_kind))
		var e_mul := maxf(1.0, merged_pow / base_pow)
		var offset := Vector3(cos(float(s_i) * 1.1) * 2.2, 0, sin(float(s_i) * 1.1) * 2.2)
		var sp_pos := spawn_center + offset
		sp_pos.x = clampf(sp_pos.x, -170.0, 170.0)
		sp_pos.z = clampf(sp_pos.z, -180.0, 138.0)
		_spawn_raider_enemy(primary_kind, sp_pos, grp_idx, e_mul)
	# Fog of War: Do NOT auto-report threat at spawn! Guard Post scouts or city perimeter detection will trigger Alert.
	_refresh_tactical_hud_now()


func _set_messenger_badge(s: Soldier, active: bool) -> void:
	if s == null or not is_instance_valid(s):
		return
	var lbl := s.get_node_or_null("ScoutBadge") as Label3D
	if active:
		if lbl == null:
			lbl = Label3D.new()
			lbl.name = "ScoutBadge"
			lbl.text = "📯 Báo tin!"
			lbl.font_size = 36
			lbl.modulate = Color(1.0, 0.85, 0.22)
			lbl.outline_size = 6
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.position = Vector3(0.0, 2.55, 0.0)
			s.add_child(lbl)
		lbl.visible = true
	elif lbl != null:
		lbl.visible = false


func step_scout_messengers(delta: float, enemy_dicts: Array, hall_pos: Vector3 = CAMP_CENTER) -> void:
	if command_center == null or alert_system == null:
		return
	var soldier_by_uid: Dictionary = {}
	for s in _soldier_nodes:
		if is_instance_valid(s):
			soldier_by_uid[s.unit_state.id] = s

	# If no living raiders remain anywhere, cancel any in-flight messengers immediately so no late phantom alert fires!
	if _living_raider_count() == 0:
		for pid_c in command_center.posts.keys():
			var pc: Dictionary = command_center.posts[pid_c]
			var muid_c := int(pc.get("messenger_uid", -1))
			if muid_c > 0:
				var ms_c: Soldier = soldier_by_uid.get(muid_c)
				if ms_c != null:
					_set_messenger_badge(ms_c, false)
				pc["messenger_uid"] = -1
				pc["pending_intel"] = {}
				pc["pending_retry_timer"] = 0.0
				var ct := command_center.ensure_unit_task(muid_c)
				if int(ct.get("state", 0)) == CommandCenter.AssignState.MESSENGER:
					ct["state"] = CommandCenter.AssignState.MOVING_TO_POST
		return

	# 1. Check active messengers running back to Town Hall
	for pid in command_center.posts.keys():
		var p: Dictionary = command_center.posts[pid]
		p["scout_cooldown"] = maxf(0.0, float(p.get("scout_cooldown", 0.0)) - delta)
		if float(p.get("pending_retry_timer", 0.0)) > 0.0:
			p["pending_retry_timer"] = maxf(0.0, float(p["pending_retry_timer"]) - delta)

		var muid := int(p.get("messenger_uid", -1))
		if muid > 0:
			var ms: Soldier = soldier_by_uid.get(muid)
			var m_cur_st := int(command_center.ensure_unit_task(muid).get("state", 0))
			var use_virtual_messenger := (ms == null and use_mass_battle and battle_bridge != null)
			if not use_virtual_messenger and (ms == null or ms.unit_state.is_down()):
				if ms != null:
					_set_messenger_badge(ms, false)
				p["messenger_uid"] = -1
				p["pending_retry_timer"] = 3.0
				p["scout_cooldown"] = 0.0
			elif m_cur_st != CommandCenter.AssignState.MESSENGER:
				_set_messenger_badge(ms, false)
				p["messenger_uid"] = -1
			else:
				var d_hall := 999.0
				if use_virtual_messenger:
					var rem_eta := maxf(0.0, float(p.get("messenger_eta", 0.0)) - delta)
					p["messenger_eta"] = rem_eta
					if rem_eta <= 0.0:
						d_hall = 0.0
				else:
					d_hall = Vector2(ms.global_position.x - hall_pos.x, ms.global_position.z - hall_pos.z).length()
				if d_hall <= 22.0:
					var intel: Dictionary = p.get("pending_intel", {})
					var ipos: Vector3 = intel.get("pos", p["pos"])
					var icnt := int(intel.get("count", 1))
					var ipow := float(intel.get("power", 10.0))
					# Refresh ipos to the current live centroid of raiders on that front (since raiders kept marching while messenger ran)
					var idir := AlertSystem.direction_from_pos(ipos)
					var live_sum := Vector3.ZERO
					var live_cnt := 0
					var live_pow := 0.0
					for ed_live in enemy_dicts:
						if int(ed_live.get("hp", 0)) <= 0 or not bool(ed_live.get("is_raider", false)):
							continue
						var ep_live: Vector3 = ed_live.get("position", Vector3.ZERO)
						if AlertSystem.direction_from_pos(ep_live) == idir or Vector2(ep_live.x - ipos.x, ep_live.z - ipos.z).length() <= 60.0:
							live_sum += ep_live
							live_cnt += 1
							live_pow += float(ed_live.get("power", 6.0))
					if live_cnt > 0:
						ipos = live_sum / float(live_cnt)
						icnt = live_cnt
						ipow = live_pow
					alert_system.report_threat(ipos, icnt, ipow, _ally_power_near(ipos), false)
					if garrison_commander != null and garrison_commander.is_active():
						# Scout messenger already ran physically to Town Hall with direct intel -> mobilize promptly!
						garrison_commander._battle_warm_timer = 35.0
						garrison_commander.decision_cooldown_timer = 0.0
						if garrison_commander.state == GarrisonCommander.State.ASSESSING:
							garrison_commander.reaction_timer = minf(garrison_commander.reaction_timer, 0.25)
						_tactical_tick_timer = 0.25
					sfx.play_tactical("horn_ally_command", 2.0)
					if hud != null:
						var dname := GameCatalog.direction_name(AlertSystem.direction_from_pos(ipos))
						hud.set_hint("📯 Lính truyền tin từ Trạm gác #%d cấp báo: Phát hiện %d quái hướng %s!" % [int(pid), icnt, dname])
					_set_messenger_badge(ms, false)
					p["messenger_uid"] = -1
					p["pending_intel"] = {}
					var mtask := command_center.ensure_unit_task(muid)
					mtask["state"] = CommandCenter.AssignState.GUARD if use_virtual_messenger else CommandCenter.AssignState.ENGAGE
					continue

		# 2. Check Guard Post detection radius (22m / 34m / 48m)
		if int(p.get("messenger_uid", -1)) > 0 or float(p.get("scout_cooldown", 0.0)) > 0.0 or float(p.get("pending_retry_timer", 0.0)) > 0.0:
			continue
		var det_r := command_center.post_detect_radius(int(pid))
		var ppos: Vector3 = p["pos"]
		var seen_cnt := 0
		var seen_pow := 0.0
		var sum_epos := Vector3.ZERO
		for ed in enemy_dicts:
			if int(ed.get("hp", 0)) <= 0 or not bool(ed.get("is_raider", false)):
				continue
			var ep: Vector3 = ed.get("position", Vector3.ZERO)
			if Vector2(ep.x - ppos.x, ep.z - ppos.z).length() <= det_r:
				seen_cnt += maxi(1, int(ed.get("count", 1)))
				seen_pow += float(ed.get("power", 6.0))
				sum_epos += ep * float(maxi(1, int(ed.get("count", 1))))
		var saved_intel: Dictionary = p.get("pending_intel", {})
		var has_relay_intel := not saved_intel.is_empty() and _living_raider_count() > 0
		if seen_cnt > 0 or has_relay_intel:
			var picked_uid := command_center.pick_messenger_unit_id(int(pid), army)
			if picked_uid > 0:
				var ptask := command_center.ensure_unit_task(picked_uid)
				ptask["state"] = CommandCenter.AssignState.MESSENGER
				p["messenger_uid"] = picked_uid
				p["messenger_eta"] = clampf(Vector2(ppos.x - hall_pos.x, ppos.z - hall_pos.z).length() / 7.5, 1.2, 8.0)
				p["scout_cooldown"] = 18.0
				if seen_cnt > 0:
					p["pending_intel"] = {
						"pos": sum_epos / float(seen_cnt),
						"count": seen_cnt,
						"power": seen_pow,
					}
				var ms2: Soldier = soldier_by_uid.get(picked_uid)
				_set_messenger_badge(ms2, true)
				for uid in command_center.squad_unit_ids_at_post(int(pid)):
					if uid != picked_uid:
						var ot := command_center.ensure_unit_task(uid)
						if int(ot["state"]) in [CommandCenter.AssignState.GUARD, CommandCenter.AssignState.MOVING_TO_POST]:
							ot["state"] = CommandCenter.AssignState.ENGAGE

	# 3. Unscouted direction fallback: raiders reaching <= 30m of city trigger alarm directly
	for ed in enemy_dicts:
		if int(ed.get("hp", 0)) <= 0 or not bool(ed.get("is_raider", false)):
			continue
		var ep: Vector3 = ed.get("position", Vector3.ZERO)
		var near_city := territory_system.is_world_owned(ep, 30.0) if territory_system != null else (CityZone.distance_to_edge(ep) <= 30.0)
		if not near_city:
			continue
		var already_covered := false
		for a in alert_system.alerts.values():
			var apos: Vector3 = a["pos"]
			if Vector2(apos.x - ep.x, apos.z - ep.z).length() <= 35.0:
				already_covered = true
				break
		if not already_covered:
			var edir := AlertSystem.direction_from_pos(ep)
			var grp_sum := Vector3.ZERO
			var grp_cnt := 0
			var grp_pow := 0.0
			for ed2 in enemy_dicts:
				if int(ed2.get("hp", 0)) <= 0 or not bool(ed2.get("is_raider", false)):
					continue
				var ep2: Vector3 = ed2.get("position", Vector3.ZERO)
				if AlertSystem.direction_from_pos(ep2) == edir or Vector2(ep2.x - ep.x, ep2.z - ep.z).length() <= 45.0:
					grp_sum += ep2
					grp_cnt += 1
					grp_pow += float(ed2.get("power", 10.0))
			var cpos := (grp_sum / float(grp_cnt)) if grp_cnt > 0 else ep
			alert_system.report_threat(cpos, maxi(1, grp_cnt), maxf(10.0, grp_pow), _ally_power_near(cpos), false)
			if garrison_commander != null and garrison_commander.is_active():
				garrison_commander._battle_warm_timer = 35.0
				garrison_commander.decision_cooldown_timer = 0.0


func _spawn_raider_enemy(kind: String, pos: Vector3, group_id: int, elite_mul: float = 1.0) -> Enemy:
	pos.y = _ground_y(pos.x, pos.z) + 0.25
	var e := Enemy.new()
	e.is_raider = true
	e.raid_group_id = group_id
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.75 if kind == "BRUTE" else 0.4
	cap.height = 2.0 if kind == "BRUTE" else 1.4
	col.shape = cap
	col.position = Vector3(0, cap.height * 0.5, 0)
	e.add_child(col)
	e.collision_layer = 8
	e.collision_mask = 1 | 16 # Blocked by intact player walls on layer 16!
	e.terrain_ref = _tgen
	e.grid_ref = construction.grid
	e.territory_ref = territory_system
	e.setup(_next_enemy_id, kind, pos)
	if elite_mul > 1.02:
		e.apply_elite_multiplier(elite_mul)
	e.state = Enemy.State.CHASE
	_next_enemy_id += 1

	var model_path := "res://assets/models/enemy_melee.glb"
	if kind == "RANGED":
		model_path = "res://assets/models/enemy_ranged.glb"
	elif kind == "BRUTE":
		model_path = "res://assets/models/enemy_brute.glb" if ResourceLoader.exists("res://assets/models/enemy_brute.glb") else "res://assets/models/enemy_melee.glb"
	var m := _attach_glb(e, model_path)
	if kind == "BRUTE" and m != null and not ResourceLoader.exists("res://assets/models/enemy_brute.glb"):
		m.scale = Vector3(1.55, 1.55, 1.55)
	e.attacked.connect(_on_enemy_attacked)
	e.building_attacked.connect(_on_raider_attacked_building)
	e.downed.connect(_on_raider_downed)
	add_child(e)
	_raiders.append(e)
	return e


func _living_raider_count() -> int:
	var cnt := 0
	for re in _raiders:
		if is_instance_valid(re) and not re.unit_state.is_down():
			cnt += 1
	if use_mass_battle and battle_bridge != null:
		cnt += battle_bridge.count_active_raiders()
	return cnt


func _refresh_tactical_hud_now() -> void:
	if tactical_hud == null:
		return
	tactical_hud.refresh_tactical_state(
		raid_director,
		_living_raider_count(),
		repair_system,
		_builders.size(),
		repair_system.max_builders_for_hall(construction.town_hall_level()),
		construction.buildings,
		command_center,
		army,
		construction.town_hall_level(),
		garrison_commander,
		stockpile,
		civilian_shelter
	)


func _on_raider_downed(_eid: int, gold: int, _is_boss: bool) -> void:
	_raid_killed_count += 1
	economy.add_pending(gold)
	_check_raid_completion_now()
	_refresh_tactical_hud_now()


func _check_raid_completion_now() -> void:
	if raid_director.state != RaidDirector.State.ACTIVE:
		return
	var th: Dictionary = construction.buildings.get(1, {})
	if bool(th.get("ruined", false)) or int(th.get("hp", 1500)) <= 0:
		_conclude_active_raid(false)
		return
	if not _pending_capped_groups.is_empty() and _living_raider_count() <= MAX_ACTIVE_RAIDERS - 2:
		var nxt_g: Dictionary = _pending_capped_groups.pop_front()
		_on_raid_group_due(nxt_g)
		return
	var all_spawned := _pending_capped_groups.is_empty()
	for g in raid_director.planned_groups:
		if not bool(g["spawned"]):
			all_spawned = false
			break
	if not all_spawned and _living_raider_count() == 0:
		for g in raid_director.planned_groups:
			if not bool(g["spawned"]):
				g["spawned"] = true
				raid_director.raid_group_due.emit(g)
				break
		return
	if all_spawned and _living_raider_count() == 0:
		_conclude_active_raid(true)
	elif raid_director.active_elapsed > 600.0:
		# Safety cap after 10 minutes siege -> remaining stuck stragglers retreat
		_conclude_active_raid(true)


func _on_raider_attacked_building(bid: int, amount: int) -> void:
	if not construction.buildings.has(bid):
		return
	_raid_bldg_damage_taken += amount
	var wpos := _building_world_pos(bid)
	var just_ruined := construction.take_damage(bid, amount)
	_sync_building_damage_visual(bid)
	CombatFX.spawn_damage_number(self, wpos + Vector3(0, 1.6, 0), amount, Color(1.0, 0.45, 0.15))
	CombatFX.spawn_hit_sparks(self, wpos + Vector3(0, 1.0, 0), Color(1.0, 0.5, 0.2))
	if just_ruined:
		_recalc_warehouse_count()
		sfx.play_3d("building_collapse", wpos, 180)
		var bname := GameCatalog.building_name(str(construction.buildings[bid].get("type", "")))
		if hud != null and bid != 1:
			hud.set_hint("🏚️ %s đã bị phá ĐỔ NÁT! Thợ xây sẽ tự sửa sau khi an toàn." % bname)
	else:
		sfx.play_3d("wall_hit", wpos, 110)
	var near_cnt := 0
	var near_pow := 0.0
	for re_h in _raiders:
		if is_instance_valid(re_h) and not re_h.unit_state.is_down() and re_h.global_position.distance_to(wpos) <= 38.0:
			near_cnt += 1
			near_pow += Power.enemy_power(re_h.kind_name) * re_h.elite_mul
	if use_mass_battle and battle_bridge != null:
		for cl_h in battle_bridge.get_active_raid_clusters():
			if (cl_h["position"] as Vector3).distance_to(wpos) <= 45.0:
				near_cnt += int(cl_h["count"])
				near_pow += float(cl_h["power"])
	alert_system.report_threat(wpos, maxi(2, near_cnt), maxf(18.0, near_pow), _ally_power_near(wpos), bid == 1)
	if garrison_commander != null and garrison_commander.is_active():
		garrison_commander._battle_warm_timer = 35.0
		garrison_commander.decision_cooldown_timer = 0.0
		if garrison_commander.state == GarrisonCommander.State.ASSESSING:
			garrison_commander.reaction_timer = minf(garrison_commander.reaction_timer, 0.35)
		_tactical_tick_timer = 0.25
	if _edit_mode and _selected_bid == bid:
		_refresh_selected_edit_bar()


func _ally_power_near(pos: Vector3) -> float:
	var p := 0.0
	if general != null and not general.unit_state.is_down() and general.global_position.distance_to(pos) <= 28.0:
		p += Power.GENERAL_POWER
	if use_mass_battle and battle_bridge != null:
		p += battle_bridge.ally_power_near(pos, 28.0)
	for s in _soldier_nodes:
		if not s.unit_state.is_down() and s.global_position.distance_to(pos) <= 28.0:
			p += Power.unit_power(s.unit_state.type, s.unit_state.level, s.unit_state.weapon_level, s.unit_state.armor_level, s.unit_state.is_lieutenant)
	for wt in _watchtowers:
		var bid := int(wt.get("id", -1))
		if bid > 0 and construction.buildings.has(bid) and not bool(construction.buildings[bid].get("ruined", false)):
			if Vector3(wt["pos"]).distance_to(pos) <= 22.0:
				p += float(Power.TOWER_POWER.get(int(wt.get("level", 1)), 12.0))
	return p


func _rebuild_cached_raid_target_bldgs() -> void:
	_cached_raid_target_bldgs.clear()
	_cached_raid_bldg_by_id.clear()
	for bid in construction.buildings.keys():
		var b: Dictionary = construction.buildings[bid]
		if bool(b.get("ruined", false)) or int(b.get("hp", 0)) <= 0:
			continue
		var bt := str(b["type"])
		var prio := 2.0
		var rad := 1.8
		if bt == "town_hall":
			prio = 4.0; rad = 3.2
		elif bt == "shelter":
			prio = 3.8; rad = 3.9
		elif bt == "watchtower" or bt == "guard_post" or bt == "builder_hut":
			prio = 5.0; rad = 2.0
		elif bt.begins_with("gate_") or bt.begins_with("wall_"):
			prio = 3.5; rad = 1.3
		var entry := {
			"id": int(bid),
			"pos": _building_world_pos(int(bid)),
			"radius": rad,
			"hp": int(b["hp"]),
			"ruined": false,
			"priority": prio,
		}
		_cached_raid_target_bldgs.append(entry)
		_cached_raid_bldg_by_id[int(bid)] = entry
	_raid_bldgs_dirty = false


func _step_raiders(delta: float, player_dicts: Array) -> void:
	if _raiders.is_empty() and raid_director.state != RaidDirector.State.ACTIVE:
		return

	if _raid_bldgs_dirty:
		_rebuild_cached_raid_target_bldgs()

	var exposed_civs := _gather_exposed_civilian_dicts()
	for i in range(_raiders.size() - 1, -1, -1):
		var re := _raiders[i]
		if not is_instance_valid(re) or re.unit_state.is_down():
			if is_instance_valid(re):
				re.queue_free()
			_raiders.remove_at(i)
			continue
		re.step_raid(delta, player_dicts, _cached_raid_target_bldgs, exposed_civs)

	_check_raid_completion_now()


func _conclude_active_raid(won: bool) -> void:
	for re in _raiders:
		if is_instance_valid(re):
			re.queue_free()
	_raiders.clear()
	_pending_capped_groups.clear()
	if use_mass_battle and battle_bridge != null:
		battle_bridge.clear_raid_enemies()
		battle_bridge.set_garrison_mobilized(false)
	# Clear all raid alerts & any in-flight scout messengers immediately so UI & minimap clear on the exact frame!
	var active_aids := alert_system.alerts.keys()
	for aid in active_aids:
		alert_system.alerts.erase(aid)
		alert_system.alert_resolved.emit(int(aid))
	for pid_r in command_center.posts.keys():
		var pr: Dictionary = command_center.posts[pid_r]
		var muid_r := int(pr.get("messenger_uid", -1))
		if muid_r > 0:
			var rt := command_center.ensure_unit_task(muid_r)
			if int(rt.get("state", 0)) == CommandCenter.AssignState.MESSENGER:
				rt["state"] = CommandCenter.AssignState.MOVING_TO_POST
		pr["messenger_uid"] = -1
		pr["pending_intel"] = {}
		pr["pending_retry_timer"] = 0.0
		pr["scout_cooldown"] = 0.0
	for s_b in _soldier_nodes:
		_set_messenger_badge(s_b, false)
	var end_alive := 0
	for u in army.get_units():
		if not u.is_down():
			end_alive += 1
	var alive_frac := float(end_alive) / float(maxi(1, _raid_start_alive))
	var dmg_frac := clampf(float(_raid_bldg_damage_taken) / float(maxi(1, _raid_start_bldg_hp)), 0.0, 1.0)
	var reward := raid_director.finish_raid(won, _raid_killed_count, alive_frac, dmg_frac, economy, stockpile, construction)
	civilian_shelter.set_manual_alarm(false)
	civilian_shelter.evaluate_alarm(false, 999.0, false, INF)
	economy.bank_pending()
	_revive_all_soldiers(false)
	garrison_commander.recover_after_battle()
	_sync_commander_visuals()
	if tactical_hud != null:
		tactical_hud.hide_sos_prompt()
		tactical_hud.show_alert_prompt({}, army.total(), false)
		var post_pts_end: Array = []
		for pid_m in command_center.posts.keys():
			post_pts_end.append(command_center.posts[pid_m]["pos"])
		var sq_pts_end: Array = []
		for s_m in _soldier_nodes:
			if is_instance_valid(s_m) and not s_m.unit_state.is_down():
				sq_pts_end.append(s_m.global_position)
		tactical_hud.update_minimap(general.global_position if general != null else Vector3.ZERO, post_pts_end, sq_pts_end, [], [])
	_sync_building_damage_visual(1)
	_sync_hud_resources()
	_refresh_tactical_hud_now()
	if won:
		sfx.set_bgm_state(SoundFX.BgmState.PEACE, false)
		sfx.play_tactical("fanfare_victory", 3.5)
		if hud != null:
			hud.set_hint("🏆 ĐÃ ĐẨY LÙI ĐỢT TẬP KÍCH! Thưởng +%d Vàng & +15 vật liệu (Quân phòng thủ đã hồi phục)!" % reward)
	else:
		sfx.set_bgm_state(SoundFX.BgmState.PEACE, false)
		sfx.play_tactical("horn_retreat", 2.5)
		if hud != null:
			hud.set_hint("💔 Nhà chính thất thủ! Mất 20%% kho, Nhà chính còn 25%% máu (Quân đội đã hồi phục).")
	_auto_save(true)


func _on_raid_ended(_won: bool, _reward: int) -> void:
	pass


func _step_tactical_systems(delta: float, unit_pos_map: Dictionary, _unit_state_map: Dictionary) -> void:
	var p_pow := Power.total_player_power(army, construction.buildings, command_center.lieutenants)
	raid_director.step(delta, p_pow, construction.town_hall_level(), _home_defense_power())

	if tactical_hud != null:
		tactical_hud.update_edge_indicator(get_viewport().get_camera_3d())

	if _sos_flare_timer > 0.0:
		_sos_flare_timer -= delta
		if _sos_flare_timer <= 0.0 and _sos_flare_node != null:
			_sos_flare_node.visible = false

	_tactical_tick_timer += delta
	if _tactical_tick_timer < 0.25:
		return
	var step_dt := _tactical_tick_timer
	_tactical_tick_timer = 0.0

	var active_raider_dicts: Array = []
	var raider_pts: Array = []
	var threats_in_city := false
	for re in _raiders:
		if is_instance_valid(re) and not re.unit_state.is_down():
			var rp := re.global_position
			if CityZone.contains(rp, 25.0):
				threats_in_city = true
			raider_pts.append(rp)
			active_raider_dicts.append({
				"id": re.unit_state.id,
				"position": rp,
				"hp": re.unit_state.hp,
				"power": Power.enemy_power(re.kind_name) * re.elite_mul,
			})
	if use_mass_battle and battle_bridge != null:
		for cl_r in battle_bridge.get_active_raid_clusters():
			var crp: Vector3 = cl_r["position"]
			if CityZone.contains(crp, 25.0):
				threats_in_city = true
			raider_pts.append(crp)
			active_raider_dicts.append(cl_r)

	alert_system.step(step_dt, active_raider_dicts, _ally_power_near)

	# Immediately resolve cleared raid fronts (0 living raiders left within 65m / 85m on that front)
	if raid_director.state == RaidDirector.State.ACTIVE and not alert_system.alerts.is_empty():
		var cleared_aids: Array[int] = []
		for aid_chk in alert_system.alerts.keys():
			var a_chk: Dictionary = alert_system.alerts[aid_chk]
			if (alert_system.now_sec - float(a_chk.get("last_seen_at", 0.0))) > 0.01:
				cleared_aids.append(int(aid_chk))
		if not cleared_aids.is_empty():
			# Capture responders that should seamlessly pivot if another raid front is still active
			var pivot_manual_uids: Array[int] = []
			var had_responders := false
			for uid_p in command_center.unit_tasks.keys():
				var ut_p: Dictionary = command_center.unit_tasks[uid_p]
				if int(ut_p.get("state", 0)) == CommandCenter.AssignState.RESPOND and (int(ut_p.get("alert_id", -1)) in cleared_aids):
					had_responders = true
					if bool(ut_p.get("manual_override", false)) or not garrison_commander.is_active():
						pivot_manual_uids.append(int(uid_p))
			for cid in cleared_aids:
				if alert_system.alerts.has(cid):
					alert_system.alerts[cid]["resolved"] = true
					alert_system.alerts.erase(cid)
					alert_system.alert_resolved.emit(cid)
			# If defenders just finished wiping out Front A while Front B raiders are already alive on the map,
			# ensure Front B has an active alert immediately so troops pivot continuously without returning to camp to stand idle!
			if alert_system.alerts.is_empty() and not active_raider_dicts.is_empty() and (had_responders or garrison_commander.is_active()):
				var first_rp: Vector3 = active_raider_dicts[0]["position"]
				var next_dir := AlertSystem.direction_from_pos(first_rp)
				var grp_sum := Vector3.ZERO
				var grp_cnt := 0
				var grp_pow := 0.0
				for rd_item in active_raider_dicts:
					var rp_i: Vector3 = rd_item["position"]
					if AlertSystem.direction_from_pos(rp_i) == next_dir:
						grp_sum += rp_i
						grp_cnt += 1
						grp_pow += float(rd_item.get("power", 6.0))
				if grp_cnt > 0:
					var next_pos := grp_sum / float(grp_cnt)
					alert_system.report_threat(next_pos, grp_cnt, grp_pow, _ally_power_near(next_pos), false)
			if not alert_system.alerts.is_empty():
				if garrison_commander.is_active():
					garrison_commander._battle_warm_timer = 35.0
					garrison_commander.decision_cooldown_timer = 0.0
				if not pivot_manual_uids.is_empty():
					var nxt_pa := alert_system.primary_alert()
					if not nxt_pa.is_empty():
						command_center.dispatch_to_alert(int(nxt_pa["id"]), nxt_pa["pos"], pivot_manual_uids, garrison_commander.is_active())

	# Keep RESPOND soldiers' alert_pos synced in real time with moving alert centroids (never yank back to stale empty alerts!)
	for uid_t in command_center.unit_tasks.keys():
		var ut: Dictionary = command_center.unit_tasks[uid_t]
		if int(ut.get("state", 0)) == CommandCenter.AssignState.RESPOND:
			var aid_t := int(ut.get("alert_id", -1))
			if alert_system.alerts.has(aid_t):
				var al_cur: Dictionary = alert_system.alerts[aid_t]
				if absf(float(al_cur.get("last_seen_at", 0.0)) - alert_system.now_sec) <= 0.02:
					ut["alert_pos"] = al_cur["pos"]
			elif not alert_system.alerts.is_empty():
				var pa_bind := alert_system.primary_alert()
				ut["alert_id"] = int(pa_bind["id"])
				ut["alert_pos"] = pa_bind["pos"]
			elif active_raider_dicts.is_empty():
				ut["alert_id"] = -1
				ut["state"] = int(ut.get("home_state", CommandCenter.AssignState.GARRISON))

	garrison_commander.step_recovery(step_dt, threats_in_city)
	var th_b: Dictionary = construction.buildings.get(1, {})
	var th_frac := float(th_b.get("hp", 1500)) / float(maxi(1, int(th_b.get("max_hp", 1500))))
	garrison_commander.step_ai(step_dt, alert_system.active_list(), command_center, army, unit_pos_map, _tower_power_near, th_frac, command_center.commander_delegated)
	_sync_strategic_map_now()

	if tactical_hud != null:
		var post_pts: Array = []
		for pid in command_center.posts.keys():
			post_pts.append(command_center.posts[pid]["pos"])
		var sq_pts: Array = []
		for uid in unit_pos_map.keys():
			sq_pts.append(unit_pos_map[uid])
		if use_mass_battle and battle_bridge != null:
			for mk in battle_bridge.get_map_squad_markers():
				var mpos: Vector3 = mk["pos"]
				if int(mk["faction"]) == 0:
					sq_pts.append(mpos)
				elif mpos.distance_to(CAMP_CENTER) < 210.0:
					raider_pts.append(mpos)
		var al_pts: Array = []
		for aid in alert_system.alerts.keys():
			al_pts.append(alert_system.alerts[aid]["pos"])

		var pa := alert_system.primary_alert()
		tactical_hud.show_alert_prompt(pa, sq_pts.size(), false)
		tactical_hud.update_minimap(general.global_position if general != null else Vector3.ZERO, post_pts, sq_pts, raider_pts, al_pts)
		tactical_hud.refresh_tactical_state(
			raid_director,
			raider_pts.size(),
			repair_system,
			_builders.size(),
			repair_system.max_builders_for_hall(construction.town_hall_level()),
			construction.buildings,
			command_center,
			army,
			construction.town_hall_level(),
			garrison_commander,
			stockpile,
			civilian_shelter
		)


func _tower_power_near(pos: Vector3) -> float:
	var p := 0.0
	for wt in _watchtowers:
		var bid := int(wt.get("id", -1))
		if bid > 0 and construction.buildings.has(bid) and not bool(construction.buildings[bid].get("ruined", false)):
			if Vector3(wt["pos"]).distance_to(pos) <= 24.0:
				p += float(Power.TOWER_POWER.get(int(wt.get("level", 1)), 12.0))
	return p


func _sync_commander_visuals() -> void:
	if not garrison_commander.is_appointed():
		if _commander_node != null: _commander_node.visible = false
		if _war_table_node != null: _war_table_node.visible = false
		return
	var table_pos := Vector3(3.2, _ground_y(3.2, 3.2), 3.2)
	var cmd_pos := Vector3(4.5, _ground_y(4.5, 4.2), 4.2)
	garrison_commander.home_pos = cmd_pos
	if _war_table_node == null:
		_war_table_node = _place_glb("res://assets/models/war_table.glb", table_pos)
	else:
		_war_table_node.visible = true
	if _commander_node == null:
		_commander_node = _place_glb("res://assets/models/garrison_commander.glb", cmd_pos)
	else:
		_commander_node.visible = true
	if _commander_node != null:
		CombatFX.update_overhead_hp(_commander_node, garrison_commander.hp, garrison_commander.max_hp)
		if garrison_commander.state == GarrisonCommander.State.DOWN:
			CombatFX.play_anim(_commander_node, "die")
		else:
			CombatFX.play_anim(_commander_node, "idle-loop")


func _step_commander(delta: float, enemy_dicts: Array) -> void:
	if not garrison_commander.is_active() or _commander_node == null:
		return
	var lc := garrison_commander.level_cfg()
	var rng_r := float(lc.get("attack_range", 2.0))
	var self_r := float(garrison_commander.cfg.get("self_defense_radius", 8.0))
	var best_e: Dictionary = {}
	var best_d := self_r
	for ed in enemy_dicts:
		if int(ed.get("hp", 0)) <= 0:
			continue
		var d := _commander_node.global_position.distance_to(ed.get("position", Vector3.ZERO))
		if d <= best_d:
			best_d = d
			best_e = ed
	if best_e.is_empty():
		if _commander_node.global_position.distance_to(garrison_commander.home_pos) > 0.4:
			var back_d := (garrison_commander.home_pos - _commander_node.global_position).normalized()
			_commander_node.global_position += back_d * 4.0 * delta
			CombatFX.play_anim(_commander_node, "walk-loop")
		else:
			CombatFX.play_anim(_commander_node, "idle-loop")
		return

	var epos: Vector3 = best_e["position"]
	var flat_look := Vector3(epos.x, _commander_node.global_position.y, epos.z)
	if _commander_node.global_position.distance_squared_to(flat_look) > 0.001:
		_commander_node.look_at(flat_look, Vector3.UP)
	if best_d <= rng_r + float(best_e.get("radius", 0.4)):
		if garrison_commander.attack_cooldown <= 0.0:
			garrison_commander.attack_cooldown = float(lc.get("cooldown", 1.1))
			CombatFX.play_anim(_commander_node, "attack", true)
			var dmg := int(lc.get("damage", 16))
			var e_node := _find_enemy_by_id(int(best_e["id"]))
			if e_node != null:
				e_node.take_damage(dmg)
				_play_hit_fx(e_node, _commander_node.global_position)
				CombatFX.spawn_damage_number(self, e_node.global_position, dmg, Color(0.4, 0.85, 1.0))
				CombatFX.update_overhead_hp(e_node, e_node.unit_state.hp, e_node.unit_state.max_hp)
				if e_node.unit_state.is_down():
					e_node.visible = false
	else:
		var chase_d := Vector3(epos.x - _commander_node.global_position.x, 0.0, epos.z - _commander_node.global_position.z).normalized()
		_commander_node.global_position += chase_d * 4.2 * delta
		_commander_node.position.y = _ground_y(_commander_node.global_position.x, _commander_node.global_position.z)
		CombatFX.play_anim(_commander_node, "walk-loop")


func _on_appoint_or_upgrade_commander() -> void:
	var built_types: Array = []
	for bid in construction.buildings.keys():
		var b: Dictionary = construction.buildings[bid]
		if not bool(b.get("ruined", false)) and float(b.get("build_left", 0.0)) <= 0.0:
			built_types.append(str(b.get("type", "")))
	var res := garrison_commander.appoint_or_upgrade(construction.town_hall_level(), built_types, economy, stockpile)
	if bool(res["ok"]):
		_sync_commander_visuals()
		if _commander_node != null:
			CombatFX.play_anim(_commander_node, "command", true)
		sfx.play("advance")
		_sync_hud_resources()
		if hud != null:
			hud.refresh_commander_shop_ui(garrison_commander)
		_auto_save()
	if hud != null:
		hud.set_hint(str(res["reason"]))


func _on_set_expedition_count(unit_type: int, target_count: int) -> void:
	var cur := command_center.expedition_count_by_type(unit_type, army)
	if target_count > cur and general != null and general.global_position.distance_to(CAMP_CENTER) > 38.0:
		if hud != null:
			hud.set_hint("Hãy quay lại gần thành trì (≤ 38m) để nhận thêm quân Viễn Chinh!")
		return
	var final_c := command_center.set_expedition_count(unit_type, target_count, army)
	sfx.play("hold")
	if hud != null:
		hud.set_hint("🧭 Đội Viễn Chinh %s: %d lính (còn lại ở Đồn trú giữ thành)." % [_unit_type_label(unit_type), final_c])
	_auto_save()


func _on_recall_expedition() -> void:
	for ut in [CombatRules.UnitType.INFANTRY, CombatRules.UnitType.ARCHER, CombatRules.UnitType.CAVALRY]:
		command_center.set_expedition_count(ut, 0, army)
	sfx.play("retreat")
	if hud != null:
		hud.set_hint("🏰 Đã gửi toàn bộ Đội Viễn Chinh quay về Đồn trú giữ thành!")
	_auto_save()


func _on_commander_dispatched(_alert_id: int, _unit_ids: Array, reason: String) -> void:
	if _commander_node != null:
		CombatFX.play_anim(_commander_node, "command", true)
	sfx.play_tactical("horn_ally_command", 1.8)
	if hud != null:
		hud.set_hint("🎺 " + reason)


func _on_commander_sos_requested(alert: Dictionary, enemy_pow: float, garrison_pow: float) -> void:
	if _commander_node != null:
		CombatFX.play_anim(_commander_node, "command", true)
	var flare_pos := Vector3(4.5, _ground_y(4.5, 4.2), 4.2)
	if _sos_flare_node == null:
		_sos_flare_node = _place_glb("res://assets/models/sos_flare.glb", flare_pos)
	else:
		_sos_flare_node.visible = true
	_sos_flare_timer = 18.0
	sfx.play_tactical("sos_flare_whistle", 2.2)
	if tactical_hud != null and general != null:
		var th_b: Dictionary = construction.buildings.get(1, {})
		tactical_hud.show_sos_prompt(
			alert,
			garrison_commander.level,
			enemy_pow,
			garrison_pow,
			general.global_position.distance_to(CAMP_CENTER),
			int(th_b.get("hp", 1500)),
			int(th_b.get("max_hp", 1500))
		)


func _on_commander_downed() -> void:
	_sync_commander_visuals()
	sfx.play("retreat")
	if hud != null:
		hud.set_hint("🚨 ĐỒN TRƯỞNG ĐÃ NGÃ GỤC! Tự động phòng thủ tạm ngưng — Hãy tự điều quân [Tab] hoặc quay về cứu thành!")


func _on_commander_recovered() -> void:
	_sync_commander_visuals()
	if hud != null:
		hud.set_hint("🛡️ Đồn Trưởng đã hồi phục sức khỏe và tiếp tục túc trực tại Bàn Sa Bàn!")


func _on_sos_retreat_to_camp() -> void:
	army_controller.set_command(CombatRules.Command.RETREAT)
	sfx.play("retreat")
	if hud != null:
		hud.set_hint("🏇 Đội Viễn Chinh đã chuyển lệnh RÚT LUI — Hãy chạy thẳng về Thành trì giải vây!")


func _attach_glb(parent: Node3D, path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			var inst := scene.instantiate() as Node3D
			_ensure_art_systems()
			_mat_lib.reskin_node_tree(inst, path)
			parent.add_child(inst)
			return inst
	return null


func _ensure_arrow_pool() -> void:
	if not _arrow_pool.is_empty():
		return
	var holder := get_node_or_null("ArrowPool") as Node3D
	if holder == null:
		holder = Node3D.new()
		holder.name = "ArrowPool"
		add_child(holder)
	for i in range(ARROW_POOL_SIZE):
		var a := _attach_glb(holder, "res://assets/models/arrow.glb")
		if a == null:
			a = Node3D.new()
			holder.add_child(a)
		a.visible = false
		_arrow_pool.append(a)
		_arrow_tweens.append(null)
	if _night_fires != null:
		_night_fires.attach_arrow_fire_tips(_arrow_pool)


func _spawn_arrow(from_pos: Vector3, to_pos: Vector3) -> void:
	_ensure_arrow_pool()
	if _arrow_pool.is_empty():
		return
	var idx := _arrow_pool_idx
	_arrow_pool_idx = (_arrow_pool_idx + 1) % _arrow_pool.size()
	var arrow := _arrow_pool[idx]
	if not is_instance_valid(arrow):
		return
	var prev_tw = _arrow_tweens[idx]
	if prev_tw is Tween and (prev_tw as Tween).is_valid():
		(prev_tw as Tween).kill()
	arrow.position = from_pos + Vector3(0, 1.0, 0)
	arrow.visible = true
	var dest := to_pos + Vector3(0, 1.0, 0)
	var adir := dest - arrow.position
	if arrow.is_inside_tree() and adir.length_squared() > 0.001 and absf(adir.normalized().y) < 0.99:
		arrow.look_at(dest, Vector3.UP)
	var tw := create_tween()
	tw.tween_property(arrow, "position", dest, 0.18)
	tw.tween_callback(func():
		if is_instance_valid(arrow):
			arrow.visible = false
	)
	_arrow_tweens[idx] = tw


func _play_hit_fx(node: Node3D, from_pos: Vector3 = Vector3.ZERO) -> void:
	if node == null or not node.is_inside_tree():
		return
	var fx_target: Node3D = node
	if node == general:
		var m := node.get_node_or_null("Model") as Node3D
		if m != null:
			fx_target = m
	elif node is CharacterBody3D:
		var push := Vector3(node.global_position.x - from_pos.x, 0.0, node.global_position.z - from_pos.z)
		if push.length_squared() > 0.001:
			var cur_y := _ground_y(node.global_position.x, node.global_position.z)
			var cand_p := node.global_position + push.normalized() * 0.35
			cand_p.x = clampf(cand_p.x, -185.0, 185.0)
			cand_p.z = clampf(cand_p.z, -205.0, 66.0)
			var next_y := _ground_y(cand_p.x, cand_p.z)
			var on_water := _tgen != null and _tgen.surface_at(cand_p.x, cand_p.z) == TerrainGen.Surface.WATER
			if not on_water and absf(next_y - cur_y) <= 0.6:
				node.global_position = Vector3(cand_p.x, maxf(node.global_position.y, next_y + 0.15), cand_p.z)
	var tw := create_tween()
	tw.tween_property(fx_target, "scale", Vector3(1.25, 0.8, 1.25), 0.06)
	tw.tween_property(fx_target, "scale", Vector3.ONE, 0.08)


func _play_swing_fx(node: Node3D) -> void:
	if node == null or not node.is_inside_tree():
		return
	CombatFX.spawn_melee_slash(self, node)
	var arm_r := node.find_child("arm_r", true, false) as Node3D
	if arm_r != null:
		var tw := create_tween()
		tw.tween_property(arm_r, "rotation_degrees:x", -115.0, 0.08)
		tw.tween_property(arm_r, "rotation_degrees:x", 25.0, 0.09)
		tw.tween_property(arm_r, "rotation_degrees:x", 0.0, 0.12)


func _place_glb(path: String, pos: Vector3) -> Node3D:
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			var inst := scene.instantiate() as Node3D
			_ensure_art_systems()
			_mat_lib.reskin_node_tree(inst, path)
			inst.position = pos
			add_child(inst)
			return inst
	return null


# ==============================================================================
# M34: Builder Hut & Civilian Shelter Evacuation System
# ==============================================================================

func _on_toggle_shelter_alarm() -> void:
	var manual_on := civilian_shelter.toggle_manual_alarm()
	var nearest_e := _nearest_enemy_dist_to_city(_gather_enemy_dicts())
	civilian_shelter.evaluate_alarm(
		raid_director.state == RaidDirector.State.WARNING,
		raid_director.countdown,
		raid_director.state == RaidDirector.State.ACTIVE,
		nearest_e
	)
	if hud != null:
		hud.set_shelter_alarm_ui(civilian_shelter.evacuation_active, manual_on)
		if manual_on:
			sfx.play_tactical("bell_shelter_alarm", 2.0)
			hud.set_hint("🔔 Đã rung Chuông Trú Ẩn [V]! Toàn bộ Tiều phu, Thợ mỏ, Thợ xưởng đang chạy vào Hầm Trú Ẩn!")
		elif civilian_shelter.evacuation_active:
			hud.set_hint("🔔 Đã tắt khóa tay, nhưng đang có quái tập kích nên dân vẫn ở trong Hầm cho tới khi sạch quái!")
		else:
			sfx.play("hold")
			hud.set_hint("📯 Đã tắt Chuông Trú Ẩn — Toàn bộ thợ quay trở lại làm việc!")
	_refresh_tactical_hud_now()


func _nearest_enemy_dist_to_city(enemy_dicts: Array) -> float:
	var best := INF
	for ed in enemy_dicts:
		if int(ed.get("hp", 0)) <= 0:
			continue
		# Only count actual attacking raiders (wild camp monsters at z=-55 across the river stay in their camps!)
		if bool(ed.get("is_raider", false)):
			var ep: Vector3 = ed.get("position", Vector3.ZERO)
			best = minf(best, ep.distance_to(CAMP_CENTER))
	return best


func _step_civilian_shelters(delta: float, enemy_dicts: Array) -> void:
	var bpos_map: Dictionary = {}
	for bid in construction.buildings.keys():
		bpos_map[bid] = _building_world_pos(int(bid))
	civilian_shelter.sync_shelters(construction.buildings, bpos_map)
	var nearest_e := _nearest_enemy_dist_to_city(enemy_dicts)
	civilian_shelter.evaluate_alarm(
		raid_director.state == RaidDirector.State.WARNING,
		raid_director.countdown,
		raid_director.state == RaidDirector.State.ACTIVE,
		nearest_e
	)
	civilian_shelter.step_wounded(delta, raid_director.state == RaidDirector.State.ACTIVE)
	_update_shelter_overhead_labels()


func _step_single_civilian_evac(w_dict: Dictionary, delta: float) -> bool:
	var n: Node3D = w_dict.get("node")
	if n == null or not is_instance_valid(n):
		return true
	var uid := int(w_dict.get("civ_uid", -1))
	if uid <= 0 or not civilian_shelter.civilians.has(uid):
		return false
	var civ: Dictionary = civilian_shelter.civilians[uid]
	var st := int(civ["state"])
	if st == CivilianShelterSystem.CivState.DEAD:
		return true
	if st == CivilianShelterSystem.CivState.WOUNDED:
		n.visible = true
		n.rotation.z = PI * 0.5
		n.position.y = _ground_y(n.global_position.x, n.global_position.z)
		return true
	n.rotation.z = 0.0

	if not civilian_shelter.evacuation_active:
		if not n.visible and str(w_dict.get("state", "")) != "RESTING":
			n.visible = true
		return false

	if st == CivilianShelterSystem.CivState.SHELTERED:
		n.visible = false
		return true
	if str(w_dict.get("state", "")) == "RESTING":
		w_dict["state"] = "TO_NODE"
		n.visible = true

	var huddle: Vector3 = CAMP_CENTER + Vector3(w_dict.get("huddle_offset", Vector3(0, 0, 4.5)))
	var dest_info := civilian_shelter.assign_shelter_target(uid, n.global_position, huddle)
	var dest_pos: Vector3 = dest_info["target_pos"]
	var d_xz := Vector2(dest_pos.x - n.global_position.x, dest_pos.z - n.global_position.z).length()
	var sprint_spd := 4.5 * civilian_shelter.sprint_multiplier()

	if bool(dest_info["has_shelter"]):
		if d_xz <= civilian_shelter.door_enter_radius():
			var carry_amt := int(w_dict.get("carry", 0))
			var carry_res := str(w_dict.get("res", ""))
			if carry_amt > 0 and carry_res != "":
				stockpile.add_stored(carry_res, carry_amt)
				w_dict["carry"] = 0
				_sync_hud_resources()
			if civilian_shelter.notify_arrived_at_shelter(uid):
				n.visible = false
				w_dict["path"] = []
				w_dict["path_i"] = 0
				return true
		n.visible = true
		_follow_worker_waypoints(w_dict, dest_pos, sprint_spd, delta)
		CombatFX.play_anim(n, "carry_walk" if int(w_dict.get("carry", 0)) > 0 else "walk")
		return true

	# EXPOSED (no shelter or all shelters full -> huddle near Town Hall)
	n.visible = true
	if d_xz > 1.0:
		_follow_worker_waypoints(w_dict, dest_pos, sprint_spd, delta)
		CombatFX.play_anim(n, "walk")
	else:
		n.position.y = _ground_y(n.global_position.x, n.global_position.z)
		CombatFX.play_anim(n, "idle")
	return true


func _gather_exposed_civilian_dicts() -> Array:
	var out: Array = []
	for list_ref in [_woodcutters, _miners, _builders]:
		for w in list_ref:
			var n: Node3D = w.get("node")
			var uid := int(w.get("civ_uid", -1))
			if n == null or not is_instance_valid(n) or not n.visible or not civilian_shelter.civilians.has(uid):
				continue
			var civ: Dictionary = civilian_shelter.civilians[uid]
			var st := int(civ["state"])
			if st in [CivilianShelterSystem.CivState.SHELTERED, CivilianShelterSystem.CivState.WOUNDED, CivilianShelterSystem.CivState.DEAD]:
				continue
			out.append({
				"id": 100000 + uid,
				"position": n.global_position,
				"radius": 0.4,
				"hp": int(civ["hp"]),
				"type": CombatRules.UnitType.NONE,
			})
	for bid in _workshop_workers.keys():
		var ww: Dictionary = _workshop_workers[bid]
		var wn: Node3D = ww.get("node")
		var uid2 := int(ww.get("civ_uid", -1))
		if wn == null or not is_instance_valid(wn) or not wn.visible or not civilian_shelter.civilians.has(uid2):
			continue
		var civ2: Dictionary = civilian_shelter.civilians[uid2]
		var st2 := int(civ2["state"])
		if st2 in [CivilianShelterSystem.CivState.SHELTERED, CivilianShelterSystem.CivState.WOUNDED, CivilianShelterSystem.CivState.DEAD]:
			continue
		out.append({
			"id": 100000 + uid2,
			"position": wn.global_position,
			"radius": 0.4,
			"hp": int(civ2["hp"]),
			"type": CombatRules.UnitType.NONE,
		})
	return out


func _find_worker_entry_by_uid(uid: int) -> Dictionary:
	for i in range(_woodcutters.size()):
		if int(_woodcutters[i].get("civ_uid", -1)) == uid:
			return {"list": "woodcutter", "index": i, "dict": _woodcutters[i]}
	for i in range(_miners.size()):
		if int(_miners[i].get("civ_uid", -1)) == uid:
			return {"list": "miner", "index": i, "dict": _miners[i]}
	for i in range(_builders.size()):
		if int(_builders[i].get("civ_uid", -1)) == uid:
			return {"list": "builder", "index": i, "dict": _builders[i]}
	for bid in _workshop_workers.keys():
		if int(_workshop_workers[bid].get("civ_uid", -1)) == uid:
			return {"list": "workshop", "index": int(bid), "dict": _workshop_workers[bid]}
	return {}


func _civilian_kind_vn(kind: String) -> String:
	match kind:
		"woodcutter": return "Tiều phu"
		"miner": return "Thợ mỏ"
		"builder": return "Thợ xây"
		"workshop": return "Thợ xưởng"
	return "Thợ"


func _on_civilian_attacked(uid: int, amount: int) -> void:
	var found := _find_worker_entry_by_uid(uid)
	if found.is_empty() or not civilian_shelter.civilians.has(uid):
		return
	var w_dict: Dictionary = found["dict"]
	var n: Node3D = w_dict.get("node")
	var outcome := civilian_shelter.apply_damage_to_civilian(uid, amount)
	if outcome == "" or n == null or not is_instance_valid(n):
		return
	_play_hit_fx(n, CAMP_CENTER)
	CombatFX.spawn_damage_number(self, n.global_position, amount, Color(1.0, 0.3, 0.25))
	CombatFX.spawn_hit_sparks(self, n.global_position, Color(1.0, 0.35, 0.2))
	if civilian_shelter.civilians.has(uid) and outcome == "hit":
		var civ: Dictionary = civilian_shelter.civilians[uid]
		CombatFX.update_overhead_hp(n, int(civ["hp"]), int(civ["max_hp"]))


func _on_civilian_killed_permanently(uid: int, kind: String) -> void:
	var found := _find_worker_entry_by_uid(uid)
	if not found.is_empty():
		var w_dict: Dictionary = found["dict"]
		var n: Node3D = w_dict.get("node")
		var lname := str(found["list"])
		var idx := int(found["index"])
		if lname == "woodcutter" and idx >= 0 and idx < _woodcutters.size():
			_woodcutters.remove_at(idx)
		elif lname == "miner" and idx >= 0 and idx < _miners.size():
			_miners.remove_at(idx)
		elif lname == "builder" and idx >= 0 and idx < _builders.size():
			_builders.remove_at(idx)
		if n != null and is_instance_valid(n):
			n.visible = true
			n.rotation.z = PI * 0.5
			if is_inside_tree():
				get_tree().create_timer(2.0).timeout.connect(func():
					if is_instance_valid(n):
						n.queue_free()
				)
			else:
				n.queue_free()
	civilian_shelter.unregister_civilian(uid)
	sfx.play("retreat")
	if hud != null:
		hud.set_hint("💀 1 %s đã THIỆT MẠNG vì không kịp vào Hầm Trú Ẩn! Hãy nâng cấp hoặc xây thêm Hầm Trú Ẩn!" % _civilian_kind_vn(kind))
	_refresh_tactical_hud_now()
	_auto_save()


func _on_civilian_wounded(uid: int, kind: String) -> void:
	var found := _find_worker_entry_by_uid(uid)
	if not found.is_empty():
		var w_dict: Dictionary = found["dict"]
		w_dict["carry"] = 0
		var n: Node3D = w_dict.get("node")
		if n != null and is_instance_valid(n):
			n.visible = true
			n.rotation.z = PI * 0.5
			CombatFX.update_overhead_hp(n, 0, 100)
	if hud != null:
		hud.set_hint("🩸 1 %s bị trọng thương bên ngoài hầm (cần 45s dưỡng thương sau trận)!" % _civilian_kind_vn(kind))
	_refresh_tactical_hud_now()


func _on_civilian_recovered(uid: int, _kind: String) -> void:
	var found := _find_worker_entry_by_uid(uid)
	if not found.is_empty():
		var n: Node3D = found["dict"].get("node")
		if n != null and is_instance_valid(n):
			n.rotation.z = 0.0
			n.visible = true
			CombatFX.play_anim(n, "idle")


func _on_shelter_collapsed(sbid: int, ejected_uids: Array) -> void:
	var center := _building_world_pos(sbid)
	for i in range(ejected_uids.size()):
		var uid := int(ejected_uids[i])
		var found := _find_worker_entry_by_uid(uid)
		if found.is_empty():
			continue
		var w_dict: Dictionary = found["dict"]
		var n: Node3D = w_dict.get("node")
		if n != null and is_instance_valid(n):
			var ang := float(i) * TAU / float(maxi(1, ejected_uids.size()))
			var ep := center + Vector3(cos(ang), 0.0, sin(ang)) * 3.8
			ep.y = _ground_y(ep.x, ep.z)
			n.global_position = ep
			n.rotation.z = 0.0
			n.visible = true
			w_dict["path"] = []
			w_dict["path_i"] = 0
	sfx.play("retreat")
	if hud != null:
		hud.set_hint("💥 Hầm Trú Ẩn đã bị đánh sập! %d người thợ bên trong bị bật ra ngoài!" % ejected_uids.size())


func _on_shelter_alarm_changed(active: bool, manual: bool) -> void:
	if hud != null:
		hud.set_shelter_alarm_ui(active, manual)
	if active:
		if not manual and hud != null:
			sfx.play_tactical("bell_shelter_alarm", 2.0)
			hud.set_hint("🔔 CHUÔNG TRÚ ẨN TỰ ĐỘNG! Quái sắp ập tới — Toàn bộ thợ đang chạy nước rút vào Hầm Trú Ẩn!")
	else:
		# Place exiting workers neatly outside their shelter doors and clear all evac paths so everyone disperses to work!
		var fan_idx := 0
		var shelter_bids := civilian_shelter.shelters.keys()
		for list_ref in [_woodcutters, _miners, _builders]:
			for w in list_ref:
				var n: Node3D = w.get("node")
				if n != null and is_instance_valid(n):
					if not n.visible and not shelter_bids.is_empty():
						var sbid := int(shelter_bids[fan_idx % shelter_bids.size()])
						var ep := civilian_shelter.exit_fan_position(sbid, fan_idx)
						ep.y = _ground_y(ep.x, ep.z)
						n.global_position = ep
						fan_idx += 1
					n.visible = true
					n.rotation.z = 0.0
				w["path"] = []
				w["path_i"] = 0
				if w.has("target_idx") and str(w.get("state", "TO_NODE")) == "TO_NODE":
					w["target_idx"] = -1
		for bid in _workshop_workers.keys():
			var ww: Dictionary = _workshop_workers[bid]
			var wn: Node3D = ww.get("node")
			if wn != null and is_instance_valid(wn):
				if not wn.visible and not shelter_bids.is_empty():
					var sbid2 := int(shelter_bids[fan_idx % shelter_bids.size()])
					var ep2 := civilian_shelter.exit_fan_position(sbid2, fan_idx)
					ep2.y = _ground_y(ep2.x, ep2.z)
					wn.global_position = ep2
					fan_idx += 1
				wn.visible = true
				wn.rotation.z = 0.0
			ww["path"] = []
			ww["path_i"] = 0


func _update_shelter_overhead_labels() -> void:
	for bid in construction.buildings.keys():
		var b: Dictionary = construction.buildings[bid]
		if str(b.get("type", "")) != "shelter":
			continue
		if not _building_nodes.has(bid) or not is_instance_valid(_building_nodes[bid]):
			continue
		var bn: Node3D = _building_nodes[bid]
		var lbl := bn.get_node_or_null("ShelterLabel") as Label3D
		if bool(b.get("ruined", false)):
			if lbl != null:
				lbl.visible = false
			continue
		var occ_info := civilian_shelter.shelter_occupancy(int(bid))
		var occ := int(occ_info["occupied"])
		var cap := int(occ_info["capacity"])
		var show_lbl := occ > 0 or civilian_shelter.evacuation_active or _edit_mode
		if not show_lbl:
			if lbl != null:
				lbl.visible = false
			continue
		if lbl == null:
			lbl = Label3D.new()
			lbl.name = "ShelterLabel"
			lbl.font_size = 30
			lbl.outline_size = 7
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.no_depth_test = true
			lbl.position = Vector3(0.0, 5.1, 0.0)
			bn.add_child(lbl)
		lbl.visible = true
		var is_full := occ >= cap and cap > 0
		lbl.text = "🏠 Hầm C%d: %d/%d dân%s" % [int(b.get("level", 1)), occ, cap, " (ĐẦY!)" if is_full else ""]
		lbl.modulate = Color(1.0, 0.45, 0.30) if is_full else Color(0.45, 0.98, 0.55)


# ==============================================================================
# M35: Territory Expansion + Terrain Flattening, Multi-Select & Personal Bag
# ==============================================================================

func _set_selected_bids(bids: Array) -> void:
	_selected_bids.clear()
	for v in bids:
		var ib := int(v)
		if ib > 0 and construction.buildings.has(ib) and not (ib in _selected_bids):
			_selected_bids.append(ib)
	_selected_bid = _selected_bids[0] if not _selected_bids.is_empty() else -1
	_sync_selection_highlights()


func _sync_selection_highlights() -> void:
	for k in _selection_highlights.keys():
		var hn: Node3D = _selection_highlights[k]
		if is_instance_valid(hn):
			hn.queue_free()
	_selection_highlights.clear()
	if not _edit_mode or _selected_bids.is_empty():
		return
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.85, 0.18, 0.48)
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for bid in _selected_bids:
		if not construction.buildings.has(bid):
			continue
		var b: Dictionary = construction.buildings[bid]
		var bt := str(b["type"])
		var sz: Vector2i = BaseGrid.SIZES.get(bt, Vector2i(1, 1))
		if int(b.get("rot", 0)) % 180 != 0:
			sz = Vector2i(sz.y, sz.x)
		var pad := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(float(sz.x) * 2.05, 0.14, float(sz.y) * 2.05)
		pad.mesh = bm
		pad.material_override = hmat
		var wpos := _building_world_pos(bid)
		pad.position = Vector3(wpos.x, wpos.y + 0.08, wpos.z)
		add_child(pad)
		_selection_highlights[bid] = pad


func _on_edit_select_all_same() -> void:
	if _selected_bid <= 1 or not construction.buildings.has(_selected_bid):
		if hud != null:
			hud.set_hint("Hãy chọn 1 công trình (ngoài Nhà chính) trước khi bấm Chọn tất cả cùng loại!")
		return
	var b: Dictionary = construction.buildings[_selected_bid]
	var bt := str(b["type"])
	var blvl := int(b.get("level", 1))
	var all_same := construction.ids_matching_type_and_level(bt, blvl, true)
	if _selected_bids.size() > 1 and _selected_bids.size() >= all_same.size():
		_set_selected_bids([_selected_bid])
		sfx.play("hold")
		_refresh_selected_edit_bar()
		if hud != null:
			hud.set_hint("Đã thu gọn về 1 %s." % GameCatalog.building_name(bt))
		return
	_set_selected_bids(all_same)
	sfx.play("advance")
	_refresh_selected_edit_bar()
	if hud != null:
		hud.set_hint("☑️ Đã chọn tất cả %d × %s (Cấp %d)! Bấm [U] Nâng cấp, [K] Cất vào túi, hoặc [X] Xóa hàng loạt." % [all_same.size(), GameCatalog.building_name(bt), blvl])


func _on_edit_store_to_inventory() -> void:
	if _selected_outpost_pid > 0 and command_center.posts.has(_selected_outpost_pid):
		var pid := _selected_outpost_pid
		var pinfo: Dictionary = command_center.posts[pid]
		var gp_lvl := clampi(int(pinfo.get("level", 1)), 1, 3)
		var gp_paid: Dictionary = pinfo.get("paid", Construction.COSTS["guard_post"][1]).duplicate()
		if _outpost_post_nodes.has(pid) and is_instance_valid(_outpost_post_nodes[pid]):
			_outpost_post_nodes[pid].queue_free()
		_outpost_post_nodes.erase(pid)
		command_center.remove_post(pid)
		building_inventory.store_building("guard_post", gp_lvl, gp_paid)
		_selected_outpost_pid = -1
		_moving_outpost_pid = -1
		sfx.play("gold")
		if hud != null:
			hud.set_edit_mode_ui(_edit_mode, "", "")
			hud.set_hint("🎒 Đã cất Trạm gác vào Túi đồ [I]! Mở Túi đồ để đặt lại miễn phí.")
		_auto_save()
		return

	if _selected_bid <= 1 and _selected_bids.size() <= 1:
		if hud != null:
			hud.set_hint("Không thể cất Nhà chính vào Túi đồ!")
		return
	var targets := _selected_bids.duplicate() if not _selected_bids.is_empty() else [_selected_bid]
	var stored_cnt := 0
	var skipped_ruined := 0
	var last_name := ""
	for bid in targets:
		if bid <= 1 or not construction.buildings.has(bid):
			continue
		if bool(construction.buildings[bid].get("ruined", false)):
			skipped_ruined += 1
			continue
		var old_cell: Vector2i = construction.buildings[bid]["cell"]
		var old_bt := str(construction.buildings[bid].get("type", ""))
		var snap := construction.remove_for_inventory(bid)
		if not snap.is_empty():
			_cleanup_removed_building_visuals(bid)
			if old_bt.begins_with("wall_") or old_bt.begins_with("gate_"):
				_refresh_wall_and_neighbors(old_cell, false)
			building_inventory.store_building(str(snap["type"]), int(snap["level"]), snap["paid"])
			last_name = GameCatalog.building_name(str(snap["type"]))
			stored_cnt += 1
	if stored_cnt > 0:
		_recalc_warehouse_count()
		_set_selected_bids([])
		sfx.play("gold")
		_sync_hud_resources()
		if hud != null:
			hud.set_edit_mode_ui(_edit_mode, "", "")
			if stored_cnt > 1:
				hud.set_hint("🎒 Đã cất hàng loạt %d công trình vào Túi đồ [I]!" % stored_cnt)
			else:
				hud.set_hint("🎒 Đã cất %s vào Túi đồ [I]! Bấm [I] để lấy ra đặt lại miễn phí." % last_name)
		_auto_save()
	elif skipped_ruined > 0 and hud != null:
		hud.set_hint("Không thể cất công trình đang ĐỔ NÁT — Hãy để Thợ xây sửa lại trước khi cất vào túi!")


func _on_toggle_inventory_modal() -> void:
	_set_territory_mode(false)
	if _placing_type != "":
		_cancel_place_building()
	if tactical_hud != null:
		tactical_hud.close_all_modals()
	if hud != null:
		hud.refresh_inventory_ui(building_inventory)
		hud.toggle_bag()


func _on_place_from_inventory(btype: String, level: int) -> void:
	if building_inventory.count_of(btype, level) <= 0:
		return
	_set_territory_mode(false)
	if _edit_mode:
		_on_toggle_edit_mode()
	_cancel_place_building()
	_placing_type = btype
	_placing_from_inventory = true
	_placing_inv_level = maxi(1, level)
	_create_placement_ghost(btype, _placing_inv_level)
	if hud != null:
		var cnt := building_inventory.count_of(btype, _placing_inv_level)
		var drag_tip := " (Kéo chuột đặt hàng loạt!)" if btype.begins_with("wall_") else ""
		hud.set_hint("🎒 Đang đặt %s (Cấp %d) từ Túi đồ [Còn %d cái]%s — Chuột trái đặt miễn phí, R xoay, Chuột phải hủy" % [
			GameCatalog.building_name(btype), _placing_inv_level, cnt, drag_tip
		])


func _on_toggle_territory_mode() -> void:
	_set_territory_mode(not _territory_mode)


func _set_territory_mode(active: bool) -> void:
	if _territory_mode == active:
		return
	if active:
		if _placing_type != "":
			_cancel_place_building()
		if _edit_mode:
			_edit_mode = false
			_set_selected_bids([])
			_selected_outpost_pid = -1
			_cancel_move_building()
			if hud != null:
				hud.set_edit_mode_ui(false, "", "")
		if hud != null:
			hud.close_shop()
		if tactical_hud != null:
			tactical_hud.close_all_modals()
	_territory_mode = active
	_hovered_plot = Vector2i(9999, 9999)
	if hud != null:
		hud.set_territory_mode_ui(_territory_mode)
		if _territory_mode:
			var cost := territory_system.next_plot_cost()
			hud.set_hint("🗺️ CHẾ ĐỘ MỞ RỘNG LÃNH THỔ: Click chọn bất kỳ ô đất 20×20m nào (%d Vàng, %d Gỗ, %d Đá) để mua & tự động san phẳng! [Esc hủy]" % [
				int(cost["gold"]), int(cost["wood"]), int(cost["stone"])
			])
		else:
			hud.set_hint("")
	_rebuild_territory_plot_selectors()
	_refresh_grid_border_visibility()


func _clear_territory_plot_selectors() -> void:
	for pv in _territory_plot_nodes.keys():
		var n: Node3D = _territory_plot_nodes[pv]
		if is_instance_valid(n):
			n.queue_free()
	_territory_plot_nodes.clear()


func _rebuild_territory_plot_selectors() -> void:
	_clear_territory_plot_selectors()
	if not _territory_mode:
		return
	var valid_plots := territory_system.list_purchasable_plots(_tgen, _wcfg)
	var cost := territory_system.next_plot_cost()
	for plot in valid_plots:
		var holder := Node3D.new()
		var center := TerritorySystem.plot_center_world(plot)
		center.y = _ground_y(center.x, center.z)
		holder.position = center
		var adj := territory_system.is_adjacent_to_owned(plot)

		var pad := MeshInstance3D.new()
		pad.name = "Pad"
		var bm := BoxMesh.new()
		bm.size = Vector3(19.2, 0.22, 19.2)
		pad.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.22, 0.85, 0.42, 0.28) if adj else Color(0.28, 0.65, 0.95, 0.22)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pad.material_override = mat
		pad.position.y = 0.25
		holder.add_child(pad)

		var lbl := Label3D.new()
		lbl.name = "CostLabel"
		lbl.font_size = 28
		lbl.outline_size = 7
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.position = Vector3(0.0, 2.2, 0.0)
		lbl.text = "🗺️ Vùng đất (%d,%d) [+100 ô]\n💰%d Vàng • 🪵%d Gỗ • 🪨%d Đá" % [
			plot.x, plot.y, int(cost["gold"]), int(cost["wood"]), int(cost["stone"])
		]
		lbl.modulate = Color(0.65, 1.0, 0.72) if adj else Color(0.75, 0.90, 1.0)
		holder.add_child(lbl)

		add_child(holder)
		_territory_plot_nodes[plot] = holder


func _update_territory_hover() -> void:
	var hit := _hovered_world_pos()
	var plot := TerritorySystem.world_to_plot(hit)
	if plot == _hovered_plot:
		return
	if _territory_plot_nodes.has(_hovered_plot) and is_instance_valid(_territory_plot_nodes[_hovered_plot]):
		var prev_h: Node3D = _territory_plot_nodes[_hovered_plot]
		var prev_pad := prev_h.get_node_or_null("Pad") as MeshInstance3D
		var prev_adj := territory_system.is_adjacent_to_owned(_hovered_plot)
		if prev_pad != null and prev_pad.material_override is StandardMaterial3D:
			(prev_pad.material_override as StandardMaterial3D).albedo_color = Color(0.22, 0.85, 0.42, 0.28) if prev_adj else Color(0.28, 0.65, 0.95, 0.22)
	_hovered_plot = plot
	if _territory_plot_nodes.has(_hovered_plot) and is_instance_valid(_territory_plot_nodes[_hovered_plot]):
		var cur_h: Node3D = _territory_plot_nodes[_hovered_plot]
		var cur_pad := cur_h.get_node_or_null("Pad") as MeshInstance3D
		if cur_pad != null and cur_pad.material_override is StandardMaterial3D:
			(cur_pad.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.86, 0.20, 0.52)


func _try_purchase_hovered_plot() -> void:
	var hit := _hovered_world_pos()
	var plot := TerritorySystem.world_to_plot(hit)
	var res := territory_system.purchase_plot(plot, economy, stockpile, _tgen, _wcfg)
	if bool(res.get("ok", false)):
		var dirty_rect := Rect2(-20.0 + float(plot.x) * 20.0, -20.0 + float(plot.y) * 20.0, 20.0, 20.0).grow(26.0)
		_apply_all_owned_territory_flattening(dirty_rect)
		sfx.play("gold")
		_sync_hud_resources()
		_rebuild_territory_plot_selectors()
		_refresh_grid_border_visibility()
		_auto_save(true)
	else:
		sfx.play("retreat")
	if hud != null:
		hud.set_hint(str(res.get("reason", "")))


func _apply_all_owned_territory_flattening(dirty_rect: Rect2 = Rect2()) -> void:
	construction.grid.set_owned_plots(territory_system.owned_plots)
	if _tgen != null:
		_tgen.set_owned_plots(territory_system.owned_plots)
	if strategic_map != null:
		strategic_map.mark_terrain_dirty()
	if _tview != null and _tgen != null:
		if dirty_rect.has_area():
			_tview.rebuild_chunks_in_rect(_tgen, dirty_rect)
		else:
			_tview.rebuild(_tgen, -200, 680, -440, 280)

	# Clear decorative wild trees/rocks/bushes inside all owned flattened plots
	for i in range(_env_props.size() - 1, -1, -1):
		var prop: Node3D = _env_props[i]
		if not is_instance_valid(prop):
			_env_props.remove_at(i)
			continue
		if territory_system.is_world_owned(prop.global_position, 1.5):
			prop.queue_free()
			_env_props.remove_at(i)
		else:
			prop.position.y = _ground_y(prop.position.x, prop.position.z)

	# Relocate or snap resource nodes so newly flattened territory is 100% clean for building!
	for rn in _resource_nodes:
		var rpos: Vector3 = rn["pos"]
		if territory_system.is_world_owned(rpos, 1.0):
			# Nudge wild tree/rock outside the newly claimed plot so it doesn't block grid cells
			var pushed := rpos
			for dist_out in [14.0, 22.0, 30.0]:
				var dir_out := Vector3(rpos.x, 0.0, rpos.z).normalized()
				if dir_out.length_squared() < 0.01:
					dir_out = Vector3(1.0, 0.0, 0.0)
				var cand := rpos + dir_out * float(dist_out)
				cand.x = clampf(cand.x, -175.0, 175.0)
				cand.z = clampf(cand.z, -185.0, 62.0)
				if not territory_system.is_world_owned(cand, 2.5) and (_tgen == null or _tgen.surface_at(cand.x, cand.z) != TerrainGen.Surface.WATER):
					pushed = cand
					break
			pushed.y = _ground_y(pushed.x, pushed.z)
			rn["pos"] = pushed
			var rnode: Node3D = rn.get("node")
			if is_instance_valid(rnode):
				rnode.position = pushed
		else:
			rpos.y = _ground_y(rpos.x, rpos.z)
			rn["pos"] = rpos
			var rnode2: Node3D = rn.get("node")
			if is_instance_valid(rnode2):
				rnode2.position.y = rpos.y

	_rebuild_owned_territory_borders()
	_refresh_medieval_ground_and_scatter()
	_clamp_characters_above_terrain()


func _rebuild_owned_territory_borders() -> void:
	if _owned_border_holder != null and is_instance_valid(_owned_border_holder):
		_owned_border_holder.queue_free()
	_owned_border_holder = Node3D.new()
	_owned_border_holder.name = "OwnedTerritoryBorders"
	add_child(_owned_border_holder)

	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = art_theme.territory_border_color if art_theme != null else Color(0.72, 0.59, 0.27, 0.38)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Draw thin subtle border strips ONLY along exterior edges of owned plots (hidden unless placing/editing/buying territory)
	for pv in territory_system.owned_plots.keys():
		var plot: Vector2i = pv
		var r := TerritorySystem.plot_world_rect(plot)
		var cx := r.position.x + 10.0
		var cz := r.position.y + 10.0
		if not territory_system.is_plot_owned(plot + Vector2i(0, -1)):
			_add_territory_edge_strip(Vector3(cx, 0.06, r.position.y), Vector3(20.0, 0.08, 0.18), bmat)
		if not territory_system.is_plot_owned(plot + Vector2i(0, 1)):
			_add_territory_edge_strip(Vector3(cx, 0.06, r.position.y + 20.0), Vector3(20.0, 0.08, 0.18), bmat)
		if not territory_system.is_plot_owned(plot + Vector2i(-1, 0)):
			_add_territory_edge_strip(Vector3(r.position.x, 0.06, cz), Vector3(0.18, 0.08, 20.0), bmat)
		if not territory_system.is_plot_owned(plot + Vector2i(1, 0)):
			_add_territory_edge_strip(Vector3(r.position.x + 20.0, 0.06, cz), Vector3(0.18, 0.08, 20.0), bmat)
	_refresh_grid_border_visibility()


func _add_territory_edge_strip(pos: Vector3, sz: Vector3, mat: StandardMaterial3D) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_owned_border_holder.add_child(mi)


func _count_clashing_combatants() -> int:
	var combatants := 0
	var defender_pts: Array[Vector3] = []
	if general != null and not general.unit_state.is_down():
		defender_pts.append(general.global_position)
	for s in _soldier_nodes:
		if not s.unit_state.is_down():
			defender_pts.append(s.global_position)
			if s.current_target_id >= 0:
				var te := _find_enemy_by_id(s.current_target_id)
				if te != null and not te.unit_state.is_down() and s.global_position.distance_to(te.global_position) <= s.attack_range + 4.0:
					combatants += 1
	for re in _raiders:
		if is_instance_valid(re) and not re.unit_state.is_down():
			var rp := re.global_position
			var in_clash := re.state == Enemy.State.ATTACK
			if not in_clash:
				var clash_r := re.attack_range + 3.5
				for dp in defender_pts:
					if rp.distance_to(dp) <= clash_r:
						in_clash = true
						break
			if in_clash:
				combatants += 1
	for camp in _camps:
		if camp.is_dormant:
			continue
		for e in camp.enemies:
			if not e.unit_state.is_down() and e.state == Enemy.State.ATTACK:
				combatants += 1
	return combatants


func _update_battlefield_audio_mix(delta: float, boss_fight: bool) -> void:
	sfx.set_swamp_ambient_suppressed(false)
	var combatants := _count_clashing_combatants()
	var raid_spotted := (not alert_system.alerts.is_empty()) or combatants > 0 or _nearest_enemy_dist_to_city(_gather_enemy_dicts()) <= 45.0
	var target_bgm := SoundFX.BgmState.PEACE
	if boss_fight:
		target_bgm = SoundFX.BgmState.BOSS
	elif raid_director.state == RaidDirector.State.ACTIVE:
		if not raid_spotted:
			target_bgm = SoundFX.BgmState.TENSION
		elif raid_director.current_is_major:
			target_bgm = SoundFX.BgmState.BOSS
		else:
			target_bgm = SoundFX.BgmState.SIEGE
	elif raid_director.state == RaidDirector.State.WARNING:
		target_bgm = SoundFX.BgmState.TENSION
	elif battle_tracker.in_battle() and general != null and not CityZone.contains(general.global_position):
		target_bgm = SoundFX.BgmState.SIEGE

	sfx.update_battlefield_mix(delta, combatants, target_bgm)
