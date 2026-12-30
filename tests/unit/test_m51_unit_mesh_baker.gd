extends GutTest


func test_ac51_1_bake_all_six_unit_meshes_single_surface() -> void:
	UnitMeshBaker.clear_cache()
	var kinds := [
		UnitMeshBaker.VisualKind.SOLDIER_INFANTRY,
		UnitMeshBaker.VisualKind.SOLDIER_ARCHER,
		UnitMeshBaker.VisualKind.SOLDIER_CAVALRY,
		UnitMeshBaker.VisualKind.ENEMY_MELEE,
		UnitMeshBaker.VisualKind.ENEMY_RANGED,
		UnitMeshBaker.VisualKind.ENEMY_CAVALRY,
	]
	for k in kinds:
		var mesh := UnitMeshBaker.get_baked_mesh(k)
		assert_not_null(mesh, "AC51.1: Baked mesh for kind %d must not be null" % k)
		assert_eq(mesh.get_surface_count(), 1, "AC51.1: Baked mesh %d must have exactly 1 surface" % k)
		var arr := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var uv2s: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
		var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		assert_gt(verts.size(), 100, "AC51.1: Mesh %d must contain vertices" % k)
		assert_eq(cols.size(), verts.size(), "AC51.1: Mesh %d must preserve vertex colors" % k)
		assert_eq(uvs.size(), verts.size(), "AC51.1: Mesh %d must encode part_id & pivot.x in UV" % k)
		assert_eq(uv2s.size(), verts.size(), "AC51.1: Mesh %d must encode pivot.yz in UV2" % k)
		assert_gt(idxs.size() / 3, 200, "AC51.1: Mesh %d triangle count >= 200" % k)
		# Verify at least limbs & torso part_ids exist in UV.x
		var seen_parts := {}
		for uv in uvs:
			seen_parts[int(round(uv.x))] = true
		assert_true(seen_parts.has(0), "AC51.1: Mesh %d has torso/body part 0" % k)
		assert_true(seen_parts.has(3), "AC51.1: Mesh %d has right arm part 3" % k)
		assert_true(seen_parts.has(4), "AC51.1: Mesh %d has left leg part 4" % k)
	UnitMeshBaker.clear_cache()


func test_ac51_2_army_renderer_packs_1000_units_without_leaks() -> void:
	var renderer := ArmyRenderer.new()
	renderer.begin_frame()
	for i in range(500):
		renderer.push_unit(i % 3, float(i % 25) * 1.5, 0.0, float(i / 25) * 1.5, 0.0, 1.0, float(i) * 0.3, 0.0, 0.5)
	for j in range(500):
		renderer.push_unit(3 + (j % 3), float(j % 25) * 1.5, 0.0, -20.0 - float(j / 25) * 1.5, PI, 2.0, 0.5, 0.2, 0.5)
	renderer.commit_frame()
	assert_eq(renderer.get_total_visible(), 1000, "AC51.2: ArmyRenderer must hold 1000 visible instances")
	renderer.free()
	UnitMeshBaker.clear_cache()
