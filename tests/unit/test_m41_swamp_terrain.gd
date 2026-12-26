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
