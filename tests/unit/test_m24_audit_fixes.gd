extends GutTest


class CliffStubTerrain extends TerrainGen:
	func _init() -> void:
		super({}, 20261223)

	func height_at(x: float, z: float) -> float:
		# Vertical 3.0m wall along z = -16 spanning x in [-8, 8]; open pass at |x| > 8
		if absf(z - (-16.0)) <= 2.5 and absf(x) <= 8.0:
			return 3.0
		return 0.0

	func surface_at(_x: float, _z: float) -> int:
		return TerrainGen.Surface.GRASS


func test_worker_ai_spreads_woodcutters_across_directions() -> void:
	var sp := Stockpile.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var nodes := [
		{"type": "wood", "pos": Vector3(-24, 0, -10), "remaining": 40},
		{"type": "wood", "pos": Vector3(24, 0, -12), "remaining": 40},
		{"type": "wood", "pos": Vector3(-12, 0, 25), "remaining": 40},
		{"type": "wood", "pos": Vector3(18, 0, 24), "remaining": 40},
	]
	var assigned := {}
	var chosen_set := {}
	for i in range(4):
		var idx := WorkerAI.pick_resource_index("woodcutter", Vector3.ZERO, Vector3.ZERO, nodes, assigned, sp, {}, rng)
		assert_true(idx >= 0, "Woodcutter %d must pick a valid tree" % i)
		assigned[idx] = int(assigned.get(idx, 0)) + 1
		chosen_set[idx] = true
		assert_true(int(assigned[idx]) <= WorkerAI.MAX_WORKERS_PER_NODE, "At most 2 woodcutters per tree")
	assert_true(chosen_set.size() >= 2, "4 woodcutters must spread across at least 2 trees")


func test_worker_ai_balances_stone_and_iron_ore() -> void:
	var sp := Stockpile.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	# Stone nodes come FIRST in array (simulating ResourceLayout indices 30..45 before iron_ore 46..55)
	var nodes := [
		{"type": "stone", "pos": Vector3(25, 0, 0), "remaining": 40},
		{"type": "stone", "pos": Vector3(-25, 0, 0), "remaining": 40},
		{"type": "iron_ore", "pos": Vector3(0, 0, -45), "remaining": 30},
		{"type": "iron_ore", "pos": Vector3(30, 0, -45), "remaining": 30},
	]

	# Case 1: Stockpile already has more stone than iron_ore -> miner MUST pick iron_ore
	sp.add_stored("stone", 20)
	var idx_iron := WorkerAI.pick_resource_index("miner", Vector3.ZERO, Vector3.ZERO, nodes, {}, sp, {}, rng)
	assert_true(idx_iron == 2 or idx_iron == 3, "Miner must prioritize iron_ore when stone > iron_ore")

	# Case 2: Fresh empty stockpile with 2 miners -> 1 picks stone, 1 picks iron_ore
	var sp2 := Stockpile.new()
	var assigned_counts := {}
	var assigned_types := {"stone": 0, "iron_ore": 0}
	var idx1 := WorkerAI.pick_resource_index("miner", Vector3.ZERO, Vector3.ZERO, nodes, assigned_counts, sp2, assigned_types, rng)
	assigned_counts[idx1] = 1
	var t1: String = nodes[idx1]["type"]
	assigned_types[t1] = 1

	var idx2 := WorkerAI.pick_resource_index("miner", Vector3.ZERO, Vector3.ZERO, nodes, assigned_counts, sp2, assigned_types, rng)
	var t2: String = nodes[idx2]["type"]
	assert_ne(t1, t2, "Two miners on empty stockpile must split between stone and iron_ore")


func test_worker_ai_terrain_path_detours_around_tall_cliff() -> void:
	var tgen := CliffStubTerrain.new()
	var path := WorkerAI.find_terrain_path(Vector3(0, 0, -4), Vector3(0, 0, -28), tgen)
	assert_gt(path.size(), 1, "Path must contain detour waypoints around the 3m cliff")
	var detoured := false
	for wp in path:
		assert_lt(wp.y, 2.0, "Waypoints must never climb onto the 3.0m impassable cliff")
		if absf(wp.x) > 8.0:
			detoured = true
	assert_true(detoured, "Path must detour laterally past |x| > 8.0 around the cliff")


