extends GutTest


func _load_world_cfg() -> Dictionary:
	var f := FileAccess.open("res://config/world.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


func test_territory_purchase_any_plot_flattens_terrain_and_unlocks_grid() -> void:
	var cfg := _load_world_cfg()
	var tgen := TerrainGen.new(cfg, 20261223)
	var ts := TerritorySystem.new()
	var eco := Economy.new(2000, 0)
	var sp := Stockpile.new()
	sp.add_stored("wood", 500, true)
	sp.add_stored("stone", 500, true)
	var c := Construction.new()

	# Pick a distant non-adjacent plot e.g. East-South (3, 2) -> world [40..60] x [20..40], cells [30..39] x [20..29]
	var target_plot := Vector2i(3, 2)
	assert_false(ts.is_plot_owned(target_plot), "Plot (3,2) initially unowned")
	assert_false(ts.is_adjacent_to_owned(target_plot), "User can even pick a non-adjacent valid plot")
	assert_true(ts.is_plot_valid_for_purchase(target_plot, tgen, cfg), "Plot (3,2) is dry valid land")

	# Cannot build on cell (32, 22) before buying plot (3, 2)
	assert_eq(c.start("wall_wood", Vector2i(32, 22), 0, sp, eco), -1, "Cannot place building on unowned plot")

	# Verify terrain at (50, 30) can be uneven (> 0 or noise) before flattening, and becomes strictly 0.0 after purchase!
	var res := ts.purchase_plot(target_plot, eco, sp, tgen, cfg)
	assert_true(bool(res["ok"]), "Purchased plot (3,2) with resources")
	assert_eq(eco.banked, 2000 - 150, "Spent 150 Gold on 1st extra plot")
	assert_eq(sp.stored("wood"), 500 - 60, "Spent 60 Wood")
	assert_eq(sp.stored("stone"), 500 - 40, "Spent 40 Stone")

	tgen.set_owned_plots(ts.owned_plots)
	c.grid.set_owned_plots(ts.owned_plots)
	for sx in [42.0, 50.0, 58.0]:
		for sz in [22.0, 30.0, 38.0]:
			assert_almost_eq(tgen.height_at(sx, sz), 0.0, 0.001, "Purchased plot flattened to 0.0 at (%.0f, %.0f)" % [sx, sz])

	# Now building on cell (32, 22) inside plot (3, 2) succeeds!
	var wid := c.start("wall_wood", Vector2i(32, 22), 0, sp, eco)
	assert_gt(wid, 0, "Building placed cleanly on newly purchased & flattened territory plot")

	# Water plot on the river (0, -1) covering [-20..0] x [-40..-20] (river at z ~ -30) is rejected!
	var river_res := ts.purchase_plot(Vector2i(0, -1), eco, sp, tgen, cfg)
	assert_false(bool(river_res["ok"]), "Cannot buy plot covering river/bridge")


func test_select_all_same_type_batch_upgrade_and_batch_store_to_bag() -> void:
	var real_save := AccountManager.save_path_for("thi")
	var backup_bytes := PackedByteArray()
	var had_real_save := FileAccess.file_exists(real_save)
	if had_real_save:
		backup_bytes = FileAccess.get_file_as_bytes(real_save)

	var w := World.new()
	add_child_autofree(w)
	w._save_path = ""
	w.construction = Construction.new()
	w.building_inventory.clear()
	w.economy.banked = 3000
	w.stockpile.warehouse_count = 3
	for k in ["wood", "stone", "plank", "stone_block", "iron_ingot"]:
		w.stockpile.add_stored(k, 500, true)

	# Upgrade Town Hall to Lv2 so wall_wood -> wall_stone is unlocked
	assert_true(w.construction.upgrade(1, w.stockpile, w.economy))

	# Place 5 wood walls and 1 watchtower Lv2
	var wall_ids: Array[int] = []
	for i in range(5):
		var id := w.construction.start("wall_wood", Vector2i(2 + i, 2), 0, w.stockpile, w.economy)
		assert_gt(id, 0)
		wall_ids.append(id)
	var wt_id := w.construction.start("watchtower", Vector2i(14, 2), 0, w.stockpile, w.economy)
	w.construction.buildings[wt_id]["build_left"] = 0.0
	assert_true(w.construction.upgrade(wt_id, w.stockpile, w.economy), "Watchtower -> Lv2")

	# 1. Select 1 wood wall, press Select All Same Type -> all 5 wood walls selected (not watchtower or town hall)!
	w._edit_mode = true
	w._set_selected_bids([wall_ids[0]])
	w._on_edit_select_all_same()
	assert_eq(w._selected_bids.size(), 5, "Select All Same Type selected all 5 wood walls")

	# 1b. Batch Rotate [R] -> all 5 selected wood walls rotate +90 degrees together!
	w._on_edit_rotate()
	for wid in wall_ids:
		assert_eq(int(w.construction.buildings[wid]["rot"]), 90, "Wall %d batch-rotated to 90 deg" % wid)

	# 2. Batch Upgrade -> all 5 wood walls upgrade to stone walls in ONE action!
	var blocks_before := w.stockpile.stored("stone_block")
	w._on_edit_upgrade()
	for wid in wall_ids:
		assert_eq(str(w.construction.buildings[wid]["type"]), "wall_stone", "Wall %d batch-upgraded to wall_stone" % wid)
	assert_eq(w.stockpile.stored("stone_block"), blocks_before - 20, "Spent 5 * 4 = 20 stone_block")

	# 3. Batch Store to Personal Bag -> all 5 stone walls + Lv2 watchtower stored, preserving level!
	w._set_selected_bids(wall_ids)
	w._on_edit_store_to_inventory()
	assert_eq(w.building_inventory.count_of("wall_stone", 1), 5, "5 stone walls stored in personal bag")
	for wid in wall_ids:
		assert_false(w.construction.buildings.has(wid), "Stored wall removed from map grid")

	w._set_selected_bids([wt_id])
	w._on_edit_store_to_inventory()
	assert_eq(w.building_inventory.count_of("watchtower", 2), 1, "Lv2 Watchtower stored in bag preserving Level 2")

	# 4. Place Lv2 Watchtower back from Bag onto map -> costs 0 resources and restores Level 2 (800 HP)!
	var blocks_mid := w.stockpile.stored("stone_block")
	var item := w.building_inventory.take_building("watchtower", 2)
	assert_true(bool(item["ok"]))
	var restored_wt := w.construction.place_from_inventory("watchtower", int(item["level"]), Vector2i(14, 4), 0, item["paid"], w.stockpile)
	assert_gt(restored_wt, 0, "Placed Watchtower from bag")
	assert_eq(int(w.construction.buildings[restored_wt]["level"]), 2, "Restored Watchtower kept Level 2")
	assert_eq(int(w.construction.buildings[restored_wt]["max_hp"]), 800, "Restored Watchtower has Lv2 800 HP")
	assert_eq(w.stockpile.stored("stone_block"), blocks_mid, "Placing from bag spent 0 resources")

	# 5. Save/Load roundtrip for TerritorySystem and BuildingInventory
	w.territory_system.purchase_plot(Vector2i(2, 2), w.economy, w.stockpile, w._tgen, w._wcfg)
	var saved_plots := w.territory_system.to_save_array()
	var saved_bag := w.building_inventory.to_save_array()
	var ts2 := TerritorySystem.new()
	ts2.load_save_array(saved_plots)
	assert_true(ts2.is_plot_owned(Vector2i(2, 2)), "Expanded plot preserved in save data")
	var inv2 := BuildingInventory.new()
	inv2.load_save_array(saved_bag)
	assert_eq(inv2.count_of("wall_stone", 1), 5, "5 stone walls in bag preserved in save data")

	if had_real_save:
		var wf := FileAccess.open(real_save, FileAccess.WRITE)
		if wf != null:
			wf.store_buffer(backup_bytes)
			wf.close()


func test_hud_compact_dropdown_menu_and_bag_modal_opens_cleanly() -> void:
	var hud := HUD.new()
	add_child_autofree(hud)
	var inv := BuildingInventory.new()
	inv.store_building("wall_wood", 1, {"wood": 5})
	hud.refresh_inventory_ui(inv)

	assert_not_null(hud._menu_btn, "Single compact feature menu button exists")
	assert_not_null(hud._menu_dropdown, "Feature dropdown panel exists")
	assert_false(hud._menu_dropdown.visible, "Dropdown starts collapsed")
	assert_true("(🎒1)" in hud._menu_btn.text, "Menu button shows bag count badge")

	hud.toggle_feature_menu()
	assert_true(hud._menu_dropdown.visible, "Clicking menu icon opens vertical dropdown")

	# Regression test: toggle_bag MUST keep _bag_panel and _bag_backdrop visible!
	hud.toggle_bag()
	assert_true(hud.is_bag_open(), "Bag modal opens and stays visible")
	assert_true(hud._bag_backdrop.visible, "Bag backdrop stays visible")
	assert_false(hud._menu_dropdown.visible, "Opening bag collapses feature dropdown")
