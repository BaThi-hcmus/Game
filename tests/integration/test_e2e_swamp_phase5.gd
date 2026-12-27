extends GutTest


func test_e2e_swamp_phase5_unified_map_and_post_dispatch() -> void:
	var map := StrategicMap.new()
	add_child_autofree(map)
	map._canvas.size = Vector2(1000.0, 800.0)

	var cmd := CommandCenter.new()
	var army := Army.new()
	for _i in range(4):
		army.add_unit(CombatRules.UnitType.INFANTRY)
	var sq: Squad = cmd.create_squad_by_counts({1: 4, 2: 0, 3: 0}, army, "Đội Trạm")["squad"]
	var pid := cmd.register_post(Vector3(0.0, 0.0, -50.0), 0)

	map.sync_world_state(cmd, army, null, {}, Callable(), [], SwampTerrain.WORLD_DOCK_POS, {}, [], [])
	map.sync_swamp_landmarks([], SwampTerrain.WORLD_MOUND_CENTER, false, false)

	var dispatched := []
	map.assign_post_requested.connect(func(sid: int, p: int):
		cmd.assign_squad_to_post(sid, p)
		dispatched.append([sid, p])
	)

	map.open_map()
	assert_almost_eq(Engine.time_scale, 1.0, 0.001)
	map._select_squad(sq.id)
	map._try_select_post_at(Vector3(1.0, 0.0, -50.0))
	assert_eq(map._pending_mode, "post")
	map.confirm_pending_order()

	assert_eq(dispatched.size(), 1)
	assert_eq(sq.order_type, Squad.OrderType.GUARD_POST)
	assert_eq(sq.post_id, pid)

	# Hovering mud zone inside swamp produces informative label
	var mud_lbl := map._canvas.update_hover_at(map._canvas.world_to_screen(Vector3(165.0, 0.0, 75.0)))
	assert_true("Đầm bùn" in mud_lbl)
	map.close_map()
