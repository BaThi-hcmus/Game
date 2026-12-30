extends GutTest

const CAVALRY_BASE_SPEED := 7.0
const INFANTRY_BASE_SPEED := 5.5


func test_ac41_1_cavalry_speed_in_mud() -> void:
	var mud_pos := Vector3(0.0, 0.0, 0.0)
	var spd := SwampTerrain.effective_speed(CAVALRY_BASE_SPEED, CombatRules.UnitType.CAVALRY, mud_pos, false)
	assert_almost_eq(spd, 2.8, 0.001, "AC41.1: Cavalry in mud must move at 2.8 m/s")


func test_ac41_2_infantry_speed_in_mud() -> void:
	var mud_pos := Vector3(-10.0, 0.0, 10.0)
	var spd := SwampTerrain.effective_speed(INFANTRY_BASE_SPEED, CombatRules.UnitType.INFANTRY, mud_pos, false)
	assert_almost_eq(spd, 2.75, 0.001, "AC41.2: Infantry in mud must move at 2.75 m/s")


func test_ac41_3_bamboo_concealment_without_recent_attack() -> void:
	var bamboo_pos := Vector3(-30.0, 0.0, 0.0)
	assert_eq(SwampTerrain.get_zone(bamboo_pos), SwampTerrain.Zone.BAMBOO)
	assert_true(SwampTerrain.is_concealed_in_bamboo(bamboo_pos, 5.0), "AC41.3: Unit in bamboo without recent attack is concealed")
	assert_false(SwampTerrain.is_concealed_in_bamboo(bamboo_pos, 2.0), "Unit that attacked within 3s is revealed")


func test_zones_and_drained_mud() -> void:
	assert_eq(SwampTerrain.get_zone(Vector3(0.0, 0.0, 35.0)), SwampTerrain.Zone.DOCK)
	assert_eq(SwampTerrain.get_zone(Vector3(25.0, 0.0, 0.0)), SwampTerrain.Zone.ROCKS)
	assert_eq(SwampTerrain.get_zone(Vector3(0.0, 0.0, -32.0)), SwampTerrain.Zone.MOUND)
	assert_eq(SwampTerrain.get_zone(Vector3(0.0, 0.0, 0.0), true), SwampTerrain.Zone.DRY, "Drained mud becomes dry")
	assert_almost_eq(SwampTerrain.effective_speed(CAVALRY_BASE_SPEED, CombatRules.UnitType.CAVALRY, Vector3.ZERO, true), 7.0, 0.001)


func test_soldier_river_bridges_and_swamp_wading() -> void:
	var f := FileAccess.open("res://config/world.json", FileAccess.READ)
	var cfg: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	f.close()
	var tgen := TerrainGen.new(cfg)
	tgen.build_cache()
	var s := Soldier.new()
	s.terrain_ref = tgen
	add_child_autofree(s)

	# Deep river at (50, -18) outside bridges is blocked
	assert_true(s._is_dir_blocked_ram(Vector3(50.0, 0.0, -12.0), tgen.walkable_height_at(50.0, -12.0), Vector3(0.0, 0.0, -1.0), 6.0), "Deep river must block soldiers")
	# Swamp dock bridge & stream footbridge are passable
	assert_true(Soldier._on_bridge_surface(170.0, -41.1), "Dock bridge at (170, -41.1) passable")
	assert_true(Soldier._on_bridge_surface(189.0, -20.0), "Stream footbridge at (189, -20) passable")
	assert_false(s._is_dir_blocked_ram(Vector3(170.0, 0.0, -39.0), tgen.walkable_height_at(170.0, -39.0), Vector3(0.0, 0.0, -1.0), 2.1), "Dock bridge not blocked")
	assert_false(s._is_dir_blocked_ram(Vector3(187.0, 0.0, -20.0), tgen.walkable_height_at(187.0, -20.0), Vector3(1.0, 0.0, 0.0), 2.0), "Stream footbridge not blocked")
	# Swamp basin shallow water is wadable AND properly submerged (-1.25m below WATER_Y = -0.62)
	assert_false(s._is_dir_blocked_ram(Vector3(220.0, 0.0, 78.0), tgen.walkable_height_at(220.0, 78.0), Vector3(0.0, 0.0, 1.0), 2.0), "Swamp basin must allow soldier wading")
	assert_almost_eq(tgen.walkable_height_at(220.0, 80.0), -1.25, 0.01, "Swamp wading depth must submerge units at -1.25m")
	# Soldier routes from Dock (170, -32) to Swamp (220, 60) via Stream Footbridge (181.5, -20)
	var wp_stream := s._route_via_river_bridge(Vector3(170.0, 0.0, -32.0), Vector3(220.0, 0.0, 60.0))
	assert_almost_eq(wp_stream.x, 181.5, 0.01, "Routes to west entrance of stream footbridge")
	assert_almost_eq(wp_stream.z, -20.0, 0.01)
	# Soldier near Farmer on South bank (168, -35) moving to Farmer (165.4, -34.6) is NOT pulled onto bridge
	var wp_farmer := s._route_via_river_bridge(Vector3(168.0, 0.0, -35.0), Vector3(165.4, 0.0, -34.6))
	assert_almost_eq(wp_farmer.x, 165.4, 0.01, "Not pulled back onto bridge when both on South bank")
