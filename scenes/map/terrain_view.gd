class_name TerrainView
extends Node3D

const CHUNK_COLS := 10
const CHUNK_ROWS := 10
const TERRAIN_SHADER_PATH := "res://assets/shaders/terrain_medieval.gdshader"
const WATER_SHADER_PATH := "res://assets/shaders/water_medieval.gdshader"
const SWAMP_WATER_SHADER_PATH := "res://assets/shaders/swamp_water.gdshader"
const DEFAULT_THEME_PATH := "res://config/medieval_art_theme.tres"
const WATER_Y := -0.62

var art_theme: ArtThemeResource = null
var _terrain_mat: ShaderMaterial = null
var _fallback_mat: StandardMaterial3D = null
var _splat_img: Image = null
var _splat_tex: ImageTexture = null
var _water_depth_img: Image = null
var _water_depth_tex: ImageTexture = null
var _night_factor: float = 0.0

var _chunks: Dictionary = {} # Vector2i(cx, cz) -> {"node": Node3D, "tris": int, "rect": Rect2}
var _water_node: MeshInstance3D = null
var _water_mat: Material = null
var _swamp_water_node: MeshInstance3D = null
var _swamp_water_mat: Material = null
var water_triangles: int = 0
var _bounds_x_min: int = -200
var _bounds_x_max: int = 680
var _bounds_z_min: int = -440
var _bounds_z_max: int = 280
var _step: int = 3
var _tex_noise: Texture2D = null
var _tex_grass: Texture2D = null
var _tex_grass_nrm: Texture2D = null
var _tex_dry_grass: Texture2D = null
var _tex_dirt: Texture2D = null
var _tex_gravel: Texture2D = null
var _tex_dirt_nrm: Texture2D = null
var _tex_rock: Texture2D = null
var _tex_rock_nrm: Texture2D = null

var total_triangles: int = 0
var last_rebuilt_chunks: int = 0


func chunk_count() -> int:
	return _chunks.size()


func apply_art_theme(theme: ArtThemeResource) -> void:
	art_theme = theme
	if _terrain_mat != null and art_theme != null:
		_sync_terrain_shader_params()
	_sync_water_shader_params()


func set_night_factor(nf: float) -> void:
	_night_factor = clampf(nf, 0.0, 1.0)
	if _swamp_water_mat is ShaderMaterial:
		(_swamp_water_mat as ShaderMaterial).set_shader_parameter("night_factor", _night_factor)
	if _water_mat == null or art_theme == null:
		return
	if _water_mat is ShaderMaterial:
		(_water_mat as ShaderMaterial).set_shader_parameter("night_factor", _night_factor)
	elif _water_mat is StandardMaterial3D:
		(_water_mat as StandardMaterial3D).albedo_color = art_theme.water_day_deep_color.lerp(art_theme.water_night_deep_color, _night_factor)


func rebuild(tgen: TerrainGen, x_min: int = -200, x_max: int = 680, z_min: int = -440, z_max: int = 280, step: int = 3) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_chunks.clear()
	_water_node = null
	_water_mat = null
	_swamp_water_node = null
	_swamp_water_mat = null
	total_triangles = 0
	water_triangles = 0
	build(tgen, x_min, x_max, z_min, z_max, step)


func build(tgen: TerrainGen, x_min: int = -200, x_max: int = 680, z_min: int = -440, z_max: int = 280, step: int = 3) -> void:
	_bounds_x_min = x_min
	_bounds_x_max = x_max
	_bounds_z_min = z_min
	_bounds_z_max = z_max
	_step = maxi(3, step)
	_ensure_terrain_material()

	var total_w := x_max - x_min
	var total_d := z_max - z_min
	var rebuilt := 0
	for cx_idx in range(CHUNK_COLS):
		var cx0 := x_min + int(round(float(total_w * cx_idx) / float(CHUNK_COLS)))
		var cx1 := x_min + int(round(float(total_w * (cx_idx + 1)) / float(CHUNK_COLS)))
		cx0 -= posmod(cx0 - x_min, _step)
		if cx_idx < CHUNK_COLS - 1:
			cx1 -= posmod(cx1 - x_min, _step)
		else:
			cx1 = x_max
		for cz_idx in range(CHUNK_ROWS):
			var cz0 := z_min + int(round(float(total_d * cz_idx) / float(CHUNK_ROWS)))
			var cz1 := z_min + int(round(float(total_d * (cz_idx + 1)) / float(CHUNK_ROWS)))
			cz0 -= posmod(cz0 - z_min, _step)
			if cz_idx < CHUNK_ROWS - 1:
				cz1 -= posmod(cz1 - z_min, _step)
			else:
				cz1 = z_max
			_build_chunk(tgen, Vector2i(cx_idx, cz_idx), cx0, cx1, cz0, cz1, _step)
			rebuilt += 1
	last_rebuilt_chunks = rebuilt
	_rebuild_localized_water_mesh(tgen)


func rebuild_chunks_in_rect(tgen: TerrainGen, dirty_rect: Rect2) -> int:
	if _chunks.is_empty():
		rebuild(tgen, _bounds_x_min, _bounds_x_max, _bounds_z_min, _bounds_z_max, _step)
		return last_rebuilt_chunks
	_ensure_terrain_material()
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


