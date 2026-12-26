extends GutTest


func _load_world_cfg() -> Dictionary:
	var f := FileAccess.open("res://config/world.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


func test_ac28_3_camps_20m_outside_city() -> void:
	var cfg := _load_world_cfg()
	for cname in ["camp_1", "camp_2", "camp_3", "boss_lair"]:
		var cc: Array = cfg["camps"][cname]["center"]
		var d := CityZone.distance_to_edge(Vector3(float(cc[0]), 0, float(cc[1])))
		assert_gte(d, 20.0, "AC28.3: %s is >= 20m from city edge" % cname)


func test_ac28_4_city_zone_bounds() -> void:
	assert_true(CityZone.contains(Vector3(19.9, 0, 0)), "AC28.4: (19.9,0,0) inside")
	assert_false(CityZone.contains(Vector3(20.1, 0, 0)), "AC28.4: (20.1,0,0) outside")
	assert_almost_eq(CityZone.distance_to_edge(Vector3(30, 0, 0)), 10.0, 0.01, "AC28.4: distance_to_edge(30,0,0) == 10")


func test_ac29_1_2_3_4_6_terrain_gen() -> void:
	var cfg := _load_world_cfg()
	var t1 := TerrainGen.new(cfg, 20261223)
	var t2 := TerrainGen.new(cfg, 20261223)
	for i in range(10):
		var x := float(i * 7 - 30)
		var z := float(i * -9)
		assert_almost_eq(t1.height_at(x, z), t2.height_at(x, z), 0.0001, "AC29.1: Deterministic height")

	assert_almost_eq(t1.height_at(0, 0), 0.0, 0.001, "AC29.2: City center flat 0")
	assert_almost_eq(t1.height_at(18, -18), 0.0, 0.001, "AC29.2: City corner flat 0")
	var bc: Array = cfg["camps"]["boss_lair"]["center"]
	assert_almost_eq(t1.height_at(float(bc[0]), float(bc[1])), 3.0, 0.1, "AC29.4: Boss plateau height 3")

	var lc: Array = cfg["lakes"][0]["center"]
	assert_eq(t1.surface_at(float(lc[0]), float(lc[1])), TerrainGen.Surface.WATER, "AC29.6: Lake center is WATER")
	assert_almost_eq(t1.speed_factor_at(float(lc[0]), float(lc[1])), 0.6, 0.01, "AC29.6: Water speed factor 0.6")
	assert_false(t1.is_buildable(float(lc[0]), float(lc[1])), "AC29.6: Water not buildable")
	assert_true(t1.is_buildable(0, 0), "AC29.6: City center buildable")


func test_ac29_8_resource_layout_deterministic() -> void:
	var cfg := _load_world_cfg()
	var t := TerrainGen.new(cfg, 20261223)
	var r1 := ResourceLayout.generate(20261223, t, cfg)
	var r2 := ResourceLayout.generate(20261223, t, cfg)
	assert_eq(r1.size(), 30, "AC29.8 / CAP-03: 16 trees + 8 stone + 6 iron = 30 high-yield nodes")
	assert_eq(r1[0]["pos"], r2[0]["pos"], "AC29.8: Deterministic positions")
