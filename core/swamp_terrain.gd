class_name SwampTerrain
extends RefCounted

enum Zone {
	DRY,
	DOCK,
	MUD,
	BAMBOO,
	ROCKS,
	MOUND,
}

const MAP_MIN := -40.0
const MAP_MAX := 40.0

const DOCK_MIN_X := -10.0
const DOCK_MAX_X := 10.0
const DOCK_MIN_Z := 30.0
const DOCK_MAX_Z := 40.0

const MUD_MIN_X := -20.0
const MUD_MAX_X := 15.0
const MUD_MIN_Z := -20.0
const MUD_MAX_Z := 20.0

const BAMBOO_MIN_X := -40.0
const BAMBOO_MAX_X := -22.0
const BAMBOO_MIN_Z := -30.0
const BAMBOO_MAX_Z := 30.0

const ROCKS_MIN_X := 18.0
const ROCKS_MAX_X := 34.0
const ROCKS_MIN_Z := -8.0
const ROCKS_MAX_Z := 16.0

const MOUND_CENTER := Vector3(0.0, 0.0, -32.0)
const MOUND_RADIUS := 6.0

const DAM_POS := Vector3(30.0, 0.0, -28.0)
const CARCASS_POS := Vector3(-21.0, 0.0, 0.0)
const BAIT_POS := Vector3(-10.0, 0.0, 10.0)

const MUD_MULT_CAVALRY := 0.4
const MUD_MULT_OTHER := 0.5
const BAMBOO_ATTACK_REVEAL_S := 3.0

# Real-world placement far East across the river (expanded swamp centered at (240, 100))
const WORLD_CENTER := Vector3(240.0, 0.0, 100.0)
const WORLD_BRIDGE_POS := Vector3(180.0, 0.0, -39.3)
const WORLD_DOCK_POS := Vector3(180.0, 0.0, -31.0)
const WORLD_MOUND_CENTER := Vector3(240.0, 0.0, 100.0)
const WORLD_BOSS_POS := Vector3(254.0, 0.0, 90.0)
const WORLD_CARCASS_POS := Vector3(192.0, 0.0, 95.0)
const WORLD_BAIT_POS := Vector3(212.0, 0.0, 95.0)


static func world_dam_pos() -> Vector3:
	var z := 12.0
	var x := 180.0 + 10.0 * sin((z + 39.0) * 0.06)
	return Vector3(x, 0.0, z)


static func local_to_world(local_pos: Vector3) -> Vector3:
	return Vector3(WORLD_CENTER.x + local_pos.x, local_pos.y, WORLD_CENTER.z + local_pos.z)


static func world_to_local(world_pos: Vector3) -> Vector3:
	return Vector3(world_pos.x - WORLD_CENTER.x, world_pos.y, world_pos.z - WORLD_CENTER.z)


static func get_world_zone(world_pos: Vector3, mud_drained: bool = false) -> int:
	if Vector2(world_pos.x - WORLD_DOCK_POS.x, world_pos.z - WORLD_DOCK_POS.z).length() <= 10.0:
		return Zone.DOCK
	if Vector2(world_pos.x - WORLD_MOUND_CENTER.x, world_pos.z - WORLD_MOUND_CENTER.z).length() <= 11.5:
		return Zone.MOUND
	if world_pos.x >= 120.0 and world_pos.x <= 175.0 and world_pos.z >= 35.0 and world_pos.z <= 175.0:
		return Zone.BAMBOO
	if world_pos.x >= 315.0 and world_pos.x <= 368.0 and world_pos.z >= 45.0 and world_pos.z <= 165.0:
		return Zone.ROCKS
	if not mud_drained and Vector2(world_pos.x - WORLD_CENTER.x, world_pos.z - WORLD_CENTER.z).length() <= 95.0:
		return Zone.MUD
	return Zone.DRY


static func world_speed_multiplier(unit_type: int, world_pos: Vector3, mud_drained: bool = false) -> float:
	if get_world_zone(world_pos, mud_drained) != Zone.MUD:
		return 1.0
	return MUD_MULT_CAVALRY if unit_type == CombatRules.UnitType.CAVALRY else MUD_MULT_OTHER


static func is_world_in_swamp(world_pos: Vector3) -> bool:
	return world_pos.x >= 115.0 and world_pos.x <= 385.0 and world_pos.z >= -48.0 and world_pos.z <= 240.0


static func _in_rect(pos: Vector3, min_x: float, max_x: float, min_z: float, max_z: float) -> bool:
	return pos.x >= min_x and pos.x <= max_x and pos.z >= min_z and pos.z <= max_z


static func is_in_bounds(pos: Vector3) -> bool:
	return _in_rect(pos, MAP_MIN, MAP_MAX, MAP_MIN, MAP_MAX)


static func get_zone(pos: Vector3, mud_drained: bool = false) -> int:
	if _in_rect(pos, DOCK_MIN_X, DOCK_MAX_X, DOCK_MIN_Z, DOCK_MAX_Z):
		return Zone.DOCK
	if not mud_drained and _in_rect(pos, MUD_MIN_X, MUD_MAX_X, MUD_MIN_Z, MUD_MAX_Z):
		return Zone.MUD
	if _in_rect(pos, BAMBOO_MIN_X, BAMBOO_MAX_X, BAMBOO_MIN_Z, BAMBOO_MAX_Z):
		return Zone.BAMBOO
	if _in_rect(pos, ROCKS_MIN_X, ROCKS_MAX_X, ROCKS_MIN_Z, ROCKS_MAX_Z):
		return Zone.ROCKS
	var flat_dist := Vector2(pos.x - MOUND_CENTER.x, pos.z - MOUND_CENTER.z).length()
	if flat_dist <= MOUND_RADIUS:
		return Zone.MOUND
	return Zone.DRY


static func speed_multiplier(unit_type: int, pos: Vector3, mud_drained: bool = false) -> float:
	if get_zone(pos, mud_drained) != Zone.MUD:
		return 1.0
	if unit_type == CombatRules.UnitType.CAVALRY:
		return MUD_MULT_CAVALRY
	return MUD_MULT_OTHER


static func effective_speed(base_speed: float, unit_type: int, pos: Vector3, mud_drained: bool = false) -> float:
	return base_speed * speed_multiplier(unit_type, pos, mud_drained)


static func is_concealed_in_bamboo(pos: Vector3, last_attack_age_s: float) -> bool:
	if get_zone(pos, false) != Zone.BAMBOO:
		return false
	return last_attack_age_s >= BAMBOO_ATTACK_REVEAL_S


static func is_concealed_in_bamboo_world(world_pos: Vector3, last_attack_age_s: float) -> bool:
	if get_world_zone(world_pos, false) != Zone.BAMBOO:
		return false
	return last_attack_age_s >= BAMBOO_ATTACK_REVEAL_S