func _ensure_terrain_material() -> void:
	if art_theme == null:
		if ResourceLoader.exists(DEFAULT_THEME_PATH):
			art_theme = ResourceLoader.load(DEFAULT_THEME_PATH) as ArtThemeResource
		if art_theme == null:
			art_theme = ArtThemeResource.new()

	if _splat_img == null:
		var res := maxi(64, art_theme.splatmap_resolution)
		_splat_img = Image.create(res, res, false, Image.FORMAT_RGB8)
		_splat_img.fill(Color(0.0, 0.0, 0.0, 1.0))
		_splat_tex = ImageTexture.create_from_image(_splat_img)

	if _terrain_mat == null and ResourceLoader.exists(TERRAIN_SHADER_PATH):
		var sh := ResourceLoader.load(TERRAIN_SHADER_PATH) as Shader
		if sh != null:
			_terrain_mat = ShaderMaterial.new()
			_terrain_mat.shader = sh
	if _terrain_mat != null:
		_sync_terrain_shader_params()
	elif _fallback_mat == null:
		_fallback_mat = StandardMaterial3D.new()
		_fallback_mat.albedo_color = art_theme.grass_moss_color
		_fallback_mat.roughness = 0.94


func _sync_terrain_shader_params() -> void:
	if _terrain_mat == null or art_theme == null:
		return
	_terrain_mat.set_shader_parameter("grass_moss_color", art_theme.grass_moss_color)
	_terrain_mat.set_shader_parameter("grass_dry_color", art_theme.grass_dry_color)
	_terrain_mat.set_shader_parameter("grass_ochre_color", art_theme.grass_ochre_color)
	_terrain_mat.set_shader_parameter("dirt_color", art_theme.dirt_color)
	_terrain_mat.set_shader_parameter("dirt_wet_color", art_theme.dirt_wet_color)
	_terrain_mat.set_shader_parameter("cliff_rock_color", art_theme.cliff_rock_color)
	_terrain_mat.set_shader_parameter("cliff_dark_color", art_theme.cliff_dark_color)
	_terrain_mat.set_shader_parameter("macro_scale", art_theme.terrain_macro_noise_scale)
	_terrain_mat.set_shader_parameter("mid_scale", art_theme.terrain_mid_noise_scale)
	_terrain_mat.set_shader_parameter("detail_scale", art_theme.terrain_detail_noise_scale)
	_terrain_mat.set_shader_parameter("slope_rock_threshold", art_theme.terrain_slope_rock_threshold)
	_terrain_mat.set_shader_parameter("terrain_roughness", art_theme.terrain_roughness)
	_terrain_mat.set_shader_parameter("detail_fade_start", art_theme.detail_fade_start_dist)
	_terrain_mat.set_shader_parameter("detail_fade_end", art_theme.detail_fade_end_dist)
	_terrain_mat.set_shader_parameter("map_bounds", Vector4(
		float(_bounds_x_min),
		float(_bounds_z_min),
		maxf(1.0, float(_bounds_x_max - _bounds_x_min)),
		maxf(1.0, float(_bounds_z_max - _bounds_z_min))
	))
	if _splat_tex != null:
		_terrain_mat.set_shader_parameter("splat_map", _splat_tex)
	if _tex_noise == null and ResourceLoader.exists("res://assets/textures/medieval_noise.png"):
		_tex_noise = load("res://assets/textures/medieval_noise.png") as Texture2D
	if _tex_grass == null and ResourceLoader.exists("res://assets/textures/medieval_grass.png"):
		_tex_grass = load("res://assets/textures/medieval_grass.png") as Texture2D
	if _tex_grass_nrm == null and ResourceLoader.exists("res://assets/textures/medieval_grass_nrm.png"):
		_tex_grass_nrm = load("res://assets/textures/medieval_grass_nrm.png") as Texture2D
	if _tex_dry_grass == null and ResourceLoader.exists("res://assets/textures/medieval_dry_grass.png"):
		_tex_dry_grass = load("res://assets/textures/medieval_dry_grass.png") as Texture2D
	if _tex_dirt == null and ResourceLoader.exists("res://assets/textures/medieval_dirt.png"):
		_tex_dirt = load("res://assets/textures/medieval_dirt.png") as Texture2D
	if _tex_gravel == null and ResourceLoader.exists("res://assets/textures/medieval_gravel.png"):
		_tex_gravel = load("res://assets/textures/medieval_gravel.png") as Texture2D
	if _tex_dirt_nrm == null and ResourceLoader.exists("res://assets/textures/medieval_dirt_nrm.png"):
		_tex_dirt_nrm = load("res://assets/textures/medieval_dirt_nrm.png") as Texture2D
	if _tex_rock == null and ResourceLoader.exists("res://assets/textures/medieval_rock.png"):
		_tex_rock = load("res://assets/textures/medieval_rock.png") as Texture2D
	if _tex_rock_nrm == null and ResourceLoader.exists("res://assets/textures/medieval_rock_nrm.png"):
		_tex_rock_nrm = load("res://assets/textures/medieval_rock_nrm.png") as Texture2D
	if _tex_noise != null:
		_terrain_mat.set_shader_parameter("tex_noise", _tex_noise)
	if _tex_grass != null:
		_terrain_mat.set_shader_parameter("tex_grass", _tex_grass)
	if _tex_grass_nrm != null:
		_terrain_mat.set_shader_parameter("tex_grass_nrm", _tex_grass_nrm)
	if _tex_dry_grass != null:
		_terrain_mat.set_shader_parameter("tex_dry_grass", _tex_dry_grass)
	if _tex_dirt != null:
		_terrain_mat.set_shader_parameter("tex_dirt", _tex_dirt)
	if _tex_gravel != null:
		_terrain_mat.set_shader_parameter("tex_gravel", _tex_gravel)
	if _tex_dirt_nrm != null:
		_terrain_mat.set_shader_parameter("tex_dirt_nrm", _tex_dirt_nrm)
	if _tex_rock != null:
		_terrain_mat.set_shader_parameter("tex_rock", _tex_rock)
	if _tex_rock_nrm != null:
		_terrain_mat.set_shader_parameter("tex_rock_nrm", _tex_rock_nrm)


