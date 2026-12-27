class_name TerrainView
extends Node3D

const TILE_NAMES := ["dirt", "grass_top", "grass_side", "sand", "stone"]
const CHUNK_SIZE := 40

static var _shared_mats: Array[StandardMaterial3D] = []

var _chunks: Dictionary = {} # Vector2i(cx, cz) -> {"node": Node3D, "tris": int, "rect": Rect2}
var _water_node: MeshInstance3D = null
var _swamp_water_node: MeshInstance3D = null
var _swamp_water_mat: StandardMaterial3D = null
var water_triangles: int = 0
var _bounds_x_min: int = -200
var _bounds_x_max: int = 280
var _bounds_z_min: int = -220
var _bounds_z_max: int = 220
var _step: int = 2

var total_triangles: int = 0
var last_rebuilt_chunks: int = 0


func chunk_count() -> int:
	return _chunks.size()


func rebuild(tgen: TerrainGen, x_min: int = -200, x_max: int = 280, z_min: int = -220, z_max: int = 220, step: int = 2) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_chunks.clear()
	_water_node = null
	_swamp_water_node = null
	_swamp_water_mat = null
	total_triangles = 0
	water_triangles = 0
	build(tgen, x_min, x_max, z_min, z_max, step)


func build(tgen: TerrainGen, x_min: int = -200, x_max: int = 280, z_min: int = -220, z_max: int = 220, step: int = 2) -> void:
	_bounds_x_min = x_min
	_bounds_x_max = x_max
	_bounds_z_min = z_min
	_bounds_z_max = z_max
	_step = maxi(1, step)
	_ensure_shared_materials()

	var rebuilt := 0
	var cx_idx := 0
	for cx0 in range(x_min, x_max, CHUNK_SIZE):
		var cx1 := mini(cx0 + CHUNK_SIZE, x_max)
		var cz_idx := 0
		for cz0 in range(z_min, z_max, CHUNK_SIZE):
			var cz1 := mini(cz0 + CHUNK_SIZE, z_max)
			_build_chunk(tgen, Vector2i(cx_idx, cz_idx), cx0, cx1, cz0, cz1, _step)
			rebuilt += 1
			cz_idx += 1
		cx_idx += 1
	last_rebuilt_chunks = rebuilt
	_rebuild_localized_water_mesh(tgen)


func rebuild_chunks_in_rect(tgen: TerrainGen, dirty_rect: Rect2) -> int:
	if _chunks.is_empty():
		rebuild(tgen, _bounds_x_min, _bounds_x_max, _bounds_z_min, _bounds_z_max, _step)
		return last_rebuilt_chunks
	_ensure_shared_materials()
	var rebuilt := 0
	for key in _chunks.keys():
		var info: Dictionary = _chunks[key]
		var crect: Rect2 = info["rect"]
		if crect.intersects(dirty_rect, true):
			var cx0 := int(round(crect.position.x))
			var cz0 := int(round(crect.position.y))
			var cx1 := int(round(crect.end.x))
			var cz1 := int(round(crect.end.y))
			_build_chunk(tgen, key, cx0, cx1, cz0, cz1, _step)
			rebuilt += 1
	last_rebuilt_chunks = rebuilt
	if rebuilt > 0:
		_rebuild_localized_water_mesh(tgen)
	return rebuilt


