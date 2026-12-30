extends GutTest


func _spawn_clean_world() -> World:
	var scene := load("res://scenes/map/world.tscn") as PackedScene
	var w := scene.instantiate() as World
	add_child_autofree(w)
	# Reset to deterministic clean baseline independent of local user save
	w._save_path = ""
	w._save_dirty = false
	for bid in w.construction.buildings.keys().duplicate():
		if int(bid) > 1:
			w.construction.grid.remove(int(bid))
			w.construction.buildings.erase(int(bid))
			w._cleanup_removed_building_visuals(int(bid))
	for wc in w._woodcutters:
		if is_instance_valid(wc.get("node")):
			(wc["node"] as Node3D).queue_free()
	w._woodcutters.clear()
	for mn in w._miners:
		if is_instance_valid(mn.get("node")):
			(mn["node"] as Node3D).queue_free()
	w._miners.clear()
	for bd in w._builders:
		if is_instance_valid(bd.get("node")):
			(bd["node"] as Node3D).queue_free()
	w._builders.clear()
	w.worker_mastery_mul = {"woodcutter": 1.0, "miner": 1.0, "builder": 1.0}
	w.worker_mastery_level = {"woodcutter": 1, "miner": 1, "builder": 1}
	w._sync_worker_mastery_systems()
	w._flush_dirty_wall_lv3_plots()
	return w


func test_opt01_compatibility_renderer_and_3d_resolution_scaling() -> void:
	assert_eq(
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"gl_compatibility",
		"OPT-01: Renderer switched to gl_compatibility for Intel UHD 620"
	)
	assert_lte(
		int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")),
		2048,
		"OPT-01: Directional shadow map capped at <= 2048"
	)

	var w := _spawn_clean_world()
	var vp := w.get_viewport()
	w.apply_graphics_preset("high")
	assert_almost_eq(vp.scaling_3d_scale, 1.0, 0.01, "High preset uses 100% 3D resolution")
	w.apply_graphics_preset("medium")
	assert_almost_eq(vp.scaling_3d_scale, 0.80, 0.01, "Medium preset uses 80% 3D resolution")
	w.apply_graphics_preset("low")
	assert_almost_eq(vp.scaling_3d_scale, 0.65, 0.01, "Low preset uses 65% 3D resolution")
	w.apply_graphics_preset("high")