func update_splatmap(
	tgen: TerrainGen,
	world_cfg: Dictionary,
	buildings: Dictionary,
	grid: BaseGrid,
	camp_center: Vector3 = Vector3.ZERO
) -> void:
	_ensure_terrain_material()
	if _splat_img == null:
		return
	var res := _splat_img.get_width()
	_splat_img.fill(Color(0.0, 0.0, 0.0, 1.0))

	var span_x := maxf(1.0, float(_bounds_x_max - _bounds_x_min))
	var span_z := maxf(1.0, float(_bounds_z_max - _bounds_z_min))

	# 1. Outer Farmland Furrows (Green channel) on flat dry plains outside castle
	var farm_rects := [
		Rect2(-96.0, -18.0, 42.0, 32.0),
		Rect2(-92.0, 22.0, 46.0, 28.0),
		Rect2(36.0, 26.0, 44.0, 30.0),
		Rect2(-44.0, 34.0, 38.0, 26.0),
	]
	for fr in farm_rects:
		_paint_splat_rect(fr, Color(0.0, 0.92, 0.0), tgen, true)

	# 2. World paths from world.json (Red channel = ragged dirt road)
	var road_half := (art_theme.road_width_meters if art_theme != null else 4.8) * 0.5
	for path_arr in world_cfg.get("paths", []):
		if path_arr is Array:
			for i in range(path_arr.size() - 1):
				var a := Vector2(float(path_arr[i][0]), float(path_arr[i][1]))
				var b := Vector2(float(path_arr[i + 1][0]), float(path_arr[i + 1][1]))
				_paint_splat_segment(a, b, road_half, 0.88)

	# 3. Camp rally courtyard dirt
	var camp_r := art_theme.camp_dirt_radius_meters if art_theme != null else 9.0
	_paint_splat_circle(Vector2(camp_center.x, camp_center.z), camp_r, 0.86)

	# 4. Trampled dirt around every building & organic paths from gates/center to buildings
	var gate_positions: Array[Vector2] = [Vector2(camp_center.x, camp_center.z)]
	var bldg_centers: Array[Vector2] = []
	var dirt_margin := art_theme.building_dirt_margin_meters if art_theme != null else 3.2
	for bid in buildings.keys():
		var b: Dictionary = buildings[bid]
		var bt := str(b.get("type", ""))
		var cell: Vector2i = b.get("cell", Vector2i.ZERO)
		var rot := int(b.get("rot", 0))
		var fp := BaseGrid.get_footprint(bt, cell, rot)
		if fp.is_empty():
			continue
		var min_wx := INF
		var max_wx := -INF
		var min_wz := INF
		var max_wz := -INF
		for c in fp:
			var wp := BaseGrid.cell_to_world(c)
			min_wx = minf(min_wx, wp.x - 1.0)
			max_wx = maxf(max_wx, wp.x + 1.0)
			min_wz = minf(min_wz, wp.z - 1.0)
			max_wz = maxf(max_wz, wp.z + 1.0)
		var center_2d := Vector2((min_wx + max_wx) * 0.5, (min_wz + max_wz) * 0.5)
		if bt.begins_with("wall_"):
			_paint_splat_rect(Rect2(min_wx - 1.1, min_wz - 1.1, (max_wx - min_wx) + 2.2, (max_wz - min_wz) + 2.2), Color(0.55, 0.0, 0.0), null, false)
		else:
			_paint_splat_rect(
				Rect2(min_wx - dirt_margin, min_wz - dirt_margin, (max_wx - min_wx) + dirt_margin * 2.0, (max_wz - min_wz) + dirt_margin * 2.0),
				Color(0.92, 0.0, 0.0), null, false
			)
			if bt.begins_with("gate_"):
				gate_positions.append(center_2d)
			else:
				bldg_centers.append(center_2d)

	for bc in bldg_centers:
		var best_anchor := gate_positions[0]
		var best_d := bc.distance_to(best_anchor)
		for gp in gate_positions:
			var d := bc.distance_to(gp)
			if d < best_d:
				best_d = d
				best_anchor = gp
		if best_d <= 48.0:
			_paint_splat_segment(best_anchor, bc, road_half * 0.85, 0.84)

	# 4b. Giant Enemy Citadel: lush green grass plateau with neat dirt/gravel avenues & muddy lake shore
	_paint_splat_segment(Vector2(430.0, -166.0), Vector2(430.0, -226.0), 8.5, 0.96)
	_paint_splat_segment(Vector2(430.0, -258.0), Vector2(430.0, -280.0), 8.5, 0.96)
	_paint_splat_ring(Vector2(430.0, -242.0), 12.0, 17.5, 0.88)
	_paint_splat_segment(Vector2(342.0, -242.0), Vector2(414.0, -242.0), 4.5, 0.90)
	_paint_splat_segment(Vector2(446.0, -242.0), Vector2(518.0, -242.0), 4.5, 0.90)
	_paint_splat_segment(Vector2(354.0, -202.0), Vector2(506.0, -202.0), 4.5, 0.88)
	_paint_splat_segment(Vector2(374.0, -196.0), Vector2(374.0, -322.0), 4.0, 0.84)
	_paint_splat_segment(Vector2(486.0, -196.0), Vector2(486.0, -322.0), 4.0, 0.84)
	for ri in range(CitadelTerrain.RAMP_POINTS.size() - 1):
		_paint_splat_segment(CitadelTerrain.RAMP_POINTS[ri], CitadelTerrain.RAMP_POINTS[ri + 1], CitadelTerrain.RAMP_HALF_W * 0.92, 0.96)
	_paint_splat_segment(Vector2(615.0, -118.0), Vector2(410.0, -96.0), 4.5, 0.90)
	_paint_splat_segment(Vector2(410.0, -96.0), Vector2(260.0, -76.0), 4.0, 0.88)
	_paint_splat_segment(Vector2(260.0, -76.0), Vector2(174.0, -57.0), 3.6, 0.88)

	# 5. Lake muddy shorelines (Blue channel)
	for lake in world_cfg.get("lakes", []):
		var lc: Array = lake.get("center", [0, 0])
		var lr := float(lake.get("radius", 16.0))
		_paint_splat_ring(Vector2(float(lc[0]), float(lc[1])), lr - 1.5, lr + 4.2, 0.85)

	if _splat_tex == null:
		_splat_tex = ImageTexture.create_from_image(_splat_img)
	else:
		_splat_tex.update(_splat_img)
	if _terrain_mat != null:
		_terrain_mat.set_shader_parameter("splat_map", _splat_tex)