func _rebuild_localized_water_mesh(tgen: TerrainGen) -> void:
	if tgen == null:
		return
	var cols := maxi(1, (_bounds_x_max - _bounds_x_min) / _step)
	var rows := maxi(1, (_bounds_z_max - _bounds_z_min) / _step)
	var n_cells := cols * rows
	var is_water := PackedByteArray()
	is_water.resize(n_cells)
	var half_s := float(_step) * 0.5
	for rz in range(rows):
		var cz := float(_bounds_z_min + rz * _step) + half_s
		var row_off := rz * cols
		for rx in range(cols):
			var cx := float(_bounds_x_min + rx * _step) + half_s
			if tgen.cached_surface_at(cx, cz) == TerrainGen.Surface.WATER or tgen.quantized_height_at(cx, cz) < -0.62:
				is_water[row_off + rx] = 1

	var visited := PackedByteArray()
	visited.resize(n_cells)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_swamp := SurfaceTool.new()
	st_swamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w_tris := 0
	var sw_tris := 0
	const WATER_Y := -0.62
	for rz in range(rows):
		for rx in range(cols):
			var idx0 := rz * cols + rx
			if is_water[idx0] == 0 or visited[idx0] != 0:
				continue
			var w := 1
			while rx + w < cols:
				var n_idx := rz * cols + (rx + w)
				if is_water[n_idx] == 0 or visited[n_idx] != 0:
					break
				w += 1
			var d := 1
			while rz + d < rows:
				var row_ok := true
				var next_off := (rz + d) * cols
				for k in range(w):
					var c_idx := next_off + (rx + k)
					if is_water[c_idx] == 0 or visited[c_idx] != 0:
						row_ok = false
						break
				if not row_ok:
					break
				d += 1
			for dz in range(d):
				var v_off := (rz + dz) * cols
				for dx in range(w):
					visited[v_off + rx + dx] = 1
			var wx := float(_bounds_x_min + rx * _step)
			var wz := float(_bounds_z_min + rz * _step)
			var ww := float(w * _step)
			var wd := float(d * _step)
			var mid_x := wx + ww * 0.5
			var mid_z := wz + wd * 0.5
			var in_swamp_basin := mid_x >= 120.0 and mid_x <= 240.0 and mid_z >= 15.0 and mid_z <= 135.0
			var target_st := st_swamp if in_swamp_basin else st
			_emit_quad_uv(
				target_st,
				Vector3(wx, WATER_Y, wz),
				Vector3(wx + ww, WATER_Y, wz),
				Vector3(wx + ww, WATER_Y, wz + wd),
				Vector3(wx, WATER_Y, wz + wd),
				float(w),
				float(d)
			)
			if in_swamp_basin:
				sw_tris += 2
			else:
				w_tris += 2

	water_triangles = w_tris + sw_tris
	var wmesh := ArrayMesh.new()
	if w_tris > 0:
		st.generate_normals()
		st.commit(wmesh)
	if _water_node == null or not is_instance_valid(_water_node):
		_water_node = MeshInstance3D.new()
		_water_node.name = "LocalizedWaterMesh"
		_water_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.15, 0.50, 0.76, 1.0)
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_water_node.material_override = wmat
		add_child(_water_node)
	_water_node.position = Vector3.ZERO
	_water_node.mesh = wmesh

	var sw_mesh := ArrayMesh.new()
	if sw_tris > 0:
		st_swamp.generate_normals()
		st_swamp.commit(sw_mesh)
	if _swamp_water_node == null or not is_instance_valid(_swamp_water_node):
		_swamp_water_node = MeshInstance3D.new()
		_swamp_water_node.name = "SwampWaterMesh"
		_swamp_water_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_swamp_water_mat = _make_swamp_water_material()
		_swamp_water_node.material_override = _swamp_water_mat
		add_child(_swamp_water_node)
	_swamp_water_node.position = Vector3.ZERO
	_swamp_water_node.mesh = sw_mesh


func _make_swamp_water_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2f4438")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.roughness = 0.28
	mat.metallic = 0.05
	mat.uv1_scale = Vector3(0.35, 0.35, 1.0)
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for py in range(64):
		for px in range(64):
			var ripple := 0.85 + 0.15 * sin(float(px) * 0.29 + cos(float(py) * 0.22) * 1.8) * cos(float(py) * 0.31)
			img.set_pixel(px, py, Color(ripple, ripple, ripple, 1.0))
	mat.albedo_texture = ImageTexture.create_from_image(img)
	return mat


func _process(delta: float) -> void:
	if _swamp_water_mat != null:
		_swamp_water_mat.uv1_offset.x = fmod(_swamp_water_mat.uv1_offset.x + 0.02 * delta, 100.0)
		_swamp_water_mat.uv1_offset.y = fmod(_swamp_water_mat.uv1_offset.y + 0.02 * delta, 100.0)


func _ensure_shared_materials() -> void:
	if _shared_mats.size() == TILE_NAMES.size():
		return
	_shared_mats.clear()
	for tname in TILE_NAMES:
		var path := "res://assets/textures/%s.png" % tname
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
		var mat := StandardMaterial3D.new()
		if tex != null:
			mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.roughness = 0.95
		_shared_mats.append(mat)


func _tile_indices(surf: int) -> Vector2i:
	match surf:
		TerrainGen.Surface.DIRT:
			return Vector2i(0, 0)
		TerrainGen.Surface.SAND:
			return Vector2i(3, 3)
		TerrainGen.Surface.ROCK, TerrainGen.Surface.WATER:
			return Vector2i(4, 4)
	return Vector2i(1, 2) # GRASS: top=grass_top(1), side=grass_side(2)