func test_bug01_boss_down_grants_single_500g_victory() -> void:
	var eco := Economy.new(100, 30)
	var army := Army.new()
	var expd := Expedition.new(eco, army)
	var camp := EnemyCamp.new()
	camp.is_boss_camp = true
	var boss := Enemy.new()
	boss.setup(999, "BOSS", Vector3(0, 3.0, -170))
	camp.add_enemy(boss)

	var boss_signals := [0]
	var normal_signals := [0]
	camp.boss_down.connect(func(_id: int):
		boss_signals[0] += 1
		expd.boss_killed()
	)
	camp.enemy_down.connect(func(_id: int, _g: int):
		normal_signals[0] += 1
	)

	boss.take_damage(2000)
	assert_eq(boss_signals[0], 1, "boss_down emitted once")
	assert_eq(normal_signals[0], 0, "enemy_down not double-emitted for boss")
	assert_true(expd.boss_defeated, "boss_defeated flag set")
	assert_eq(eco.banked, 630, "100 banked + 30 pending + 500 boss reward banked once")
	assert_eq(eco.pending, 0, "pending gold banked on victory")
	camp.free()


func test_bug04_perched_tower_archer_stays_elevated_and_shoots() -> void:
	var camp := EnemyCamp.new()
	var archer := Enemy.new()
	archer.is_perched = true
	archer.setup(201, "RANGED", Vector3(-8, 4.8, -55))
	archer.attack_range = 16.0
	camp.add_enemy(archer)

	var shots := [0]
	archer.attacked.connect(func(_tid: int, _amt: int): shots[0] += 1)

	var player_units := [{"id": 0, "position": Vector3(-8, 0.0, -43), "radius": 0.4, "hp": 300, "type": CombatRules.UnitType.NONE}]
	camp.step(0.1, player_units, Vector3.ZERO, CityZone.HALF_SIZE)
	assert_almost_eq(archer.position.y, 4.8, 0.01, "Perched archer never falls off watchtower")
	assert_gt(shots[0], 0, "Perched archer shoots player unit within 16m range")
	camp.free()


func test_bug05_enemy_stops_at_square_city_zone_corner() -> void:
	var e := Enemy.new()
	e.setup(301, "MELEE", Vector3(24, 0, 24))
	e.state = Enemy.State.CHASE
	# Target sits at (18, 0, 18) — inside 40x40 CityZone ([-20,20]) even though distance to (0,0) is 25.4m > 8m
	e.position = Vector3(20.1, 0, 18.0)
	var player_units := [{"id": 0, "position": Vector3(18.0, 0, 18.0), "radius": 0.4, "hp": 300, "type": CombatRules.UnitType.NONE}]
	e.step(0.5, player_units, Vector3.ZERO, CityZone.HALF_SIZE)
	assert_eq(e.velocity, Vector3.ZERO, "Enemy blocked from entering square 40x40 CityZone")
	e.free()


func test_bug09_equipment_upgrades_apply_to_army_stats() -> void:
	var eco := Economy.new(500, 0)
	var sp := Stockpile.new()
	sp.add_stored("iron_ingot", 50)
	sp.add_stored("plank", 50)
	sp.add_stored("stone_block", 50)
	var eq := Equipment.new()
	var army := Army.new()
	var u1 := army.add_unit(CombatRules.UnitType.INFANTRY)
	assert_eq(u1.max_hp, 100)

	assert_true(eq.upgrade_weapon(CombatRules.UnitType.INFANTRY, 1, sp, eco), "Forge lv1 upgrades infantry weapon to 1")
	assert_true(eq.upgrade_armor(CombatRules.UnitType.INFANTRY, 1, sp, eco), "Armory lv1 upgrades infantry armor to 1")
	army.apply_equipment(CombatRules.UnitType.INFANTRY, eq.weapon_levels[CombatRules.UnitType.INFANTRY], eq.armor_levels[CombatRules.UnitType.INFANTRY])

	assert_eq(u1.weapon_level, 1)
	assert_eq(u1.armor_level, 1)
	assert_eq(u1.max_hp, 110, "Infantry HP increased +10% by armor lv1")
	assert_eq(CombatRules.damage(10, u1.level, u1.type, CombatRules.UnitType.INFANTRY, u1.weapon_level), 11, "Infantry damage increased +10% by weapon lv1")

	var u2 := army.add_unit(CombatRules.UnitType.INFANTRY)
	assert_eq(u2.max_hp, 110, "Newly recruited infantry inherits armor lv1")
	assert_eq(u2.weapon_level, 1, "Newly recruited infantry inherits weapon lv1")