func _world_to_splat_px(wx: float, wz: float) -> Vector2i:
	var res := _splat_img.get_width()
	var u := clampf((wx - float(_bounds_x_min)) / maxf(1.0, float(_bounds_x_max - _bounds_x_min)), 0.0, 0.9999)
	var v := clampf((wz - float(_bounds_z_min)) / maxf(1.0, float(_bounds_z_max - _bounds_z_min)), 0.0, 0.9999)
	return Vector2i(int(u * float(res)), int(v * float(res)))


func _splat_px_to_world(px: int, pz: int) -> Vector2:
	var res := float(_splat_img.get_width())
	return Vector2(
		float(_bounds_x_min) + (float(px) + 0.5) / res * float(_bounds_x_max - _bounds_x_min),
		float(_bounds_z_min) + (float(pz) + 0.5) / res * float(_bounds_z_max - _bounds_z_min)
	)


func _paint_splat_rect(r: Rect2, add_col: Color, tgen: TerrainGen, check_dry_unowned: bool) -> void:
	var p0 := _world_to_splat_px(r.position.x, r.position.y)
	var p1 := _world_to_splat_px(r.end.x, r.end.y)
	for pz in range(p0.y, p1.y + 1):
		for px in range(p0.x, p1.x + 1):
			var wp := _splat_px_to_world(px, pz)
			if check_dry_unowned and tgen != null:
				if tgen.cached_surface_at(wp.x, wp.y) == TerrainGen.Surface.WATER or tgen.slope_deg_at(wp.x, wp.y) > 10.0:
					continue
				if tgen._distance_to_city(wp.x, wp.y) < 6.0:
					continue
			var edge_dx := minf(wp.x - r.position.x, r.end.x - wp.x)
			var edge_dz := minf(wp.y - r.position.y, r.end.y - wp.y)
			var soft := clampf(minf(edge_dx, edge_dz) / 2.6, 0.15, 1.0)
			var cur := _splat_img.get_pixel(px, pz)
			_splat_img.set_pixel(px, pz, Color(
				maxf(cur.r, add_col.r * soft),
				maxf(cur.g if add_col.r < 0.2 else 0.0, add_col.g * soft),
				maxf(cur.b, add_col.b * soft),
				1.0
			))


func _paint_splat_circle(center: Vector2, radius: float, strength: float) -> void:
	var p0 := _world_to_splat_px(center.x - radius, center.y - radius)
	var p1 := _world_to_splat_px(center.x + radius, center.y + radius)
	for pz in range(p0.y, p1.y + 1):
		for px in range(p0.x, p1.x + 1):
			var wp := _splat_px_to_world(px, pz)
			var d := wp.distance_to(center)
			if d <= radius:
				var w := smoothstep(radius, radius * 0.45, d) * strength
				var cur := _splat_img.get_pixel(px, pz)
				_splat_img.set_pixel(px, pz, Color(maxf(cur.r, w), cur.g * (1.0 - w), cur.b, 1.0))


func _paint_splat_ring(center: Vector2, r_inner: float, r_outer: float, strength: float) -> void:
	var p0 := _world_to_splat_px(center.x - r_outer, center.y - r_outer)
	var p1 := _world_to_splat_px(center.x + r_outer, center.y + r_outer)
	for pz in range(p0.y, p1.y + 1):
		for px in range(p0.x, p1.x + 1):
			var wp := _splat_px_to_world(px, pz)
			var d := wp.distance_to(center)
			if d >= r_inner and d <= r_outer:
				var mid := (r_inner + r_outer) * 0.5
				var half := maxf(0.5, (r_outer - r_inner) * 0.5)
				var w := (1.0 - absf(d - mid) / half) * strength
				var cur := _splat_img.get_pixel(px, pz)
				_splat_img.set_pixel(px, pz, Color(cur.r, cur.g, maxf(cur.b, w), 1.0))


