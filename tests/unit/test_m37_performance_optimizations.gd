extends GutTest

const TEST_SAVE_PATH := "user://test_pa01_save.json"

var _real_save_path: String = ""
var _had_real_save: bool = false
var _real_save_backup: PackedByteArray = PackedByteArray()


func before_each() -> void:
	_real_save_path = AccountManager.save_path_for("thi")
	_had_real_save = FileAccess.file_exists(_real_save_path)
	if _had_real_save:
		_real_save_backup = FileAccess.get_file_as_bytes(_real_save_path)
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))


func after_each() -> void:
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	if _had_real_save:
		var f := FileAccess.open(_real_save_path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_real_save_backup)
			f.close()
	elif FileAccess.file_exists(_real_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_real_save_path))


func _spawn_test_world() -> World:
	var w := load("res://scenes/map/world.tscn").instantiate() as World
	add_child_autofree(w)
	w._save_path = TEST_SAVE_PATH
	w._save_dirty = false
	w._save_timer = 0.0
	w._save_flush_count = 0
	return w


func test_ac85_debounced_autosave_batches_rapid_stockpile_and_gold_changes() -> void:
	var w := _spawn_test_world()
	var start_wood := w.stockpile.stored("wood")
	var start_gold := w.economy.banked

	# Simulate 20 rapid resource & gold updates within 1.0 second
	for i in range(20):
		w.stockpile.add_stored("wood", 3, true)
		w.economy.add_pending(5)
		w.economy.bank_pending()
		w.step_auto_save(0.05)

	assert_true(w._save_dirty, "Rapid stockpile/gold changes must mark _save_dirty = true")
	assert_eq(w._save_flush_count, 0, "No disk write allowed during 1.0s burst")
	assert_false(FileAccess.file_exists(TEST_SAVE_PATH), "Save file must not be written before cooldown")

	# Advance to 7.5s total (< 8.0s cooldown): still deferred
	w.step_auto_save(6.5)
	assert_true(w._save_dirty, "Still dirty before 8.0s cooldown elapses")
	assert_eq(w._save_flush_count, 0, "Still 0 disk writes at 7.5s")

	# Cross 8.0s cooldown -> exactly 1 batched disk write
	w.step_auto_save(0.6)
	assert_false(w._save_dirty, "_save_dirty cleared after flush")
	assert_almost_eq(w._save_timer, 0.0, 0.0001, "_save_timer reset after flush")
	assert_eq(w._save_flush_count, 1, "All 20 changes batched into exactly 1 disk write")

	var res := SaveData.read(TEST_SAVE_PATH)
	assert_true(res["ok"], "Saved JSON must be readable")
	var st: Dictionary = res["state"]
	assert_eq(int(st["stock"]["wood"]), start_wood + 60, "Latest wood total persisted accurately")
	assert_eq(int(st["gold"]), start_gold + 100, "Latest gold total persisted accurately")


func test_ac85_flush_hooks_for_raid_end_close_request_and_exit_tree() -> void:
	var w := _spawn_test_world()

	# 1. Immediate flush on _conclude_active_raid (note: winning raid also grants +15 material bonus capped by storage)
	w.stockpile.add_stored("stone", 17, true)
	assert_true(w._save_dirty, "Dirty after stone change")
	w._conclude_active_raid(true)
	var expected_stone := w.stockpile.stored("stone")
	assert_false(w._save_dirty, "Raid conclusion must flush immediately")
	assert_eq(w._save_flush_count, 1, "Raid conclusion performed 1 immediate flush")
	var res_raid := SaveData.read(TEST_SAVE_PATH)
	assert_true(res_raid["ok"], "Save exists after raid end")
	assert_eq(int(res_raid["state"]["stock"]["stone"]), expected_stone, "Stone persisted at raid end")

	# 2. Immediate flush on NOTIFICATION_WM_CLOSE_REQUEST
	w.stockpile.add_stored("iron_ore", 11, true)
	var expected_ore := w.stockpile.stored("iron_ore")
	assert_true(w._save_dirty, "Dirty after iron_ore change")
	w._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_false(w._save_dirty, "WM_CLOSE_REQUEST must flush pending changes")
	assert_eq(w._save_flush_count, 2, "WM_CLOSE_REQUEST performed immediate flush")
	var res_close := SaveData.read(TEST_SAVE_PATH)
	assert_eq(int(res_close["state"]["stock"]["iron_ore"]), expected_ore, "Iron ore persisted on close request")

	# 3. Immediate flush on _exit_tree() BEFORE systems are nulled
	w.stockpile.add_stored("plank", 9, true)
	var expected_plank := w.stockpile.stored("plank")
	assert_true(w._save_dirty, "Dirty after plank change")
	w.queue_free()
	await get_tree().process_frame
	var res_exit := SaveData.read(TEST_SAVE_PATH)
	assert_true(res_exit["ok"], "Save readable after _exit_tree")
	assert_eq(int(res_exit["state"]["stock"]["plank"]), expected_plank, "Plank persisted on _exit_tree")


