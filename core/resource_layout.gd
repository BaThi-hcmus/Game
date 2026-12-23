class_name ResourceLayout
extends RefCounted


static func generate(seed_val: int, terrain: TerrainGen, cfg: Dictionary) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var out: Array[Dictionary] = []

	# 30 trees around city (4-30m outside city edge)
	var tries := 0
	while out.size() < 30 and tries < 1000:
		tries += 1
		var x := rng.randf_range(-50.0, 50.0)
		var z := rng.randf_range(-50.0, 50.0)
		var d := CityZone.distance_to_edge(Vector3(x, 0, z))
		if d >= 4.0 and d <= 30.0 and _valid_spot(x, z, terrain, out):
			out.append({"type": "wood", "pos": Vector3(x, terrain.height_at(x, z), z), "remaining": 40})

	# 16 stone near camp_1 & camp_2
	var stones := 0
	tries = 0
	var c1: Array = cfg.get("camps", {}).get("camp_1", {}).get("center", [0, -48])
	var c2: Array = cfg.get("camps", {}).get("camp_2", {}).get("center", [-50, -75])
	while stones < 16 and tries < 1000:
		tries += 1
		var c: Array = c1 if stones < 8 else c2
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(14.0, 30.0)
		var x := float(c[0]) + cos(ang) * rad
		var z := float(c[1]) + sin(ang) * rad
		if _valid_spot(x, z, terrain, out):
			out.append({"type": "stone", "pos": Vector3(x, terrain.height_at(x, z), z), "remaining": 40})
			stones += 1

	# 10 iron_ore near camp_3 & boss_lair
	var irons := 0
	tries = 0
	var c3: Array = cfg.get("camps", {}).get("camp_3", {}).get("center", [50, -85])
	var cb: Array = cfg.get("camps", {}).get("boss_lair", {}).get("center", [0, -120])
	while irons < 10 and tries < 1000:
		tries += 1
		var c: Array = c3 if irons < 5 else cb
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(14.0, 30.0)
		var x := float(c[0]) + cos(ang) * rad
		var z := float(c[1]) + sin(ang) * rad
		if _valid_spot(x, z, terrain, out):
			out.append({"type": "iron_ore", "pos": Vector3(x, terrain.height_at(x, z), z), "remaining": 30})
			irons += 1

	return out


static func _valid_spot(x: float, z: float, terrain: TerrainGen, existing: Array[Dictionary]) -> bool:
	if terrain.surface_at(x, z) == TerrainGen.Surface.WATER:
		return false
	if terrain.slope_deg_at(x, z) > 20.0:
		return false
	var p := Vector3(x, 0, z)
	for e in existing:
		var ep := Vector3(e["pos"].x, 0, e["pos"].z)
		if p.distance_to(ep) < 3.0:
			return false
	return true