func _paint_splat_segment(a: Vector2, b: Vector2, half_w: float, strength: float) -> void:
	var pad := 2.4
	var min_x := minf(a.x, b.x) - half_w - pad
	var max_x := maxf(a.x, b.x) + half_w + pad
	var min_z := minf(a.y, b.y) - half_w - pad
	var max_z := maxf(a.y, b.y) + half_w + pad
	var p0 := _world_to_splat_px(min_x, min_z)
	var p1 := _world_to_splat_px(max_x, max_z)
	for pz in range(p0.y, p1.y + 1):
		for px in range(p0.x, p1.x + 1):
			var wp := _splat_px_to_world(px, pz)
			var closest := Geometry2D.get_closest_point_to_segment(wp, a, b)
			var d := wp.distance_to(closest)
			if d <= half_w + pad:
				var w := smoothstep(half_w + pad, half_w * 0.15, d) * strength
				var cur := _splat_img.get_pixel(px, pz)
				_splat_img.set_pixel(px, pz, Color(maxf(cur.r, w), cur.g * (1.0 - w), cur.b, 1.0))


func _sample_smooth_normal(tgen: TerrainGen, wx: float, wz: float) -> Vector3:
	var eps := 1.0
	var hl := tgen.cached_height_at(wx - eps, wz)
	var hr := tgen.cached_height_at(wx + eps, wz)
	var hd := tgen.cached_height_at(wx, wz - eps)
	var hu := tgen.cached_height_at(wx, wz + eps)
	return Vector3(hl - hr, 2.0 * eps, hd - hu).normalized()


func _sample_analytic_normal(tgen: TerrainGen, wx: float, wz: float) -> Vector3:
	var eps := 0.75
	var hl := tgen.height_at(wx - eps, wz)
	var hr := tgen.height_at(wx + eps, wz)
	var hd := tgen.height_at(wx, wz - eps)
	var hu := tgen.height_at(wx, wz + eps)
	return Vector3(hl - hr, 2.0 * eps, hd - hu).normalized()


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
	var v_cols := cols + 1
	var v_rows := rows + 1
	var n_verts := v_cols * v_rows

	var v_heights := PackedFloat32Array()
	v_heights.resize(n_verts)
	var v_normals: Array[Vector3] = []
	v_normals.resize(n_verts)

	for vz in range(v_rows):
		var wz := float(z0 + vz * step) if vz < rows else float(z1)
		var v_off := vz * v_cols
		for vx in range(v_cols):
			var wx := float(x0 + vx * step) if vx < cols else float(x1)
			var vi := v_off + vx
			v_heights[vi] = tgen.cached_height_at(wx, wz)
			v_normals[vi] = _sample_smooth_normal(tgen, wx, wz)

	# Identify strictly coplanar flat cells so flat plains/city merge into crack-free quads while curves stay 2m smooth
	var n_cells := cols * rows
	var flat_flag := PackedByteArray()
	flat_flag.resize(n_cells)
	var flat_h := PackedFloat32Array()
	flat_h.resize(n_cells)
	for rz in range(rows):
		for rx in range(cols):
			var i00 := rz * v_cols + rx
			var i10 := i00 + 1
			var i01 := (rz + 1) * v_cols + rx
			var i11 := i01 + 1
			var h00 := v_heights[i00]
			if absf(v_heights[i10] - h00) < 0.0005 and absf(v_heights[i01] - h00) < 0.0005 and absf(v_heights[i11] - h00) < 0.0005:
				if v_normals[i00].y > 0.9996 and v_normals[i10].y > 0.9996 and v_normals[i01].y > 0.9996 and v_normals[i11].y > 0.9996:
					# Require 1-cell flat buffer around merged cells so greedy quads never create T-junction slits against slopes
					var ring_flat := true
					for nz in range(maxi(0, rz - 1), mini(v_rows - 1, rz + 2) + 1):
						for nx in range(maxi(0, rx - 1), mini(v_cols - 1, rx + 2) + 1):
							if absf(v_heights[nz * v_cols + nx] - h00) >= 0.0005:
								ring_flat = false
								break
						if not ring_flat:
							break
					if ring_flat:
						var ci := rz * cols + rx
						flat_flag[ci] = 1
						flat_h[ci] = h00

	var visited := PackedByteArray()
	visited.resize(n_cells)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri_count := 0

	for rz in range(rows):
		for rx in range(cols):
			var ci := rz * cols + rx
			if visited[ci] != 0:
				continue
			if flat_flag[ci] == 1:
				var h0 := flat_h[ci]
				var w := 1
				while rx + w < cols:
					var ni := rz * cols + (rx + w)
					if visited[ni] != 0 or flat_flag[ni] == 0 or absf(flat_h[ni] - h0) >= 0.0005:
						break
					w += 1
				var d := 1
				while rz + d < rows:
					var row_ok := true
					var roff := (rz + d) * cols
					for k in range(w):
						var ti := roff + (rx + k)
						if visited[ti] != 0 or flat_flag[ti] == 0 or absf(flat_h[ti] - h0) >= 0.0005:
							row_ok = false
							break
					if not row_ok:
						break
					d += 1
				for dz in range(d):
					var voff := (rz + dz) * cols
					for dx in range(w):
						visited[voff + rx + dx] = 1
				var wx0 := float(x0 + rx * step)
				var wx1 := float(x1) if (rx + w >= cols) else float(x0 + (rx + w) * step)
				var wz0 := float(z0 + rz * step)
				var wz1 := float(z1) if (rz + d >= rows) else float(z0 + (rz + d) * step)
				_emit_smooth_quad(
					st,
					Vector3(wx0, h0, wz0), Vector3.UP,
					Vector3(wx1, h0, wz0), Vector3.UP,
					Vector3(wx1, h0, wz1), Vector3.UP,
					Vector3(wx0, h0, wz1), Vector3.UP
				)
				tri_count += 2
			else:
				visited[ci] = 1
				var i00 := rz * v_cols + rx
				var i10 := i00 + 1
				var i01 := (rz + 1) * v_cols + rx
				var i11 := i01 + 1
				var wx0 := float(x0 + rx * step)
				var wx1 := float(x1) if (rx + 1 >= cols) else float(x0 + (rx + 1) * step)
				var wz0 := float(z0 + rz * step)
				var wz1 := float(z1) if (rz + 1 >= rows) else float(z0 + (rz + 1) * step)
				var h00 := v_heights[i00]
				var h10 := v_heights[i10]
				var h01 := v_heights[i01]
				var h11 := v_heights[i11]
				var min_h := minf(minf(h00, h10), minf(h01, h11))
				var max_h := maxf(maxf(h00, h10), maxf(h01, h11))
				# Subdivide cells that cross WATER_Y (including swamp & island shorelines) so rims curve smoothly
				if min_h < WATER_Y + 0.55 and max_h > WATER_Y - 0.85:
					var wxm := (wx0 + wx1) * 0.5
					var wzm := (wz0 + wz1) * 0.5
					var hm0 := tgen.height_at(wxm, wz0)
					var h0m := tgen.height_at(wx0, wzm)
					var hmm := tgen.height_at(wxm, wzm)
					var h1m := tgen.height_at(wx1, wzm)
					var hm1 := tgen.height_at(wxm, wz1)
					var nm0 := _sample_analytic_normal(tgen, wxm, wz0)
					var n0m := _sample_analytic_normal(tgen, wx0, wzm)
					var nmm := _sample_analytic_normal(tgen, wxm, wzm)
					var n1m := _sample_analytic_normal(tgen, wx1, wzm)
					var nm1 := _sample_analytic_normal(tgen, wxm, wz1)
					_emit_smooth_quad(st, Vector3(wx0, h00, wz0), v_normals[i00], Vector3(wxm, hm0, wz0), nm0, Vector3(wxm, hmm, wzm), nmm, Vector3(wx0, h0m, wzm), n0m)
					_emit_smooth_quad(st, Vector3(wxm, hm0, wz0), nm0, Vector3(wx1, h10, wz0), v_normals[i10], Vector3(wx1, h1m, wzm), n1m, Vector3(wxm, hmm, wzm), nmm)
					_emit_smooth_quad(st, Vector3(wx0, h0m, wzm), n0m, Vector3(wxm, hmm, wzm), nmm, Vector3(wxm, hm1, wz1), nm1, Vector3(wx0, h01, wz1), v_normals[i01])
					_emit_smooth_quad(st, Vector3(wxm, hmm, wzm), nmm, Vector3(wx1, h1m, wzm), n1m, Vector3(wx1, h11, wz1), v_normals[i11], Vector3(wxm, hm1, wz1), nm1)
					tri_count += 8
				else:
					_emit_smooth_quad(
						st,
						Vector3(wx0, h00, wz0), v_normals[i00],
						Vector3(wx1, h10, wz0), v_normals[i10],
						Vector3(wx1, h11, wz1), v_normals[i11],
						Vector3(wx0, h01, wz1), v_normals[i01]
					)
					tri_count += 2

	var mesh := ArrayMesh.new()
	if tri_count > 0:
		st.commit(mesh)
		var mat_to_use: Material = _terrain_mat if _terrain_mat != null else _fallback_mat
		if mat_to_use != null and mesh.get_surface_count() > 0:
			mesh.surface_set_material(0, mat_to_use)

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