func test_opt02_static_sky_localized_opaque_water_and_single_heightmap_collider() -> void:
	var w := _spawn_clean_world()
	assert_eq(w._clouds.size(), 0, "OPT-02: 0 transparent cloud meshes")

	var bakes_before := w._atmo_ctrl.sky_bake_count
	var t_before := w._day_night.t
	w._step_sky_and_clouds(0.016)
	assert_eq(w._world_env.environment.ambient_light_source, Environment.AMBIENT_SOURCE_COLOR, "Color ambient source avoids 60Hz sky cubemap bake")
	assert_eq(w._atmo_ctrl.sky_bake_count, bakes_before, "Sub-frame 60Hz step does not re-bake ProceduralSkyMaterial")
	w._step_sky_and_clouds(150.0)
	assert_ne(w._day_night.t, t_before, "Continuous DayNight cycle advances smoothly over time")

	var tv := w._tview
	assert_not_null(tv, "TerrainView exists")
	assert_not_null(tv._water_node, "Localized water mesh exists")
	assert_not_null(tv._water_node.material_override, "Water has opaque material_override")
	if tv._water_node.material_override is StandardMaterial3D:
		var wmat := tv._water_node.material_override as StandardMaterial3D
		assert_eq(wmat.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, "Water uses opaque material (0 alpha overdraw)")
	else:
		assert_true(tv._water_node.material_override is ShaderMaterial, "Water uses opaque per-pixel depth ShaderMaterial")
	assert_eq(tv._water_node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Water casts no shadow")
	assert_gt(tv.water_triangles, 0, "River & lakes still have water geometry")
	assert_lt(tv.water_triangles, 600, "Greedy localized water uses tiny triangle count instead of full-map alpha plane")

	# Verify all 100 terrain chunk nodes have 0 StaticBody3D trimesh colliders (eliminating 42,692 concave physics triangles!)
	var static_bodies := 0
	for c in tv.get_children():
		if c is StaticBody3D:
			static_bodies += 1
		for sub in c.get_children():
			if sub is StaticBody3D:
				static_bodies += 1
	assert_eq(static_bodies, 0, "OPT-05: 0 StaticBody3D terrain colliders (all units & General clamp via O(1) TerrainGen RAM)")
	assert_not_null(w.general.terrain_ref, "General uses O(1) TerrainGen RAM floor reference")


func test_opt03_chunked_wall_lv3_plot_merging_damage_and_demolish() -> void:
	var w := _spawn_clean_world()
	w.economy.banked = 9000
	for rid in Stockpile.IDS:
		w.stockpile.add_stored(rid, 900, true)
	while w.construction.town_hall_level() < 3:
		assert_true(w.construction.upgrade(1, w.stockpile, w.economy))

	# Place 8 connected wall_stone Lv3 tiles inside plot (1, 1) -> cells [10..19, 10..19]
	var wall_cells: Array[Vector2i] = [
		Vector2i(13, 13), Vector2i(14, 13), Vector2i(15, 13), Vector2i(16, 13),
		Vector2i(13, 14), Vector2i(16, 14),
		Vector2i(13, 15), Vector2i(14, 15),
	]
	var wall_ids: Array[int] = []
	for cell in wall_cells:
		var wid := w.construction.start("wall_stone", cell, 0, w.stockpile, w.economy)
		assert_gt(wid, 0, "Placed wall_stone at %s" % str(cell))
		assert_true(w.construction.upgrade(wid, w.stockpile, w.economy), "Upgraded to Lv3")
		var b: Dictionary = w.construction.buildings[wid]
		w._spawn_building_visual(wid, b["type"], w._placement_world_pos(b["type"], b["cell"], b["rot"]), b["rot"], b["level"])
		wall_ids.append(wid)

	var plot := TerritorySystem.cell_to_plot(Vector2i(13, 13))
	assert_true(w._wall_lv3_plot_meshes.has(plot), "PlotWallLv3 mesh created for plot (1,1)")
	var plot_mi: MeshInstance3D = w._wall_lv3_plot_meshes[plot]
	assert_eq(int(plot_mi.get_meta("merged_tile_count", 0)), 8, "All 8 Lv3 walls merged into 1 plot ArrayMesh")
	assert_eq(plot_mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "Merged Lv3 wall casts shadow on Medium/High preset")
	w.apply_graphics_preset("low")
	assert_eq(plot_mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Merged Lv3 wall disables shadow on Low preset")
	w.apply_graphics_preset("medium")
	assert_lte(plot_mi.mesh.get_surface_count(), 4, "8 Lv3 walls merged into <= 4 material surfaces instead of 40 draw calls")

	# Individual wall holder nodes must have 0 MeshInstance3D children
	for wid in wall_ids:
		var holder: Node3D = w._building_nodes[wid]
		var child_meshes := 0
		for ch in holder.get_children():
			if ch is MeshInstance3D:
				child_meshes += 1
		assert_eq(child_meshes, 0, "Individual Lv3 wall holder has 0 MeshInstance3D children")

	# Ruining 1 Lv3 wall removes it from the merged plot mesh and spawns rubble; repairing puts it back!
	var target_wid := wall_ids[0]
	assert_true(w.construction.take_damage(target_wid, 5000), "Wall ruined")
	w._sync_building_damage_visual(target_wid)
	assert_eq(int(plot_mi.get_meta("merged_tile_count", 0)), 7, "Ruined Lv3 wall excluded from plot mesh")

	w.construction.buildings[target_wid]["hp"] = 2000
	w.construction.buildings[target_wid]["ruined"] = false
	w.construction.set_ruined_passable(target_wid, false)
	w._on_building_repaired(target_wid)
	assert_eq(int(plot_mi.get_meta("merged_tile_count", 0)), 8, "Repaired Lv3 wall re-merged into plot mesh")

	# Demolishing all 8 walls frees the plot mesh node cleanly
	for wid in wall_ids:
		assert_true(w.construction.demolish(wid, w.stockpile, w.economy))
		w._cleanup_removed_building_visuals(wid)
	assert_false(w._wall_lv3_plot_meshes.has(plot), "Empty plot Lv3 wall mesh freed cleanly")


func test_opt04_opt05_cached_raid_buildings_throttled_retarget_and_ram_movement() -> void:
	var w := _spawn_clean_world()
	w.stockpile.add_stored("wood", 200, true)
	var wid := w.construction.start("wall_wood", Vector2i(10, 5), 0, w.stockpile, w.economy)
	var b: Dictionary = w.construction.buildings[wid]
	w._spawn_building_visual(wid, b["type"], w._placement_world_pos(b["type"], b["cell"], b["rot"]), b["rot"], b["level"])

	assert_true(w._raid_bldgs_dirty, "Marked dirty after building placement")
	var re := w._spawn_raider_enemy("MELEE", Vector3(0, 0.2, -55), 0)
	var p_dicts := w._gather_player_dicts()
	w._step_raiders(0.05, p_dicts)
	assert_false(w._raid_bldgs_dirty, "Raid target buildings cache built once and cleared dirty flag")
	assert_gt(re._raid_retarget_timer, 0.25, "Raider caches target for 0.35s instead of rescanning 175 buildings every frame")

	var cached_ref := w._cached_raid_target_bldgs.size()
	w._step_raiders(0.05, p_dicts)
	assert_eq(w._cached_raid_target_bldgs.size(), cached_ref, "Cache reused without rebuilding on clean frame")

	# Verify Soldier moves via RAM terrain clamping without getting stuck or needing test_move
	var s: Soldier = w._soldier_nodes[0]
	assert_not_null(s.terrain_ref, "Soldier has terrain_ref injected")
	var start_p := Vector3(0.0, w._ground_y(0.0, -10.0) + 0.18, -10.0)
	s.global_position = start_p
	var task := w.command_center.ensure_unit_task(s.unit_state.id)
	task["state"] = CommandCenter.AssignState.MOVING_TO_POST
	for _i in range(10):
		s.step_tactical(0.05, task, Vector3(0, 0, -25), Vector3(0, 0, -25), 20.0, 26.0, 0.02, [])
	assert_lt(s.global_position.z, -11.5, "Soldier advances smoothly via O(1) RAM ground movement")


func test_cap01_elite_raider_consolidation_caps_at_14_and_preserves_100_percent_power() -> void:
	var w := _spawn_clean_world()
	w.raid_director.state = RaidDirector.State.ACTIVE

	# Group of 32 raiders: 4 BRUTE (88) + 18 MELEE (108) + 10 RANGED (50) = 246 total power
	var big_group := {
		"index": 0,
		"direction": 0,
		"spawned": true,
		"counts": {"BRUTE": 4, "MELEE": 18, "RANGED": 10},
	}
	var expected_power := 4.0 * Power.enemy_power("BRUTE") + 18.0 * Power.enemy_power("MELEE") + 10.0 * Power.enemy_power("RANGED")
	w._on_raid_group_due(big_group)

	assert_eq(w._raiders.size(), World.MAX_ACTIVE_RAIDERS, "CAP-01: Concurrent active raiders capped at 14")
	var actual_power := 0.0
	var any_elite := false
	for r in w._raiders:
		if r.is_elite:
			any_elite = true
		actual_power += Power.enemy_power(r.kind_name) * r.elite_mul
	assert_true(any_elite, "Excess raiders consolidated into Elite Raiders")
	assert_almost_eq(actual_power, expected_power, 0.5, "100% of wave combat power preserved across 14 Elite Raiders")

	# Second group arriving while 14 raiders are still alive queues into _pending_capped_groups instead of exceeding 14
	var second_group := {
		"index": 1,
		"direction": 1,
		"spawned": true,
		"counts": {"MELEE": 6},
	}
	w._on_raid_group_due(second_group)
	assert_eq(w._raiders.size(), World.MAX_ACTIVE_RAIDERS, "Second group never pushes active raiders above 14")
	assert_eq(w._pending_capped_groups.size(), 1, "Second group queued safely until screen slots open")

	# Kill 4 raiders -> pending group automatically spawns into free slots without exceeding 14
	for i in range(4):
		var r_kill: Enemy = w._raiders[i]
		r_kill.take_damage(99999)
	w._step_raiders(0.05, w._gather_player_dicts())
	assert_eq(w._pending_capped_groups.size(), 0, "Queued group spawned once screen slots freed")
	assert_lte(w._living_raider_count(), World.MAX_ACTIVE_RAIDERS, "Living raiders still <= 14 after reinforcement")


func test_cap02_worker_caps_and_legacy_35_worker_save_mastery_migration() -> void:
	var tmp_save := "user://test_m40_legacy_migration.json"
	var legacy := SaveData.new_game()
	legacy["gold"] = 1200
	legacy["workers"] = {"woodcutter": 9, "miner": 14, "builder": 12}
	assert_eq(SaveData.write(legacy, tmp_save), OK, "Wrote legacy 35-worker save")

	var w := _spawn_clean_world()
	w._on_authenticated("test_m40", tmp_save)

	assert_eq(w._woodcutters.size(), World.MAX_WOODCUTTERS, "9 legacy woodcutters capped to 4 3D models")
	assert_eq(w._miners.size(), World.MAX_MINERS, "14 legacy miners capped to 5 3D models")
	assert_eq(w._builders.size(), World.MAX_BUILDERS, "12 legacy builders capped to 4 3D models")
	assert_almost_eq(w.effective_worker_mul("woodcutter"), 9.0 / 4.0, 0.01, "Woodcutter mastery auto-boosted to 2.25x")
	assert_almost_eq(w.effective_worker_mul("miner"), 14.0 / 5.0, 0.01, "Miner mastery auto-boosted to 2.80x")
	assert_almost_eq(w.effective_worker_mul("builder"), 12.0 / 4.0, 0.01, "Builder mastery auto-boosted to 3.00x")
	assert_almost_eq(w.repair_system.builder_mastery_mul, 3.0, 0.01, "RepairSystem speed multiplier synced to 3.0x")

	# Flush save (now saving 4/5/4 workers + worker_mastery) and reload into a fresh world to prove zero loss on 2nd load!
	assert_true(w.flush_auto_save_now(), "Flushed migrated save")
	var w2 := _spawn_clean_world()
	w2._on_authenticated("test_m40", tmp_save)
	w2._save_path = ""
	w._save_path = ""
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))

	assert_eq(w2._woodcutters.size(), 4, "Reloaded save keeps 4 woodcutters")
	assert_eq(w2._miners.size(), 5, "Reloaded save keeps 5 miners")
	assert_eq(w2._builders.size(), 4, "Reloaded save keeps 4 builders")
	assert_almost_eq(w2.effective_worker_mul("woodcutter"), 2.25, 0.01, "Reloaded save preserves 2.25x woodcutter mastery")
	assert_almost_eq(w2.effective_worker_mul("miner"), 2.80, 0.01, "Reloaded save preserves 2.80x miner mastery")
	assert_almost_eq(w2.effective_worker_mul("builder"), 3.00, 0.01, "Reloaded save preserves 3.00x builder mastery")

	# Verify Shop mastery upgrade path from fresh 4 woodcutters at 1.0x -> 1.5x
	var w3 := _spawn_clean_world()
	w3.economy.banked = 1000
	for _i in range(4):
		w3._on_buy_woodcutter()
	assert_eq(w3._woodcutters.size(), 4, "Hired 4 woodcutters up to cap")
	assert_almost_eq(w3.effective_worker_mul("woodcutter"), 1.0, 0.01)
	w3._on_buy_woodcutter() # 5th click upgrades Tinh Thong Lv2 (1.5x) instead of spawning 5th 3D model!
	assert_eq(w3._woodcutters.size(), 4, "Still 4 3D woodcutter models after mastery upgrade")
	assert_almost_eq(w3.effective_worker_mul("woodcutter"), 1.5, 0.01, "Woodcutter mastery upgraded to 1.5x")


