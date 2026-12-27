extends GutTest


func test_ac45_1_unified_map_preserves_time_scale_and_post_only_mode() -> void:
	var map := StrategicMap.new()
	add_child_autofree(map)
	Engine.time_scale = 1.0

	map.open_map()
	assert_true(map.visible)
	assert_almost_eq(Engine.time_scale, 1.0, 0.001, "AC45.1: Unified StrategicMap keeps normal Engine.time_scale = 1.0")

	var cmd := CommandCenter.new()
	var army := Army.new()
	var pid := cmd.register_post(Vector3(0.0, 0.0, -45.0), 0)
	map.sync_world_state(cmd, army, null, {}, Callable(), [], Vector3.ZERO, {}, [], [])

	# Clicking away from any Guard Post must NOT enter point/line drawing
	map.selected_squad_id = StrategicMap.RESERVE_CARD_ID
	map._try_select_post_at(Vector3(30.0, 0.0, 30.0))
	assert_false(map.has_pending_order(), "AC45.1: Map no longer allows point/line placement away from Guard Posts")

	# Clicking near Guard Post selects post mode
	map._try_select_post_at(Vector3(2.0, 0.0, -45.0))
	assert_true(map.has_pending_order())
	assert_eq(map._pending_mode, "post")
	assert_eq(map._pending_post_id, pid)

	map.close_map()
	assert_false(map.has_pending_order())


func test_ac45_2_map_hover_labels_for_world_and_swamp_landmarks() -> void:
	var map := StrategicMap.new()
	add_child_autofree(map)
	map._canvas.size = Vector2(1000.0, 800.0)
	map._canvas.reset_view()

	var cmd := CommandCenter.new()
	var army := Army.new()
	var pid := cmd.register_post(Vector3(0.0, 0.0, -45.0), 0)
	var bpos_fn := func(_bid: int) -> Vector3: return Vector3.ZERO
	map.sync_world_state(cmd, army, null, {1: {"type": "town_hall", "ruined": false}}, bpos_fn, [], Vector3(10.0, 0.0, 10.0), {}, [], [])
	map.sync_swamp_landmarks(
		[
			{"id": SwampRegion.DAM_TARGET_ID, "pos": SwampTerrain.world_dam_pos(), "kind": "dam"},
			{"id": SwampRegion.CARCASS_TARGET_ID, "pos": SwampTerrain.WORLD_CARCASS_POS, "kind": "carcass"},
			{"id": 9001, "pos": Vector3(165.0, 0.0, 68.0), "kind": "croc"},
			{"id": 9009, "pos": Vector3(182.0, 0.0, 64.0), "kind": "boss"},
		],
		SwampTerrain.WORLD_MOUND_CENTER,
		false,
		false
	)

	var lbl_gen := map._canvas.update_hover_at(map._canvas.world_to_screen(Vector3(10.0, 0.0, 10.0)))
	assert_true("Tướng" in lbl_gen, "Hovering General shows label")

	var lbl_post := map._canvas.update_hover_at(map._canvas.world_to_screen(Vector3(0.0, 0.0, -45.0)))
	assert_true(("Trạm gác #%d" % pid) in lbl_post, "Hovering Guard Post shows post ID label")

	var lbl_smith := map._canvas.update_hover_at(map._canvas.world_to_screen(SwampTerrain.WORLD_MOUND_CENTER))
	assert_true("Thợ rèn" in lbl_smith, "Hovering Blacksmith shows label")

	var lbl_dam := map._canvas.update_hover_at(map._canvas.world_to_screen(SwampTerrain.world_dam_pos()))
	assert_true("Đập gỗ" in lbl_dam, "Hovering Dam shows label")

	var lbl_carc := map._canvas.update_hover_at(map._canvas.world_to_screen(SwampTerrain.WORLD_CARCASS_POS))
	assert_true("Đống xác" in lbl_carc, "Hovering Carcass shows label")

	var lbl_dock := map._canvas.update_hover_at(map._canvas.world_to_screen(SwampTerrain.WORLD_DOCK_POS))
	assert_true("Bến thuyền" in lbl_dock, "Hovering Dock shows label")

	var lbl_bamboo := map._canvas.update_hover_at(map._canvas.world_to_screen(Vector3(125.0, 0.0, 75.0)))
	assert_true("Rừng tre" in lbl_bamboo, "Hovering Bamboo zone shows label")

	var lbl_rocks := map._canvas.update_hover_at(map._canvas.world_to_screen(Vector3(235.0, 0.0, 75.0)))
	assert_true("Bãi đá" in lbl_rocks, "Hovering Rocks zone shows label")