func _emit_smooth_quad(
	st: SurfaceTool,
	p0: Vector3, n0: Vector3,
	p1: Vector3, n1: Vector3,
	p2: Vector3, n2: Vector3,
	p3: Vector3, n3: Vector3
) -> void:
	st.set_normal(n0)
	st.add_vertex(p0)
	st.set_normal(n1)
	st.add_vertex(p1)
	st.set_normal(n2)
	st.add_vertex(p2)
	st.set_normal(n0)
	st.add_vertex(p0)
	st.set_normal(n2)
	st.add_vertex(p2)
	st.set_normal(n3)
	st.add_vertex(p3)


func _rebuild_localized_water_mesh(tgen: TerrainGen) -> void:
	if tgen == null:
		return
	var w_step := 8
	var cols := maxi(1, int(ceil(float(_bounds_x_max - _bounds_x_min) / float(w_step))))
	var rows := maxi(1, int(ceil(float(_bounds_z_max - _bounds_z_min) / float(w_step))))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_swamp := SurfaceTool.new()
	st_swamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w_tris := 0
	var sw_tris := 0

	# Shallow-to-deep vertex color modulation so lakes/rivers have muddy shallow shores & dark deep centers
	var shallow_mod := Color(1.42, 1.32, 1.02, 1.0)
	var deep_mod := Color(0.76, 0.92, 0.95, 1.0)

	# 1. Swamp basin greedy water (kept ultra-low tri count & separate SwampWaterMesh for UC47.2)
	var sw_cells := PackedByteArray()
	sw_cells.resize(cols * rows)
	for rz in range(rows):
		var wz0 := float(_bounds_z_min + rz * w_step)
		var wz1 := minf(float(_bounds_z_max), wz0 + float(w_step))
		var mid_z := (wz0 + wz1) * 0.5
		for rx in range(cols):
			var wx0 := float(_bounds_x_min + rx * w_step)
			var wx1 := minf(float(_bounds_x_max), wx0 + float(w_step))
			var mid_x := (wx0 + wx1) * 0.5
			var any_water := (
				tgen.cached_height_at(mid_x, mid_z) < WATER_Y + 0.12
				or tgen.cached_height_at(wx0, wz0) < WATER_Y + 0.05
				or tgen.cached_height_at(wx1, wz0) < WATER_Y + 0.05
				or tgen.cached_height_at(wx1, wz1) < WATER_Y + 0.05
				or tgen.cached_height_at(wx0, wz1) < WATER_Y + 0.05
			)
			if not any_water:
				continue
			var in_swamp_basin := mid_x >= 122.0 and mid_x <= 388.0 and mid_z >= 12.0 and mid_z <= 238.0
			if in_swamp_basin:
				sw_cells[rz * cols + rx] = 1
			else:
				# Emit depth-colored water quad tucked cleanly beneath smooth terrain shoreline
				var c00 := shallow_mod.lerp(deep_mod, clampf((WATER_Y - tgen.cached_height_at(wx0, wz0)) / 1.4, 0.0, 1.0))
				var c10 := shallow_mod.lerp(deep_mod, clampf((WATER_Y - tgen.cached_height_at(wx1, wz0)) / 1.4, 0.0, 1.0))
				var c11 := shallow_mod.lerp(deep_mod, clampf((WATER_Y - tgen.cached_height_at(wx1, wz1)) / 1.4, 0.0, 1.0))
				var c01 := shallow_mod.lerp(deep_mod, clampf((WATER_Y - tgen.cached_height_at(wx0, wz1)) / 1.4, 0.0, 1.0))
				_emit_water_quad_colored(
					st,
					Vector3(wx0, WATER_Y, wz0), c00,
					Vector3(wx1, WATER_Y, wz0), c10,
					Vector3(wx1, WATER_Y, wz1), c11,
					Vector3(wx0, WATER_Y, wz1), c01
				)
				w_tris += 2

	var sw_vis := PackedByteArray()
	sw_vis.resize(cols * rows)
	for rz in range(rows):
		for rx in range(cols):
			var idx0 := rz * cols + rx
			if sw_cells[idx0] == 0 or sw_vis[idx0] != 0:
				continue
			var w := 1
			while rx + w < cols and sw_cells[rz * cols + rx + w] != 0 and sw_vis[rz * cols + rx + w] == 0:
				w += 1
			var d := 1
			while rz + d < rows:
				var ok := true
				for k in range(w):
					if sw_cells[(rz + d) * cols + rx + k] == 0 or sw_vis[(rz + d) * cols + rx + k] != 0:
						ok = false
						break
				if not ok:
					break
				d += 1
			for dz in range(d):
				for dx in range(w):
					sw_vis[(rz + dz) * cols + rx + dx] = 1
			var wx := float(_bounds_x_min + rx * w_step)
			var wz := float(_bounds_z_min + rz * w_step)
			var ww := minf(float(_bounds_x_max) - wx, float(w * w_step))
			var wd := minf(float(_bounds_z_max) - wz, float(d * w_step))
			_emit_quad_uv(
				st_swamp,
				Vector3(wx, WATER_Y, wz),
				Vector3(wx + ww, WATER_Y, wz),
				Vector3(wx + ww, WATER_Y, wz + wd),
				Vector3(wx, WATER_Y, wz + wd),
				ww * 0.25,
				wd * 0.25
			)
			sw_tris += 2

	water_triangles = w_tris + sw_tris
	_update_water_depth_texture(tgen)
	var wmesh := ArrayMesh.new()
	if w_tris > 0:
		st.commit(wmesh)
	if _water_node == null or not is_instance_valid(_water_node):
		_water_node = MeshInstance3D.new()
		_water_node.name = "LocalizedWaterMesh"
		_water_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_water_mat = _make_medieval_water_material()
		_water_node.material_override = _water_mat
		add_child(_water_node)
	else:
		_sync_water_shader_params()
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
	else:
		_sync_swamp_water_shader_params()
	_swamp_water_node.position = Vector3.ZERO
	_swamp_water_node.mesh = sw_mesh


