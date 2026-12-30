extends GutTest


func test_ac50_1_walkable_height_at_uses_cache_and_runs_fast() -> void:
	var tg := TerrainGen.new()
	tg.build_cache()

	# Dam bao do chinh xac cac diem cau va vung nuoc sau
	assert_gte(tg.walkable_height_at(0.0, -30.0), 0.05, "AC50.1: Cau da chinh giu do cao >= 0.05m")
	assert_gte(tg.walkable_height_at(170.0, -41.1), 0.05, "AC50.1: Cau dam lay giu do cao >= 0.05m")
	assert_gte(tg.walkable_height_at(189.0, -20.0), 0.05, "AC50.1: Cau nhanh song giu do cao >= 0.05m")
	assert_almost_eq(tg.walkable_height_at(430.0, -200.0), 19.0, 0.5, "AC50.1: San thanh dich cao ~19m")

	# Do hieu nang 10.000 lan goi lien tiep (tuong duong 10 tick x 1.000 linh, phai < 30ms trong GDScript)
	var t0 := Time.get_ticks_usec()
	var acc := 0.0
	for i in range(10000):
		var x := -150.0 + float(i % 700)
		var z := -350.0 + float((i * 7) % 550)
		acc += tg.walkable_height_at(x, z)
	var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	assert_true(acc != 0.0, "AC50.1: Sanity check accumulated height")
	assert_lt(elapsed_ms, 30.0, "AC50.1: 10k walkable_height_at calls must finish under 30 ms (got %.2f ms)" % elapsed_ms)