func _build_chunk(tgen: TerrainGen, key: Vector2i, x0: int, x1: int, z0: int, z1: int, step: int) -> void:
	if _chunks.has(key):
		var old_info: Dictionary = _chunks[key]
		total_triangles -= int(old_info.get("tris", 0))
		var old_node: Node = old_info.get("node")
		if is_instance_valid(old_node):
			remove_child(old_node)
			old_node.free()

	var cols := maxi(1, (x1 - x0) / step)
	var rows := maxi(1, (z1 - z0) / step)
	var n_cells := cols * rows
	var hs := PackedFloat32Array()
	hs.resize(n_cells)
	var top_mats := PackedByteArray()
	top_mats.resize(n_cells)
	var side_mats := PackedByteArray()
	side_mats.resize(n_cells)

	var half_s := float(step) * 0.5
	for rz in range(rows):
		var cz := float(z0 + rz * step) + half_s
		var row_off := rz * cols
		for rx in range(cols):
			var cx := float(x0 + rx * step) + half_s
			var idx := row_off + rx
			hs[idx] = tgen.quantized_height_at(cx, cz)
			var surf := tgen.cached_surface_at(cx, cz)
			var tidx := _tile_indices(surf)
			top_mats[idx] = tidx.x
			side_mats[idx] = tidx.y

	var sts: Array[SurfaceTool] = []
	for i in range(TILE_NAMES.size()):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts.append(st)
	var mat_used := PackedByteArray()
	mat_used.resize(TILE_NAMES.size())
	var tri_count := 0

	# 1. 2D Greedy Meshing for Top Faces
	var visited := PackedByteArray()
	visited.resize(n_cells)
	for rz in range(rows):
		for rx in range(cols):
			var start_idx := rz * cols + rx
			if visited[start_idx] != 0:
				continue
			var h0 := hs[start_idx]
			var m0 := top_mats[start_idx]
			var w := 1
			while rx + w < cols:
				var n_idx := rz * cols + (rx + w)
				if visited[n_idx] != 0 or hs[n_idx] != h0 or top_mats[n_idx] != m0:
					break
				w += 1
			var d := 1
			while rz + d < rows:
				var row_ok := true
				var next_row_off := (rz + d) * cols
				for k in range(w):
					var c_idx := next_row_off + (rx + k)
					if visited[c_idx] != 0 or hs[c_idx] != h0 or top_mats[c_idx] != m0:
						row_ok = false
						break
				if not row_ok:
					break
				d += 1
			for dz in range(d):
				var v_off := (rz + dz) * cols
				for dx in range(w):
					visited[v_off + rx + dx] = 1

			var wx := float(x0 + rx * step)
			var wz := float(z0 + rz * step)
			var ww := float(w * step)
			var wd := float(d * step)
			_emit_quad_uv(sts[m0],
				Vector3(wx, h0, wz),
				Vector3(wx + ww, h0, wz),
				Vector3(wx + ww, h0, wz + wd),
				Vector3(wx, h0, wz + wd),
				float(w), float(d)
			)
			mat_used[m0] = 1
			tri_count += 2

	# 2. 1D Run-Length Greedy Merging for Side Faces
	var s_step := float(step)
	# South (+Z) and North (-Z) edges along X
	for rz in range(rows):
		var wz := float(z0 + rz * step)
		var cz := wz + half_s
		var rx := 0
		while rx < cols:
			var idx := rz * cols + rx
			var h := hs[idx]
			var h_s := hs[(rz + 1) * cols + rx] if rz + 1 < rows else tgen.quantized_height_at(float(x0 + rx * step) + half_s, cz + s_step)
			if h > h_s:
				var sm := side_mats[idx]
				var run := 1
				while rx + run < cols:
					var n_idx := rz * cols + (rx + run)
					var nh := hs[n_idx]
					var nh_s := hs[(rz + 1) * cols + (rx + run)] if rz + 1 < rows else tgen.quantized_height_at(float(x0 + (rx + run) * step) + half_s, cz + s_step)
					if nh != h or nh_s != h_s or side_mats[n_idx] != sm:
						break
					run += 1
				var wx0 := float(x0 + rx * step)
				var ww := float(run * step)
				var vh := maxf(0.25, (h - h_s) / s_step)
				_emit_quad_uv(sts[sm],
					Vector3(wx0, h, wz + s_step),
					Vector3(wx0 + ww, h, wz + s_step),
					Vector3(wx0 + ww, h_s, wz + s_step),
					Vector3(wx0, h_s, wz + s_step),
					float(run), vh
				)
				mat_used[sm] = 1
				tri_count += 2
				rx += run
			else:
				rx += 1

		rx = 0
		while rx < cols:
			var idx := rz * cols + rx
			var h := hs[idx]
			var h_n := hs[(rz - 1) * cols + rx] if rz > 0 else tgen.quantized_height_at(float(x0 + rx * step) + half_s, cz - s_step)
			if h > h_n:
				var sm := side_mats[idx]
				var run := 1
				while rx + run < cols:
					var n_idx := rz * cols + (rx + run)
					var nh := hs[n_idx]
					var nh_n := hs[(rz - 1) * cols + (rx + run)] if rz > 0 else tgen.quantized_height_at(float(x0 + (rx + run) * step) + half_s, cz - s_step)
					if nh != h or nh_n != h_n or side_mats[n_idx] != sm:
						break
					run += 1
				var wx0 := float(x0 + rx * step)
				var ww := float(run * step)
				var vh := maxf(0.25, (h - h_n) / s_step)
				_emit_quad_uv(sts[sm],
					Vector3(wx0 + ww, h, wz),
					Vector3(wx0, h, wz),
					Vector3(wx0, h_n, wz),
					Vector3(wx0 + ww, h_n, wz),
					float(run), vh
				)
				mat_used[sm] = 1
				tri_count += 2
				rx += run
			else:
				rx += 1

	# West (-X) and East (+X) edges along Z
	for rx in range(cols):
		var wx := float(x0 + rx * step)
		var cx := wx + half_s
		var rz := 0
		while rz < rows:
			var idx := rz * cols + rx
			var h := hs[idx]
			var h_w := hs[rz * cols + (rx - 1)] if rx > 0 else tgen.quantized_height_at(cx - s_step, float(z0 + rz * step) + half_s)
			if h > h_w:
				var sm := side_mats[idx]
				var run := 1
				while rz + run < rows:
					var n_idx := (rz + run) * cols + rx
					var nh := hs[n_idx]
					var nh_w := hs[(rz + run) * cols + (rx - 1)] if rx > 0 else tgen.quantized_height_at(cx - s_step, float(z0 + (rz + run) * step) + half_s)
					if nh != h or nh_w != h_w or side_mats[n_idx] != sm:
						break
					run += 1
				var wz0 := float(z0 + rz * step)
				var wd := float(run * step)
				var vh := maxf(0.25, (h - h_w) / s_step)
				_emit_quad_uv(sts[sm],
					Vector3(wx, h, wz0),
					Vector3(wx, h, wz0 + wd),
					Vector3(wx, h_w, wz0 + wd),
					Vector3(wx, h_w, wz0),
					float(run), vh
				)
				mat_used[sm] = 1
				tri_count += 2
				rz += run
			else:
				rz += 1

		rz = 0
		while rz < rows:
			var idx := rz * cols + rx
			var h := hs[idx]
			var h_e := hs[rz * cols + (rx + 1)] if rx + 1 < cols else tgen.quantized_height_at(cx + s_step, float(z0 + rz * step) + half_s)
			if h > h_e:
				var sm := side_mats[idx]
				var run := 1
				while rz + run < rows:
					var n_idx := (rz + run) * cols + rx
					var nh := hs[n_idx]
					var nh_e := hs[(rz + run) * cols + (rx + 1)] if rx + 1 < cols else tgen.quantized_height_at(cx + s_step, float(z0 + (rz + run) * step) + half_s)
					if nh != h or nh_e != h_e or side_mats[n_idx] != sm:
						break
					run += 1
				var wz0 := float(z0 + rz * step)
				var wd := float(run * step)
				var vh := maxf(0.25, (h - h_e) / s_step)
				_emit_quad_uv(sts[sm],
					Vector3(wx + s_step, h, wz0 + wd),
					Vector3(wx + s_step, h, wz0),
					Vector3(wx + s_step, h_e, wz0),
					Vector3(wx + s_step, h_e, wz0 + wd),
					float(run), vh
				)
				mat_used[sm] = 1
				tri_count += 2
				rz += run
			else:
				rz += 1

	var mesh := ArrayMesh.new()
	var surf_idx := 0
	for m_id in range(TILE_NAMES.size()):
		if mat_used[m_id] == 0:
			continue
		sts[m_id].generate_normals()
		sts[m_id].commit(mesh)
		mesh.surface_set_material(surf_idx, _shared_mats[m_id])
		surf_idx += 1

	var chunk_node := Node3D.new()
	chunk_node.name = "Chunk_%d_%d" % [key.x, key.y]
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk_node.add_child(mi)

	add_child(chunk_node)
	_chunks[key] = {
		"node": chunk_node,
		"tris": tri_count,
		"rect": Rect2(float(x0), float(z0), float(x1 - x0), float(z1 - z0)),
	}
	total_triangles += tri_count


func _emit_quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u_rep: float, v_rep: float) -> void:
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(u_rep, 0.0))
	st.add_vertex(b)
	st.set_uv(Vector2(u_rep, v_rep))
	st.add_vertex(c)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(u_rep, v_rep))
	st.add_vertex(c)
	st.set_uv(Vector2(0.0, v_rep))
	st.add_vertex(d)