func _update_water_depth_texture(tgen: TerrainGen) -> void:
	if tgen == null:
		return
	var dres := 256
	var bytes := PackedByteArray()
	bytes.resize(dres * dres)
	var span_x := maxf(1.0, float(_bounds_x_max - _bounds_x_min))
	var span_z := maxf(1.0, float(_bounds_z_max - _bounds_z_min))
	for pz in range(dres):
		var wz := float(_bounds_z_min) + (float(pz) + 0.5) / float(dres) * span_z
		var row_off := pz * dres
		for px in range(dres):
			var wx := float(_bounds_x_min) + (float(px) + 0.5) / float(dres) * span_x
			var h := tgen.cached_height_at(wx, wz)
			if h < WATER_Y + 0.45:
				var exact_h := tgen.height_at(wx, wz)
				if exact_h < WATER_Y + 0.25:
					bytes[row_off + px] = clampi(int(round(clampf((WATER_Y - exact_h) / 1.85, 0.0, 1.0) * 255.0)), 0, 255)
	_water_depth_img = Image.create_from_data(dres, dres, false, Image.FORMAT_R8, bytes)
	if _water_depth_tex == null:
		_water_depth_tex = ImageTexture.create_from_image(_water_depth_img)
	else:
		_water_depth_tex.update(_water_depth_img)