func test_ac85_autosave_safety_guards_when_uninitialized_or_no_path() -> void:
	var w := World.new()
	w._save_path = ""
	w.request_auto_save()
	assert_false(w._save_dirty, "Empty save path must not mark dirty")
	assert_false(w.flush_auto_save_now(), "Empty save path must return false")

	w._save_path = TEST_SAVE_PATH
	w.expedition = null
	w.request_auto_save()
	assert_false(w._save_dirty, "Null systems must not mark dirty")
	assert_false(w.flush_auto_save_now(), "Null systems must return false")
	if is_instance_valid(w.army_controller):
		w.army_controller.free()
	if is_instance_valid(w.sfx):
		w.sfx.free()
	w.free()


func _collect_nodes_of_type(root: Node, type_name: String, out: Array) -> void:
	if root.get_class() == type_name or root.name == type_name:
		out.append(root)
	for c in root.get_children():
		_collect_nodes_of_type(c, type_name, out)


func test_ac86_hud_shop_and_bag_use_baked_textures_with_zero_subviewports() -> void:
	HUD._thumb_cache.clear()
	var h := HUD.new()
	add_child_autofree(h)

	assert_true(h._preview_viewports.is_empty(), "No persistent shop SubViewports should remain")
	assert_true(h._bag_preview_viewports.is_empty(), "No persistent bag SubViewports should remain")

	var subviewports: Array = []
	_collect_nodes_of_type(h, "SubViewport", subviewports)
	assert_eq(subviewports.size(), 0, "HUD scene tree must contain 0 SubViewports after initialization")

	var thumbs: Array = []
	_collect_nodes_of_type(h, "ThumbTexture", thumbs)
	assert_gte(thumbs.size(), 30, "All shop cards must have ThumbTexture TextureRects")
	for tr_v in thumbs:
		var tr := tr_v as TextureRect
		assert_not_null(tr, "ThumbTexture must be a TextureRect")
		assert_not_null(tr.texture, "Each shop card thumbnail must have a baked Texture2D")

	# Shared model_name entries must reuse cached ImageTexture instances
	assert_true(HUD._thumb_cache.has("soldier_infantry"), "Cache stores soldier_infantry")
	assert_true(HUD._thumb_cache.has("forge"), "Cache stores forge")

	# Bag UI also uses cached ThumbTexture with 0 SubViewports
	var inv := BuildingInventory.new()
	inv.store_building("wall_wood", 1, {"wood": 5})
	inv.store_building("watchtower", 2, {"wood": 40, "stone": 30})
	h.refresh_inventory_ui(inv)
	var subviewports_after_bag: Array = []
	_collect_nodes_of_type(h, "SubViewport", subviewports_after_bag)
	assert_eq(subviewports_after_bag.size(), 0, "Bag refresh must also leave 0 SubViewports")
	var thumbs_after_bag: Array = []
	_collect_nodes_of_type(h, "ThumbTexture", thumbs_after_bag)
	assert_eq(thumbs_after_bag.size(), thumbs.size() + 2, "Bag adds 2 ThumbTextures")


func test_ac87_combat_fx_caches_animation_player_and_loop_modes() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var sub := Node3D.new()
	sub.name = "Model"
	root.add_child(sub)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	sub.add_child(ap)

	var lib := AnimationLibrary.new()
	for anim_id in ["idle", "walk", "attack"]:
		var a := Animation.new()
		a.length = 1.0
		a.loop_mode = Animation.LOOP_NONE
		lib.add_animation(anim_id, a)
	ap.add_animation_library("", lib)

	assert_false(root.has_meta("_cached_ap"), "Cache meta not set before first lookup")
	CombatFX.play_anim(root, "walk")
	assert_true(root.has_meta("_cached_ap"), "Cache meta set after first play_anim")
	assert_eq(root.get_meta("_cached_ap"), ap, "_cached_ap points to exact AnimationPlayer")
	assert_eq(CombatFX.get_anim_player(root), ap, "get_anim_player returns cached instance")
	assert_eq(ap.get_animation("idle").loop_mode, Animation.LOOP_LINEAR, "idle loop_mode configured once")
	assert_eq(ap.get_animation("walk").loop_mode, Animation.LOOP_LINEAR, "walk loop_mode configured once")
	assert_eq(ap.get_animation("attack").loop_mode, Animation.LOOP_NONE, "attack remains non-looping")
	assert_eq(ap.current_animation, "walk", "walk animation started")
	assert_eq(root.get_meta("_last_req_anim"), "walk", "_last_req_anim cached")

	# Non-interrupting attack check
	CombatFX.play_anim(root, "attack", true)
	assert_eq(ap.current_animation, "attack", "attack started when forced")
	CombatFX.play_anim(root, "idle", false)
	assert_eq(ap.current_animation, "attack", "idle does not interrupt active attack")

	# Static node without AnimationPlayer also caches null in O(1)
	var static_node := Node3D.new()
	add_child_autofree(static_node)
	assert_null(CombatFX.get_anim_player(static_node), "Static node has no AnimationPlayer")
	assert_true(static_node.has_meta("_cached_ap"), "Static node caches null result")
	assert_null(static_node.get_meta("_cached_ap"), "Cached meta is null")


