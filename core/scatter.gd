class_name Scatter
extends RefCounted


static func points(seed_val: int, rect: Rect2, density_per_100m2: float, terrain: TerrainGen, exclusions: Array = []) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var area := rect.size.x * rect.size.y
	var target_count := int(round(area * density_per_100m2 / 100.0))
	var out: Array[Vector3] = []
	var tries := 0
	var max_tries := target_count * 4
	while out.size() < target_count and tries < max_tries:
		tries += 1
		var x := rng.randf_range(rect.position.x, rect.end.x)
		var z := rng.randf_range(rect.position.y, rect.end.y)
		if terrain.surface_at(x, z) == TerrainGen.Surface.WATER:
			continue
		if terrain.slope_deg_at(x, z) > 25.0:
			continue
		if CityZone.distance_to_edge(Vector3(x, 0, z)) < 6.0:
			continue
		var excluded := false
		for ex in exclusions:
			var ep: Vector3 = ex.get("pos", Vector3.ZERO)
			var er: float = ex.get("radius", 3.0)
			if Vector2(x - ep.x, z - ep.z).length() < er:
				excluded = true
				break
		if not excluded:
			out.append(Vector3(x, terrain.height_at(x, z), z))
	return out