func _make_medieval_water_material() -> Material:
	if ResourceLoader.exists(WATER_SHADER_PATH):
		var sh := ResourceLoader.load(WATER_SHADER_PATH) as Shader
		if sh != null:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			_water_mat = sm
			_sync_water_shader_params()
			return sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = art_theme.water_day_deep_color if art_theme != null else Color("#2f5556")
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.roughness = 0.24
	mat.metallic = 0.04
	return mat


func _sync_water_shader_params() -> void:
	if not (_water_mat is ShaderMaterial):
		if _water_mat is StandardMaterial3D and art_theme != null:
			(_water_mat as StandardMaterial3D).albedo_color = art_theme.water_day_deep_color
		return
	var sm := _water_mat as ShaderMaterial
	var th := art_theme if art_theme != null else ArtThemeResource.new()
	var day_sh := th.water_day_shallow_color
	var day_dp := th.water_day_deep_color
	var day_md := day_sh.lerp(day_dp, 0.58)
	var ngt_sh := th.water_night_shallow_color
	var ngt_dp := th.water_night_deep_color
	var ngt_md := ngt_sh.lerp(ngt_dp, 0.54)
	sm.set_shader_parameter("day_shore_mud_color", th.dirt_wet_color)
	sm.set_shader_parameter("day_shallow_color", day_sh)
	sm.set_shader_parameter("day_mid_color", day_md)
	sm.set_shader_parameter("day_deep_color", day_dp)
	sm.set_shader_parameter("night_shore_mud_color", th.water_night_shallow_color.darkened(0.28))
	sm.set_shader_parameter("night_shallow_color", ngt_sh)
	sm.set_shader_parameter("night_mid_color", ngt_md)
	sm.set_shader_parameter("night_deep_color", ngt_dp)
	sm.set_shader_parameter("night_factor", _night_factor)
	sm.set_shader_parameter("map_bounds", Vector4(
		float(_bounds_x_min),
		float(_bounds_z_min),
		maxf(1.0, float(_bounds_x_max - _bounds_x_min)),
		maxf(1.0, float(_bounds_z_max - _bounds_z_min))
	))
	if _water_depth_tex != null:
		sm.set_shader_parameter("depth_map", _water_depth_tex)
	if _tex_noise == null and ResourceLoader.exists("res://assets/textures/medieval_noise.png"):
		_tex_noise = load("res://assets/textures/medieval_noise.png") as Texture2D
	if _tex_noise != null:
		sm.set_shader_parameter("tex_noise", _tex_noise)


func _make_swamp_water_material() -> Material:
	if ResourceLoader.exists(SWAMP_WATER_SHADER_PATH):
		var sh := ResourceLoader.load(SWAMP_WATER_SHADER_PATH) as Shader
		if sh != null:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			_swamp_water_mat = sm
			_sync_swamp_water_shader_params()
			return sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2f4438")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.roughness = 0.28
	mat.metallic = 0.05
	return mat


func _sync_swamp_water_shader_params() -> void:
	if not (_swamp_water_mat is ShaderMaterial):
		return
	var sm := _swamp_water_mat as ShaderMaterial
	sm.set_shader_parameter("night_factor", _night_factor)
	sm.set_shader_parameter("map_bounds", Vector4(
		float(_bounds_x_min),
		float(_bounds_z_min),
		maxf(1.0, float(_bounds_x_max - _bounds_x_min)),
		maxf(1.0, float(_bounds_z_max - _bounds_z_min))
	))
	if _water_depth_tex != null:
		sm.set_shader_parameter("depth_map", _water_depth_tex)
	if _tex_noise == null and ResourceLoader.exists("res://assets/textures/medieval_noise.png"):
		_tex_noise = load("res://assets/textures/medieval_noise.png") as Texture2D
	if _tex_noise != null:
		sm.set_shader_parameter("tex_noise", _tex_noise)


func _process(delta: float) -> void:
	if _swamp_water_mat is StandardMaterial3D:
		var swm := _swamp_water_mat as StandardMaterial3D
		swm.uv1_offset.x = fmod(swm.uv1_offset.x + 0.02 * delta, 100.0)
		swm.uv1_offset.y = fmod(swm.uv1_offset.y + 0.02 * delta, 100.0)
	if _water_mat is StandardMaterial3D:
		var wm := _water_mat as StandardMaterial3D
		wm.uv1_offset.x = fmod(wm.uv1_offset.x + 0.012 * delta, 100.0)
		wm.uv1_offset.y = fmod(wm.uv1_offset.y + 0.009 * delta, 100.0)


func _emit_water_quad_colored(
	st: SurfaceTool,
	a: Vector3, ca: Color,
	b: Vector3, cb: Color,
	c: Vector3, cc: Color,
	d: Vector3, cd: Color
) -> void:
	st.set_normal(Vector3.UP)
	st.set_color(ca)
	st.set_uv(Vector2(a.x, a.z))
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.set_color(cb)
	st.set_uv(Vector2(b.x, b.z))
	st.add_vertex(b)
	st.set_normal(Vector3.UP)
	st.set_color(cc)
	st.set_uv(Vector2(c.x, c.z))
	st.add_vertex(c)

	st.set_normal(Vector3.UP)
	st.set_color(ca)
	st.set_uv(Vector2(a.x, a.z))
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.set_color(cc)
	st.set_uv(Vector2(c.x, c.z))
	st.add_vertex(c)
	st.set_normal(Vector3.UP)
	st.set_color(cd)
	st.set_uv(Vector2(d.x, d.z))
	st.add_vertex(d)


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