func _load_world_cfg() -> Dictionary:
	var f := FileAccess.open("res://config/world.json", FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


func test_ac88_terrain_gen_ram_cache_matches_height_and_updates_on_new_plot() -> void:
	var cfg := _load_world_cfg()
	var tgen := TerrainGen.new(cfg, int(cfg.get("seed", 20261223)))
	var ts := TerritorySystem.new()
	tgen.set_owned_plots(ts.owned_plots)
	tgen.build_cache()

	var pts := [
		Vector2(0.0, 0.0),
		Vector2(0.0, -30.0),
		Vector2(0.0, -176.0),
		Vector2(35.0, -10.0),
		Vector2(-65.0, -55.0),
		Vector2(95.0, -70.0),
	]
	for p in pts:
		var exact_h := tgen.height_at(p.x, p.y)
		var cached_h := tgen.cached_height_at(p.x, p.y)
		assert_almost_eq(cached_h, exact_h, 0.001, "Cached height matches exact height at %s" % str(p))
		assert_almost_eq(tgen.quantized_height_at(p.x, p.y), roundf(exact_h * 2.0) * 0.5, 0.001, "Quantized height matches at %s" % str(p))
		assert_eq(tgen.cached_surface_at(p.x, p.y), tgen.surface_at(p.x, p.y), "Cached surface matches at %s" % str(p))

	assert_almost_eq(tgen.cached_height_at(0.0, 0.0), 0.0, 0.001, "City center is 0.0")
	assert_lt(tgen.cached_height_at(0.0, -30.0), -0.8, "River channel is < -0.8")
	assert_almost_eq(tgen.cached_height_at(0.0, -176.0), 3.0, 0.001, "Boss plateau is 3.0")

	# Buy plot (2, 0) => [20..40] x [-20..0] and verify incremental cache refresh flattens it to 0.0
	var next_plots := ts.owned_plots.duplicate()
	next_plots[Vector2i(2, 0)] = true
	tgen.set_owned_plots(next_plots)
	assert_almost_eq(tgen.cached_height_at(30.0, -10.0), 0.0, 0.001, "New plot center flattened in cache")
	assert_almost_eq(tgen.quantized_height_at(30.0, -10.0), 0.0, 0.001, "New plot quantized height is 0.0")


func test_ac89_terrain_view_chunked_greedy_meshing_and_partial_rebuild() -> void:
	var cfg := _load_world_cfg()
	var tgen := TerrainGen.new(cfg, int(cfg.get("seed", 20261223)))
	var ts := TerritorySystem.new()
	tgen.set_owned_plots(ts.owned_plots)

	var tv := TerrainView.new()
	add_child_autofree(tv)
	tv.build(tgen)

	assert_eq(tv.chunk_count(), 100, "400x380m map splits into 10x10 = 100 chunks of 40x40m")
	# Chunked 2D Greedy Meshing reduces total triangles drastically vs >125k unmerged.
	assert_lt(tv.total_triangles, 56000, "Greedy meshing drastically reduces total triangles vs ~125k unmerged")
	assert_gt(tv.total_triangles, 500, "Terrain still contains valid geometry")

	# Partial chunk rebuild when purchasing plot (2, 0) => [20..40] x [-20..0]
	var next_plots := ts.owned_plots.duplicate()
	next_plots[Vector2i(2, 0)] = true
	tgen.set_owned_plots(next_plots)
	var dirty_rect := Rect2(20.0, -20.0, 20.0, 20.0).grow(26.0)
	var rebuilt := tv.rebuild_chunks_in_rect(tgen, dirty_rect)
	assert_gt(rebuilt, 0, "At least 1 chunk rebuilt")
	assert_lte(rebuilt, 12, "Partial rebuild touches only nearby chunks, not all 100")
	assert_eq(tv.last_rebuilt_chunks, rebuilt, "last_rebuilt_chunks matches return value")
	assert_eq(tv.chunk_count(), 100, "Chunk count preserved after partial rebuild")
	assert_lt(tv.total_triangles, 56000, "Total triangles stays below 56k after partial rebuild")

	# Verify world.tscn no longer includes redundant Ground node
	var w_scene := load("res://scenes/map/world.tscn") as PackedScene
	var w_state := w_scene.get_state()
	var has_ground := false
	for idx in range(w_state.get_node_count()):
		if w_state.get_node_name(idx) == &"Ground":
			has_ground = true
			break
	assert_false(has_ground, "Redundant Ground node removed from world.tscn")


func test_ac90_merged_wall_meshes_shadow_splits_and_prop_culling() -> void:
	var w := _spawn_test_world()

	var ww := w._place_wall_wood_4(Vector3(4, 0, 4))
	var ws := w._place_wall_stone_4(Vector3(6, 0, 4))
	assert_eq(ww.get_child_count(), 1, "Wood wall merges 4 posts into 1 MeshInstance3D")
	assert_eq(ws.get_child_count(), 1, "Stone wall merges 4 posts into 1 MeshInstance3D")
	var ww_mi := ww.get_node_or_null("MergedWallMesh") as MeshInstance3D
	var ws_mi := ws.get_node_or_null("MergedWallMesh") as MeshInstance3D
	assert_not_null(ww_mi, "Wood wall has MergedWallMesh")
	assert_not_null(ws_mi, "Stone wall has MergedWallMesh")
	assert_gt(ww_mi.mesh.get_surface_count(), 0, "Baked wood wall mesh has surfaces")
	assert_gt(ws_mi.mesh.get_surface_count(), 0, "Baked stone wall mesh has surfaces")

	assert_not_null(w._sun_light, "DirectionalLight3D exists")
	assert_eq(w._sun_light.directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "Sun uses 2-split shadows")
	assert_lte(w._sun_light.directional_shadow_max_distance, 150.0, "Sun shadow distance capped <= 150m for diorama camera")

	assert_eq(w._clouds.size(), 0, "OPT-02: Alpha cloud meshes removed to eliminate sky overdraw")

	assert_gt(w._small_deco_props.size(), 0, "Small decorative props tracked")
	for dp in w._small_deco_props:
		if not is_instance_valid(dp):
			continue
		var gis: Array = []
		_collect_nodes_of_type(dp, "MeshInstance3D", gis)
		for g_v in gis:
			var gi := g_v as GeometryInstance3D
			assert_eq(gi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Small deco has shadow OFF")
			assert_gt(gi.visibility_range_end, 0.0, "Small deco has visibility_range_end set")
			assert_lte(gi.visibility_range_end, 150.0, "Small deco culls within 150m")


func test_ac91_distant_enemy_camps_sleep_and_wake_when_player_approaches() -> void:
	var w := _spawn_test_world()
	assert_eq(w._camps.size(), 4, "World has 4 enemy camps")

	w.general.global_position = Vector3(0, 0, 0)
	for s in w._soldier_nodes:
		s.global_position = Vector3(0, 0, 0)
	var player_dicts := w._gather_player_dicts()
	for camp in w._camps:
		camp.step(0.05, player_dicts, w.CAMP_CENTER, CityZone.HALF_SIZE)

	for i in range(w._camps.size()):
		assert_true(w._camps[i].is_dormant, "Camp %d (>52m from player at origin) must sleep" % i)

	# Move general to within 45m of Boss Lair (0, 0, -170)
	w.general.global_position = Vector3(0, 0, -125)
	player_dicts = w._gather_player_dicts()
	for camp in w._camps:
		camp.step(0.4, player_dicts, w.CAMP_CENTER, CityZone.HALF_SIZE)

	assert_false(w._camps[3].is_dormant, "Boss lair wakes up when player is within 45m")
	assert_true(w._camps[1].is_dormant, "Distant camp 2 remains dormant")
	assert_true(w._camps[2].is_dormant, "Distant camp 3 remains dormant")

	# Move general into Camp 0 (-18, 0, -96) aggro range
	w.general.global_position = Vector3(-18, 0, -93)
	player_dicts = w._gather_player_dicts()
	w._camps[0].step(0.4, player_dicts, w.CAMP_CENTER, CityZone.HALF_SIZE)
	w._camps[0].step(0.05, player_dicts, w.CAMP_CENTER, CityZone.HALF_SIZE)
	assert_false(w._camps[0].is_dormant, "Camp 0 wakes up on approach")
	var any_chasing := false
	for e in w._camps[0].enemies:
		if e.state == Enemy.State.CHASE:
			any_chasing = true
			break
	assert_true(any_chasing, "Woken camp enemies engage in CHASE normally")


func test_ac92_combat_fx_and_arrow_pools_reuse_nodes_and_graphics_preset_toggles() -> void:
	var w := _spawn_test_world()

	# 1. Damage number & hit spark pools do not bloat beyond fixed sizes
	for i in range(50):
		CombatFX.spawn_damage_number(w, Vector3(float(i % 5), 0.0, 0.0), 15 + i)
	for i in range(40):
		CombatFX.spawn_hit_sparks(w, Vector3(0.0, 0.0, float(i % 5)))

	var counts := CombatFX.get_pool_counts(w)
	assert_eq(int(counts["dmg"]), CombatFX.DMG_POOL_SIZE, "Damage Label3D pool capped at 24")
	assert_eq(int(counts["sparks"]), CombatFX.SPARK_POOL_SIZE, "Hit sparks pool capped at 16")
	var pool_root := w.get_node_or_null("CombatFXPools")
	assert_not_null(pool_root, "CombatFXPools container exists")
	assert_eq(pool_root.get_child_count(), CombatFX.DMG_POOL_SIZE + CombatFX.SPARK_POOL_SIZE, "Exact pool child count with zero bloat")

	# 2. Arrow pool does not bloat beyond 20 nodes
	for i in range(35):
		w._spawn_arrow(Vector3(0, 0, 0), Vector3(8, 0, float(i % 4)))
	assert_eq(w._arrow_pool.size(), w.ARROW_POOL_SIZE, "Arrow pool capped at 20")
	var arrow_root := w.get_node_or_null("ArrowPool")
	assert_not_null(arrow_root, "ArrowPool container exists")
	assert_eq(arrow_root.get_child_count(), w.ARROW_POOL_SIZE, "ArrowPool child count fixed at 20")

	# 3. Graphics presets: high / medium / low
	w.apply_graphics_preset("high")
	assert_true(w._sun_light.shadow_enabled, "High preset enables shadows")
	assert_almost_eq(w._sun_light.directional_shadow_max_distance, 145.0, 0.1, "High preset shadow range = 145m")
	assert_true(w._world_env.environment.fog_enabled, "High preset enables fog")

	w.apply_graphics_preset("low")
	assert_false(w._sun_light.shadow_enabled, "Low preset disables shadows")
	assert_false(w._world_env.environment.fog_enabled, "Low preset disables fog")
	for dp in w._small_deco_props:
		if is_instance_valid(dp):
			assert_false(dp.visible, "Low preset hides small decorative grass/flowers")
	for rn_d in w._resource_nodes:
		var rn: Node3D = rn_d.get("node")
		if is_instance_valid(rn) and int(rn_d.get("remaining", 1)) > 0:
			assert_true(rn.visible, "Low preset keeps resource trees/mines visible")

	w.apply_graphics_preset("medium")
	assert_true(w._sun_light.shadow_enabled, "Medium preset re-enables shadows")
	assert_almost_eq(w._sun_light.directional_shadow_max_distance, 128.0, 0.1, "Medium preset shadow range = 128m")
	assert_true(w._world_env.environment.fog_enabled, "Medium preset re-enables fog")
	if w.hud != null:
		w.hud._cycle_graphics_preset()
		assert_eq(w.graphics_preset, "low", "HUD button cycles medium -> low")
		w.hud._cycle_graphics_preset()
		assert_eq(w.graphics_preset, "high", "HUD button cycles low -> high")
		w.hud._cycle_graphics_preset()
		assert_eq(w.graphics_preset, "medium", "HUD button cycles high -> medium")


func test_ac93_demand_rate_worker_dispatch_and_indoor_resting() -> void:
	var w := _spawn_test_world()
	# Reset mastery to 1.0x baseline so 9-woodcutter / 6-miner unit demand math is deterministic
	w.worker_mastery_mul = {"woodcutter": 1.0, "miner": 1.0, "builder": 1.0}
	w.worker_mastery_level = {"woodcutter": 1, "miner": 1, "builder": 1}
	w._sync_worker_mastery_systems()
	# Ensure 9 woodcutters and 6 miners exist for deterministic testing
	while w._woodcutters.size() < 9:
		var wc_n := Node3D.new()
		w.add_child(wc_n)
		w._woodcutters.append(w._make_worker_dict(wc_n, "wood"))
	while w._miners.size() < 6:
		var m_n := Node3D.new()
		w.add_child(m_n)
		w._miners.append(w._make_worker_dict(m_n, "stone"))
	if w._builders.is_empty():
		w._spawn_builder_worker()

	var cap := w.stockpile.capacity()
	for rid in ["wood", "stone", "iron_ore"]:
		var need_fill := cap - w.stockpile.stored(rid)
		if need_fill > 0:
			w.stockpile.add_stored(rid, need_fill)
	w._consume_rate_per_sec = {"wood": 0.0, "stone": 0.0, "iron_ore": 0.0}
	w._consume_window = {"wood": 0, "stone": 0, "iron_ore": 0}

	# 1. Storage 100% full -> 0 needed workers, WorkerAI picks -1, workers go RESTING (visible = false)
	assert_eq(w.compute_needed_workers("woodcutter", w._woodcutters.size()), 0, "Full storage needs 0 woodcutters")
	assert_eq(w.compute_needed_workers("miner", w._miners.size()), 0, "Full storage needs 0 miners")
	assert_eq(WorkerAI.pick_resource_index("woodcutter", Vector3.ZERO, Vector3.ZERO, w._resource_nodes, {}, w.stockpile), -1, "Woodcutter skips full wood")
	assert_eq(WorkerAI.pick_resource_index("miner", Vector3.ZERO, Vector3.ZERO, w._resource_nodes, {}, w.stockpile), -1, "Miner skips full stone & iron")

	var drop_w := w._get_dropoff_pos("sawmill")
	for wc in w._woodcutters:
		wc["state"] = "TO_NODE"
		wc["carry"] = 0
		wc["timer"] = 0.0
		(wc["node"] as Node3D).global_position = drop_w
	w._step_woodcutters(0.05) # TO_NODE -> TO_REST
	w._step_woodcutters(0.05) # TO_REST -> RESTING
	for wc in w._woodcutters:
		assert_eq(wc["state"], "RESTING", "Full storage puts woodcutters into RESTING")
		assert_false((wc["node"] as Node3D).visible, "RESTING woodcutter is not rendered")

	# 2. Small deficit (2 wood, 0/s rate) -> wakes ONLY 1 minimal woodcutter
	assert_true(w.stockpile.spend({"wood": 2}), "Spend 2 wood")
	w._consume_rate_per_sec["wood"] = 0.0
	assert_eq(w.compute_needed_workers("woodcutter", 9), 1, "2-wood deficit needs exactly 1 woodcutter")
	w._step_woodcutters(0.05)
	var awake_1 := 0
	for wc in w._woodcutters:
		if wc["state"] == "TO_NODE" and (wc["node"] as Node3D).visible:
			awake_1 += 1
	assert_eq(awake_1, 1, "Exactly 1 woodcutter wakes up for 2-wood deficit")

	# 3. High consumption rate/sec (multiple workshops consuming 2.5 wood/s) scales active workers up
	w._consume_window["wood"] = 0
	w._consume_rate_per_sec["wood"] = 0.0
	w.stockpile.spend({"wood": 3}) # triggers consumed signal (+3)
	w._step_consumption_rates(1.0) # EMA -> 1.5/s
	w.stockpile.spend({"wood": 3})
	w._step_consumption_rates(1.0) # EMA -> 2.25/s
	assert_gt(w._consume_rate_per_sec["wood"], 2.0, "Consumption rate tracked per second")
	var needed_rate := w.compute_needed_workers("woodcutter", 9)
	assert_gte(needed_rate, 5, "High factory consumption rate schedules >= 5 woodcutters continuously")

	# 4. Sudden large deficit (40 wood spent on building) -> wakes >= 8 woodcutters
	assert_true(w.stockpile.spend({"wood": 40}), "Spend 40 wood")
	w._consume_rate_per_sec["wood"] = 0.0
	assert_gte(w.compute_needed_workers("woodcutter", 9), 8, "40-wood deficit needs >= 8 woodcutters")
	w._step_woodcutters(0.05)
	var awake_many := 0
	for wc in w._woodcutters:
		if wc["state"] == "TO_NODE" and (wc["node"] as Node3D).visible:
			awake_many += 1
	assert_gte(awake_many, 8, ">= 8 woodcutters wake up to refill sudden 40-wood drop")

	# 5. Miner skips full stone and only mines iron_ore when iron_ore < cap
	w.stockpile._stored["stone"] = cap
	w.stockpile._stored["iron_ore"] = 0
	var picked_idx := WorkerAI.pick_resource_index("miner", Vector3.ZERO, Vector3.ZERO, w._resource_nodes, {}, w.stockpile)
	assert_gte(picked_idx, 0, "Miner finds node when iron_ore has room")
	assert_eq(w._resource_nodes[picked_idx]["type"], "iron_ore", "Miner skips full stone and picks iron_ore")

	# 6. Idle builder with no damaged buildings enters RESTING (visible = false)
	for bid in w.construction.buildings.keys():
		var b: Dictionary = w.construction.buildings[bid]
		b["ruined"] = false
		b["hp"] = int(b.get("max_hp", 500))
	var bpos_map: Dictionary = {}
	for bid in w.construction.buildings.keys():
		bpos_map[bid] = w._building_world_pos(int(bid))
	var b0: Dictionary = w._builders[0]
	(b0["node"] as Node3D).global_position = w.repair_system.builder_idle_slot_pos(0, w.construction.buildings, bpos_map, w.CAMP_CENTER)
	w._step_builders(0.05, [])
	assert_eq(b0["state"], "RESTING", "Idle builder at hut/hall enters RESTING")
	assert_false((b0["node"] as Node3D).visible, "RESTING builder is hidden")


func _clear_non_hall_buildings(w: World) -> void:
	for bid in w.construction.buildings.keys().duplicate():
		if int(bid) > 1:
			w.construction.grid.remove(int(bid))
			w.construction.buildings.erase(int(bid))
			w._cleanup_removed_building_visuals(int(bid))


func test_rotated_drag_walls_preserve_user_rotation() -> void:
	var w := _spawn_test_world()
	_clear_non_hall_buildings(w)
	w.stockpile.add_stored("wood", 100, true)

	# Simulate stale _placing_rot = 90 from earlier move/edit, then select wall_wood
	w._placing_rot = 90
	w._on_select_building("wall_wood")
	assert_eq(w._placing_rot, 0, "Selecting a new building resets _placing_rot to 0 to match ghost")
	assert_not_null(w._ghost_node, "Ghost node created")
	assert_almost_eq(w._ghost_node.rotation_degrees.y, 0.0, 0.01, "Ghost visual matches 0 deg")

	# User presses R to rotate to 90 deg, then drags 4 walls
	w._placing_rot = 90
	w._ghost_node.rotation_degrees.y = 90.0
	var before_ids := w.construction.buildings.keys()
	w._confirm_drag_walls(Vector2i(2, 2), Vector2i(2, 5))

	var new_ids: Array = []
	for bid in w.construction.buildings.keys():
		if not (bid in before_ids):
			new_ids.append(bid)
	assert_eq(new_ids.size(), 4, "4 dragged walls placed")
	for bid in new_ids:
		assert_eq(int(w.construction.buildings[bid]["rot"]), 90, "Placed wall keeps rot=90")
		var bnode: Node3D = w._building_nodes.get(bid)
		assert_not_null(bnode, "Wall visual spawned")
		assert_almost_eq(bnode.rotation_degrees.y, 90.0, 0.01, "Wall visual keeps 90 deg rotation")


func test_wall_lv3_upgrade_and_walkway_safe_auto_tiling() -> void:
	var w := _spawn_test_world()
	_clear_non_hall_buildings(w)
	w.economy.banked = 5000
	for rid in Stockpile.IDS:
		w.stockpile.add_stored(rid, 500, true)

	# Ensure Town Hall is Lv3
	while w.construction.town_hall_level() < 3:
		assert_true(w.construction.upgrade(1, w.stockpile, w.economy), "Town Hall upgrades toward Lv3")
	assert_eq(w.construction.town_hall_level(), 3, "Town Hall at Lv3")

	# 1. Test wall_wood L-corner auto-tiling & revert on demolish
	var id_c := w.construction.start("wall_wood", Vector2i(3, 3), 0, w.stockpile, w.economy)
	var id_e := w.construction.start("wall_wood", Vector2i(4, 3), 0, w.stockpile, w.economy)
	var id_s := w.construction.start("wall_wood", Vector2i(3, 4), 90, w.stockpile, w.economy)
	for wid in [id_c, id_e, id_s]:
		var b: Dictionary = w.construction.buildings[wid]
		w._spawn_building_visual(wid, b["type"], w._placement_world_pos(b["type"], b["cell"], b["rot"]), b["rot"], b["level"])

	var node_c: Node3D = w._building_nodes[id_c]
	assert_eq(str(node_c.get_meta("wall_shape", "")), "junction_6", "Wood wall L-corner (S+E = 2|4 = 6) auto-joins")
	assert_not_null(node_c.get_node_or_null("MergedWallMesh"), "Corner merges into 1 MeshInstance3D")

	# Demolish South neighbor -> corner reverts cleanly to straight
	assert_true(w.construction.demolish(id_s, w.stockpile, w.economy), "Demolish south wall")
	w._cleanup_removed_building_visuals(id_s)
	w._refresh_wall_and_neighbors(Vector2i(3, 4), false)
	node_c = w._building_nodes[id_c]
	assert_eq(str(node_c.get_meta("wall_shape", "")), "straight", "Reverts to straight after perpendicular wall removed")

	# 2. Test wall_wood -> wall_stone (Lv1) -> wall_stone (Lv3 Great Wall)
	assert_true(w.construction.upgrade(id_c, w.stockpile, w.economy), "wall_wood -> wall_stone Lv1")
	assert_eq(w.construction.buildings[id_c]["type"], "wall_stone")
	assert_eq(int(w.construction.buildings[id_c]["level"]), 1)
	assert_true(w.construction.upgrade(id_c, w.stockpile, w.economy), "wall_stone Lv1 -> Lv3 Great Wall")
	assert_eq(int(w.construction.buildings[id_c]["level"]), 3, "Upgraded to Lv3")
	assert_eq(int(w.construction.buildings[id_c]["max_hp"]), 2000, "Lv3 Great Wall has 2000 HP")

	# 3. Build an L, T, and + intersection of Lv3 walls and verify walkway-safe orientations
	var cells := {
		"center": Vector2i(14, 14),
		"n": Vector2i(14, 13),
		"s": Vector2i(14, 15),
		"e": Vector2i(15, 14),
		"w": Vector2i(13, 14),
		"ne": Vector2i(15, 13),
	}
	var ids := {}
	for k in cells.keys():
		var cid := w.construction.start("wall_stone", cells[k], 0, w.stockpile, w.economy)
		assert_gt(cid, 0, "Placed wall_stone at %s" % k)
		assert_true(w.construction.upgrade(cid, w.stockpile, w.economy), "Upgraded %s to Lv3" % k)
		ids[k] = cid
		var b: Dictionary = w.construction.buildings[cid]
		w._spawn_building_visual(cid, b["type"], w._placement_world_pos(b["type"], b["cell"], b["rot"]), b["rot"], b["level"])

	# Center has N, S, E, W => cross (4-way open walkway), batched into plot-level ArrayMesh
	var n_center: Node3D = w._building_nodes[ids["center"]]
	assert_eq(str(n_center.get_meta("wall_shape", "")), "cross", "4-way center uses open cross walkway")
	var center_plot := TerritorySystem.cell_to_plot(cells["center"])
	assert_true(w._wall_lv3_plot_meshes.has(center_plot), "Plot-level merged Lv3 wall MeshInstance3D created")
	var plot_mi: MeshInstance3D = w._wall_lv3_plot_meshes[center_plot]
	assert_not_null(plot_mi.mesh, "Plot-level Lv3 wall ArrayMesh committed")

	# North (14, 13) has S (center) and E (15, 13) => L-corner opening S+E => 270 deg
	var n_north: Node3D = w._building_nodes[ids["n"]]
	assert_eq(str(n_north.get_meta("wall_shape", "")), "corner", "N node is L-corner")
	assert_almost_eq(float(n_north.get_meta("wall_visual_rot", -1.0)), 270.0, 0.01, "S+E corner opens at 270 deg")

	# East (15, 14) has N (15, 13) and W (center) => L-corner opening N+W => 90 deg
	var n_east: Node3D = w._building_nodes[ids["e"]]
	assert_eq(str(n_east.get_meta("wall_shape", "")), "corner", "E node is L-corner")
	assert_almost_eq(float(n_east.get_meta("wall_visual_rot", -1.0)), 90.0, 0.01, "N+W corner opens at 90 deg")

	# West (13, 14) has only E (center) => straight E-W segment => 90 deg
	var n_west: Node3D = w._building_nodes[ids["w"]]
	assert_eq(str(n_west.get_meta("wall_shape", "")), "segment", "W node is straight E-W segment")
	assert_almost_eq(float(n_west.get_meta("wall_visual_rot", -1.0)), 90.0, 0.01, "E-W segment opens at 90 deg")

	# South (14, 15) has only N (center) => straight N-S segment => 0 deg
	var n_south: Node3D = w._building_nodes[ids["s"]]
	assert_eq(str(n_south.get_meta("wall_shape", "")), "segment", "S node is straight N-S segment")
	assert_almost_eq(float(n_south.get_meta("wall_visual_rot", -1.0)), 0.0, 0.01, "N-S segment opens at 0 deg")

	# Add (14, 12) north of N => N (14, 13) becomes T-junction (N+S+E, missing W => 180 deg)
	var id_nn := w.construction.start("wall_stone", Vector2i(14, 12), 0, w.stockpile, w.economy)
	w.construction.upgrade(id_nn, w.stockpile, w.economy)
	var bnn: Dictionary = w.construction.buildings[id_nn]
	w._spawn_building_visual(id_nn, bnn["type"], w._placement_world_pos(bnn["type"], bnn["cell"], bnn["rot"]), bnn["rot"], bnn["level"])
	n_north = w._building_nodes[ids["n"]]
	assert_eq(str(n_north.get_meta("wall_shape", "")), "t_junction", "N node upgrades to T-junction")
	assert_almost_eq(float(n_north.get_meta("wall_visual_rot", -1.0)), 180.0, 0.01, "N+S+E T-junction opens at 180 deg")