func test_cap03_army_cap_40_and_30_double_yield_resource_nodes() -> void:
	assert_eq(Army.MAX_SOLDIERS, 40, "CAP-03: Army cap set to 40 (4 full squads of 10)")
	var w := _spawn_clean_world()
	assert_eq(w._resource_nodes.size(), 30, "CAP-03: 30 scattered resource nodes (16 wood + 8 stone + 6 iron)")

	var wood_total := 0
	var stone_total := 0
	var iron_total := 0
	for rn in w._resource_nodes:
		match str(rn["type"]):
			"wood": wood_total += int(rn["remaining"])
			"stone": stone_total += int(rn["remaining"])
			"iron_ore": iron_total += int(rn["remaining"])
	assert_eq(wood_total, 16 * 80, "16 wood trees carry 80 wood each = 1,280 total")
	assert_eq(stone_total, 8 * 80, "8 stone rocks carry 80 stone each = 640 total")
	assert_eq(iron_total, 6 * 60, "6 iron veins carry 60 iron_ore each = 360 total")

	# Respawn restores 2x yield (80 / 60)
	w._resource_nodes[0]["remaining"] = 0
	w._resource_nodes[0]["respawn_timer"] = 0.05
	w._step_resource_respawns(0.1)
	assert_eq(int(w._resource_nodes[0]["remaining"]), 80, "Respawned wood node restores 80 yield")
